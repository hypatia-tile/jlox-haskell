module ScannerSpec (spec) where

import Data.Text (Text)
import Test.Hspec

import Lox.Error (ScanError)
import Lox.Scanner (scanTokens)
import Lox.Token (Literal (..), Token (..), TokenType (..))

spec :: Spec
spec = do
  it "scans punctuation and keywords" $ do
    typesOf "var x = 1;"
      `shouldBe` Right
        [Var, Identifier, Equal, Number, Semicolon, Eof]

  it "scans strings and numbers" $ do
    case scanTokens "\"hi\" 12.5" of
      Left err -> expectationFailure (show err)
      Right toks -> do
        map tokenType toks `shouldBe` [String, Number, Eof]
        literal (toks !! 0) `shouldBe` Just (LitString "hi")
        literal (toks !! 1) `shouldBe` Just (LitNumber 12.5)

  it "reports unterminated strings" $ do
    scanTokens "\"no end" `shouldSatisfy` isLeft

  it "ignores line comments" $ do
    typesOf "print 1; // comment\nprint 2;"
      `shouldBe` Right
        [Print, Number, Semicolon, Print, Number, Semicolon, Eof]

typesOf :: Text -> Either [ScanError] [TokenType]
typesOf src = fmap (map tokenType) (scanTokens src)

isLeft :: Either a b -> Bool
isLeft (Left _) = True
isLeft _ = False
