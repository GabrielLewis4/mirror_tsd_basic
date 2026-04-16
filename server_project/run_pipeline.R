# ============================================================
# run_pipeline.R
#
# Master script: compute worker flows and fit the SBM.
# Does NOT regenerate synthetic data — run generate_synthetic_aord.R
# separately if you need new data (see README.md).
#
# Interactive use (from RStudio with mirror_tsd.Rproj open):
#   source(here::here("run_pipeline.R"))
#
# Shell use (from repo root):
#   (cd server_project && Rscript --vanilla run_pipeline.R)
# ============================================================

library(here)

# Step 1: compute worker-flow edge list via DuckDB ---------------
message("=== Step 1: compute_flows.R ===")
source(here("compute_flows.R"))

# Step 2: fit SBM and write outputs ------------------------------
# conda run ensures the mirror_tsd environment (graph-tool etc.) is active.
# On the TSD server replace "conda run -n mirror_tsd python" with plain "python".
message("\n=== Step 2: sbm_firms.py ===")
exit_code <- system2(
  "conda",
  args   = c("run", "-n", "mirror_tsd", "python", shQuote(here("sbm_firms.py"))),
  stdout = "",
  stderr = ""
)
if (exit_code != 0) stop("sbm_firms.py exited with code ", exit_code)

message("\nPipeline complete.")
