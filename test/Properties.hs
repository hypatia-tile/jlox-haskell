-- | Property-based tests that act as /light formal verification/.
--
-- These are not mechanized proofs, but executable statements of laws
-- we claim about the scanner, values, and environments. See
-- @docs/VERIFICATION.md@ for the informal arguments that justify them.
module Properties (spec) where

import Data.Text (Text)
import qualified Data.Text as T
import Test.Hspec
import Test.Hspec.QuickCheck (prop)
import Test.QuickCheck

import Lox.Environment
  ( Loc (..)
  , childEnv
  , define
  , emptyEnv
  , getLoc
  )
import Lox.Scanner (scanTokens)
import Lox.Token (Token (..), TokenType, keyword)
import qualified Lox.Token as Tok
import Lox.Value (Value (..), isTruthy, valuesEqual)

spec :: Spec
spec = do
  describe "scanner determinism" $ do
    prop "scanning twice yields the same tokens" $ \(LoxChunk chunk) ->
      scanTokens chunk === scanTokens chunk

    prop "EOF is always the final token on success" $ \(SafeLox src) ->
      case scanTokens src of
        Left _ -> property True
        Right [] -> property False
        Right toks -> tokenType (last toks) === Tok.Eof

  describe "keyword table" $ do
    prop "known keywords classify as themselves" $ \(Kw word expected) ->
      keyword word === Just expected

  describe "truthiness laws" $ do
    prop "nil is falsey" $
      isTruthy VNil === False
    prop "false is falsey" $
      isTruthy (VBool False) === False
    prop "true is truthy" $
      isTruthy (VBool True) === True
    prop "all numbers are truthy (including 0)" $ \n ->
      isTruthy (VNumber n) === True
    prop "all strings are truthy (including empty)" $ \(SafeText s) ->
      isTruthy (VString s) === True

  describe "equality laws (scalar fragment)" $ do
    prop "reflexivity for numbers" $ \n ->
      valuesEqual (VNumber n) (VNumber n)
    prop "symmetry for numbers" $ \a b ->
      valuesEqual (VNumber a) (VNumber b)
        === valuesEqual (VNumber b) (VNumber a)
    prop "nil only equals nil" $ \(Scalar v) ->
      valuesEqual VNil v === (case v of VNil -> True; _ -> False)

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

------------------------------------------------------------------------
-- Generators
------------------------------------------------------------------------

newtype LoxChunk = LoxChunk Text
  deriving (Show)

instance Arbitrary LoxChunk where
  arbitrary = LoxChunk . T.pack <$> listOf (elements alphabet)
    where
      alphabet =
        ['a' .. 'z']
          ++ ['0' .. '9']
          ++ " \n\t_+-*/=!<>(){}\",.;"

newtype SafeLox = SafeLox Text
  deriving (Show)

instance Arbitrary SafeLox where
  arbitrary =
    SafeLox . T.pack
      <$> listOf
        ( elements
            (['a' .. 'z'] ++ ['0' .. '9'] ++ " \n_+-*/=!<>(){},.;")
        )

newtype SafeText = SafeText Text
  deriving (Show)

instance Arbitrary SafeText where
  arbitrary = SafeText . T.pack <$> listOf (elements ['a' .. 'z'])

newtype SafeIdent = SafeIdent Text
  deriving (Show)

instance Arbitrary SafeIdent where
  arbitrary = do
    let first = elements ('_' : ['a' .. 'z'])
        rest = listOf (elements ('_' : ['a' .. 'z'] ++ ['0' .. '9']))
    SafeIdent . T.pack <$> ((:) <$> first <*> rest)

data Kw = Kw Text TokenType
  deriving (Show)

instance Arbitrary Kw where
  arbitrary =
    elements
      [ Kw "and" Tok.And
      , Kw "class" Tok.Class
      , Kw "else" Tok.Else
      , Kw "false" Tok.FalseTok
      , Kw "for" Tok.For
      , Kw "fun" Tok.Fun
      , Kw "if" Tok.If
      , Kw "nil" Tok.Nil
      , Kw "or" Tok.Or
      , Kw "print" Tok.Print
      , Kw "return" Tok.Return
      , Kw "super" Tok.Super
      , Kw "this" Tok.This
      , Kw "true" Tok.TrueTok
      , Kw "var" Tok.Var
      , Kw "while" Tok.While
      ]

newtype Scalar = Scalar Value
  deriving (Show)

instance Arbitrary Scalar where
  arbitrary =
    Scalar
      <$> oneof
        [ pure VNil
        , VBool <$> arbitrary
        , VNumber <$> arbitrary
        , VString . T.pack <$> listOf (elements ['a' .. 'z'])
        ]

fakeTok :: Text -> Token
fakeTok name = Token Tok.Identifier name Nothing 1
