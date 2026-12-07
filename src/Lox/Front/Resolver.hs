-- | Static resolution pass (Chapters 11–13).
module Lox.Front.Resolver
  ( resolve,
    ResolveResult (..),
  )
where

import Control.Monad (forM_, when)
import Control.Monad.Except (Except, runExcept, throwError)
import Control.Monad.State (StateT, execStateT, gets, modify)
import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Text (Text)
import Lox.Error (ResolveError (..))
import Lox.Syntax.Expr (Expr (..), ExprId)
import Lox.Syntax.Stmt (Method (..), Stmt (..))
import Lox.Syntax.Token (Token (..))

data FunctionType
  = FnNone
  | FnFunction
  | FnInitializer
  | FnMethod
  deriving (Eq, Show)

data ClassType
  = ClassNone
  | ClassClass
  | ClassSubclass
  deriving (Eq, Show)

data ScopeEntry = ScopeEntry {entryDefined :: Bool}

data ResolverState = ResolverState
  { rsScopes :: [Map Text ScopeEntry],
    rsLocals :: Map ExprId Int,
    rsCurrentFunction :: FunctionType,
    rsCurrentClass :: ClassType
  }

type Resolver a = StateT ResolverState (Except ResolveError) a

data ResolveResult = ResolveResult
  { resolvedLocals :: Map ExprId Int
  }
  deriving (Eq, Show)

resolve :: [Stmt] -> Either ResolveError ResolveResult
resolve stmts =
  let initial =
        ResolverState
          { rsScopes = [],
            rsLocals = Map.empty,
            rsCurrentFunction = FnNone,
            rsCurrentClass = ClassNone
          }
   in case runExcept (execStateT (mapM_ resolveStmt stmts) initial) of
        Left err -> Left err
        Right st -> Right (ResolveResult (rsLocals st))

resolveStmt :: Stmt -> Resolver ()
resolveStmt stmt = case stmt of
  Block stmts -> beginScope >> mapM_ resolveStmt stmts >> endScope
  Class name superclass methods -> resolveClass name superclass methods
  Expression expr -> resolveExpr expr
  Function name params body -> do
    declare name
    define name
    resolveFunctionBody params body FnFunction
  If cond thenBranch elseBranch -> do
    resolveExpr cond
    resolveStmt thenBranch
    forM_ elseBranch resolveStmt
  Print expr -> resolveExpr expr
  Return keyword value -> do
    fn <- gets rsCurrentFunction
    when (fn == FnNone) $
      throwError (ResolveError keyword "Can't return from top-level code.")
    forM_ value $ \expr -> do
      when (fn == FnInitializer) $
        throwError
          (ResolveError keyword "Can't return a value from an initializer.")
      resolveExpr expr
  Var name initializer -> do
    declare name
    forM_ initializer resolveExpr
    define name
  While cond body -> resolveExpr cond >> resolveStmt body

resolveClass :: Token -> Maybe Expr -> [Method] -> Resolver ()
resolveClass name superclass methods = do
  enclosingClass <- gets rsCurrentClass
  modify (\s -> s {rsCurrentClass = ClassClass})
  declare name
  define name

  forM_ superclass $ \superExpr -> do
    case superExpr of
      Variable _ superTok ->
        when (tokenLexeme name == tokenLexeme superTok) $
          throwError
            (ResolveError superTok "A class can't inherit from itself.")
      _ -> pure ()
    modify (\s -> s {rsCurrentClass = ClassSubclass})
    resolveExpr superExpr
    beginScope
    defineName "super"

  beginScope
  defineName "this"

  forM_ methods $ \method -> do
    let ft =
          if tokenLexeme (methodName method) == "init"
            then FnInitializer
            else FnMethod
    resolveFunctionBody (methodParams method) (methodBody method) ft

  endScope
  forM_ superclass $ \_ -> endScope
  modify (\s -> s {rsCurrentClass = enclosingClass})

resolveFunctionBody :: [Token] -> [Stmt] -> FunctionType -> Resolver ()
resolveFunctionBody params body fnType = do
  enclosing <- gets rsCurrentFunction
  modify (\s -> s {rsCurrentFunction = fnType})
  beginScope
  forM_ params $ \param -> declare param >> define param
  mapM_ resolveStmt body
  endScope
  modify (\s -> s {rsCurrentFunction = enclosing})

resolveExpr :: Expr -> Resolver ()
resolveExpr expr = case expr of
  Assign i name value -> resolveExpr value >> resolveLocal i name
  Binary _ left _ right -> resolveExpr left >> resolveExpr right
  Call callee _ args -> resolveExpr callee >> mapM_ resolveExpr args
  Get object _ -> resolveExpr object
  Grouping inner -> resolveExpr inner
  Literal _ -> pure ()
  Logical _ left _ right -> resolveExpr left >> resolveExpr right
  Set object _ value -> resolveExpr value >> resolveExpr object
  Super i keyword _method -> do
    cls <- gets rsCurrentClass
    when (cls == ClassNone) $
      throwError (ResolveError keyword "Can't use 'super' outside of a class.")
    when (cls /= ClassSubclass) $
      throwError
        ( ResolveError
            keyword
            "Can't use 'super' in a class with no superclass."
        )
    resolveLocal i keyword
  This i keyword -> do
    cls <- gets rsCurrentClass
    when (cls == ClassNone) $
      throwError (ResolveError keyword "Can't use 'this' outside of a class.")
    resolveLocal i keyword
  Unary _ _ right -> resolveExpr right
  Variable i name -> do
    scopes <- gets rsScopes
    case scopes of
      (scope : _) ->
        case Map.lookup (tokenLexeme name) scope of
          Just entry
            | not (entryDefined entry) ->
                throwError
                  ( ResolveError
                      name
                      "Can't read local variable in its own initializer."
                  )
          _ -> pure ()
      [] -> pure ()
    resolveLocal i name

beginScope :: Resolver ()
beginScope = modify (\s -> s {rsScopes = Map.empty : rsScopes s})

endScope :: Resolver ()
endScope = modify $ \s ->
  case rsScopes s of
    [] -> s
    (_ : rest) -> s {rsScopes = rest}

declare :: Token -> Resolver ()
declare name = do
  scopes <- gets rsScopes
  case scopes of
    [] -> pure ()
    (scope : rest) -> do
      when (Map.member (tokenLexeme name) scope) $
        throwError
          ( ResolveError
              name
              "Already a variable with this name in this scope."
          )
      let scope' = Map.insert (tokenLexeme name) (ScopeEntry False) scope
      modify (\s -> s {rsScopes = scope' : rest})

define :: Token -> Resolver ()
define name = defineName (tokenLexeme name)

defineName :: Text -> Resolver ()
defineName name = modify $ \s ->
  case rsScopes s of
    [] -> s
    (scope : rest) ->
      let scope' = Map.insert name (ScopeEntry True) scope
       in s {rsScopes = scope' : rest}

resolveLocal :: ExprId -> Token -> Resolver ()
resolveLocal eid name = do
  scopes <- gets rsScopes
  go 0 scopes
  where
    go :: Int -> [Map Text ScopeEntry] -> Resolver ()
    go _ [] = pure ()
    go depth (scope : rest) =
      if Map.member (tokenLexeme name) scope
        then modify (\s -> s {rsLocals = Map.insert eid depth (rsLocals s)})
        else go (depth + 1) rest
