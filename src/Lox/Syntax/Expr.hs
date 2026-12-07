-- | Expression AST. Only resolvable nodes carry 'ExprId' (compromise C3).
module Lox.Syntax.Expr
  ( ExprId (..),
    Expr (..),
    LiteralValue (..),
    BinaryOp (..),
    UnaryOp (..),
    LogicalOp (..),
    resolvableId,
  )
where

import Data.Text (Text)
import Lox.Syntax.Token (Token)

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

-- | Identity used by the resolver/interpreter for locals lookup.
resolvableId :: Expr -> Maybe ExprId
resolvableId (Variable i _) = Just i
resolvableId (Assign i _ _) = Just i
resolvableId (This i _) = Just i
resolvableId (Super i _ _) = Just i
resolvableId _ = Nothing
