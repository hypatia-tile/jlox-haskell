-- | Injected host effects so tests need not capture stdout (compromise C5).
module Lox.Eval.Host
  ( Host (..),
    defaultHost,
    capturingHost,
  )
where

import Data.IORef (IORef, modifyIORef')
import Data.Text (Text)
import qualified Data.Text.IO as TIO
import System.CPUTime (getCPUTime)

-- | Capabilities the interpreter needs from the outside world.
data Host = Host
  { hostPrint :: Text -> IO (),
    hostClock :: IO Double
  }

defaultHost :: Host
defaultHost =
  Host
    { hostPrint = TIO.putStrLn,
      hostClock = do
        picoseconds <- getCPUTime
        pure (fromIntegral picoseconds / 1e12)
    }

-- | Append printed lines into an 'IORef' buffer (no trailing newlines stored).
capturingHost :: IORef [Text] -> Host
capturingHost buffer =
  defaultHost
    { hostPrint = \line -> modifyIORef' buffer (++ [line])
    }
