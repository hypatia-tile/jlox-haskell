-- | Tree-walk interpreter with injected 'Host' and unified store.
--
-- Runtime state ownership is intentional and mode-specific:
--
-- * __Batch (file) mode__ creates one 'Session', runs the whole file as a
--   single chunk, then discards the session.
-- * __REPL mode__ creates one 'Session' for the process and reuses it across
--   prompts so top-level bindings, heap cells, and resolver locals survive
--   (book jlox behavior).
--
-- 'sessionLocals' accumulates across prompts. 'ExprId's must be unique for the
-- whole session (see 'Lox.Front.Parser.parseFrom'), otherwise a later prompt
-- would overwrite depths for closures still live on the heap.
module Lox.Eval.Interpreter
  ( Session (..),
    newSession,
    interpret,
    interpretInSession,
    interpretCapturing,
    InterpreterResult (..),
  )
where

import Control.Applicative ((<|>))
import Control.Monad (foldM, when)
import Control.Monad.Except (ExceptT, catchError, runExceptT, throwError)
import Control.Monad.IO.Class (MonadIO (..), liftIO)
import Control.Monad.Reader (ReaderT (..), ask, runReaderT)
import Control.Monad.State (StateT, gets, modify, runStateT)
import Data.IORef (newIORef, readIORef)
import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Text (Text)
import qualified Data.Text as T
import Lox.Error (RuntimeError (..))
import Lox.Eval.Env
  ( Env (..),
    Loc (..),
    assignLoc,
    childEnv,
    define,
    emptyEnv,
    getLoc,
    globalEnv,
    locateAt,
  )
import Lox.Eval.Host (Host (..), capturingHost, defaultHost)
import Lox.Eval.Store
  ( HeapCell (..),
    InstanceRecord (..),
    Store (..),
    allocCell,
    emptyStore,
    readCell,
    writeCell,
  )
import Lox.Eval.Value
  ( LoxClass (..),
    LoxFunction (..),
    NativeFn (..),
    Value (..),
    isTruthy,
    stringify,
    valuesEqual,
  )
import Lox.Syntax.Expr
  ( BinaryOp (..),
    Expr (..),
    ExprId,
    LiteralValue (..),
    LogicalOp (..),
    UnaryOp (..),
    resolvableId,
  )
import Lox.Syntax.Stmt (Method (..), Stmt (..))
import Lox.Syntax.Token (Token (..), TokenType (Identifier))

-- | Persistent runtime + resolve state for one batch run or one REPL process.
data Session = Session
  { sessionGlobals :: Env,
    sessionStore :: Store,
    -- | Accumulated resolver depths (book: Interpreter.locals Map).
    sessionLocals :: Map ExprId Int,
    -- | Next free 'ExprId' so REPL chunks never collide with live closures.
    sessionNextExprId :: Int
  }
  deriving (Show)

data InterpState = InterpState
  { stStore :: Store,
    -- | Top-level environment; updated after each successful top-level stmt.
    stGlobals :: Env,
    stLocals :: Map ExprId Int
  }

data InterpException
  = ExRuntime RuntimeError
  | ExReturn Value

newtype Interp a = Interp
  { unInterp :: ReaderT Host (ExceptT InterpException (StateT InterpState IO)) a
  }

instance Functor Interp where
  fmap f (Interp m) = Interp (fmap f m)

instance Applicative Interp where
  pure a = Interp (pure a)
  Interp f <*> Interp a = Interp (f <*> a)

instance Monad Interp where
  Interp m >>= f = Interp (m >>= unInterp . f)

instance MonadIO Interp where
  liftIO io = Interp (liftIO io)

askHost :: Interp Host
askHost = Interp ask

liftEx :: ExceptT InterpException (StateT InterpState IO) a -> Interp a
liftEx = Interp . ReaderT . const

getsI :: (InterpState -> a) -> Interp a
getsI f = liftEx (gets f)

modifyI :: (InterpState -> InterpState) -> Interp ()
modifyI f = liftEx (modify f)

throwE :: InterpException -> Interp a
throwE e = liftEx (throwError e)

