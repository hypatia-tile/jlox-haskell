-- | High-level driver: source → scan → parse → resolve → interpret.
module Lox.Driver.Run
  ( runSource,
    runSourceCapturing,
    RunOutcome (..),
  )
where

import Data.Map.Strict (Map)
import Data.Text (Text)
import qualified Data.Text.IO as TIO
import Lox.Error
  ( formatParseError,
    formatResolveError,
    formatRuntimeError,
    formatScanError,
  )
import Lox.Eval.Interpreter
  ( InterpreterResult (..),
    interpret,
    interpretCapturing,
  )
import Lox.Front.Parser (parse)
import Lox.Front.Resolver (ResolveResult (..), resolve)
import Lox.Front.Scanner (scanTokens)
import Lox.Syntax.Expr (ExprId)
import Lox.Syntax.Stmt (Stmt)
import System.IO (stderr)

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

-- | Like 'runSource' but returns printed lines for tests.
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
