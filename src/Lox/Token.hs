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
  | String
  | Number
    -- Keywords
  | And
  | Class
  | Else
  | FalseTok
  | Fun
  | For
  | If
  | Nil
  | Or
  | Print
  | Return
  | Super
  | This
  | TrueTok
  | Var
  | While
  | Eof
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
  "and" -> Just And
  "class" -> Just Class
  "else" -> Just Else
  "false" -> Just FalseTok
  "for" -> Just For
  "fun" -> Just Fun
  "if" -> Just If
  "nil" -> Just Nil
  "or" -> Just Or
  "print" -> Just Print
  "return" -> Just Return
  "super" -> Just Super
  "this" -> Just This
  "true" -> Just TrueTok
  "var" -> Just Var
  "while" -> Just While
  _ -> Nothing
