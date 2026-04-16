# ============================================================
# compute_flows.R
#
# Step 1 of the SBM pipeline: read a-ordningen monthly parquet
# files and compute directed firm-to-firm worker flow counts.
# Output: data/processed/flows_virk_occ.parquet
#
# Strategy
# --------
# 1. Materialise a narrow primary_jobs table inside a persistent
#    DuckDB file and add a composite index on (person_id, month_seq).
#    This is the only step that uses raw SQL (CREATE TABLE / CREATE
#    INDEX are DDL that dbplyr does not translate).
# 2. All subsequent manipulation uses dplyr verbs on a lazy tbl()
#    frame — dbplyr translates these to SQL executed entirely inside
#    DuckDB, so no full in-memory load occurs in R.
# 3. collect() once at the very end to bring the small edge list
#    into R, then write it as flows_virk_occ.parquet.
#
# Usage (from server_project/ as working dir, or via here::here())
# ---------
#   Rscript --vanilla compute_flows.R              # use cached DuckDB table
#   Rscript --vanilla compute_flows.R --recompute  # force rebuild of table
# ============================================================


# ==== PACKAGES ===============================================================

library(duckdb)   # DuckDB R driver
library(dplyr)    # verbs; dbplyr translates to SQL when tbl() is a DB table
library(dbplyr)   # backend translation layer (loaded for side-effects)
library(arrow)
library(here)     # here::here() paths relative to mirror_tsd.Rproj
library(glue)     # glue_sql() for safe SQL interpolation


# ==== PARAMETERS =============================================================

# Data source folder (relative to server_project/ working directory).
# Use synthetic_data locally; switch to data on the TSD server.
DATA_SOURCE  <- "synthetic_data"

# Time interval to process (YYYY_MM format, both ends inclusive).
# primary_jobs caches all available data, so changing these does NOT
# require --recompute; only changes to the parquet files do.
date_from    <- "2024_01"
date_to      <- "2024_12"   # default: one calendar year
memory_limit <- "6GB"       # ~75% of available RAM; increase on TSD server

# Derived integer bounds used in the DuckDB filter.
.parse_ym <- function(ym) {
  as.integer(substr(ym, 1, 4)) * 12L + as.integer(substr(ym, 6, 7))
}
month_seq_from <- .parse_ym(date_from)
month_seq_to   <- .parse_ym(date_to)


# ==== PATHS ==================================================================

parquet_glob <- here(DATA_SOURCE, "parquet/aord_monthly/*.parquet")
db_path      <- here(DATA_SOURCE, "processed/duckdb_files/aord_cache.duckdb")
flows_out    <- here(DATA_SOURCE, "processed/flows_virk_occ.parquet")

dir.create(
  here(DATA_SOURCE, "processed/duckdb_files"), recursive = TRUE, showWarnings = FALSE
)


# ==== CONNECT + QUERY (wrapped in local() so on.exit fires at block end) =====
# local() creates a proper function frame: on.exit(dbDisconnect(...)) registers
# for the local() block's exit, not for the eval() frame of the individual
# on.exit() statement. This makes the script safe to source() as well as to
# run directly via Rscript.

local({

con <- dbConnect(duckdb(), dbdir = db_path, read_only = FALSE)
on.exit(dbDisconnect(con, shutdown = TRUE), add = TRUE)
invisible(dbExecute(con, glue("SET memory_limit = '{memory_limit}'")))
# Set temp dir for spilling; silently ignored on reconnect (already set)
tryCatch(
  invisible(dbExecute(con, glue(
    "SET temp_directory = '{here(DATA_SOURCE, 'processed/duckdb_files/duckdb_tmp')}'"
  ))),
  error = function(e) NULL
)


# ==== STEP 1: MATERIALISE PRIMARY_JOBS =======================================
# Drop and recreate on every run. No ORDER BY — sorting forces a large disk
# spill on a single-disk server. Step 2 uses point-filter equi-joins on
# month_seq which DuckDB handles efficiently without sorted order.
#
# month_seq = year * 12 + month  — a monotone integer; consecutive months
# are simply month_seq and month_seq + 1, with no December → January edge case.

if (dbExistsTable(con, "primary_jobs")) {
  dbExecute(con, "DROP TABLE primary_jobs")
}

message("Materialising primary_jobs from parquet files...")
dbExecute(con, glue_sql(
  "CREATE TABLE primary_jobs AS
   SELECT
     w24_1259_lopenr_person            AS person_id,
     lopenr_virksomhet                 AS virksomhet_id,
     CAST(year  AS INTEGER) * 12 +
     CAST(month AS INTEGER)            AS month_seq
   FROM read_parquet({parquet_glob})
   WHERE arb_hovedarbeid      = 1    -- primary job (1=primary, 2=secondary)
     AND arb_arbmark_status   = 1    -- wage earner; 4=non-wage, 9=non-relevant
     AND lopenr_virksomhet IS NOT NULL",
  .con = con
))
n_rows <- dbGetQuery(con, "SELECT COUNT(*) AS n FROM primary_jobs")$n
message(glue("  primary_jobs: {format(n_rows, big.mark = ',')} rows."))


# ==== STEP 2: COMPUTE FLOWS VIA MONTH-PAIR LOOP ==============================
# For each consecutive month pair (m, m+1), join primary_jobs on person_id
# for just those two months. DuckDB's zone-map statistics on the sorted table
# make each pair's filter near-instantaneous, and memory use is ~2 months of
# rows at a time — constant regardless of date range.

month_pairs <- seq(month_seq_from, month_seq_to - 1L)

transitions <- lapply(month_pairs, function(m) {
  tbl(con, "primary_jobs") |>
    filter(month_seq == m) |>
    inner_join(
      tbl(con, "primary_jobs") |> filter(month_seq == m + 1L),
      by = "person_id",
      suffix = c("_from", "_to")
    ) |>
    filter(virksomhet_id_from != virksomhet_id_to) |>
    select(
      virksomhet_from = virksomhet_id_from,
      virksomhet_to   = virksomhet_id_to
    ) |>
    collect()
})

flows <- bind_rows(transitions) |>
  count(virksomhet_from, virksomhet_to, name = "weight") |>
  arrange(virksomhet_from, virksomhet_to)

message(glue("  {nrow(flows)} directed virksomhet flows found."))


# ==== STEP 3: WRITE FLOWS.PARQUET ============================================

write_parquet(as_arrow_table(flows), flows_out)
message(glue("Flows written to {flows_out}"))

}) # end local()
