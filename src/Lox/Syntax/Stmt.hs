-- | Statement AST, including a dedicated 'Method' type (compromise C6).
module Lox.Syntax.Stmt
  ( Stmt (..),
    Method (..),
  )
where

import Lox.Syntax.Expr (Expr)
import Lox.Syntax.Token (Token)

data Method = Method
  { methodName :: Token,
    methodParams :: [Token],
    methodBody :: [Stmt]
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
