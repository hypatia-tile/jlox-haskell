-- | Lexical environments: name → store location.
module Lox.Eval.Env
  ( Loc (..),
    Env (..),
    emptyEnv,
    childEnv,
    define,
    getLoc,
    assignLoc,
    ancestor,
    globalEnv,
    locateAt,
  )
where

import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Text (Text)
import Lox.Error (RuntimeError (..))
import Lox.Syntax.Token (Token (..), TokenType (Identifier))

newtype Loc = Loc Int
  deriving (Eq, Ord, Show)

data Env = Env
  { envSlots :: Map Text Loc,
    envEnclosing :: Maybe Env
  }
  deriving (Eq, Show)

emptyEnv :: Env
emptyEnv = Env Map.empty Nothing

childEnv :: Env -> Env
childEnv parent = Env Map.empty (Just parent)

define :: Text -> Loc -> Env -> Env
define name loc env =
  env {envSlots = Map.insert name loc (envSlots env)}

getLoc :: Token -> Env -> Either RuntimeError Loc
getLoc name env =
  case Map.lookup (tokenLexeme name) (envSlots env) of
    Just loc -> Right loc
    Nothing ->
      case envEnclosing env of
        Just parent -> getLoc name parent
        Nothing ->
          Left
            ( RuntimeError
                name
                ("Undefined variable '" <> tokenLexeme name <> "'.")
            )

assignLoc :: Token -> Env -> Either RuntimeError Loc
assignLoc = getLoc

ancestor :: Int -> Env -> Env
ancestor 0 env = env
ancestor n env = case envEnclosing env of
  Just parent -> ancestor (n - 1) parent
  Nothing -> env

globalEnv :: Env -> Env
globalEnv env = case envEnclosing env of
  Nothing -> env
  Just parent -> globalEnv parent

locateAt :: Int -> Text -> Env -> Either RuntimeError Loc
locateAt depth name env =
  let frame = ancestor depth env
   in case Map.lookup name (envSlots frame) of
        Just loc -> Right loc
        Nothing ->
          Left
            ( RuntimeError
                (Token Identifier name Nothing 0)
                ("Undefined variable '" <> name <> "'.")
            )
