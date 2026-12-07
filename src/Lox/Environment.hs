-- | Lexical environments as maps from names to store locations.
--
-- We deliberately separate /bindings/ (this module) from /values/
-- ('Lox.Value'). That keeps the module graph acyclic and makes the
-- store-passing interpreter easier to explain to newcomers:
--
--   * An 'Env' answers “where does this name live?”
--   * A 'Store' (owned by the interpreter) answers “what is there?”
module Lox.Environment
  ( Loc (..)
  , Env (..)
  , emptyEnv
  , childEnv
  , define
  , getLoc
  , assignLoc
  ) where

import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Text (Text)

import Lox.Error (RuntimeError (..))
import Lox.Token (Token (..))

-- | Address of a mutable binding in the interpreter store.
newtype Loc = Loc Int
  deriving (Eq, Ord, Show)

-- | One environment frame with an optional enclosing frame.
data Env = Env
  { envSlots :: Map Text Loc
  , envEnclosing :: Maybe Env
  }
  deriving (Eq, Show)

emptyEnv :: Env
emptyEnv = Env Map.empty Nothing

-- | Create a nested block/function scope.
childEnv :: Env -> Env
childEnv parent = Env Map.empty (Just parent)

-- | Bind @name@ to @loc@ in the /current/ frame (shadowing is allowed).
define :: Text -> Loc -> Env -> Env
define name loc env =
  env {envSlots = Map.insert name loc (envSlots env)}

-- | Look up a variable location, walking enclosing frames.
getLoc :: Token -> Env -> Either RuntimeError Loc
getLoc name env =
  case Map.lookup (lexeme name) (envSlots env) of
    Just loc -> Right loc
    Nothing ->
      case envEnclosing env of
        Just parent -> getLoc name parent
        Nothing ->
          Left
            ( RuntimeError
                name
                ("Undefined variable '" <> lexeme name <> "'.")
            )

-- | Resolve an assignment target; must already be defined somewhere.
assignLoc :: Token -> Env -> Either RuntimeError Loc
assignLoc = getLoc
