-- | Recursive-descent parser for Lox.
--
-- Mirrors Chapters 6 and 8–12 of Crafting Interpreters. Parser state is
-- an explicit record threaded through a State + Except stack rather than
-- a Java class with mutable fields.
module Lox.Parser
  ( parse
  ) where

import Control.Monad (when)
import Control.Monad.Except (Except, runExcept, throwError)
import Control.Monad.State (StateT, evalStateT, get, gets, modify, put)
import Data.Text (Text)

import Lox.Ast
  ( BinaryOp (..)
  , Expr (..)
  , ExprId (..)
  , LiteralValue (..)
  , LogicalOp (..)
  , Stmt (..)
  , UnaryOp (..)
  )
import Lox.Error (ParseError (..))
import Lox.Token (Literal (..), Token (..), TokenType (..))

data ParserState = ParserState
  { psTokens :: [Token]
  , psCurrent :: Int
  , psNextId :: Int
  }

type Parser a = StateT ParserState (Except ParseError) a

-- | Parse a token stream into a list of statements.
parse :: [Token] -> Either ParseError [Stmt]
parse tokens =
  runExcept (evalStateT parseProgram (ParserState tokens 0 0))

parseProgram :: Parser [Stmt]
parseProgram = manyDeclarations

manyDeclarations :: Parser [Stmt]
manyDeclarations = go []
  where
    go acc = do
      done <- isAtEnd
      if done
        then pure (reverse acc)
        else do
          stmt <- declaration
          go (stmt : acc)

------------------------------------------------------------------------
-- Declarations
------------------------------------------------------------------------

declaration :: Parser Stmt
declaration = do
  matchedClass <- matchOne KwClass
  if matchedClass
    then classDeclaration
    else do
      matchedFun <- matchOne KwFun
      if matchedFun
        then function "function"
        else do
          matchedVar <- matchOne KwVar
          if matchedVar
            then varDeclaration
            else statement

classDeclaration :: Parser Stmt
classDeclaration = do
  name <- consume Identifier "Expect class name."
  superclass <- do
    hasSuper <- matchOne Less
    if hasSuper
      then do
        superName <- consume Identifier "Expect superclass name."
        i <- freshId
        pure (Just (Variable i superName))
      else pure Nothing
  _ <- consume LeftBrace "Expect '{' before class body."
  methods <- manyMethods
  _ <- consume RightBrace "Expect '}' after class body."
  pure (Class name superclass methods)
  where
    manyMethods = go []
      where
        go acc = do
          closing <- check RightBrace
          done <- isAtEnd
          if closing || done
            then pure (reverse acc)
            else do
              m <- function "method"
              go (m : acc)

function :: Text -> Parser Stmt
function kind = do
  name <- consume Identifier ("Expect " <> kind <> " name.")
  _ <- consume LeftParen ("Expect '(' after " <> kind <> " name.")
  params <- parameters
  _ <- consume RightParen "Expect ')' after parameters."
  _ <- consume LeftBrace ("Expect '{' before " <> kind <> " body.")
  body <- blockBody
  pure (Function name params body)

parameters :: Parser [Token]
parameters = do
  empty <- check RightParen
  if empty
    then pure []
    else go [] 0
  where
    go acc count = do
      when (count >= 255) $ do
        tok <- peek
        throwError (ParseError tok "Can't have more than 255 parameters.")
      p <- consume Identifier "Expect parameter name."
      let acc' = p : acc
      more <- matchOne Comma
      if more then go acc' (count + 1) else pure (reverse acc')

varDeclaration :: Parser Stmt
varDeclaration = do
  name <- consume Identifier "Expect variable name."
  initializer <- do
    hasInit <- matchOne Equal
    if hasInit then Just <$> expression else pure Nothing
  _ <- consume Semicolon "Expect ';' after variable declaration."
  pure (Var name initializer)

------------------------------------------------------------------------
-- Statements
------------------------------------------------------------------------

statement :: Parser Stmt
statement = do
  mFor <- matchOne KwFor
  if mFor
    then forStatement
    else do
      mIf <- matchOne KwIf
      if mIf
        then ifStatement
        else do
          mPrint <- matchOne KwPrint
          if mPrint
            then printStatement
            else do
              mReturn <- matchOne KwReturn
              if mReturn
                then returnStatement
                else do
                  mWhile <- matchOne KwWhile
                  if mWhile
                    then whileStatement
                    else do
                      mBlock <- matchOne LeftBrace
                      if mBlock
                        then Block <$> blockBody
                        else expressionStatement

