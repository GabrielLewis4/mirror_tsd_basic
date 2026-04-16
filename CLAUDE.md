# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Guiding Principles
1) Plan first. First assess if a task is non-trivial; if so, enter planning mode; if necessary, ask clarifying questions.


## Project Overview

Off-server VSCode workspace mirroring a TSD (Tjenester for Sensitive Data, Norway) R analysis project. Real data lives on the secure server; here we use fully synthetic parquet files. Code is developed locally, then manually transferred to the server.

## Folder Structure and Roles

```
mirror_tsd/
├── server_project/         # Mirrors the on-server RStudio project
│   ├── mirror_tsd.Rproj      # Working directory root for .qmd scripts
│   ├── compute_flows.R       # Step 1: build worker flow edge list via DuckDB
│   ├── sbm_firms.py          # Step 2: fit SBM on flow network
│   ├── run_pipeline.R        # Orchestrates both steps
│   ├── data/                 # Real data (TSD server); empty skeleton locally (gitignored)
│   │   └── parquet/aord_monthly/
│   ├── synthetic_data/       # Synthetic data for local dev (gitignored)
│   │   └── parquet/aord_monthly/
│   └── output/tables-and-figures/
└── synth_data_gen/           # Off-server only; NOT on the TSD server
    ├── generate_synthetic_aord.R
    ├── data_schema_aord.csv
    └── ssb_aordningen_codes.md
```

- `server_project/` is the stand-in for the server RStudio project. Analysis `.qmd` scripts live here.
- `synth_data_gen/` is infrastructure scaffolding that does not exist on the server.
- `server_project/data/` (real data) and `server_project/synthetic_data/` are both gitignored.
- After cloning, run `generate_synthetic_aord.R` from `synth_data_gen/` to populate `synthetic_data/`.
- To switch the pipeline between data sources, change `DATA_SOURCE` in `compute_flows.R` and `sbm_firms.py`.

## Running Scripts

### Working directory convention
All R scripts in `server_project/` use `here::here()` anchored to `server_project/mirror_tsd.Rproj`.
They **must** run with `server_project/` as the working directory to resolve paths correctly.
Scripts in `synth_data_gen/` use relative paths (`../server_project/...`) anchored to `synth_data_gen/`.

### How Claude runs scripts (from repo root)
Always use a subshell `(cd dir && ...)` so the repo root CWD is never changed:

```bash
# Regenerate synthetic data (when needed):
(cd synth_data_gen && Rscript --vanilla generate_synthetic_aord.R)

# Run the full analysis pipeline (compute flows + fit SBM):
(cd server_project && Rscript --vanilla run_pipeline.R)

# Validate SBM recovery against planted types (synthetic data only):
(cd server_project && conda run -n mirror_tsd python sbm_firms_validate.py)
```

### How the user runs scripts interactively (from RStudio)
Open `server_project/mirror_tsd.Rproj` in RStudio (sets CWD to `server_project/`), then:

```r
# Full pipeline:
source(here::here("run_pipeline.R"))

# Individual steps:
source(here::here("compute_flows.R"))                       # flows only
conda run -n mirror_tsd python sbm_firms.py                 # SBM only (terminal)
```

### Why `local({})` wraps the DuckDB block in `compute_flows.R`
R's `on.exit()` at the top level of a `source()`d file registers per `eval()` frame,
not per script — the disconnect fires between statements rather than at the end.
Wrapping in `local({})` creates a proper function frame so cleanup fires correctly.
This makes `compute_flows.R` safe to `source()` from `run_pipeline.R` and also to
run directly via `Rscript --vanilla compute_flows.R`.

**Switch pipeline data source:** Change `DATA_SOURCE` at the top of `compute_flows.R` and `sbm_firms.py` — `"synthetic_data"` locally, `"data"` on the TSD server.

**Run a Quarto document:**
```bash
(cd server_project && Rscript -e "quarto::quarto_render('path/to/script.qmd')")
```

## Data: A-ordningen Schema

One parquet file per month: `aord_raw_YYYY_MM.parquet`. Schema defined in [synth_data_gen/data_schema_aord.csv](synth_data_gen/data_schema_aord.csv).

**Critical column conventions:**
- `w24_1259_lopenr_person` — person ID, zero-padded 10-digit **VARCHAR string**
- `lopenr_foretak` — firm ID, 9-digit **VARCHAR string** (starts with 8 or 9)
- `lopenr_virksomhet` — establishment ID, 9-digit **VARCHAR string**
- All `lonn_*` wage variables — numeric values stored as **VARCHAR strings** (e.g. `"50000.00"`)
- `year` and `month` — **INTEGER**, always derived from the filename/month string, never hardcoded
- `frtk_org_form` — stored as BLOB in raw schema, treat as VARCHAR in analysis

**SSB code references:** Valid codes for NACE, sector, municipality, employment type, etc. are documented in [synth_data_gen/ssb_aordningen_codes.md](synth_data_gen/ssb_aordningen_codes.md) and in `generate_synthetic_aord.R`.

## Synthetic Data Generation

Script: [synth_data_gen/generate_synthetic_aord.R](synth_data_gen/generate_synthetic_aord.R)

Key design decisions:
- Longitudinal structure: worker–firm assignments built once upfront; monthly snapshots derived from overlapping spells (not re-randomised per month)
- ~15% of workers have a secondary job at a different establishment
- Parameters at top of script: `N_WORKERS`, `N_FIRMS`, `N_ESTAB_PER_FIRM`, `MONTHS`, `OUTPUT_DIR`, `SEED`

When refining distributions or adding variables, maintain the longitudinal assignment pattern and ensure `year`/`month` columns are always derived from `MONTHS` parameter strings.
