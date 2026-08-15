# Ally Bank Statement Parser

A small Haskell CLI that extracts transactions from Ally Bank PDF statements and
writes database-friendly CSV, JSON, or SQL. Monetary values are integer cents,
so imports do not introduce floating-point rounding errors.

The parser currently targets the classic Ally combined-statement layout represented
by `pdf-sample.pdf`. It handles statements of any page count and joins wrapped
merchant/details lines into the transaction description.

## Requirements

- GHC and Cabal (GHCup is the easiest installation method)
- Poppler's `pdftotext` command for PDF input:
  - macOS: `brew install poppler`
  - Debian/Ubuntu: `sudo apt install poppler-utils`

## Build and test

```sh
cabal build
cabal test
```

## Parse a statement

CSV is the default and is usually the simplest database import format:

```sh
cabal run ally-bank-statement-parser -- pdf-sample.pdf -o transactions.csv
```

JSON and portable SQL are also available:

```sh
cabal run ally-bank-statement-parser -- pdf-sample.pdf --format json -o transactions.json
cabal run ally-bank-statement-parser -- pdf-sample.pdf --format sql -o transactions.sql
```

The SQL output creates an `ally_transactions` table and emits `INSERT` statements.
It uses common SQL types and works directly with SQLite and PostgreSQL; it is also
easy to adapt for another database. CSV columns are:

```text
account_number,statement_date,transaction_date,description,credit_cents,debit_cents,balance_cents
```

The masked account number printed on the statement is retained as the account
identifier. Debit values retain Ally's negative sign. Beginning Balance and Ending
Balance are statement markers and are intentionally not emitted as transactions.

For debugging or integration with a separate PDF extraction service, the CLI also
accepts a layout-preserving `.txt` file instead of a PDF.

## Import examples

SQLite:

```sh
cabal run ally-bank-statement-parser -- pdf-sample.pdf --format sql -o transactions.sql
sqlite3 finances.db < transactions.sql
```

PostgreSQL (after creating a matching table or using the generated SQL):

```sh
psql finances < transactions.sql
```

Bank statements contain sensitive financial information. Parse locally, protect
exports with appropriate filesystem permissions, and do not commit generated data.
