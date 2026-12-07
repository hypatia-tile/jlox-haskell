module ScannerSpec (spec) where

import Data.Text (Text)
import Test.Hspec

import Lox.Error (ScanError)
import Lox.Front.Scanner (scanTokens)
import Lox.Syntax.Token (Literal (..), Token (..), TokenType (..))

spec :: Spec
spec = do
  it "scans punctuation and keywords" $ do
    typesOf "var x = 1;"
      `shouldBe` Right
        [KwVar, Identifier, Equal, NumberLit, Semicolon, TokEof]

  it "scans strings and numbers" $ do
    case scanTokens "\"hi\" 12.5" of
      Left err -> expectationFailure (show err)
      Right toks -> do
        map tokenType toks `shouldBe` [StringLit, NumberLit, TokEof]
        tokenLiteral (toks !! 0) `shouldBe` Just (LitString "hi")
        tokenLiteral (toks !! 1) `shouldBe` Just (LitNumber 12.5)

  it "reports unterminated strings" $ do
    scanTokens "\"no end" `shouldSatisfy` isLeft

  it "ignores line comments" $ do
    typesOf "print 1; // comment\nprint 2;"
      `shouldBe` Right
        [KwPrint, NumberLit, Semicolon, KwPrint, NumberLit, Semicolon, TokEof]

typesOf :: Text -> Either [ScanError] [TokenType]
typesOf src = fmap (map tokenType) (scanTokens src)

isLeft :: Either a b -> Bool
isLeft (Left _) = True
isLeft _ = False
