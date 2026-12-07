module ParserSpec (spec) where

import Data.Text (pack)
import Test.Hspec

import Lox.Front.Parser (parse)
import Lox.Front.Scanner (scanTokens)
import Lox.Syntax.Stmt (Stmt (..))

spec :: Spec
spec = do
  it "parses a print statement" $ do
    stmts <- parseSource "print 1 + 2;"
    length stmts `shouldBe` 1
    case head stmts of
      Print _ -> pure ()
      other -> expectationFailure ("expected Print, got " <> show other)

  it "parses function declarations" $ do
    stmts <- parseSource "fun add(a, b) { return a + b; }"
    case stmts of
      [Function _ params body] -> do
        length params `shouldBe` 2
        length body `shouldBe` 1
      other -> expectationFailure (show other)

  it "desugars for-loops into while" $ do
    stmts <- parseSource "for (var i = 0; i < 3; i = i + 1) print i;"
    case stmts of
      [Block _] -> pure ()
      other -> expectationFailure ("expected desugared Block, got " <> show other)

  it "rejects invalid assignment targets" $ do
    case parseSourceEither "1 = 2;" of
      Left _ -> pure ()
      Right s -> expectationFailure ("expected parse error, got " <> show s)

parseSource :: String -> IO [Stmt]
parseSource src = case parseSourceEither src of
  Left err -> expectationFailure err >> pure []
  Right stmts -> pure stmts

parseSourceEither :: String -> Either String [Stmt]
parseSourceEither src = do
  tokens <- case scanTokens (pack src) of
    Left err -> Left ("scan: " <> show err)
    Right t -> Right t
  case parse tokens of
    Left err -> Left ("parse: " <> show err)
    Right stmts -> Right stmts
