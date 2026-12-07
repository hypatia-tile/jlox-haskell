-- | High-level driver: source text → scan → parse → resolve → interpret.
module Lox.Run
  ( runSource
  , RunOutcome (..)
  ) where

import Data.Text (Text)
import qualified Data.Text.IO as TIO
import System.IO (stderr)

import Lox.Error
  ( formatParseError
  , formatResolveError
  , formatRuntimeError
  , formatScanError
  )
import Lox.Interpreter (InterpreterResult (..), interpret)
import Lox.Parser (parse)
import Lox.Resolver (ResolveResult (..), resolve)
import Lox.Scanner (scanTokens)

-- | Distinguishes the exit-style outcomes used by the CLI.
data RunOutcome
  = RunOk
  | RunCompileError
  | RunRuntimeError
  deriving (Eq, Show)

-- | Run a Lox program from source. Prints diagnostics to stderr.
runSource :: Text -> IO RunOutcome
runSource source = case scanTokens source of
  Left scanErrs -> do
    mapM_ (TIO.hPutStrLn stderr . formatScanError) scanErrs
    pure RunCompileError
  Right tokens -> case parse tokens of
    Left parseErr -> do
      TIO.hPutStrLn stderr (formatParseError parseErr)
      pure RunCompileError
    Right stmts -> case resolve stmts of
      Left resolveErr -> do
        TIO.hPutStrLn stderr (formatResolveError resolveErr)
        pure RunCompileError
      Right (ResolveResult locals) -> do
        result <- interpret locals stmts
        case result of
          Ok -> pure RunOk
          RuntimeFailure err -> do
            TIO.hPutStrLn stderr (formatRuntimeError err)
            pure RunRuntimeError
