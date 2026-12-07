-- | Tree-walk interpreter for Lox.
--
-- Monad stack (order matters!):
--
-- > ExceptT InterpException (StateT InterpState IO)
--
-- Putting 'StateT' /under/ 'ExceptT' means a @return@ exception still
-- keeps store mutations performed inside the function body.
module Lox.Interpreter
  ( interpret
  , InterpreterResult (..)
  ) where

import Control.Applicative ((<|>))
import Control.Monad (foldM, when)
import Control.Monad.Except (ExceptT, catchError, runExceptT, throwError)
import Control.Monad.IO.Class (liftIO)
import Control.Monad.State (StateT, gets, modify, runStateT)
import Data.IORef (IORef, newIORef, readIORef, writeIORef)
import Data.IntMap.Strict (IntMap)
import qualified Data.IntMap.Strict as IntMap
import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Text.IO as TIO
import System.CPUTime (getCPUTime)

import Lox.Ast
  ( BinaryOp (..)
  , Expr (..)
  , ExprId
  , LiteralValue (..)
  , LogicalOp (..)
  , Stmt (..)
  , UnaryOp (..)
  , exprId
  )
import Lox.Environment
  ( Env (..)
  , Loc (..)
  , assignLoc
  , childEnv
  , define
  , emptyEnv
  , getLoc
  )
import Lox.Error (RuntimeError (..))
import Lox.Token (Token (..))
import qualified Lox.Token as Tok
import Lox.Value
  ( LoxClass (..)
  , LoxFunction (..)
  , LoxInstance (..)
  , NativeFn (..)
  , Value (..)
  , isTruthy
  , stringify
  , valuesEqual
  )

data InterpState = InterpState
  { stNextLoc :: Int
  , stHeap :: IntMap Value
  , stLocals :: Map ExprId Int
  }

data InterpException
  = ExRuntime RuntimeError
  | ExReturn Value

type Interp a = ExceptT InterpException (StateT InterpState IO) a

-- | Outcome of running a program.
data InterpreterResult
  = Ok
  | RuntimeFailure RuntimeError
  deriving (Eq, Show)

-- | Execute statements with a precomputed locals map from the resolver.
interpret :: Map ExprId Int -> [Stmt] -> IO InterpreterResult
interpret locals stmts = do
  let initial = InterpState 0 IntMap.empty locals
  (result, _) <- runStateT (runExceptT (bootAndRun stmts)) initial
  pure $ case result of
    Left (ExRuntime err) -> RuntimeFailure err
    Left (ExReturn _) -> Ok
    Right () -> Ok

bootAndRun :: [Stmt] -> Interp ()
bootAndRun stmts = do
  globals <- installNatives emptyEnv
  _ <- executeBlock stmts globals
  pure ()

installNatives :: Env -> Interp Env
installNatives env = do
  loc <-
    alloc
      ( VNative
          NativeFn
            { nativeArity = 0
            , nativeName = "clock"
            , nativeCall = \_ -> do
                picoseconds <- getCPUTime
                pure (VNumber (fromIntegral picoseconds / 1e12))
            }
      )
  pure (define "clock" loc env)

------------------------------------------------------------------------
-- Statements
------------------------------------------------------------------------

execute :: Env -> Stmt -> Interp Env
execute env stmt = case stmt of
  Expression expr -> do
    _ <- evaluate env expr
    pure env
  Print expr -> do
    value <- evaluate env expr
    liftIO (TIO.putStrLn (stringify value))
    pure env
  Var name initializer -> do
    value <- case initializer of
      Nothing -> pure VNil
      Just expr -> evaluate env expr
    loc <- alloc value
    pure (define (lexeme name) loc env)
  Block stmts -> do
    _ <- executeBlock stmts (childEnv env)
    pure env
  If cond thenBranch elseBranch -> do
    c <- evaluate env cond
    if isTruthy c
      then do
        _ <- execute env thenBranch
        pure env
      else case elseBranch of
        Nothing -> pure env
        Just b -> do
          _ <- execute env b
          pure env
  While cond body -> do
    let loop = do
          c <- evaluate env cond
          when (isTruthy c) $ do
            _ <- execute env body
            loop
    loop
    pure env
  Function name params body -> do
    loc <- alloc VNil
    let env' = define (lexeme name) loc env
        fun =
          LoxFunction
            { funName = name
            , funParams = params
            , funBody = body
            , funClosure = env'
            , funIsInitializer = False
            }
    writeLoc loc (VFun fun)
    pure env'
  Return _keyword valueExpr -> do
    value <- case valueExpr of
      Nothing -> pure VNil
      Just expr -> evaluate env expr
    throwError (ExReturn value)
  Class name superclassExpr methods -> defineClass env name superclassExpr methods

