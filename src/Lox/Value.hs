-- | Runtime values of the Lox interpreter.
module Lox.Value
  ( Value (..)
  , LoxFunction (..)
  , LoxClass (..)
  , LoxInstance (..)
  , NativeFn (..)
  , isTruthy
  , valuesEqual
  , stringify
  ) where

import Data.IORef (IORef)
import Data.Map.Strict (Map)
import Data.Text (Text)
import qualified Data.Text as T

import Lox.Ast (Stmt)
import Lox.Environment (Env)
import Lox.Token (Token (..))

-- | A Lox runtime value.
--
-- Instance fields are mutable in the book, so 'VInstance' holds an
-- 'IORef'. Everything else is an ordinary immutable Haskell value.
data Value
  = VNil
  | VBool Bool
  | VNumber Double
  | VString Text
  | VNative NativeFn
  | VFun LoxFunction
  | VClass LoxClass
  | VInstance (IORef LoxInstance)

instance Show Value where
  show = T.unpack . stringify

-- | Built-in function (currently only @clock@).
data NativeFn = NativeFn
  { nativeArity :: Int
  , nativeName :: Text
  , nativeCall :: [Value] -> IO Value
  }

instance Show NativeFn where
  show n = "<native fn " <> T.unpack (nativeName n) <> ">"

instance Eq NativeFn where
  a == b = nativeName a == nativeName b && nativeArity a == nativeArity b

-- | User-defined function closure.
data LoxFunction = LoxFunction
  { funName :: Token
  , funParams :: [Token]
  , funBody :: [Stmt]
  , funClosure :: Env
  , funIsInitializer :: Bool
  }

instance Show LoxFunction where
  show f = "<fn " <> T.unpack (lexeme (funName f)) <> ">"

instance Eq LoxFunction where
  a == b =
    funName a == funName b
      && funParams a == funParams b
      && funIsInitializer a == funIsInitializer b

-- | Class object with optional superclass and method table.
data LoxClass = LoxClass
  { className :: Token
  , classSuper :: Maybe LoxClass
  , classMethods :: Map Text LoxFunction
  }

instance Show LoxClass where
  show c = T.unpack (lexeme (className c))

instance Eq LoxClass where
  a == b = className a == className b

-- | Instance with mutable fields.
data LoxInstance = LoxInstance
  { instClass :: LoxClass
  , instFields :: Map Text Value
  }

instance Show LoxInstance where
  show i = T.unpack (lexeme (className (instClass i))) <> " instance"

-- | Lox truthiness: only @nil@ and @false@ are falsey.
isTruthy :: Value -> Bool
isTruthy VNil = False
isTruthy (VBool b) = b
isTruthy _ = True

-- | Lox equality (no implicit conversions).
valuesEqual :: Value -> Value -> Bool
valuesEqual VNil VNil = True
valuesEqual (VBool a) (VBool b) = a == b
valuesEqual (VNumber a) (VNumber b) = a == b
valuesEqual (VString a) (VString b) = a == b
valuesEqual _ _ = False

-- | Pretty-print a value the way jlox's @stringify@ does.
stringify :: Value -> Text
stringify VNil = "nil"
stringify (VBool True) = "true"
stringify (VBool False) = "false"
stringify (VNumber n) =
  let s = T.pack (show n)
   in if ".0" `T.isSuffixOf` s then T.dropEnd 2 s else s
stringify (VString s) = s
stringify (VNative _) = "<native fn>"
stringify (VFun f) = "<fn " <> lexeme (funName f) <> ">"
stringify (VClass c) = lexeme (className c)
stringify (VInstance _) = "<instance>"
