module Main (main) where

import Ally.Parser (parseMoney, parseStatement)
import Ally.Types
import System.Exit (exitFailure)

main :: IO ()
main = do
  assert "negative money" (parseMoney "-$1,234.56" == Just (-123456))
  assert "parenthesized money" (parseMoney "($2.95)" == Just (-295))
  case parseStatement fixture of
    Left err -> failTest err
    Right statement -> do
      assert "account" (accountNumber statement == "xxxxxx9540")
      assert "statement date" (statementDate statement == "2013-10-25")
      assert "transaction count" (length (transactions statement) == 2)
      let first = head (transactions statement)
      assert "ISO transaction date" (transactionDate first == "2013-10-03")
      assert "multi-line description" (description first == "Check Card Purchase TRIMANA GRILL EL SEGUNDO, CA, US")
      assert "debit cents" (debitCents first == -325)
      assert "balance cents" (balanceCents first == 193687)
  putStrLn "All parser tests passed."

fixture :: String
fixture = unlines
  [ "Statement Date"
  , "10/25/2013"
  , "Account Number: xxxxxx9540"
  , "Activity"
  , "Date Description Credits Debits Balance"
  , "09/26/2013 Beginning Balance $100.01"
  , "10/03/2013 Check Card Purchase $0.00 -$3.25 $1,936.87"
  , "             TRIMANA GRILL"
  , "             EL SEGUNDO, CA, US"
  , "10/15/2013 eCheck Deposit $970.32 -$0.00 $2,643.15"
  , "Ally Bank Member FDIC"
  ]

assert :: String -> Bool -> IO ()
assert _ True = pure ()
assert label False = failTest ("Assertion failed: " ++ label)

failTest :: String -> IO a
failTest message = putStrLn message >> exitFailure