forStatement :: Parser Stmt
forStatement = do
  _ <- consume LeftParen "Expect '(' after 'for'."
  initializer <- do
    mSemi <- matchOne Semicolon
    if mSemi
      then pure Nothing
      else do
        mVar <- matchOne KwVar
        if mVar
          then Just <$> varDeclaration
          else Just <$> expressionStatement
  condition <- do
    mSemi <- check Semicolon
    if mSemi
      then do
        i <- freshId
        pure (Literal i (LitBool True))
      else expression
  _ <- consume Semicolon "Expect ';' after loop condition."
  increment <- do
    mClose <- check RightParen
    if mClose then pure Nothing else Just <$> expression
  _ <- consume RightParen "Expect ')' after for clauses."
  body <- statement
  let body' = case increment of
        Nothing -> body
        Just inc -> Block [body, Expression inc]
      whileLoop = While condition body'
   in pure $ case initializer of
        Nothing -> whileLoop
        Just initStmt -> Block [initStmt, whileLoop]

ifStatement :: Parser Stmt
ifStatement = do
  _ <- consume LeftParen "Expect '(' after 'if'."
  cond <- expression
  _ <- consume RightParen "Expect ')' after if condition."
  thenBranch <- statement
  elseBranch <- do
    mElse <- matchOne KwElse
    if mElse then Just <$> statement else pure Nothing
  pure (If cond thenBranch elseBranch)

printStatement :: Parser Stmt
printStatement = do
  value <- expression
  _ <- consume Semicolon "Expect ';' after value."
  pure (Print value)

returnStatement :: Parser Stmt
returnStatement = do
  keywordTok <- previous
  value <- do
    mSemi <- check Semicolon
    if mSemi then pure Nothing else Just <$> expression
  _ <- consume Semicolon "Expect ';' after return value."
  pure (Return keywordTok value)

whileStatement :: Parser Stmt
whileStatement = do
  _ <- consume LeftParen "Expect '(' after 'while'."
  cond <- expression
  _ <- consume RightParen "Expect ')' after condition."
  body <- statement
  pure (While cond body)

expressionStatement :: Parser Stmt
expressionStatement = do
  expr <- expression
  _ <- consume Semicolon "Expect ';' after expression."
  pure (Expression expr)

blockBody :: Parser [Stmt]
blockBody = go []
  where
    go acc = do
      closing <- check RightBrace
      done <- isAtEnd
      if closing || done
        then do
          _ <- consume RightBrace "Expect '}' after block."
          pure (reverse acc)
        else do
          stmt <- declaration
          go (stmt : acc)

------------------------------------------------------------------------
-- Expressions (Pratt / precedence climbing via layered functions)
------------------------------------------------------------------------

expression :: Parser Expr
expression = assignment

assignment :: Parser Expr
assignment = do
  expr <- orExpr
  mEq <- matchOne Equal
  if not mEq
    then pure expr
    else do
      equals <- previous
      value <- assignment
      case expr of
        Variable _ name -> do
          i <- freshId
          pure (Assign i name value)
        Get _ object name -> do
          i <- freshId
          pure (Set i object name value)
        _ -> throwError (ParseError equals "Invalid assignment target.")

orExpr :: Parser Expr
orExpr = do
  left <- andExpr
  go left
  where
    go left = do
      m <- matchOne KwOr
      if not m
        then pure left
        else do
          op <- previous
          right <- andExpr
          i <- freshId
          go (Logical i LOr left op right)

andExpr :: Parser Expr
andExpr = do
  left <- equality
  go left
  where
    go left = do
      m <- matchOne KwAnd
      if not m
        then pure left
        else do
          op <- previous
          right <- equality
          i <- freshId
          go (Logical i LAnd left op right)

equality :: Parser Expr
equality = binaryPred comparison [BangEqual, EqualEqual] mapEq
  where
    mapEq BangEqual = BNe
    mapEq EqualEqual = BEq
    mapEq _ = error "equality: unreachable"

comparison :: Parser Expr
comparison =
  binaryPred term [Greater, GreaterEqual, Less, LessEqual] mapCmp
  where
    mapCmp Greater = BGt
    mapCmp GreaterEqual = BGe
    mapCmp Less = BLt
    mapCmp LessEqual = BLe
    mapCmp _ = error "comparison: unreachable"

term :: Parser Expr
term = binaryPred factor [Minus, Plus] mapTerm
  where
    mapTerm Minus = BSub
    mapTerm Plus = BAdd
    mapTerm _ = error "term: unreachable"

factor :: Parser Expr
factor = binaryPred unary [Slash, Star] mapFac
  where
    mapFac Slash = BDiv
    mapFac Star = BMul
    mapFac _ = error "factor: unreachable"

binaryPred
  :: Parser Expr
  -> [TokenType]
  -> (TokenType -> BinaryOp)
  -> Parser Expr
binaryPred next ops toOp = do
  left <- next
  go left
  where
    go left = do
      m <- matchAny ops
      if not m
        then pure left
        else do
          opTok <- previous
          right <- next
          i <- freshId
          go (Binary i (toOp (tokenType opTok)) left opTok right)

