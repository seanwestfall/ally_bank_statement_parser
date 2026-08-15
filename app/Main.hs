module Main (main) where

import Ally.Parser (parseStatement)
import Ally.Render (OutputFormat (..), renderStatement)
import Control.Exception (IOException, try)
import System.Directory (findExecutable)
import System.Environment (getArgs)
import System.Exit (ExitCode (..), die)
import System.FilePath (takeExtension)
import System.IO (hPutStrLn, stderr)
import System.Process (readProcessWithExitCode)

data Options = Options
  { inputPath :: FilePath
  , outputPath :: Maybe FilePath
  , outputFormat :: OutputFormat
  }

main :: IO ()
main = do
  args <- getArgs
  options <- either die pure (parseOptions args)
  extracted <- extractInput (inputPath options)
  statement <- either die pure (parseStatement extracted)
  let result = renderStatement (outputFormat options) statement
  case outputPath options of
    Nothing -> putStr result
    Just path -> do
      writeFile path result
      hPutStrLn stderr ("Wrote parsed statement to " ++ path)

extractInput :: FilePath -> IO String
extractInput path
  | takeExtension path /= ".pdf" = readFile path
  | otherwise = do
      executable <- findExecutable "pdftotext"
      tool <- maybe (die "pdftotext was not found. Install Poppler (brew install poppler / apt install poppler-utils).") pure executable
      result <- try (readProcessWithExitCode tool ["-layout", path, "-"] "") :: IO (Either IOException (ExitCode, String, String))
      case result of
        Left err -> die ("Could not run pdftotext: " ++ show err)
        Right (ExitSuccess, stdoutText, _) -> pure stdoutText
        Right (_, _, stderrText) -> die ("Could not extract the PDF: " ++ stderrText)

parseOptions :: [String] -> Either String Options
parseOptions args = go args Nothing Nothing Csv
  where
    go [] Nothing _ _ = Left usage
    go [] (Just input) output format = Right (Options input output format)
    go ("--output":path:rest) input _ format = go rest input (Just path) format
    go ("-o":path:rest) input _ format = go rest input (Just path) format
    go ("--format":value:rest) input output _ = do
      format <- parseFormat value
      go rest input output format
    go ("--help":_) _ _ _ = Left usage
    go (arg:rest) Nothing output format
      | not ("-" `prefixOf` arg) = go rest (Just arg) output format
    go (arg:_) _ _ _ = Left ("Unknown or repeated argument: " ++ arg ++ "\n\n" ++ usage)

    parseFormat "csv" = Right Csv
    parseFormat "json" = Right Json
    parseFormat "sql" = Right Sql
    parseFormat value = Left ("Unknown format: " ++ value ++ " (expected csv, json, or sql)")

    prefixOf prefix value = take (length prefix) value == prefix
    usage = unlines
      [ "Usage: ally-bank-statement-parser STATEMENT.pdf [--format csv|json|sql] [-o FILE]"
      , "       ally-bank-statement-parser EXTRACTED.txt [--format csv|json|sql] [-o FILE]"
      ]
