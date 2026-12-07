-- | Scanner using a remaining-'Text' cursor (compromise C4).
module Lox.Front.Scanner
  ( scanTokens,
  )
where

import Data.Char (isAlpha, isAlphaNum, isDigit)
import Data.Text (Text)
import qualified Data.Text as T
import Lox.Error (ScanError (..))
import Lox.Syntax.Token
  ( Literal (..),
    Token (..),
    TokenType (..),
    keyword,
  )

-- | Scan an entire source string into tokens, always appending 'TokEof'.
scanTokens :: Text -> Either [ScanError] [Token]
scanTokens source =
  let (toks, errs) = go source 1 [] []
   in if null errs then Right (reverse toks) else Left (reverse errs)
  where
    go :: Text -> Int -> [Token] -> [ScanError] -> ([Token], [ScanError])
    go rest lineNo toks errs
      | T.null rest = (Token TokEof "" Nothing lineNo : toks, errs)
      | otherwise =
          case step rest lineNo of
            Left (err, rest', line') -> go rest' line' toks (err : errs)
            Right (Nothing, rest', line') -> go rest' line' toks errs
            Right (Just tok, rest', line') -> go rest' line' (tok : toks) errs

    step ::
      Text ->
      Int ->
      Either (ScanError, Text, Int) (Maybe Token, Text, Int)
    step rest lineNo =
      let (c, more) = case T.uncons rest of
            Just p -> p
            Nothing -> ('\0', T.empty)
       in case c of
            '(' -> one LeftParen rest lineNo
            ')' -> one RightParen rest lineNo
            '{' -> one LeftBrace rest lineNo
            '}' -> one RightBrace rest lineNo
            ',' -> one Comma rest lineNo
            '.' -> one Dot rest lineNo
            '-' -> one Minus rest lineNo
            '+' -> one Plus rest lineNo
            ';' -> one Semicolon rest lineNo
            '*' -> one Star rest lineNo
            '!' -> two rest lineNo Bang BangEqual
            '=' -> two rest lineNo Equal EqualEqual
            '<' -> two rest lineNo Less LessEqual
            '>' -> two rest lineNo Greater GreaterEqual
            '/' ->
              if startsWith '/' more
                then
                  let rest' = T.dropWhile (/= '\n') (T.drop 1 more)
                   in Right (Nothing, rest', lineNo)
                else one Slash rest lineNo
            ' ' -> Right (Nothing, more, lineNo)
            '\r' -> Right (Nothing, more, lineNo)
            '\t' -> Right (Nothing, more, lineNo)
            '\n' -> Right (Nothing, more, lineNo + 1)
            '"' -> scanString rest lineNo
            _
              | isDigit c -> scanNumber rest lineNo
              | isAlpha c || c == '_' -> scanIdent rest lineNo
              | otherwise ->
                  Left (ScanError lineNo "Unexpected character.", more, lineNo)

    startsWith :: Char -> Text -> Bool
    startsWith ch t = case T.uncons t of
      Just (c, _) -> c == ch
      Nothing -> False

    one :: TokenType -> Text -> Int -> Either a (Maybe Token, Text, Int)
    one ty rest lineNo =
      let lexemeTxt = T.take 1 rest
       in Right (Just (Token ty lexemeTxt Nothing lineNo), T.drop 1 rest, lineNo)

    two ::
      Text ->
      Int ->
      TokenType ->
      TokenType ->
      Either a (Maybe Token, Text, Int)
    two rest lineNo single double =
      let more = T.drop 1 rest
       in if startsWith '=' more
            then
              let lexemeTxt = T.take 2 rest
               in Right
                    ( Just (Token double lexemeTxt Nothing lineNo),
                      T.drop 2 rest,
                      lineNo
                    )
            else one single rest lineNo

    scanString :: Text -> Int -> Either (ScanError, Text, Int) (Maybe Token, Text, Int)
    scanString rest line0 =
      let body = T.drop 1 rest
          loop t ln
            | T.null t = Left (ScanError ln "Unterminated string.", T.empty, ln)
            | otherwise =
                case T.uncons t of
                  Just ('"', after) ->
                    let raw = T.take (T.length body - T.length t) body
                        lexemeTxt = T.take (T.length raw + 2) rest
                        tok = Token StringLit lexemeTxt (Just (LitString raw)) ln
                     in Right (Just tok, after, ln)
                  Just ('\n', after) -> loop after (ln + 1)
                  Just (_, after) -> loop after ln
                  Nothing -> Left (ScanError ln "Unterminated string.", T.empty, ln)
       in loop body line0

    scanNumber :: Text -> Int -> Either a (Maybe Token, Text, Int)
    scanNumber rest lineNo =
      let (digits, afterInt) = T.span isDigit rest
          (lexemeTxt, after) =
            case T.uncons afterInt of
              Just ('.', more)
                | not (T.null more) && isDigit (T.head more) ->
                    let (frac, afterFrac) = T.span isDigit more
                     in (digits <> T.cons '.' frac, afterFrac)
              _ -> (digits, afterInt)
          value = read (T.unpack lexemeTxt) :: Double
          tok = Token NumberLit lexemeTxt (Just (LitNumber value)) lineNo
       in Right (Just tok, after, lineNo)

    scanIdent :: Text -> Int -> Either a (Maybe Token, Text, Int)
    scanIdent rest lineNo =
      let (lexemeTxt, after) =
            T.span (\ch -> isAlphaNum ch || ch == '_') rest
          ty = maybe Identifier id (keyword lexemeTxt)
          tok = Token ty lexemeTxt Nothing lineNo
       in Right (Just tok, after, lineNo)
