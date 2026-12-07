-- | Runtime values. Instances are referenced by 'Loc' into the unified store.
module Lox.Value
  ( Value (..)
  , LoxFunction (..)
  , LoxClass (..)
  , NativeFn (..)
  , isTruthy
  , valuesEqual
  , stringify
  ) where

import Data.Map.Strict (Map)
import Data.Text (Text)
import qualified Data.Text as T

import Lox.Ast (Stmt)
import Lox.Environment (Env, Loc)
import Lox.Token (Token (..))

data Value
  = VNil
  | VBool Bool
  | VNumber Double
  | VString Text
  | VNative NativeFn
  | VFun LoxFunction
  | VClass LoxClass
  | VInstanceRef Loc
  deriving (Show)

data NativeFn = NativeFn
  { nativeArity :: Int
  , nativeName :: Text
  , nativeCall :: [Value] -> IO Value
  }

instance Show NativeFn where
  show n = "<native fn " <> T.unpack (nativeName n) <> ">"

data LoxFunction = LoxFunction
  { funName :: Token
  , funParams :: [Token]
  , funBody :: [Stmt]
  , funClosure :: Env
  , funIsInitializer :: Bool
  }

instance Show LoxFunction where
  show f = "<fn " <> T.unpack (lexeme (funName f)) <> ">"

data LoxClass = LoxClass
  { className :: Token
  , classSuper :: Maybe LoxClass
  , classMethods :: Map Text LoxFunction
  }

instance Show LoxClass where
  show c = T.unpack (lexeme (className c))

isTruthy :: Value -> Bool
isTruthy VNil = False
isTruthy (VBool b) = b
isTruthy _ = True

valuesEqual :: Value -> Value -> Bool
valuesEqual VNil VNil = True
valuesEqual (VBool a) (VBool b) = a == b
valuesEqual (VNumber a) (VNumber b) = a == b
valuesEqual (VString a) (VString b) = a == b
valuesEqual _ _ = False

stringify :: Value -> Text
stringify VNil = "nil"
stringify (VBool True) = "true"
stringify (VBool False) = "false"
stringify (VNumber n)
  | n == fromInteger (round n) = T.pack (show (round n :: Integer))
  | otherwise = T.pack (show n)
stringify (VString s) = s
stringify (VNative _) = "<native fn>"
stringify (VFun f) = "<fn " <> lexeme (funName f) <> ">"
stringify (VClass c) = lexeme (className c)
stringify (VInstanceRef _) = "<instance>"
