-- | Unified heap for variables and instance records (compromise C1).
module Lox.Eval.Store
  ( Store (..),
    HeapCell (..),
    InstanceRecord (..),
    emptyStore,
    allocCell,
    readCell,
    writeCell,
  )
where

import Data.IntMap.Strict (IntMap)
import qualified Data.IntMap.Strict as IntMap
import Data.Map.Strict (Map)
import Data.Text (Text)
import Lox.Eval.Env (Loc (..))
import Lox.Eval.Value (LoxClass, Value)

-- | Everything live on the heap is a 'HeapCell'.
data HeapCell
  = CellVal Value
  | CellInst InstanceRecord
  deriving (Show)

data InstanceRecord = InstanceRecord
  { irClass :: LoxClass,
    irFields :: Map Text Value
  }
  deriving (Show)

data Store = Store
  { storeNext :: Int,
    storeHeap :: IntMap HeapCell
  }
  deriving (Show)

emptyStore :: Store
emptyStore = Store 0 IntMap.empty

allocCell :: HeapCell -> Store -> (Loc, Store)
allocCell cell st =
  let n = storeNext st
   in ( Loc n,
        st
          { storeNext = n + 1,
            storeHeap = IntMap.insert n cell (storeHeap st)
          }
      )

readCell :: Loc -> Store -> Maybe HeapCell
readCell (Loc n) st = IntMap.lookup n (storeHeap st)

writeCell :: Loc -> HeapCell -> Store -> Store
writeCell (Loc n) cell st =
  st {storeHeap = IntMap.insert n cell (storeHeap st)}