catchE :: Interp a -> (InterpException -> Interp a) -> Interp a
catchE (Interp action) handler = Interp $ ReaderT $ \host ->
  catchError (runReaderT action host) $ \ex ->
    runReaderT (unInterp (handler ex)) host

data InterpreterResult
  = Ok
  | RuntimeFailure RuntimeError
  deriving (Eq, Show)

-- | Fresh session with an empty heap and native 'clock' installed once.
newSession :: Host -> IO Session
newSession host = do
  let initial = InterpState emptyStore emptyEnv Map.empty
  (result, st) <-
    runStateT
      ( runExceptT
          ( runReaderT
              ( unInterp $ do
                  env <- installNatives emptyEnv
                  modifyI (\s -> s {stGlobals = env})
                  pure env
              )
              host
          )
      )
      initial
  let base localsEnv =
        Session
          { sessionGlobals = localsEnv,
            sessionStore = stStore st,
            sessionLocals = Map.empty,
            sessionNextExprId = 0
          }
  pure $ case result of
    Right env -> base env
    -- Native install never throws; keep a usable empty session if it did.
    Left _ -> base emptyEnv

-- | One-shot batch entry: new session seeded with this file's locals.
interpret :: Map ExprId Int -> [Stmt] -> IO InterpreterResult
interpret locals stmts = do
  session <- newSession defaultHost
  let session' = session {sessionLocals = locals}
  fst <$> interpretInSession defaultHost session' stmts

-- | Run statements inside an existing session (REPL reuse point).
--
-- Caller must already merge this chunk's resolver locals into 'sessionLocals'
-- and advance 'sessionNextExprId' (see 'Lox.Driver.Run').
interpretInSession ::
  Host ->
  Session ->
  [Stmt] ->
  IO (InterpreterResult, Session)
