-- | Error types shared across the pipeline.
module Lox.Error
  ( ScanError (..)
  , ParseError (..)
  , RuntimeError (..)
  , ResolveError (..)
  , formatScanError
  , formatParseError
  , formatRuntimeError
  , formatResolveError
  ) where

import Data.Text (Text)
import qualified Data.Text as T

import Lox.Token (Token (..), TokenType (TokEof))

data ScanError = ScanError
  { scanLine :: Int
  , scanMessage :: Text
  }
  deriving (Eq, Show)

data ParseError = ParseError
  { parseToken :: Token
  , parseMessage :: Text
  }
  deriving (Eq, Show)

data RuntimeError = RuntimeError
  { runtimeToken :: Token
  , runtimeMessage :: Text
  }
  deriving (Eq, Show)

data ResolveError = ResolveError
  { resolveToken :: Token
  , resolveMessage :: Text
  }
  deriving (Eq, Show)

formatScanError :: ScanError -> Text
formatScanError (ScanError ln msg) =
  "[line " <> T.pack (show ln) <> "] Error: " <> msg

formatParseError :: ParseError -> Text
formatParseError (ParseError tok msg) =
  "[line " <> T.pack (show (line tok)) <> "] Error at "
    <> displayTok tok
    <> ": "
    <> msg

formatRuntimeError :: RuntimeError -> Text
formatRuntimeError (RuntimeError tok msg) =
  msg <> "\n[line " <> T.pack (show (line tok)) <> "]"

formatResolveError :: ResolveError -> Text
formatResolveError (ResolveError tok msg) =
  "[line " <> T.pack (show (line tok)) <> "] Error at "
    <> displayTok tok
    <> ": "
    <> msg

displayTok :: Token -> Text
displayTok tok
  | tokenType tok == TokEof = "end"
  | otherwise = "'" <> lexeme tok <> "'"
