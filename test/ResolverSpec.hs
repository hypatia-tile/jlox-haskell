module ResolverSpec (spec) where

import Data.Text (pack)
import Test.Hspec

import Lox.Error (ResolveError (..))
import Lox.Parser (parse)
import Lox.Resolver (ResolveResult, resolve)
import Lox.Scanner (scanTokens)

spec :: Spec
spec = do
  it "accepts nested blocks with shadowing" $ do
    case pipeline "var a = 1; { var a = 2; print a; }" of
      Left err -> expectationFailure err
      Right _ -> pure ()

  it "rejects returning at top level" $ do
    case pipeline "return 1;" of
      Left msg ->
        msg `shouldContain` "Can't return from top-level code."
      Right _ -> expectationFailure "expected resolve error"

  it "rejects this outside class" $ do
    case pipeline "print this;" of
      Left msg ->
        msg `shouldContain` "Can't use 'this' outside of a class."
      Right _ -> expectationFailure "expected resolve error"

pipeline :: String -> Either String ResolveResult
pipeline src = do
  tokens <- case scanTokens (pack src) of
    Left err -> Left ("scan: " <> show err)
    Right t -> Right t
  stmts <- case parse tokens of
    Left err -> Left ("parse: " <> show err)
    Right s -> Right s
  case resolve stmts of
    Left err -> Left (show (resolveMessage err))
    Right ok -> Right ok
