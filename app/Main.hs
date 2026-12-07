-- | Command-line entry point for the jlox-compatible Haskell interpreter.
module Main (main) where

import qualified Data.Text.IO as TIO
import System.Environment (getArgs)
import System.Exit (ExitCode (..), exitWith)
import System.IO (hFlush, hIsEOF, stdin, stdout)

import Lox.Driver.Run (RunOutcome (..), runSource)

main :: IO ()
main = do
  args <- getArgs
  case args of
    [] -> runPrompt
    [path] -> runFile path
    _ -> do
      putStrLn "Usage: jlox [script]"
      exitWith (ExitFailure 64)

runFile :: FilePath -> IO ()
runFile path = do
  source <- TIO.readFile path
  outcome <- runSource source
  case outcome of
    RunOk -> pure ()
    RunCompileError -> exitWith (ExitFailure 65)
    RunRuntimeError -> exitWith (ExitFailure 70)

runPrompt :: IO ()
runPrompt = loop
  where
    loop = do
      putStr "> "
      hFlush stdout
      eof <- hIsEOF stdin
      if eof
        then putStrLn ""
        else do
          line <- TIO.getLine
          _ <- runSource (line <> "\n")
          loop