defineClass
  :: Env
  -> Token
  -> Maybe Expr
  -> [Stmt]
  -> Interp Env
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

  classLoc <- alloc VNil
  let envAfterName = define (lexeme name) classLoc env

  methodClosure <- case superClass of
    Nothing -> pure envAfterName
    Just klass -> do
      superLoc <- alloc (VClass klass)
      pure (define "super" superLoc (childEnv envAfterName))

  let methodMap =
        Map.fromList
          [ (lexeme methodName, makeMethod methodClosure methodName params body)
          | Function methodName params body <- methods
          ]
      klass =
        LoxClass
          { className = name
          , classSuper = superClass
          , classMethods = methodMap
          }
  writeLoc classLoc (VClass klass)
  pure envAfterName

makeMethod :: Env -> Token -> [Token] -> [Stmt] -> LoxFunction
makeMethod closure name params body =
  LoxFunction
    { funName = name
    , funParams = params
    , funBody = body
    , funClosure = closure
    , funIsInitializer = lexeme name == "init"
    }

executeBlock :: [Stmt] -> Env -> Interp Env
executeBlock stmts env = foldM execute env stmts

------------------------------------------------------------------------
-- Expressions
------------------------------------------------------------------------

evaluate :: Env -> Expr -> Interp Value
evaluate env expr = case expr of
  Literal _ lit -> pure (literalToValue lit)
  Grouping _ inner -> evaluate env inner
  Unary _ op opTok right -> do
    value <- evaluate env right
    applyUnary opTok op value
  Binary _ op leftExpr opTok rightExpr -> do
    left <- evaluate env leftExpr
    right <- evaluate env rightExpr
    applyBinary opTok op left right
  Logical _ op leftExpr _ rightExpr -> do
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
  Call _ calleeExpr paren argsExprs -> do
    callee <- evaluate env calleeExpr
    args <- mapM (evaluate env) argsExprs
    callValue paren callee args
  Get _ objectExpr name -> do
    object <- evaluate env objectExpr
    case object of
      VInstance ref -> instanceGet ref name
      _ -> throwRuntime name "Only instances have properties."
  Set _ objectExpr name valueExpr -> do
    object <- evaluate env objectExpr
    case object of
      VInstance ref -> do
        value <- evaluate env valueExpr
        instanceSet ref name value
        pure value
      _ -> throwRuntime name "Only instances have fields."
  This _ keywordTok -> lookUpVariable keywordTok expr env
  Super _ keywordTok methodTok -> evaluateSuper env expr keywordTok methodTok

evaluateSuper :: Env -> Expr -> Token -> Token -> Interp Value
evaluateSuper env expr keywordTok methodTok = do
  locals <- gets stLocals
  case Map.lookup (exprId expr) locals of
    Nothing -> throwRuntime keywordTok "Unresolved super expression."
    Just distance -> do
      superVal <- getAt distance "super" env
      thisVal <- getAt (distance - 1) "this" env
      case (superVal, thisVal) of
        (VClass superClass, VInstance thisRef) ->
          case findMethod (Just superClass) (lexeme methodTok) of
            Just method -> VFun <$> bindMethod method thisRef
            Nothing ->
              throwRuntime
                methodTok
                ("Undefined property '" <> lexeme methodTok <> "'.")
        _ -> throwRuntime keywordTok "Invalid super resolution."

------------------------------------------------------------------------
-- Variable lookup / assignment with resolver depths
------------------------------------------------------------------------

lookUpVariable :: Token -> Expr -> Env -> Interp Value
lookUpVariable name expr env = do
  locals <- gets stLocals
  case Map.lookup (exprId expr) locals of
    Just depth -> readAt depth (lexeme name) env
    Nothing -> readGlobalOrLocal env name

assignVariable :: Token -> Expr -> Env -> Value -> Interp ()
assignVariable name expr env value = do
  locals <- gets stLocals
  case Map.lookup (exprId expr) locals of
    Just depth -> do
      loc <- liftEither (locateAt depth (lexeme name) env)
      writeLoc loc value
    Nothing -> do
      loc <- liftEither (assignLoc name (globalEnv env))
      writeLoc loc value