unary :: Parser Expr
unary = do
  mBang <- matchOne Bang
  if mBang
    then do
      op <- previous
      right <- unary
      i <- freshId
      pure (Unary i UNot op right)
    else do
      mMinus <- matchOne Minus
      if mMinus
        then do
          op <- previous
          right <- unary
          i <- freshId
          pure (Unary i UMinus op right)
        else call

call :: Parser Expr
call = do
  callee <- primary
  go callee
  where
    go expr = do
      mCall <- matchOne LeftParen
      if mCall
        then do
          args <- arguments
          paren <- consume RightParen "Expect ')' after arguments."
          i <- freshId
          go (Call i expr paren args)
        else do
          mDot <- matchOne Dot
          if mDot
            then do
              name <- consume Identifier "Expect property name after '.'."
              i <- freshId
              go (Get i expr name)
            else pure expr

arguments :: Parser [Expr]
arguments = do
  empty <- check RightParen
  if empty
    then pure []
    else go [] 0
  where
    go acc count = do
      when (count >= 255) $ do
        tok <- peek
        throwError (ParseError tok "Can't have more than 255 arguments.")
      arg <- expression
      let acc' = arg : acc
      more <- matchOne Comma
      if more then go acc' (count + 1) else pure (reverse acc')

primary :: Parser Expr
primary = do
  mFalse <- matchOne KwFalse
  if mFalse
    then lit (LitBool False)
    else do
      mTrue <- matchOne KwTrue
      if mTrue
        then lit (LitBool True)
        else do
          mNil <- matchOne KwNil
          if mNil
            then lit LitNil
            else do
              mNum <- matchOne NumberLit
              if mNum
                then do
                  tok <- previous
                  case literal tok of
                    Just (LitNumber d) -> lit (LitNum d)
                    _ -> throwError (ParseError tok "Corrupt number token.")
                else do
                  mStr <- matchOne StringLit
                  if mStr
                    then do
                      tok <- previous
                      case literal tok of
                        Just (LitString s) -> lit (LitStr s)
                        _ -> throwError (ParseError tok "Corrupt string token.")
                    else do
                      mSuper <- matchOne KwSuper
                      if mSuper
                        then do
                          keywordTok <- previous
                          _ <- consume Dot "Expect '.' after 'super'."
                          method <-
                            consume Identifier "Expect superclass method name."
                          i <- freshId
                          pure (Super i keywordTok method)
                        else do
                          mThis <- matchOne KwThis
                          if mThis
                            then do
                              keywordTok <- previous
                              i <- freshId
                              pure (This i keywordTok)
                            else do
                              mIdent <- matchOne Identifier
                              if mIdent
                                then do
                                  name <- previous
                                  i <- freshId
                                  pure (Variable i name)
                                else do
                                  mParen <- matchOne LeftParen
                                  if mParen
                                    then do
                                      expr <- expression
                                      _ <-
                                        consume
                                          RightParen
                                          "Expect ')' after expression."
                                      i <- freshId
                                      pure (Grouping i expr)
                                    else do
                                      tok <- peek
                                      throwError
                                        ( ParseError
                                            tok
                                            "Expect expression."
                                        )

lit :: LiteralValue -> Parser Expr
lit v = do
  i <- freshId
  pure (Literal i v)

------------------------------------------------------------------------
-- Token helpers
------------------------------------------------------------------------

freshId :: Parser ExprId
freshId = do
  st <- get
  let i = psNextId st
  put st {psNextId = i + 1}
  pure (ExprId i)

matchOne :: TokenType -> Parser Bool
matchOne ty = matchAny [ty]

matchAny :: [TokenType] -> Parser Bool
matchAny types = do
  ok <- anyCheck types
  if ok
    then advance >> pure True
    else pure False

anyCheck :: [TokenType] -> Parser Bool
anyCheck types = do
  tok <- peek
  pure (tokenType tok `elem` types)

check :: TokenType -> Parser Bool
check ty = do
  done <- isAtEnd
  if done
    then pure False
    else do
      tok <- peek
      pure (tokenType tok == ty)

advance :: Parser Token
advance = do
  done <- isAtEnd
  when (not done) $ modify (\s -> s {psCurrent = psCurrent s + 1})
  previous

isAtEnd :: Parser Bool
isAtEnd = do
  tok <- peek
  pure (tokenType tok == TokEof)

peek :: Parser Token
peek = do
  st <- get
  pure (psTokens st !! psCurrent st)

previous :: Parser Token
previous = gets (\s -> psTokens s !! (psCurrent s - 1))

consume :: TokenType -> Text -> Parser Token
consume ty msg = do
  ok <- check ty
  if ok
    then advance
    else do
      tok <- peek
      throwError (ParseError tok msg)
