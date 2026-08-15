module Ally.Types
  ( Statement (..)
  , Transaction (..)
  ) where

-- Money is stored as integer cents. This avoids rounding errors when the
-- resulting records are inserted into a database.
data Transaction = Transaction
  { transactionDate :: String
  , description     :: String
  , creditCents     :: Int
  , debitCents      :: Int
  , balanceCents    :: Int
  } deriving (Eq, Show)

data Statement = Statement
  { accountNumber :: String
  , statementDate :: String
  , transactions  :: [Transaction]
  } deriving (Eq, Show)
