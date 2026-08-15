module Ally.Parser
  ( parseStatement
  , parseMoney
  ) where

import Ally.Types
import Data.Char (isDigit, isSpace)
import Data.List (dropWhileEnd, isInfixOf, isPrefixOf, tails)

data ParseState = ParseState
  { inActivity :: Bool
  , pending    :: Maybe Transaction
  , completed  :: [Transaction]
  }

parseStatement :: String -> Either String Statement
parseStatement input = do
  acct <- maybe (Left "Could not find an Ally account number") Right (findAccount ls)
  stmtDate <- maybe (Left "Could not find the statement date") Right (findStatementDate ls)
  let endState = foldl parseLine (ParseState False Nothing []) ls
      txs = reverse (finishPending endState)
  if null txs
    then Left "No activity transactions were found"
    else Right Statement
      { accountNumber = acct
      , statementDate = toIsoDate stmtDate
      , transactions = txs
      }
  where
    ls = lines input

parseLine :: ParseState -> String -> ParseState
parseLine state raw
  | trim raw == "Activity" = state { inActivity = True }
  | not (inActivity state) = state
  | isActivityEnd raw = state { inActivity = False, pending = Nothing,
                                completed = finishPending state }
  | isColumnHeader raw = state
  | otherwise = case parseTransactionLine raw of
      Just tx -> state { pending = Just tx, completed = finishPending state }
      Nothing
        | shouldAppend raw -> state { pending = appendDescription raw <$> pending state }
        | otherwise -> state

finishPending :: ParseState -> [Transaction]
finishPending state = maybe (completed state) (: completed state) (pending state)

appendDescription :: String -> Transaction -> Transaction
appendDescription raw tx = tx
  { description = unwords [description tx, trim raw] }

parseTransactionLine :: String -> Maybe Transaction
parseTransactionLine raw = do
  let value = trim raw
      (datePart, rest0) = splitAt 10 value
  if isDate datePart then pure () else Nothing
  let ws = words rest0
      money = filter looksLikeMoney ws
  -- Beginning/Ending Balance rows contain only a balance and are statement
  -- markers, not posted transactions.
  if length money < 3 then Nothing else pure ()
  credit <- parseMoney (money !! (length money - 3))
  debit <- parseMoney (money !! (length money - 2))
  balance <- parseMoney (last money)
  let descWords = take (length ws - 3) ws
  if null descWords then Nothing else Just Transaction
    { transactionDate = toIsoDate datePart
    , description = unwords descWords
    , creditCents = credit
    , debitCents = debit
    , balanceCents = balance
    }

parseMoney :: String -> Maybe Int
parseMoney value = do
  let negative = "-" `isPrefixOf` value || ("(" `isPrefixOf` value && ")" `suffixOf` value)
      clean = filter (\c -> isDigit c || c == '.') value
      (whole, fraction0) = break (== '.') clean
      fraction = take 2 (drop 1 fraction0 ++ "00")
  if null whole || any (not . isDigit) fraction
    then Nothing
    else let cents = read whole * 100 + read fraction
         in Just (if negative then negate cents else cents)

findAccount :: [String] -> Maybe String
findAccount = firstMatch extract
  where
    extract line = do
      rest <- after "Account Number:" line
      case words rest of
        (number:_) -> Just number
        _ -> Nothing

findStatementDate :: [String] -> Maybe String
findStatementDate ls = firstMatch direct ls `orElse` paired ls
  where
    direct line = do
      rest <- after "Statement Date:" line
      firstDate (words rest)
    paired (a:b:xs)
      | "Statement Date" `isInfixOf` a = firstDate (words b) `orElse` paired (b:xs)
      | otherwise = paired (b:xs)
    paired _ = Nothing
    firstDate = firstMatch (\word -> if isDate word then Just word else Nothing)

after :: String -> String -> Maybe String
after needle haystack = case filter (isPrefixOf needle) (tails haystack) of
  (match:_) -> Just (drop (length needle) match)
  [] -> Nothing

firstMatch :: (a -> Maybe b) -> [a] -> Maybe b
firstMatch _ [] = Nothing
firstMatch f (x:xs) = f x `orElse` firstMatch f xs

orElse :: Maybe a -> Maybe a -> Maybe a
orElse (Just x) _ = Just x
orElse Nothing y = y

isDate :: String -> Bool
isDate [m1,m2,'/',d1,d2,'/',y1,y2,y3,y4] =
  all isDigit [m1,m2,d1,d2,y1,y2,y3,y4]
isDate _ = False

toIsoDate :: String -> String
toIsoDate [m1,m2,'/',d1,d2,'/',y1,y2,y3,y4] =
  [y1,y2,y3,y4,'-',m1,m2,'-',d1,d2]
toIsoDate value = value

looksLikeMoney :: String -> Bool
looksLikeMoney value = '$' `elem` value && maybe False (const True) (parseMoney value)

isColumnHeader :: String -> Bool
isColumnHeader line = all (`isInfixOf` line) ["Date", "Description", "Balance"]

isActivityEnd :: String -> Bool
isActivityEnd line = any (`isInfixOf` line)
  [ "Ally Bank Member FDIC"
  , "Regulatory Requirement:"
  ]

shouldAppend :: String -> Bool
shouldAppend raw =
  let value = trim raw
  in not (null value)
     && not (any (`isInfixOf` value)
       [ "COMBINED CUST"
       , "Statement Date"
       , "Customer Care Information"
       , "Toll Free"
       , "www.ally.com"
       , "Page "
       ])
     && not (all (\c -> isDigit c || c `elem` "- /") value)

trim :: String -> String
trim = dropWhileEnd isSpace . dropWhile isSpace

suffixOf :: Eq a => [a] -> [a] -> Bool
suffixOf needle haystack = reverse needle `isPrefixOf` reverse haystack
