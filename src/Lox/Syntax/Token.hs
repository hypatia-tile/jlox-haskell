-- | Lexical tokens. Keyword constructors are prefixed with @Kw@ so they
-- never clash with statement/expression constructors (compromise C2).
module Lox.Syntax.Token
  ( TokenType (..),
    Token (..),
    Literal (..),
    keyword,
  )
where

import Data.Text (Text)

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
  | -- One or two character tokens
    Bang
  | BangEqual
  | Equal
  | EqualEqual
  | Greater
  | GreaterEqual
  | Less
  | LessEqual
  | -- Literals
    Identifier
  | StringLit
  | NumberLit
  | -- Keywords (Kw* avoids AST collisions)
    KwAnd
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

data Token = Token
  { tokenType :: TokenType,
    tokenLexeme :: Text,
    tokenLiteral :: Maybe Literal,
    tokenLine :: Int
  }
  deriving (Eq, Show)

data Literal
  = LitString Text
  | LitNumber Double
  deriving (Eq, Show)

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
