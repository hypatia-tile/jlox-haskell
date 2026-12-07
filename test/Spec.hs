module Main (main) where

import Test.Hspec

import qualified InterpreterSpec
import qualified ParserSpec
import qualified Properties
import qualified ResolverSpec
import qualified ScannerSpec

main :: IO ()
main = hspec $ do
  describe "Scanner" ScannerSpec.spec
  describe "Parser" ParserSpec.spec
  describe "Resolver" ResolverSpec.spec
  describe "Interpreter" InterpreterSpec.spec
  describe "Properties (light formal verification)" Properties.spec
