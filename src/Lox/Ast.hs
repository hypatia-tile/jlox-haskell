-- | Abstract syntax tree for Lox expressions and statements.
--
-- 'ExprId' appears only on resolvable nodes (variables, assigns, this, super).
-- Class bodies use a dedicated 'Method' type instead of raw 'Function' stmts.
module Lox.Ast
  ( ExprId (..)
  , Expr (..)
  , Stmt (..)
  , Method (..)
  , LiteralValue (..)
  , BinaryOp (..)
  , UnaryOp (..)
  , LogicalOp (..)
  , resolvableId
  ) where

import Data.Text (Text)

import Lox.Token (Token)

newtype ExprId = ExprId Int
  deriving (Eq, Ord, Show)

data LiteralValue
  = LitNil
  | LitBool Bool
  | LitNum Double
  | LitStr Text
  deriving (Eq, Show)

data Expr
  = Literal LiteralValue
  | Unary UnaryOp Token Expr
  | Binary BinaryOp Expr Token Expr
  | Logical LogicalOp Expr Token Expr
  | Grouping Expr
  | Variable ExprId Token
  | Assign ExprId Token Expr
  | Call Expr Token [Expr]
  | Get Expr Token
  | Set Expr Token Expr
  | This ExprId Token
  | Super ExprId Token Token
  deriving (Eq, Show)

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

data Method = Method
  { methodName :: Token
  , methodParams :: [Token]
  , methodBody :: [Stmt]
  }
  deriving (Eq, Show)

data Stmt
  = Expression Expr
  | Print Expr
  | Var Token (Maybe Expr)
  | Block [Stmt]
  | If Expr Stmt (Maybe Stmt)
  | While Expr Stmt
  | Function Token [Token] [Stmt]
  | Return Token (Maybe Expr)
  | Class Token (Maybe Expr) [Method]
  deriving (Eq, Show)

resolvableId :: Expr -> Maybe ExprId
resolvableId (Variable i _) = Just i
resolvableId (Assign i _ _) = Just i
resolvableId (This i _) = Just i
resolvableId (Super i _ _) = Just i
resolvableId _ = Nothing