readGlobalOrLocal :: Env -> Token -> Interp Value
readGlobalOrLocal env name = do
  loc <- liftEither (getLoc name (globalEnv env))
  readLoc loc

readAt :: Int -> Text -> Env -> Interp Value
readAt depth name env = do
  loc <- liftEither (locateAt depth name env)
  readLoc loc

getAt :: Int -> Text -> Env -> Interp Value
getAt = readAt

locateAt :: Int -> Text -> Env -> Either RuntimeError Loc
locateAt depth name env =
  let frame = ancestor depth env
   in case Map.lookup name (envSlots frame) of
        Just loc -> Right loc
        Nothing ->
          Left
            ( RuntimeError
                (Token Tok.Identifier name Nothing 0)
                ("Undefined variable '" <> name <> "'.")
            )

ancestor :: Int -> Env -> Env
ancestor 0 env = env
ancestor n env = case envEnclosing env of
  Just parent -> ancestor (n - 1) parent
  Nothing -> env

globalEnv :: Env -> Env
globalEnv env = case envEnclosing env of
  Nothing -> env
  Just parent -> globalEnv parent

------------------------------------------------------------------------
-- Calls
------------------------------------------------------------------------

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
      `catchError` (\ex -> case ex of
        ExReturn v -> pure v
        other -> throwError other)
  if funIsInitializer fun
    then do
      thisLoc <- liftEither (locateAt 0 "this" localEnv)
      readLoc thisLoc
    else pure result
  where
    bindParam e (param, arg) = do
      loc <- alloc arg
      pure (define (lexeme param) loc e)

callClass :: Token -> LoxClass -> [Value] -> Interp Value
callClass paren klass args = do
  ref <-
    liftIO $
      newIORef
        LoxInstance
          { instClass = klass
          , instFields = Map.empty
          }
  case findMethod (Just klass) "init" of
    Nothing -> do
      checkArity paren 0 (length args)
      pure (VInstance ref)
    Just method -> do
      bound <- bindMethod method ref
      _ <- callFunction bound args
      pure (VInstance ref)

bindMethod :: LoxFunction -> IORef LoxInstance -> Interp LoxFunction
bindMethod method thisRef = do
  thisLoc <- alloc (VInstance thisRef)
  let env = define "this" thisLoc (childEnv (funClosure method))
  pure method {funClosure = env}

findMethod :: Maybe LoxClass -> Text -> Maybe LoxFunction
findMethod Nothing _ = Nothing
findMethod (Just klass) name =
  Map.lookup name (classMethods klass)
    <|> findMethod (classSuper klass) name

instanceGet :: IORef LoxInstance -> Token -> Interp Value
instanceGet ref name = do
  inst <- liftIO (readIORef ref)
  case Map.lookup (lexeme name) (instFields inst) of
    Just value -> pure value
    Nothing ->
      case findMethod (Just (instClass inst)) (lexeme name) of
        Just method -> VFun <$> bindMethod method ref
        Nothing ->
          throwRuntime
            name
            ("Undefined property '" <> lexeme name <> "'.")

instanceSet :: IORef LoxInstance -> Token -> Value -> Interp ()
instanceSet ref name value = do
  inst <- liftIO (readIORef ref)
  let fields' = Map.insert (lexeme name) value (instFields inst)
  liftIO (writeIORef ref inst {instFields = fields'})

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

------------------------------------------------------------------------
-- Operators
------------------------------------------------------------------------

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

------------------------------------------------------------------------
-- Store helpers
------------------------------------------------------------------------

alloc :: Value -> Interp Loc
alloc value = do
  n <- gets stNextLoc
  modify $ \st ->
    st
      { stNextLoc = n + 1
      , stHeap = IntMap.insert n value (stHeap st)
      }
  pure (Loc n)

readLoc :: Loc -> Interp Value
readLoc (Loc n) = do
  heap <- gets stHeap
  case IntMap.lookup n heap of
    Just v -> pure v
    Nothing ->
      throwRuntime
        (Token Tok.Identifier "?" Nothing 0)
        "Internal error: dangling store location."

writeLoc :: Loc -> Value -> Interp ()
writeLoc (Loc n) value =
  modify $ \st -> st {stHeap = IntMap.insert n value (stHeap st)}

throwRuntime :: Token -> Text -> Interp a
throwRuntime tok msg = throwError (ExRuntime (RuntimeError tok msg))

liftEither :: Either RuntimeError a -> Interp a
liftEither (Left err) = throwError (ExRuntime err)
liftEither (Right a) = pure a
