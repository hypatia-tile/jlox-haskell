-- | Abstract syntax tree for Lox expressions and statements.
--
-- Unlike the Java jlox code, we do /not/ use the Visitor pattern.
-- Each interpreter/resolver pass is an ordinary Haskell function that
-- pattern-matches on these constructors.
--
-- Every expression carries an 'ExprId' so the resolver can record
-- “this expression refers to a local variable N scopes up” without
-- relying on Java object identity.
module Lox.Ast
  ( ExprId (..)
  , Expr (..)
  , Stmt (..)
  , LiteralValue (..)
  , BinaryOp (..)
  , UnaryOp (..)
  , LogicalOp (..)
  , exprId
  ) where

import Data.Text (Text)

import Lox.Token (Token)

-- | Unique identity assigned by the parser for resolver lookups.
newtype ExprId = ExprId Int
  deriving (Eq, Ord, Show)

-- | Literal payloads that appear in the AST (broader than scanner literals).
data LiteralValue
  = LitNil
  | LitBool Bool
  | LitNum Double
  | LitStr Text
  deriving (Eq, Show)

-- | Expression nodes. Function calls, getters, and so on nest 'Expr' values.
data Expr
  = Literal ExprId LiteralValue
  | Unary ExprId UnaryOp Token Expr
  | Binary ExprId BinaryOp Expr Token Expr
  | Logical ExprId LogicalOp Expr Token Expr
  | Grouping ExprId Expr
  | Variable ExprId Token
  | Assign ExprId Token Expr
  | Call ExprId Expr Token [Expr]
    -- ^ callee, closing paren (for errors), arguments
  | Get ExprId Expr Token
  | Set ExprId Expr Token Expr
  | This ExprId Token
  | Super ExprId Token Token
    -- ^ keyword 'super', method name
  deriving (Eq, Show)

-- | Extract the unique id from any expression (used by resolver / interpreter).
exprId :: Expr -> ExprId
exprId expr = case expr of
  Literal i _ -> i
  Unary i _ _ _ -> i
  Binary i _ _ _ _ -> i
  Logical i _ _ _ _ -> i
  Grouping i _ -> i
  Variable i _ -> i
  Assign i _ _ -> i
  Call i _ _ _ -> i
  Get i _ _ -> i
  Set i _ _ _ -> i
  This i _ -> i
  Super i _ _ -> i

data UnaryOp = UMinus | UNot
  deriving (Eq, Show)

data BinaryOp
  = BAdd
  | BSub
  | BMul
  | BDiv
  | BGt
  | BGe
  | BLt
  | BLe
  | BEq
  | BNe
  deriving (Eq, Show)

data LogicalOp = LAnd | LOr
  deriving (Eq, Show)

-- | Statement nodes. A Lox program is a list of statements.
data Stmt
  = Expression Expr
  | Print Expr
  | Var Token (Maybe Expr)
    -- ^ name, optional initializer
  | Block [Stmt]
  | If Expr Stmt (Maybe Stmt)
  | While Expr Stmt
  | Function Token [Token] [Stmt]
    -- ^ name, parameters, body
  | Return Token (Maybe Expr)
  | Class Token (Maybe Expr) [Stmt]
    -- ^ name, optional superclass variable expression, method Function stmts
  deriving (Eq, Show)