interpretInSession host session stmts = do
  let initial =
        InterpState
          { stStore = sessionStore session,
            stGlobals = sessionGlobals session,
            stLocals = sessionLocals session
          }
  (result, st) <-
    runStateT
      (runExceptT (runReaderT (unInterp (runTopLevel stmts)) host))
      initial
  let session' =
        session
          { sessionGlobals = stGlobals st,
            sessionStore = stStore st
          }
  pure $ case result of
    Left (ExRuntime err) -> (RuntimeFailure err, session')
    Left (ExReturn _) -> (Ok, session')
    Right () -> (Ok, session')

-- | Run a program and return printed lines (no stdout redirection).
interpretCapturing :: Map ExprId Int -> [Stmt] -> IO (InterpreterResult, [Text])
interpretCapturing locals stmts = do
  buf <- newIORef []
  let host = capturingHost buf
  session <- newSession host
  let session' = session {sessionLocals = locals}
  (result, _) <- interpretInSession host session' stmts
  linesOut <- readIORef buf
  pure (result, linesOut)

-- | Execute top-level statements, publishing each new global env into state
-- so a later runtime error still keeps earlier bindings in the 'Session'.
runTopLevel :: [Stmt] -> Interp ()
runTopLevel stmts = do
  env0 <- getsI stGlobals
  _ <- foldM step env0 stmts
  pure ()
  where
    step env stmt = do
      env' <- execute env stmt
      modifyI (\s -> s {stGlobals = env'})
      pure env'

installNatives :: Env -> Interp Env
installNatives env = do
  host <- askHost
  loc <-
    alloc
      ( CellVal
          ( VNative
              NativeFn
                { nativeArity = 0,
                  nativeName = "clock",
                  nativeCall = \_ -> VNumber <$> hostClock host
                }
          )
      )
  pure (define "clock" loc env)

execute :: Env -> Stmt -> Interp Env
execute env stmt = case stmt of
  Expression expr -> evaluate env expr >> pure env
  Print expr -> do
    value <- evaluate env expr
    host <- askHost
    liftIO (hostPrint host (stringify value))
    pure env
  Var name initializer -> do
    value <- maybe (pure VNil) (evaluate env) initializer
    loc <- alloc (CellVal value)
    pure (define (tokenLexeme name) loc env)
  Block stmts -> executeBlock stmts (childEnv env) >> pure env
  If cond thenBranch elseBranch -> do
    c <- evaluate env cond
    if isTruthy c
      then execute env thenBranch >> pure env
      else maybe (pure env) (\b -> execute env b >> pure env) elseBranch
  While cond body -> do
    let loop = do
          c <- evaluate env cond
          when (isTruthy c) $ execute env body >> loop
    loop
    pure env
  Function name params body -> do
    loc <- alloc (CellVal VNil)
    let env' = define (tokenLexeme name) loc env
        fun =
          LoxFunction
            { funName = name,
              funParams = params,
              funBody = body,
              funClosure = env',
              funIsInitializer = False
            }
    writeVal loc (VFun fun)
    pure env'
  Return _keyword valueExpr -> do
    value <- maybe (pure VNil) (evaluate env) valueExpr
    throwE (ExReturn value)
  Class name superclassExpr methods -> defineClass env name superclassExpr methods

defineClass :: Env -> Token -> Maybe Expr -> [Method] -> Interp Env
defineClass env name superclassExpr methods = do
  superClass <- case superclassExpr of
    Nothing -> pure Nothing
    Just superExpr -> do
      value <- evaluate env superExpr
      case value of
        VClass klass -> pure (Just klass)
        _ ->
          let tok = case superExpr of
                Variable _ t -> t
                _ -> name
           in throwRuntime tok "Superclass must be a class."

  classLoc <- alloc (CellVal VNil)
  let envAfterName = define (tokenLexeme name) classLoc env

  methodClosure <- case superClass of
    Nothing -> pure envAfterName
    Just klass -> do
      superLoc <- alloc (CellVal (VClass klass))
      pure (define "super" superLoc (childEnv envAfterName))

  let methodMap =
        Map.fromList
          [ ( tokenLexeme (methodName m),
              LoxFunction
                { funName = methodName m,
                  funParams = methodParams m,
                  funBody = methodBody m,
                  funClosure = methodClosure,
                  funIsInitializer = tokenLexeme (methodName m) == "init"
                }
            )
            | m <- methods
          ]
      klass =
        LoxClass
          { className = name,
            classSuper = superClass,
            classMethods = methodMap
          }
  writeVal classLoc (VClass klass)
  pure envAfterName

executeBlock :: [Stmt] -> Env -> Interp Env
executeBlock stmts env = foldM execute env stmts

evaluate :: Env -> Expr -> Interp Value
evaluate env expr = case expr of
  Literal lit -> pure (literalToValue lit)
  Grouping inner -> evaluate env inner
  Unary op opTok right -> applyUnary opTok op =<< evaluate env right
  Binary op leftExpr opTok rightExpr -> do
    left <- evaluate env leftExpr
    right <- evaluate env rightExpr
    applyBinary opTok op left right
  Logical op leftExpr _ rightExpr -> do
    left <- evaluate env leftExpr
    case op of
      LOr -> if isTruthy left then pure left else evaluate env rightExpr
      LAnd ->
        if not (isTruthy left)
          then pure left
          else evaluate env rightExpr
  Variable _ name -> lookUpVariable name expr env
  Assign _ name valueExpr -> do
    value <- evaluate env valueExpr
    assignVariable name expr env value
    pure value
  Call calleeExpr paren argsExprs -> do
    callee <- evaluate env calleeExpr
    args <- mapM (evaluate env) argsExprs
    callValue paren callee args
  Get objectExpr name -> do
    object <- evaluate env objectExpr
    case object of
      VInstanceRef ref -> instanceGet ref name
      _ -> throwRuntime name "Only instances have properties."
  Set objectExpr name valueExpr -> do
    object <- evaluate env objectExpr
    case object of
      VInstanceRef ref -> do
        value <- evaluate env valueExpr
        instanceSet ref name value
        pure value
      _ -> throwRuntime name "Only instances have fields."
  This _ keywordTok -> lookUpVariable keywordTok expr env
  Super _ keywordTok methodTok -> evaluateSuper env expr keywordTok methodTok

evaluateSuper :: Env -> Expr -> Token -> Token -> Interp Value
evaluateSuper env expr keywordTok methodTok = do
  locals <- getsI stLocals
  case resolvableId expr >>= (`Map.lookup` locals) of
    Nothing -> throwRuntime keywordTok "Unresolved super expression."
    Just distance -> do
      superVal <- getAt distance "super" env
      thisVal <- getAt (distance - 1) "this" env
      case (superVal, thisVal) of
        (VClass superClass, VInstanceRef thisRef) ->
          case findMethod (Just superClass) (tokenLexeme methodTok) of
            Just method -> VFun <$> bindMethod method thisRef
            Nothing ->
              throwRuntime
                methodTok
                ("Undefined property '" <> tokenLexeme methodTok <> "'.")
        _ -> throwRuntime keywordTok "Invalid super resolution."

lookUpVariable :: Token -> Expr -> Env -> Interp Value
lookUpVariable name expr env = do
  locals <- getsI stLocals
  case resolvableId expr >>= (`Map.lookup` locals) of
    Just depth -> readAt depth (tokenLexeme name) env
    Nothing -> do
      loc <- liftEither (getLoc name (globalEnv env))
      readVal loc

assignVariable :: Token -> Expr -> Env -> Value -> Interp ()
assignVariable name expr env value = do
  locals <- getsI stLocals
  case resolvableId expr >>= (`Map.lookup` locals) of
    Just depth -> do
      loc <- liftEither (locateAt depth (tokenLexeme name) env)
      writeVal loc value
    Nothing -> do
      loc <- liftEither (assignLoc name (globalEnv env))
      writeVal loc value

readAt :: Int -> Text -> Env -> Interp Value
readAt depth name env = do
  loc <- liftEither (locateAt depth name env)
  readVal loc

getAt :: Int -> Text -> Env -> Interp Value
getAt = readAt

callValue :: Token -> Value -> [Value] -> Interp Value
callValue paren callee args = case callee of
  VNative native -> do
    checkArity paren (nativeArity native) (length args)
    liftIO (nativeCall native args)
  VFun fun -> callFunction fun args
  VClass klass -> callClass paren klass args
  _ -> throwRuntime paren "Can only call functions and classes."

callFunction :: LoxFunction -> [Value] -> Interp Value
callFunction fun args = do
  checkArity (funName fun) (length (funParams fun)) (length args)
  let localEnv0 = childEnv (funClosure fun)
  localEnv <- foldM bindParam localEnv0 (zip (funParams fun) args)
  result <-
    (executeBlock (funBody fun) localEnv >> pure VNil)
      `catchE` \ex -> case ex of
        ExReturn v -> pure v
        other -> throwE other
  if funIsInitializer fun
    then do
      thisLoc <- liftEither (locateAt 0 "this" localEnv)
      readVal thisLoc
    else pure result
  where
    bindParam e (param, arg) = do
      loc <- alloc (CellVal arg)
      pure (define (tokenLexeme param) loc e)

callClass :: Token -> LoxClass -> [Value] -> Interp Value
callClass paren klass args = do
  loc <-
    alloc
      ( CellInst
          InstanceRecord
            { irClass = klass,
              irFields = Map.empty
            }
      )
  case findMethod (Just klass) "init" of
    Nothing -> do
      checkArity paren 0 (length args)
      pure (VInstanceRef loc)
    Just method -> do
      bound <- bindMethod method loc
      _ <- callFunction bound args
      pure (VInstanceRef loc)

bindMethod :: LoxFunction -> Loc -> Interp LoxFunction
bindMethod method thisRef = do
  thisLoc <- alloc (CellVal (VInstanceRef thisRef))
  let env = define "this" thisLoc (childEnv (funClosure method))
  pure method {funClosure = env}

findMethod :: Maybe LoxClass -> Text -> Maybe LoxFunction
findMethod Nothing _ = Nothing
findMethod (Just klass) name =
  Map.lookup name (classMethods klass)
    <|> findMethod (classSuper klass) name

instanceGet :: Loc -> Token -> Interp Value
instanceGet ref name = do
  cell <- readCellI ref
  case cell of
    CellInst inst ->
      case Map.lookup (tokenLexeme name) (irFields inst) of
        Just value -> pure value
        Nothing ->
          case findMethod (Just (irClass inst)) (tokenLexeme name) of
            Just method -> VFun <$> bindMethod method ref
            Nothing ->
              throwRuntime
                name
                ("Undefined property '" <> tokenLexeme name <> "'.")
    _ -> throwRuntime name "Internal error: expected instance cell."

instanceSet :: Loc -> Token -> Value -> Interp ()
instanceSet ref name value = do
  cell <- readCellI ref
  case cell of
    CellInst inst ->
      let fields' = Map.insert (tokenLexeme name) value (irFields inst)
       in writeCellI ref (CellInst inst {irFields = fields'})
    _ -> throwRuntime name "Internal error: expected instance cell."

checkArity :: Token -> Int -> Int -> Interp ()
checkArity tok expected got =
  when (expected /= got) $
    throwRuntime
      tok
      ( "Expected "
          <> T.pack (show expected)
          <> " arguments but got "
          <> T.pack (show got)
          <> "."
      )

literalToValue :: LiteralValue -> Value
literalToValue LitNil = VNil
literalToValue (LitBool b) = VBool b
literalToValue (LitNum n) = VNumber n
literalToValue (LitStr s) = VString s

applyUnary :: Token -> UnaryOp -> Value -> Interp Value
applyUnary _ UNot value = pure (VBool (not (isTruthy value)))
applyUnary opTok UMinus value = case value of
  VNumber n -> pure (VNumber (negate n))
  _ -> throwRuntime opTok "Operand must be a number."

applyBinary :: Token -> BinaryOp -> Value -> Value -> Interp Value
applyBinary opTok op left right = case op of
  BEq -> pure (VBool (valuesEqual left right))
  BNe -> pure (VBool (not (valuesEqual left right)))
  BAdd -> case (left, right) of
    (VNumber a, VNumber b) -> pure (VNumber (a + b))
    (VString a, VString b) -> pure (VString (a <> b))
    _ -> throwRuntime opTok "Operands must be two numbers or two strings."
  BSub -> num2 (-)
  BMul -> num2 (*)
  BDiv -> num2 (/)
  BGt -> numCmp (>)
  BGe -> numCmp (>=)
  BLt -> numCmp (<)
  BLe -> numCmp (<=)
  where
    num2 f = case (left, right) of
      (VNumber a, VNumber b) -> pure (VNumber (f a b))
      _ -> throwRuntime opTok "Operands must be numbers."
    numCmp f = case (left, right) of
      (VNumber a, VNumber b) -> pure (VBool (f a b))
      _ -> throwRuntime opTok "Operands must be numbers."

alloc :: HeapCell -> Interp Loc
alloc cell = do
  st <- getsI id
  let (loc, store') = allocCell cell (stStore st)
  modifyI (\s -> s {stStore = store'})
  pure loc

readCellI :: Loc -> Interp HeapCell
readCellI loc = do
  store <- getsI stStore
  case readCell loc store of
    Just cell -> pure cell
    Nothing ->
      throwRuntime
        (Token Identifier "?" Nothing 0)
        "Internal error: dangling store location."

writeCellI :: Loc -> HeapCell -> Interp ()
writeCellI loc cell =
  modifyI (\s -> s {stStore = writeCell loc cell (stStore s)})

readVal :: Loc -> Interp Value
readVal loc = do
  cell <- readCellI loc
  case cell of
    CellVal v -> pure v
    CellInst _ -> pure (VInstanceRef loc)

writeVal :: Loc -> Value -> Interp ()
writeVal loc value = writeCellI loc (CellVal value)

throwRuntime :: Token -> Text -> Interp a
throwRuntime tok msg = throwE (ExRuntime (RuntimeError tok msg))

liftEither :: Either RuntimeError a -> Interp a
liftEither (Left err) = throwE (ExRuntime err)
liftEither (Right a) = pure a
