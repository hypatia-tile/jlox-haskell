-- | Command-line entry point for the jlox-compatible Haskell interpreter.
--
-- Two modes, two lifetimes for runtime state ('Session' = globals + heap):
--
-- * __Batch__ ('runFile'): one 'runSource' call → one throwaway session.
-- * __REPL__ ('runPrompt'): 'newRunSession' once, then 'runSourceInSession'
--   on every line so definitions persist across prompts (Crafting Interpreters).
module Main (main) where

import qualified Data.Text.IO as TIO
import Lox.Driver.Run
  ( RunOutcome (..),
    newRunSession,
    runSource,
    runSourceInSession,
  )
import System.Environment (getArgs)
import System.Exit (ExitCode (..), exitWith)
import System.IO (hFlush, hIsEOF, stdin, stdout)

main :: IO ()
main = do
  args <- getArgs
  case args of
    [] -> runPrompt
    [path] -> runFile path
    _ -> do
      putStrLn "Usage: jlox [script]"
      exitWith (ExitFailure 64)

-- | File mode: the whole script shares one session, then the process exits.
runFile :: FilePath -> IO ()
runFile path = do
  source <- TIO.readFile path
  outcome <- runSource source
  case outcome of
    RunOk -> pure ()
    RunCompileError -> exitWith (ExitFailure 65)
    RunRuntimeError -> exitWith (ExitFailure 70)

-- | REPL mode: keep one session for the lifetime of the prompt loop.
runPrompt :: IO ()
runPrompt = do
  session0 <- newRunSession
  loop session0
  where
    loop session = do
      putStr "> "
      hFlush stdout
      eof <- hIsEOF stdin
      if eof
        then putStrLn ""
        else do
          line <- TIO.getLine
          -- Compile errors return the same session; runtime errors keep
          -- bindings that succeeded earlier in the chunk (and prior prompts).
          (_outcome, session') <- runSourceInSession session (line <> "\n")
          loop session'
