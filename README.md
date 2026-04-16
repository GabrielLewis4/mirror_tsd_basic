# mirror_tsd

Off-server VSCode workspace mirroring a TSD (Tjenester for Sensitive Data) analysis project, using fully synthetic data in place of real data.

## Purpose

The real data and analysis code live on the secure TSD server. This repo provides an identical folder structure populated with realistic but entirely artificial data, so that scripts can be developed and tested locally before being manually transferred to the server.

The analysis fits a degree-corrected Stochastic Block Model (Peixoto, 2018) to directed worker-flow networks — workers are edges, establishments are nodes — to recover latent labor market communities.

## Folder Structure

```
mirror_tsd/
├── environment.yml               # Conda environment (Python + graph-tool)
├── server_project/               # Mirrors the TSD server project exactly
│   ├── mirror_tsd.Rproj          # RStudio project file; anchors here::here() paths
│   ├── run_pipeline.R            # Master script: compute flows + fit SBM
│   ├── compute_flows.R           # Step 1 — worker-flow edge list via DuckDB
│   ├── sbm_firms.py              # Step 2 — fit degree-corrected SBM (graph-tool)
│   ├── sbm_firms_validate.py     # Optional — validate recovery vs. planted types
│   ├── data/                     # Real data (TSD server only; empty skeleton locally)
│   ├── synthetic_data/           # Synthetic data (local dev; gitignored)
│   └── output/tables-and-figures/
└── synth_data_gen/               # Off-server only — not transferred to TSD
    ├── generate_synthetic_aord.R
    ├── data_schema_aord.csv
    └── ssb_aordningen_codes.md
```

`server_project/data/` and `server_project/synthetic_data/` are both gitignored.
`synth_data_gen/` does not exist on the TSD server.

## Setup

**R packages:**
```r
install.packages(c("tidyverse", "arrow", "duckdb", "dplyr", "dbplyr", "here", "glue"))
```

**Python environment** (`graph-tool` is only available via conda):
```bash
conda env create -f environment.yml
```

## Workflow

### 1. Generate synthetic data (once after cloning, or to refresh)

```bash
(cd synth_data_gen && Rscript --vanilla generate_synthetic_aord.R)
```

Writes parquet files to `server_project/synthetic_data/parquet/aord_monthly/` and a ground-truth virksomhet-type reference to `server_project/synthetic_data/virk_types.csv`.

### 2. Run the analysis pipeline

The analysis pipeline can be executed in either of the following ways:

**From RStudio** (open `server_project/mirror_tsd.Rproj` first):
```r
source(here::here("run_pipeline.R"))
```

**From the terminal** (repo root):
```bash
(cd server_project && Rscript --vanilla run_pipeline.R)
```

Both commands run `compute_flows.R` then `sbm_firms.py` in sequence.

### 3. Validate block recovery (synthetic data only)

We can validate the statistical analysis with synthetic data. Validation can be run in either of two ways:

**From RStudio:**
```r
system("conda run -n mirror_tsd python sbm_firms_validate.py")
```

**From the terminal:**
```bash
(cd server_project && conda run -n mirror_tsd python sbm_firms_validate.py)
```

Reads `sbm_node_blocks.csv` and `virk_types.csv`; prints a contingency table and writes two PDFs.

### 4. Render the output report

After running the pipeline (and optionally the validation step), render `output_report.qmd` to produce a single PDF that collates all plots with captions and explanations.

**From RStudio:**
```r
quarto::quarto_render(here::here("output_report.qmd"))
```

**From the terminal** (repo root):
```bash
(cd server_project && Rscript -e "quarto::quarto_render('output_report.qmd')")
```

Produces `server_project/output_report.pdf`.

### Outputs

Raw plot files go to `server_project/output/tables-and-figures/`:

| File | Description |
|------|-------------|
| `sbm_node_blocks.csv` | Block assignment per virksomhet |
| `sbm_block_network.pdf` | Force-directed network, one edge per virksomhet pair |
| `contingency_heatmap.pdf` | Recovered blocks vs. planted types (validation only) |
| `block_flow_density.pdf` | Fraction of total transitions per block pair |

The compiled report is written to `server_project/output_report.pdf`.

## Switching between synthetic and real data

Change `DATA_SOURCE` at the top of `compute_flows.R` and `sbm_firms.py`:
- `"synthetic_data"` — local development (default)
- `"data"` — TSD server with real A-ordningen data

## Analysis overview

**`compute_flows.R`** reads monthly a-ordningen parquet snapshots via DuckDB, joins consecutive months on person ID, and produces a directed edge list of virksomhet-to-virksomhet worker transitions (primary wage earners only).

**`sbm_firms.py`** builds a directed multigraph (one edge per worker transition) and fits a degree-corrected SBM via full Bayesian MCMC, returning the MAP partition over 3000 posterior samples.

**`sbm_firms_validate.py`** (synthetic data only) reads the fitted block assignments and the planted virksomhet types, produces a contingency table, and plots a block-flow density matrix.
