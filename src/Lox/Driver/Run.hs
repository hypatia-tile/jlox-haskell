-- | High-level driver: source → scan → parse → resolve → interpret.
--
-- Batch vs REPL state (read this before changing 'Main'):
--
-- * 'runSource' / 'runSourceCapturing' — __batch__: one fresh 'Session' per call.
-- * 'newRunSession' + 'runSourceInSession' — __REPL__: one 'Session' for the
--   process; each prompt is a chunk that mutates that same session
--   (globals, heap, and accumulated resolver locals).
module Lox.Driver.Run
  ( runSource,
    runSourceCapturing,
    runChunksCapturing,
    newRunSession,
    runSourceInSession,
    RunOutcome (..),
    Session,
  )
where

import Control.Monad (foldM)
import Data.IORef (newIORef, readIORef)
import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Text (Text)
import qualified Data.Text.IO as TIO
import Lox.Error
  ( formatParseError,
    formatResolveError,
    formatRuntimeError,
    formatScanError,
  )
import Lox.Eval.Host (capturingHost, defaultHost)
import Lox.Eval.Interpreter
  ( InterpreterResult (..),
    Session (..),
    interpret,
    interpretCapturing,
    interpretInSession,
    newSession,
  )
import Lox.Front.Parser (parseFrom)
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

-- | Batch entry: compile + interpret in a throwaway session.
runSource :: Text -> IO RunOutcome
runSource source = case prepareFrom 0 source of
  Left report -> do
    mapM_ (TIO.hPutStrLn stderr) report
    pure RunCompileError
  Right (locals, stmts, _nextId) -> do
    result <- interpret locals stmts
    case result of
      Ok -> pure RunOk
      RuntimeFailure err -> do
        TIO.hPutStrLn stderr (formatRuntimeError err)
        pure RunRuntimeError

-- | Like 'runSource' but returns printed lines for tests.
runSourceCapturing :: Text -> IO (RunOutcome, [Text])
runSourceCapturing source = case prepareFrom 0 source of
  Left report -> pure (RunCompileError, report)
  Right (locals, stmts, _nextId) -> do
    (result, printed) <- interpretCapturing locals stmts
    case result of
      Ok -> pure (RunOk, printed)
      RuntimeFailure err ->
        pure (RunRuntimeError, printed ++ [formatRuntimeError err])

-- | Open a REPL (or any long-lived) session with natives installed.
newRunSession :: IO Session
newRunSession = newSession defaultHost

-- | Compile and run one chunk against an existing session (REPL prompt).
runSourceInSession :: Session -> Text -> IO (RunOutcome, Session)
runSourceInSession session source =
  case prepareFrom (sessionNextExprId session) source of
    Left report -> do
      mapM_ (TIO.hPutStrLn stderr) report
      -- Compile errors must not wipe bindings from earlier prompts.
      pure (RunCompileError, session)
    Right (chunkLocals, stmts, nextId) -> do
      let sessionReady =
            session
              { sessionLocals = Map.union chunkLocals (sessionLocals session),
                sessionNextExprId = nextId
              }
      (result, session') <- interpretInSession defaultHost sessionReady stmts
      case result of
        Ok -> pure (RunOk, session')
        RuntimeFailure err -> do
          TIO.hPutStrLn stderr (formatRuntimeError err)
          pure (RunRuntimeError, session')

-- | Multi-chunk capturing helper for REPL-style tests (one shared session).
runChunksCapturing :: [Text] -> IO ([RunOutcome], [Text])
runChunksCapturing chunks = do
  buf <- newIORef []
  let host = capturingHost buf
  session0 <- newSession host
  (outcomes, _) <-
    foldM
      ( \(acc, session) chunk ->
          case prepareFrom (sessionNextExprId session) chunk of
            Left _report ->
              -- Keep the session so later prompts can still be exercised.
              pure (acc ++ [RunCompileError], session)
            Right (chunkLocals, stmts, nextId) -> do
              let sessionReady =
                    session
                      { sessionLocals = Map.union chunkLocals (sessionLocals session),
                        sessionNextExprId = nextId
                      }
              (result, session') <- interpretInSession host sessionReady stmts
              pure (acc ++ [toOutcome result], session')
      )
      ([], session0)
      chunks
  printed <- readIORef buf
  pure (outcomes, printed)
  where
    toOutcome Ok = RunOk
    toOutcome (RuntimeFailure _) = RunRuntimeError

prepareFrom :: Int -> Text -> Either [Text] (Map ExprId Int, [Stmt], Int)
prepareFrom startId source = case scanTokens source of
  Left scanErrs -> Left (map formatScanError scanErrs)
  Right tokens -> case parseFrom startId tokens of
    Left parseErr -> Left [formatParseError parseErr]
    Right (stmts, nextId) -> case resolve stmts of
      Left resolveErr -> Left [formatResolveError resolveErr]
      Right (ResolveResult locals) -> Right (locals, stmts, nextId)
