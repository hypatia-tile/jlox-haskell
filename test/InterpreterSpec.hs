module InterpreterSpec (spec) where

import Data.Text (Text)
import qualified Data.Text.IO as TIO
import GHC.IO.Handle (hDuplicate, hDuplicateTo)
import System.Directory (removeFile)
import System.IO (hClose, openTempFile, stdout)
import Test.Hspec

import Lox.Run (RunOutcome (..), runSource)

spec :: Spec
spec = do
  it "evaluates arithmetic and print" $ do
    (outcome, out) <- runCapturing "print 1 + 2 * 3;"
    outcome `shouldBe` RunOk
    out `shouldBe` "7\n"

  it "handles variables and blocks" $ do
    (outcome, out) <-
      runCapturing
        "var a = \"global\";\n\
        \{\n\
        \  var a = \"local\";\n\
        \  print a;\n\
        \}\n\
        \print a;"
    outcome `shouldBe` RunOk
    out `shouldBe` "local\nglobal\n"

  it "runs functions and closures" $ do
    (outcome, out) <-
      runCapturing
        "fun makeCounter() {\n\
        \  var i = 0;\n\
        \  fun count() {\n\
        \    i = i + 1;\n\
        \    print i;\n\
        \  }\n\
        \  return count;\n\
        \}\n\
        \var counter = makeCounter();\n\
        \counter();\n\
        \counter();"
    outcome `shouldBe` RunOk
    out `shouldBe` "1\n2\n"

  it "supports classes, this, and inheritance" $ do
    (outcome, out) <-
      runCapturing
        "class Doughnut {\n\
        \  cook() {\n\
        \    print \"Fry until golden brown.\";\n\
        \  }\n\
        \}\n\
        \class BostonCream < Doughnut {\n\
        \  cook() {\n\
        \    super.cook();\n\
        \    print \"Pipe full of custard.\";\n\
        \  }\n\
        \}\n\
        \BostonCream().cook();"
    outcome `shouldBe` RunOk
    out
      `shouldBe` "Fry until golden brown.\nPipe full of custard.\n"

  it "reports runtime type errors" $ do
    (outcome, _) <- runCapturing "print true + 1;"
    outcome `shouldBe` RunRuntimeError

-- | Run source while capturing stdout.
runCapturing :: Text -> IO (RunOutcome, Text)
runCapturing source = do
  oldOut <- hDuplicate stdout
  (path, writeHandle) <- openTempFile "/tmp" "jlox-out"
  hDuplicateTo writeHandle stdout
  hClose writeHandle
  outcome <- runSource source
  hDuplicateTo oldOut stdout
  hClose oldOut
  out <- TIO.readFile path
  removeFile path
  pure (outcome, out)
