-- | Hand-written scanner (lexer) for Lox source text.
--
-- Follows Chapter 4 of Crafting Interpreters closely, but returns
-- @Either [ScanError] [Token]@ instead of reporting through a global
-- @Lox.error@ flag.
module Lox.Scanner
  ( scanTokens
  ) where

import Data.Char (isAlpha, isAlphaNum, isDigit)
import Data.Text (Text)
import qualified Data.Text as T

import Lox.Error (ScanError (..))
import Lox.Token
  ( Literal (..)
  , Token (..)
  , TokenType (..)
  , keyword
  )

-- | Scan an entire source string into tokens, always appending 'Eof'.
-- Accumulates all scan errors (unlike jlox, which keeps going with a flag).
scanTokens :: Text -> Either [ScanError] [Token]
scanTokens source =
  let (toks, errs) = go 0 1 [] []
   in if null errs then Right (reverse toks) else Left (reverse errs)
  where
    n = T.length source

    go :: Int -> Int -> [Token] -> [ScanError] -> ([Token], [ScanError])
    go start lineNo toks errs
      | start >= n = (Token TokEof "" Nothing lineNo : toks, errs)
      | otherwise =
          case step start lineNo of
            Left (err, next, nextLine) ->
              go next nextLine toks (err : errs)
            Right (Nothing, next, nextLine) ->
              -- Whitespace / comment consumed, no token emitted.
              go next nextLine toks errs
            Right (Just tok, next, nextLine) ->
              go next nextLine (tok : toks) errs

    step :: Int -> Int -> Either (ScanError, Int, Int) (Maybe Token, Int, Int)
    step i lineNo =
      let c = T.index source i
          advance1 = (i + 1, lineNo)
       in case c of
            '(' -> ok LeftParen i advance1
            ')' -> ok RightParen i advance1
            '{' -> ok LeftBrace i advance1
            '}' -> ok RightBrace i advance1
            ',' -> ok Comma i advance1
            '.' -> ok Dot i advance1
            '-' -> ok Minus i advance1
            '+' -> ok Plus i advance1
            ';' -> ok Semicolon i advance1
            '*' -> ok Star i advance1
            '!' ->
              if match i '='
                then ok BangEqual i (i + 2, lineNo)
                else ok Bang i advance1
            '=' ->
              if match i '='
                then ok EqualEqual i (i + 2, lineNo)
                else ok Equal i advance1
            '<' ->
              if match i '='
                then ok LessEqual i (i + 2, lineNo)
                else ok Less i advance1
            '>' ->
              if match i '='
                then ok GreaterEqual i (i + 2, lineNo)
                else ok Greater i advance1
            '/' ->
              if match i '/'
                then
                  -- Line comment: skip until newline or EOF.
                  let j = skipComment (i + 2)
                   in Right (Nothing, j, lineNo)
                else ok Slash i advance1
            ' ' -> Right (Nothing, i + 1, lineNo)
            '\r' -> Right (Nothing, i + 1, lineNo)
            '\t' -> Right (Nothing, i + 1, lineNo)
            '\n' -> Right (Nothing, i + 1, lineNo + 1)
            '"' -> scanString i lineNo
            _
              | isDigit c -> scanNumber i lineNo
              | isAlpha c || c == '_' -> scanIdent i lineNo
              | otherwise ->
                  Left
                    ( ScanError lineNo "Unexpected character."
                    , i + 1
                    , lineNo
                    )

    match :: Int -> Char -> Bool
    match i expected =
      let j = i + 1
       in j < n && T.index source j == expected

    skipComment :: Int -> Int
    skipComment j
      | j >= n = j
      | T.index source j == '\n' = j
      | otherwise = skipComment (j + 1)

    -- Data.Text has no 'slice'; take a window with drop+take.
    slice :: Int -> Int -> Text
    slice start len = T.take len (T.drop start source)

    ok :: TokenType -> Int -> (Int, Int) -> Either a (Maybe Token, Int, Int)
    ok ty start (next, nextLine) =
      let lexemeTxt = slice start (next - start)
       in Right (Just (Token ty lexemeTxt Nothing nextLine), next, nextLine)

    scanString :: Int -> Int -> Either (ScanError, Int, Int) (Maybe Token, Int, Int)
    scanString start line0 =
      let loop j ln
            | j >= n =
                Left (ScanError ln "Unterminated string.", n, ln)
            | T.index source j == '"' =
                let raw = slice (start + 1) (j - start - 1)
                    lexemeTxt = slice start (j - start + 1)
                    tok = Token StringLit lexemeTxt (Just (LitString raw)) ln
                 in Right (Just tok, j + 1, ln)
            | T.index source j == '\n' = loop (j + 1) (ln + 1)
            | otherwise = loop (j + 1) ln
       in loop (start + 1) line0

    scanNumber :: Int -> Int -> Either a (Maybe Token, Int, Int)
    scanNumber start line0 =
      let j1 = consumeDigits (start + 1)
          j2 =
            if j1 + 1 < n
              && T.index source j1 == '.'
              && isDigit (T.index source (j1 + 1))
              then consumeDigits (j1 + 1)
              else j1
          lexemeTxt = slice start (j2 - start)
          value = read (T.unpack lexemeTxt) :: Double
          tok = Token NumberLit lexemeTxt (Just (LitNumber value)) line0
       in Right (Just tok, j2, line0)

    consumeDigits :: Int -> Int
    consumeDigits j
      | j < n && isDigit (T.index source j) = consumeDigits (j + 1)
      | otherwise = j

    scanIdent :: Int -> Int -> Either a (Maybe Token, Int, Int)
    scanIdent start line0 =
      let j = consumeIdent (start + 1)
          lexemeTxt = slice start (j - start)
          ty = maybe Identifier id (keyword lexemeTxt)
          tok = Token ty lexemeTxt Nothing line0
       in Right (Just tok, j, line0)

    consumeIdent :: Int -> Int
    consumeIdent j
      | j < n =
          let c = T.index source j
           in if isAlphaNum c || c == '_'
                then consumeIdent (j + 1)
                else j
      | otherwise = j
