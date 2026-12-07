-- | High-level driver: source text → scan → parse → resolve → interpret.
module Lox.Run
  ( runSource
  , runSourceCapturing
  , RunOutcome (..)
  ) where

import Data.Map.Strict (Map)
import Data.Text (Text)
import qualified Data.Text.IO as TIO
import System.IO (stderr)

import Lox.Ast (ExprId, Stmt)
import Lox.Error
  ( formatParseError
  , formatResolveError
  , formatRuntimeError
  , formatScanError
  )
import Lox.Interpreter (InterpreterResult (..), interpret, interpretCapturing)
import Lox.Parser (parse)
import Lox.Resolver (ResolveResult (..), resolve)
import Lox.Scanner (scanTokens)

data RunOutcome
  = RunOk
  | RunCompileError
  | RunRuntimeError
  deriving (Eq, Show)

runSource :: Text -> IO RunOutcome
runSource source = case prepare source of
  Left report -> do
    mapM_ (TIO.hPutStrLn stderr) report
    pure RunCompileError
  Right (locals, stmts) -> do
    result <- interpret locals stmts
    case result of
      Ok -> pure RunOk
      RuntimeFailure err -> do
        TIO.hPutStrLn stderr (formatRuntimeError err)
        pure RunRuntimeError

runSourceCapturing :: Text -> IO (RunOutcome, [Text])
runSourceCapturing source = case prepare source of
  Left report -> pure (RunCompileError, report)
  Right (locals, stmts) -> do
    (result, printed) <- interpretCapturing locals stmts
    case result of
      Ok -> pure (RunOk, printed)
      RuntimeFailure err ->
        pure (RunRuntimeError, printed ++ [formatRuntimeError err])

prepare :: Text -> Either [Text] (Map ExprId Int, [Stmt])
prepare source = case scanTokens source of
  Left scanErrs -> Left (map formatScanError scanErrs)
  Right tokens -> case parse tokens of
    Left parseErr -> Left [formatParseError parseErr]
    Right stmts -> case resolve stmts of
      Left resolveErr -> Left [formatResolveError resolveErr]
      Right (ResolveResult locals) -> Right (locals, stmts)
