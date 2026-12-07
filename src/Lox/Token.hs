-- | Lexical tokens produced by the scanner.
--
-- Beginners: a 'Token' is a small record that remembers /what/ we saw
-- ('tokenType'), the exact source text ('lexeme'), an optional decoded
-- literal, and the 1-based line number for error messages.
module Lox.Token
  ( TokenType (..)
  , Token (..)
  , Literal (..)
  , keyword
  ) where

import Data.Text (Text)

-- | Every kind of lexeme Lox understands.
data TokenType
  = -- Single-character tokens
    LeftParen
  | RightParen
  | LeftBrace
  | RightBrace
  | Comma
  | Dot
  | Minus
  | Plus
  | Semicolon
  | Slash
  | Star
    -- One or two character tokens
  | Bang
  | BangEqual
  | Equal
  | EqualEqual
  | Greater
  | GreaterEqual
  | Less
  | LessEqual
    -- Literals
  | Identifier
  | StringLit
  | NumberLit
    -- Keywords (Kw* avoids clashing with AST constructors)
  | KwAnd
  | KwClass
  | KwElse
  | KwFalse
  | KwFun
  | KwFor
  | KwIf
  | KwNil
  | KwOr
  | KwPrint
  | KwReturn
  | KwSuper
  | KwThis
  | KwTrue
  | KwVar
  | KwWhile
  | TokEof
  deriving (Eq, Ord, Show)

-- | A single token with source location metadata.
data Token = Token
  { tokenType :: TokenType
  , lexeme :: Text
  , literal :: Maybe Literal
  , line :: Int
  }
  deriving (Eq, Show)

-- | Decoded literal payload for string/number tokens.
data Literal
  = LitString Text
  | LitNumber Double
  deriving (Eq, Show)

-- | Map a raw identifier lexeme to a keyword token type, if any.
keyword :: Text -> Maybe TokenType
keyword word = case word of
  "and" -> Just KwAnd
  "class" -> Just KwClass
  "else" -> Just KwElse
  "false" -> Just KwFalse
  "for" -> Just KwFor
  "fun" -> Just KwFun
  "if" -> Just KwIf
  "nil" -> Just KwNil
  "or" -> Just KwOr
  "print" -> Just KwPrint
  "return" -> Just KwReturn
  "super" -> Just KwSuper
  "this" -> Just KwThis
  "true" -> Just KwTrue
  "var" -> Just KwVar
  "while" -> Just KwWhile
  _ -> Nothing
