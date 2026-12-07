-- | Property-based tests (light formal verification). See docs/VERIFICATION.md.
module Properties (spec) where

import Data.Text (Text)
import qualified Data.Text as T
import Lox.Eval.Env
  ( Loc (..),
    childEnv,
    define,
    emptyEnv,
    getLoc,
  )
import Lox.Eval.Value (Value (..), isTruthy, stringify, valuesEqual)
import Lox.Front.Scanner (scanTokens)
import Lox.Syntax.Token (Token (..), TokenType (..), keyword)
import qualified Lox.Syntax.Token as Tok
import Test.Hspec
import Test.Hspec.QuickCheck (prop)
import Test.QuickCheck

spec :: Spec
spec = do
  describe "scanner determinism" $ do
    prop "scanning twice yields the same tokens" $ \(LoxChunk chunk) ->
      scanTokens chunk === scanTokens chunk

    prop "EOF is always the final token on success" $ \(SafeLox src) ->
      case scanTokens src of
        Left _ -> property True
        Right [] -> property False
        Right toks -> tokenType (last toks) === TokEof

  describe "keyword table" $ do
    prop "known keywords classify as themselves" $ \(Kw word expected) ->
      keyword word === Just expected

  describe "truthiness laws" $ do
    prop "nil is falsey" $ isTruthy VNil === False
    prop "false is falsey" $ isTruthy (VBool False) === False
    prop "true is truthy" $ isTruthy (VBool True) === True
    prop "all numbers are truthy (including 0)" $ \n ->
      isTruthy (VNumber n) === True
    prop "all strings are truthy (including empty)" $ \(SafeText s) ->
      isTruthy (VString s) === True

  describe "equality and stringify" $ do
    prop "reflexivity for numbers" $ \n ->
      valuesEqual (VNumber n) (VNumber n)
    prop "symmetry for numbers" $ \a b ->
      valuesEqual (VNumber a) (VNumber b)
        === valuesEqual (VNumber b) (VNumber a)
    prop "integral doubles stringify without trailing .0" $ \(Integralish n) ->
      stringify (VNumber n) === T.pack (show (round n :: Integer))

  describe "environment laws" $ do
    prop "define then getLoc returns the same location" $ \(SafeIdent name) n ->
      let env = define name (Loc n) emptyEnv
       in case getLoc (fakeTok name) env of
            Right loc -> loc === Loc n
            Left _ -> property False

    prop "child scope shadows without mutating parent" $ \(SafeIdent name) ->
      let parent = define name (Loc 1) emptyEnv
          child = define name (Loc 2) (childEnv parent)
       in case (getLoc (fakeTok name) child, getLoc (fakeTok name) parent) of
            (Right (Loc 2), Right (Loc 1)) -> property True
            _ -> property False

newtype LoxChunk = LoxChunk Text deriving (Show)

instance Arbitrary LoxChunk where
  arbitrary = LoxChunk . T.pack <$> listOf (elements alphabet)
    where
      alphabet =
        ['a' .. 'z'] ++ ['0' .. '9'] ++ " \n\t_+-*/=!<>(){}\",.;"

newtype SafeLox = SafeLox Text deriving (Show)

instance Arbitrary SafeLox where
  arbitrary =
    SafeLox . T.pack
      <$> listOf (elements (['a' .. 'z'] ++ ['0' .. '9'] ++ " \n_+-*/=!<>(){},.;"))

newtype SafeText = SafeText Text deriving (Show)

instance Arbitrary SafeText where
  arbitrary = SafeText . T.pack <$> listOf (elements ['a' .. 'z'])

newtype SafeIdent = SafeIdent Text deriving (Show)

instance Arbitrary SafeIdent where
  arbitrary = do
    let first = elements ('_' : ['a' .. 'z'])
        rest = listOf (elements ('_' : ['a' .. 'z'] ++ ['0' .. '9']))
    SafeIdent . T.pack <$> ((:) <$> first <*> rest)

data Kw = Kw Text TokenType deriving (Show)

instance Arbitrary Kw where
  arbitrary =
    elements
      [ Kw "and" KwAnd,
        Kw "class" KwClass,
        Kw "else" KwElse,
        Kw "false" KwFalse,
        Kw "for" KwFor,
        Kw "fun" KwFun,
        Kw "if" KwIf,
        Kw "nil" KwNil,
        Kw "or" KwOr,
        Kw "print" KwPrint,
        Kw "return" KwReturn,
        Kw "super" KwSuper,
        Kw "this" KwThis,
        Kw "true" KwTrue,
        Kw "var" KwVar,
        Kw "while" KwWhile
      ]

newtype Integralish = Integralish Double deriving (Show)

instance Arbitrary Integralish where
  arbitrary = Integralish . fromIntegral <$> (arbitrary :: Gen Int)

fakeTok :: Text -> Token
fakeTok name = Token Tok.Identifier name Nothing 1
