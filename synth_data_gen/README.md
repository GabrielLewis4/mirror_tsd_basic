# synth_data_gen

Scripts for generating and refining the synthetic a-ordningen data used in off-server development.

## Contents

- **`generate_synthetic_aord.R`** — Main generation script. Run from this directory. Writes one parquet file per reference month to `server_project/synthetic_data/parquet/aord_monthly/` by default (controlled by `OUTPUT_DIR`).
- **`data_schema_aord.csv`** — Column reference listing the name, data type, and description of every column in the generated parquet files. Use this to check conformance when adding new variables.
- **`ssb_aordningen_codes.md`** — Reference documentation for SSB variable codes (NACE, sector, occupation, labour market status, etc.), with KLASS API links and confirmed R vectors.

## Parameters

Edit the `PARAMETERS` section at the top of `generate_synthetic_aord.R` before running:

| Parameter | Default | Description |
|-----------|---------|-------------|
| `N_WORKERS` | `30000` | Total unique synthetic workers |
| `N_FIRMS` | `50` | Total unique synthetic firms |
| `N_ESTAB_PER_FIRM` | `3` | Establishments per firm |
| `MONTHS` | full year 2024 | Months to generate; format `"YYYY_MM"` |
| `OUTPUT_DIR` | `"../server_project/synthetic_data/parquet/aord_monthly"` | Output path, relative to `synth_data_gen/`; change to `../server_project/data/parquet/aord_monthly` for real data |
| `CONFIRMED` | `FALSE` | Safety guard; must be `TRUE` when `OUTPUT_DIR` points to `data/` |
| `SEED` | `42` | Random seed for reproducibility |
| `JOB_SWITCH_PROB` | `0.30` | Fraction of workers who switch firms during the window |
| `N_FIRM_TYPES` | `3` | Number of planted firm-type groups (for SBM validation) |
| `P_WITHIN_TYPE` | `0.95` | Probability a job-switcher moves to a same-type firm |

## How to Use

**Locally (default):** From the repo root:

```bash
(cd synth_data_gen && Rscript --vanilla generate_synthetic_aord.R)
```

Writes to `server_project/synthetic_data/parquet/aord_monthly/`.

**On the TSD server:** Copy `generate_synthetic_aord.R` to the server. Set `OUTPUT_DIR` to point to the real data directory and set `CONFIRMED <- TRUE`, then run the script.

## Important Notes

- **The script never reads, samples, or incorporates any real data.** All values are generated from distributions and valid code lists drawn from public SSB documentation.
- Synthetic data generation is **iterative**. As analysis needs become clearer, refine `generate_synthetic_aord.R` — for example, adjusting distributional parameters, adding new variables, or improving longitudinal consistency.
- The `synth_data_gen/` folder does **not** exist on the TSD server. It is off-server infrastructure only.
