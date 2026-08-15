module Ally.Render
  ( OutputFormat (..)
  , renderStatement
  ) where

import Ally.Types
import Data.Char (ord)
import Data.List (intercalate)
import Numeric (showHex)

data OutputFormat = Csv | Json | Sql deriving (Eq, Show)

renderStatement :: OutputFormat -> Statement -> String
renderStatement Csv = renderCsv
renderStatement Json = renderJson
renderStatement Sql = renderSql

renderCsv :: Statement -> String
renderCsv statement = unlines $
  "account_number,statement_date,transaction_date,description,credit_cents,debit_cents,balance_cents"
  : map row (transactions statement)
  where
    row tx = intercalate ","
      [ csv (accountNumber statement)
      , csv (statementDate statement)
      , csv (transactionDate tx)
      , csv (description tx)
      , show (creditCents tx)
      , show (debitCents tx)
      , show (balanceCents tx)
      ]

renderJson :: Statement -> String
renderJson statement = "{\n"
  ++ "  \"account_number\": " ++ json (accountNumber statement) ++ ",\n"
  ++ "  \"statement_date\": " ++ json (statementDate statement) ++ ",\n"
  ++ "  \"transactions\": [\n"
  ++ intercalate ",\n" (map renderTransaction (transactions statement)) ++ "\n"
  ++ "  ]\n}\n"
  where
    renderTransaction tx = "    {"
      ++ "\"transaction_date\":" ++ json (transactionDate tx) ++ ","
      ++ "\"description\":" ++ json (description tx) ++ ","
      ++ "\"credit_cents\":" ++ show (creditCents tx) ++ ","
      ++ "\"debit_cents\":" ++ show (debitCents tx) ++ ","
      ++ "\"balance_cents\":" ++ show (balanceCents tx)
      ++ "}"

renderSql :: Statement -> String
renderSql statement = unlines (schema : map insertRow (transactions statement))
  where
    schema = "CREATE TABLE IF NOT EXISTS ally_transactions (account_number TEXT NOT NULL, statement_date DATE NOT NULL, transaction_date DATE NOT NULL, description TEXT NOT NULL, credit_cents BIGINT NOT NULL, debit_cents BIGINT NOT NULL, balance_cents BIGINT NOT NULL);"
    insertRow tx = "INSERT INTO ally_transactions (account_number, statement_date, transaction_date, description, credit_cents, debit_cents, balance_cents) VALUES ("
      ++ intercalate ", "
        [ sqlString (accountNumber statement)
        , sqlString (statementDate statement)
        , sqlString (transactionDate tx)
        , sqlString (description tx)
        , show (creditCents tx)
        , show (debitCents tx)
        , show (balanceCents tx)
        ] ++ ");"

csv :: String -> String
csv value = '"' : concatMap (\c -> if c == '"' then "\"\"" else [c]) value ++ "\""

json :: String -> String
json value = '"' : concatMap escape value ++ "\""
  where
    escape '"' = "\\\""
    escape '\\' = "\\\\"
    escape '\n' = "\\n"
    escape '\r' = "\\r"
    escape '\t' = "\\t"
    escape c | ord c < 32 = "\\u" ++ pad4 (showHex (ord c) "")
             | otherwise = [c]
    pad4 s = replicate (4 - length s) '0' ++ s

sqlString :: String -> String
sqlString value = '\'' : concatMap (\c -> if c == '\'' then "''" else [c]) value ++ "'"
