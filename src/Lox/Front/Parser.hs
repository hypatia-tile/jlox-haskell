-- | Recursive-descent parser. Stops at EOF like jlox (no consume-Eof).
--
-- 'parseFrom' takes a starting 'ExprId' counter so a long-lived REPL 'Session'
-- can allocate unique ids across prompts (book jlox uses object identity).
module Lox.Front.Parser
  ( parse,
    parseFrom,
  )
where

import Control.Monad (when)
import Control.Monad.Except (Except, runExcept, throwError)
import Control.Monad.State (StateT, get, gets, modify, put, runStateT)
import Data.Text (Text)
import Lox.Error (ParseError (..))
import Lox.Syntax.Expr
  ( BinaryOp (..),
    Expr (..),
    ExprId (..),
    LiteralValue (..),
    LogicalOp (..),
    UnaryOp (..),
  )
import Lox.Syntax.Stmt (Method (..), Stmt (..))
import Lox.Syntax.Token
  ( Literal (..),
    Token (..),
    TokenType (..),
  )

data ParserState = ParserState
  { psTokens :: [Token],
    psCurrent :: Int,
    psNextId :: Int
  }

type Parser a = StateT ParserState (Except ParseError) a

parse :: [Token] -> Either ParseError [Stmt]
parse tokens = fst <$> parseFrom 0 tokens

-- | Parse and return the next free 'ExprId' seed for the following chunk.
parseFrom :: Int -> [Token] -> Either ParseError ([Stmt], Int)
parseFrom startId tokens =
  case runExcept (runStateT manyDeclarations (ParserState tokens 0 startId)) of
    Left err -> Left err
    Right (stmts, st) -> Right (stmts, psNextId st)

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

declaration :: Parser Stmt
declaration = do
  matchedClass <- matchOne KwClass
  if matchedClass
    then classDeclaration
    else do
      matchedFun <- matchOne KwFun
      if matchedFun
        then functionDecl
        else do
          matchedVar <- matchOne KwVar
          if matchedVar then varDeclaration else statement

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
              m <- parseMethod
              go (m : acc)

parseMethod :: Parser Method
parseMethod = do
  name <- consume Identifier "Expect method name."
  _ <- consume LeftParen "Expect '(' after method name."
  params <- parameters
  _ <- consume RightParen "Expect ')' after parameters."
  _ <- consume LeftBrace "Expect '{' before method body."
  body <- blockBody
  pure (Method name params body)

functionDecl :: Parser Stmt
functionDecl = do
  name <- consume Identifier "Expect function name."
  _ <- consume LeftParen "Expect '(' after function name."
  params <- parameters
  _ <- consume RightParen "Expect ')' after parameters."
  _ <- consume LeftBrace "Expect '{' before function body."
  body <- blockBody
  pure (Function name params body)

parameters :: Parser [Token]
parameters = do
  empty <- check RightParen
  if empty
    then pure []
    else go [] (0 :: Int)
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
      then pure (Literal (LitBool True))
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
        Get object name -> pure (Set object name value)
        _ -> throwError (ParseError equals "Invalid assignment target.")

orExpr :: Parser Expr
orExpr = logicalChain andExpr KwOr LOr

andExpr :: Parser Expr
andExpr = logicalChain equality KwAnd LAnd

logicalChain :: Parser Expr -> TokenType -> LogicalOp -> Parser Expr
logicalChain next ty op = do
  left <- next
  go left
  where
    go left = do
      m <- matchOne ty
      if not m
        then pure left
        else do
          opTok <- previous
          right <- next
          go (Logical op left opTok right)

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

binaryPred ::
  Parser Expr ->
  [TokenType] ->
  (TokenType -> BinaryOp) ->
  Parser Expr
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
          go (Binary (toOp (tokenType opTok)) left opTok right)

unary :: Parser Expr
unary = do
  mBang <- matchOne Bang
  if mBang
    then do
      op <- previous
      right <- unary
      pure (Unary UNot op right)
    else do
      mMinus <- matchOne Minus
      if mMinus
        then do
          op <- previous
          right <- unary
          pure (Unary UMinus op right)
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
          go (Call expr paren args)
        else do
          mDot <- matchOne Dot
          if mDot
            then do
              name <- consume Identifier "Expect property name after '.'."
              go (Get expr name)
            else pure expr

arguments :: Parser [Expr]
arguments = do
  empty <- check RightParen
  if empty
    then pure []
    else go [] (0 :: Int)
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
    then pure (Literal (LitBool False))
    else do
      mTrue <- matchOne KwTrue
      if mTrue
        then pure (Literal (LitBool True))
        else do
          mNil <- matchOne KwNil
          if mNil
            then pure (Literal LitNil)
            else do
              mNum <- matchOne NumberLit
              if mNum
                then do
                  tok <- previous
                  case tokenLiteral tok of
                    Just (LitNumber d) -> pure (Literal (LitNum d))
                    _ -> throwError (ParseError tok "Corrupt number token.")
                else do
                  mStr <- matchOne StringLit
                  if mStr
                    then do
                      tok <- previous
                      case tokenLiteral tok of
                        Just (LitString s) -> pure (Literal (LitStr s))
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
                                      pure (Grouping expr)
                                    else do
                                      tok <- peek
                                      throwError
                                        (ParseError tok "Expect expression.")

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
