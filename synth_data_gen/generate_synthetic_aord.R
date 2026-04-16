# ============================================================
# generate_synthetic_aord.R
#
# Generate fully synthetic a-ordningen (A-register) parquet files
# for offline development in the mirror_tsd project.
#
# Run from this script's own directory (synth_data_gen/).
# Output goes to server_project/synthetic_data/ by default,
# or server_project/data/ when OUTPUT_DIR and CONFIRMED are set accordingly.
#
# IMPORTANT: This script never reads, samples, or incorporates
# any real data. All values are generated from scratch.
# ============================================================


# ==== PACKAGES ===============================================

library(tidyverse)
library(arrow)


# ==== PARAMETERS =============================================

N_WORKERS        <- 30000  # Total unique synthetic workers
N_FIRMS          <- 50     # Total unique synthetic firms (~1 per 20 workers)
N_ESTAB_PER_FIRM <- 3      # Average establishments per firm
MONTHS           <- c("2024_01", "2024_02", "2024_03", "2024_04", "2024_05", "2024_06",
                       "2024_07", "2024_08", "2024_09", "2024_10", "2024_11", "2024_12")
OUTPUT_DIR       <- "../server_project/synthetic_data/parquet/aord_monthly" #Write to synthetic data
                    # To write to real data dir: "../server_project/data/parquet/aord_monthly"
                    # (also set CONFIRMED <- TRUE below)
CONFIRMED        <- FALSE  # Safety guard: must be TRUE when OUTPUT_DIR points to data/
SEED             <- 42
JOB_SWITCH_PROB  <- 0.30   # Fraction of workers whose ended spell is followed by a new one at a different firm
N_FIRM_TYPES     <- 3L     # Number of planted firm types (blocks)
P_WITHIN_TYPE    <- 0.95   # Probability a job-switcher moves to a same-type firm

set.seed(SEED)

if (grepl("/data/", OUTPUT_DIR) && !grepl("synthetic_data", OUTPUT_DIR)) {
  if (!CONFIRMED)
    stop("OUTPUT_DIR points to data/. Set CONFIRMED <- TRUE to proceed.")
  message("WARNING: Writing to data/ (real data directory). Proceeding.")
}


# ==== HELPER FUNCTIONS =======================================

# Parse "YYYY_MM" string into a list with integer year and month.
parse_month_str <- function(month_str) {
  parts <- strsplit(month_str, "_")[[1]]
  list(year = as.integer(parts[1]), month = as.integer(parts[2]))
}

# Return the first calendar date of a "YYYY_MM" reference month.
month_start_date <- function(month_str) {
  p <- parse_month_str(month_str)
  as.Date(sprintf("%04d-%02d-01", p$year, p$month))
}

# Return the last calendar date of a "YYYY_MM" reference month.
month_end_date <- function(month_str) {
  start <- month_start_date(month_str)
  as.Date(format(start + 32, "%Y-%m-01")) - 1
}

# Format a Date vector as "YYYY-MM-DD" character, returning NA_character_ for NAs.
fmt_date <- function(d) {
  dplyr::if_else(is.na(d), NA_character_, format(d, "%Y-%m-%d"))
}

# Draw n values from a lognormal distribution, return as "XXXXX.XX" strings.
lognormal_str <- function(n, meanlog, sdlog) {
  sprintf("%.2f", pmax(0, stats::rlnorm(n, meanlog, sdlog)))
}


# ==== VALID SSB CODE LISTS ===================================
# Sources: SSB a-ordningen documentation, KLASS classifications,
# Skatteetaten a-melding guide, Brønnøysundregistrene.

# --- Kommune (municipality) numbers — 2024 codes (SSB KLASS 131) ---
# Using the most populous Norwegian municipalities. Full list available via
# the SSB KLASS API: https://data.ssb.no/api/klass/v1/classifications/131/codes
kommune_codes <- as.integer(c(
  301,  4601, 5001, 1103, 3201, 3205, 3301, 3107, 3103, 3101,
  4204, 5401, 1506, 1108, 1804, 1106, 4203, 3803, 3804, 3405
))
# Corresponding names (for reference only, not used in data):
# Oslo, Bergen, Trondheim, Stavanger, Bærum, Lillestrøm, Drammen,
# Fredrikstad, Moss, Halden, Kristiansand, Tromsø, Ålesund, Sandnes,
# Bodø, Haugesund, Arendal, Porsgrunn, Skien, Hamar

# --- NACE Rev. 2 section codes — weighted toward Norwegian labour market ---
# Section codes as integers per SSB (SSB KLASS 6).
nace_codes   <- c(1L, 3L, 6L, 41L, 46L, 47L, 49L, 56L, 84L, 85L, 86L, 87L, 88L)
nace_weights <- c(2,  1,  2,   5,   4,   6,   4,   3,  10,  12,  14,   8,   8)
# 84=Public admin, 85=Education, 86=Health activities, 87=Residential care,
# 88=Social work

# --- SektorKode 2014 (SSB KLASS 39) ---
# 6100=Central govt, 6500=Municipal/county, 2100=Private AS/ASA,
# 1120=State-owned companies, 7000=Non-profits
sektor_codes   <- c(1120L, 2100L, 3100L, 6100L, 6500L, 7000L)
sektor_weights <- c(   5L,   55L,    5L,   15L,   15L,    5L)

# --- Organisational form (frtk_org_form) — Brønnøysund codes ---
# Weight heavily toward AS (private limited company).
org_form_codes   <- c("AS", "ENK", "ANS", "BA", "SA", "STI", "KF", "FKF", "ORGL")
org_form_weights <- c( 70,    10,    5,    4,    3,    3,     2,    2,     1)

# --- Firm status (frtk_status) ---
# B = active (Bestående), S = deleted (Slettet). Source: SSB a-ordningen documentation.
frtk_status_codes   <- c("B", "S")
frtk_status_weights <- c( 95,   5)

# --- Registration type (frtk_reg_type) — organisasjonsform string codes ---
# String codes from Enhetsregisteret (Brønnøysundregistrene). Source: ssb_aordningen_codes.md.
frtk_reg_type_codes   <- c("AS", "ASA", "ENK", "ANS", "DA", "BA", "KS", "SA",
                            "FLI", "STI", "IKS", "NUF", "KF", "SF", "ANNA")
frtk_reg_type_weights <- c( 60,    5,    10,    3,    2,   2,   2,   3,
                              4,    3,     1,    2,    1,   1,    1)

# --- Settlement status (pers_bosett_status) ---
# 1 = Bosatt (registered resident), 2 = Ikke bosatt (non-resident)
bosett_status_codes   <- c(1L, 2L)
bosett_status_weights <- c(90, 10)

# --- Person type (pers_persontype) ---
# 1 = Bosatte 15–74 år, 2 = Bosatte 75 år og over, 3 = Ikkebosatte
persontype_codes   <- c(1L, 2L, 3L)
persontype_weights <- c(85,  5, 10)

# --- Employment status (arb_syss) — SSB classification ---
# 1a = active with wage (main rule), 2b = active permitted leave,
# 2c = active unpaid leave, 3a = active, recent start/future wage
arb_syss_codes   <- c("1a", "1b", "2a", "2b", "2c", "3a")
arb_syss_weights <- c(  80,    2,    5,    5,    3,    5)

# --- Labour market status (arb_arbmark_status) ---
# 1 = wage earner, 4 = ikke-lønnstaker (monthly), 9 = non-relevant
arb_arbmark_status_codes   <- c(1L, 4L, 9L)
arb_arbmark_status_weights <- c(90,  5,  5)

# --- Employment type (arb_type) ---
# SSB a-ordning values: ordinaer, maritim, frilanser
arb_type_codes   <- c("ordinaer", "maritim", "frilanser")
arb_type_weights <- c(       90,        5,          5)

# --- Working time arrangement (arb_arbeidstid) — Skatteetaten/SSB values ---
# Source: Skatteetaten a-melding guide and SSB KLASS 185.
arb_arbeidstid_codes <- c(
  "notShiftWork",
  "otherShiftWork",
  "offshore336",
  "24-hourcontinuousShiftAndRotation355",
  "fullycontinuousShiftAndOtherSchemes",
  "shift365"
)
arb_arbeidstid_weights <- c(75, 12, 5, 3, 3, 2)

# --- Working time scheme (arb_tid_ordning) — same classification ---
arb_tid_ordning_codes   <- arb_arbeidstid_codes
arb_tid_ordning_weights <- arb_arbeidstid_weights

# --- Data source (arb_kilde) — SSB KLASS 173 ---
arb_kilde_codes <- c(
  "a-melding t",
  "a-melding t-1",
  "a-melding t og sfu",
  "sfu med lonn",
  "fiktivt"
)
arb_kilde_weights <- c(75, 10, 5, 5, 5)

# --- STYRK-08 occupation codes (4-digit) — most common in Norway ---
styrk_codes <- c(
  1120L, 1346L,              # Managers
  2211L, 2221L, 2230L,       # Doctors, nurses, midwives
  2310L, 2320L, 2330L, 2341L, # University & school teachers
  2411L, 2412L, 2611L,       # Accountants, auditors, lawyers
  3119L, 3257L, 3340L,       # Technicians, nursing associates, school assistants
  4110L,                     # Office clerks
  5120L, 5141L, 5311L, 5321L, # Cooks, hairdressers, child carers, personal care
  7112L, 7121L, 7212L, 7411L, # Carpenters, plumbers, welders, electricians
  8332L,                     # Truck / HGV drivers
  9112L, 9329L               # Cleaners, unskilled labourers
)
styrk_weights <- c(
  2, 2,
  5, 10, 2,
  4,  8,  6, 4,
  3,  2,  2,
  3,  4,  3,
  5,
  3,  2,  4,  3,
  3,  2,  2,  3,
  4,
  4,  3
)


# ==== GENERATE IDs ===========================================

message("Generating IDs...")

# Person IDs: zero-padded 10-digit strings, shuffled so they are not sequential.
person_ids <- sprintf("%010d", sample(seq_len(N_WORKERS)))

# Firm IDs: 9-digit strings starting with 8 or 9 (resembling Norwegian org.nr.).
firm_ids <- sprintf("%09d",
  sample(800000000:999999999, N_FIRMS, replace = FALSE))

# Establishment IDs: N_FIRMS * N_ESTAB_PER_FIRM unique 9-digit strings.
n_estab  <- N_FIRMS * N_ESTAB_PER_FIRM
estab_ids <- sprintf("%09d",
  sample(setdiff(800000000:999999999, as.integer(firm_ids)),
         n_estab, replace = FALSE))

# Each establishment is assigned to exactly one firm (round-robin by firm).
estab_to_firm <- tibble(
  lopenr_virksomhet = estab_ids,
  lopenr_foretak    = rep(firm_ids, each = N_ESTAB_PER_FIRM)
)

# Assign each virksomhet to one of N_FIRM_TYPES types (randomly shuffled, ~equal sizes).
# This is synthetic scaffolding only — virk_type does NOT appear in the parquet
# output and is not part of the real SSB schema. It is written to virk_types.csv.
virk_type_df <- tibble(
  lopenr_virksomhet = estab_ids,
  virk_type         = sample(rep(seq_len(N_FIRM_TYPES), length.out = n_estab))
)


# ==== GENERATE FIRM AND ESTABLISHMENT ATTRIBUTES =============
# Attributes are created once and kept fixed across all months.

message("Generating firm and establishment attributes...")

firm_attrs <- tibble(lopenr_foretak = firm_ids) |>
  mutate(
    frtk_komm_nr     = sample(kommune_codes, N_FIRMS, replace = TRUE),
    frtk_nace1_sn07  = sample(nace_codes, N_FIRMS, replace = TRUE,
                               prob = nace_weights),
    frtk_sektor_2014 = sample(sektor_codes, N_FIRMS, replace = TRUE,
                               prob = sektor_weights),
    frtk_org_form    = sample(org_form_codes, N_FIRMS, replace = TRUE,
                               prob = org_form_weights),
    frtk_status      = sample(frtk_status_codes, N_FIRMS, replace = TRUE,
                               prob = frtk_status_weights),
    frtk_reg_type    = sample(frtk_reg_type_codes, N_FIRMS, replace = TRUE,
                               prob = frtk_reg_type_weights)
  )

# Establishments inherit their firm's NACE and kommune.
# virk_komm_nr / virk_nace1_sn07 could differ from the firm in real data,
# but for simplicity we mirror the firm value here.
estab_attrs <- estab_to_firm |>
  left_join(
    firm_attrs |> select(lopenr_foretak, frtk_komm_nr, frtk_nace1_sn07),
    by = "lopenr_foretak"
  ) |>
  left_join(virk_type_df, by = "lopenr_virksomhet") |>
  mutate(
    virk_komm_nr    = frtk_komm_nr,
    virk_nace1_sn07 = frtk_nace1_sn07
  ) |>
  select(lopenr_virksomhet, lopenr_foretak, virk_komm_nr, virk_nace1_sn07, virk_type)


# ==== GENERATE WORKER ATTRIBUTES =============================
# Worker-level attributes are fixed across all months.

message("Generating worker attributes...")

worker_attrs <- tibble(w24_1259_lopenr_person = person_ids) |>
  mutate(
    # Age: normal ~42, sd 12, clipped to working age range 16–70.
    pers_alder          = as.integer(pmax(16L, pmin(70L,
                            round(stats::rnorm(N_WORKERS, 42, 12))))),
    pers_kjoenn         = sample(c(1L, 2L), N_WORKERS, replace = TRUE),
    pers_komm_nr        = sample(kommune_codes, N_WORKERS, replace = TRUE),
    # 1 = from Folkeregisteret, 2 = imputed. Plausible values; exact spec at SSB VedleggA.
    pers_komm_nr_kilde  = sample(c(1L, 2L), N_WORKERS, replace = TRUE,
                                  prob = c(90, 10)),
    pers_bosett_status  = sample(bosett_status_codes, N_WORKERS, replace = TRUE,
                                  prob = bosett_status_weights),
    # botid: years since first residence; 0 for most, positive tail for immigrants.
    pers_botid_forst    = as.integer(dplyr::if_else(
      stats::runif(N_WORKERS) < 0.15,
      round(stats::runif(N_WORKERS, 0, 25)),
      0
    )),
    pers_persontype     = sample(persontype_codes, N_WORKERS, replace = TRUE,
                                  prob = persontype_weights)
  )


# ==== GENERATE WORKER–FIRM ASSIGNMENTS (LONGITUDINAL STRUCTURE) ==============
#
# The core idea:
#   1. Each worker is assigned ONE primary employment spell at a specific
#      establishment. The spell has a start date and an optional end date.
#   2. ~15% of workers also have a SECONDARY employment spell at a different
#      establishment for part of the data window.
#   3. Monthly snapshots are generated from this assignment table by keeping
#      only spells that overlap with each reference month.
#
# This guarantees that a person–firm association is consistent across months
# rather than being re-randomised independently each month.

message("Building worker-firm assignments (longitudinal)...")

# Data window boundaries.
window_start <- month_start_date(MONTHS[1])
window_end   <- month_end_date(MONTHS[length(MONTHS)])

# ---- Primary employment spells ----
# Tenure start: spread over ~36 months preceding the window end.
primary_start_raw    <- window_end - sample(0L:1095L, N_WORKERS, replace = TRUE)
# Tenure length: geometric with mean ~18 months (converted to days).
primary_tenure_days  <- stats::rgeom(N_WORKERS, prob = 1 / 18) * 30L
primary_end_raw      <- primary_start_raw + primary_tenure_days
# Spells extending past window end are treated as ongoing (arb_slutt = NA).
primary_ongoing      <- primary_end_raw > window_end

primary_assign <- tibble(
  w24_1259_lopenr_person = person_ids,
  primary_estab = estab_ids[sample(seq_len(n_estab), N_WORKERS, replace = TRUE)],
  primary_start = primary_start_raw,
  primary_end   = dplyr::if_else(primary_ongoing, as.Date(NA), primary_end_raw),
  is_secondary  = FALSE
)

# ---- Secondary employment spells (~15% of workers) ----
secondary_mask       <- stats::runif(N_WORKERS) < 0.15
secondary_worker_ids <- person_ids[secondary_mask]
n_secondary          <- length(secondary_worker_ids)

if (n_secondary > 0) {
  # Secondary establishment must differ from the worker's primary establishment.
  primary_estab_map <- stats::setNames(primary_assign$primary_estab,
                                       primary_assign$w24_1259_lopenr_person)
  secondary_estabs <- purrr::map_chr(secondary_worker_ids, function(pid) {
    prim       <- primary_estab_map[[pid]]
    candidates <- estab_ids[estab_ids != prim]
    sample(candidates, 1L)
  })

  sec_start_raw    <- window_end - sample(0L:540L, n_secondary, replace = TRUE)
  sec_tenure_days  <- stats::rgeom(n_secondary, prob = 1 / 9) * 30L
  sec_end_raw      <- sec_start_raw + sec_tenure_days
  sec_ongoing      <- sec_end_raw > window_end

  secondary_assign <- tibble(
    w24_1259_lopenr_person = secondary_worker_ids,
    primary_estab = secondary_estabs,
    primary_start = sec_start_raw,
    primary_end   = dplyr::if_else(sec_ongoing, as.Date(NA), sec_end_raw),
    is_secondary  = TRUE
  )
} else {
  secondary_assign <- tibble()
}

# ---- Successor primary spells (job-switchers) ----
# Workers whose primary spell ends within the data window may start a new
# primary spell at a different establishment. This produces genuine firm-to-firm
# transitions in monthly snapshots, which are the edges in the SBM flow graph.

# Named vector: establishment ID -> firm type, for within-type biased switching.
estab_type_lookup <- stats::setNames(estab_attrs$virk_type, estab_attrs$lopenr_virksomhet)

ended_in_window <- primary_assign |>
  dplyr::filter(!is.na(primary_end), primary_end <= window_end)

if (nrow(ended_in_window) > 0) {
  switch_mask <- stats::runif(nrow(ended_in_window)) < JOB_SWITCH_PROB
  switchers   <- ended_in_window[switch_mask, ]
  n_switchers <- nrow(switchers)

  if (n_switchers > 0) {
    message(sprintf("  %d job-switchers will get a successor primary spell.", n_switchers))

    # DC-SBM in-degree propensity: weight destinations by establishment size
    # (number of primary workers). This aligns the generative process with the
    # degree-corrected SBM's assumption that larger establishments attract
    # proportionally more workers.
    estab_size_lookup <- primary_assign |>
      dplyr::count(primary_estab, name = "size") |>
      (\(df) stats::setNames(df$size, df$primary_estab))()

    # Each switcher moves to a different establishment, biased toward same type,
    # with destination weighted by establishment size (DC-SBM in-degree propensity).
    successor_estabs <- purrr::map_chr(switchers$primary_estab, function(old_estab) {
      old_type   <- estab_type_lookup[[old_estab]]
      same_type  <- estab_ids[estab_type_lookup[estab_ids] == old_type & estab_ids != old_estab]
      other_type <- estab_ids[estab_type_lookup[estab_ids] != old_type]
      # With probability P_WITHIN_TYPE, move to a same-type establishment.
      if (stats::runif(1) < P_WITHIN_TYPE && length(same_type) > 0) {
        sample(same_type,  1L, prob = estab_size_lookup[same_type])
      } else {
        sample(other_type, 1L, prob = estab_size_lookup[other_type])
      }
    })

    # Successor spell starts the day after the old spell ends.
    succ_start   <- switchers$primary_end + 1L
    succ_tenure  <- stats::rgeom(n_switchers, prob = 1 / 9) * 30L  # mean ~9 months
    succ_end_raw <- succ_start + succ_tenure
    succ_ongoing <- succ_end_raw > window_end

    successor_assign <- tibble(
      w24_1259_lopenr_person = switchers$w24_1259_lopenr_person,
      primary_estab          = successor_estabs,
      primary_start          = succ_start,
      primary_end            = dplyr::if_else(succ_ongoing, as.Date(NA), succ_end_raw),
      is_secondary           = FALSE
    )
  } else {
    successor_assign <- tibble()
  }
} else {
  successor_assign <- tibble()
}

# Combined assignment table: one row per employment spell.
all_assignments <- dplyr::bind_rows(primary_assign, secondary_assign, successor_assign)


#
# For a given reference month, an employment spell is active if:
#   - primary_start <= last day of month, AND
#   - primary_end >= first day of month  OR  primary_end is NA (ongoing)
#
# This function is called once per month string in MONTHS.

generate_month_snapshot <- function(month_str) {

  p         <- parse_month_str(month_str)
  ref_year  <- p$year
  ref_month <- p$month
  mstart    <- month_start_date(month_str)
  mend      <- month_end_date(month_str)

  message(sprintf("  Building snapshot for %s...", month_str))

  # Keep only spells active in this reference month.
  active <- all_assignments |>
    dplyr::filter(
      primary_start <= mend,
      is.na(primary_end) | primary_end >= mstart
    )

  # Join worker, establishment, and firm attributes.
  snap <- active |>
    dplyr::left_join(worker_attrs, by = "w24_1259_lopenr_person") |>
    dplyr::left_join(
      estab_attrs |> dplyr::rename(primary_estab = lopenr_virksomhet),
      by = "primary_estab"
    ) |>
    dplyr::left_join(firm_attrs, by = "lopenr_foretak") |>
    dplyr::rename(lopenr_virksomhet = primary_estab) |>
    dplyr::mutate(
      # ---- Employment dates ----
      arb_start = fmt_date(primary_start),
      arb_slutt = fmt_date(primary_end),

      # ---- Employment contract ----
      arb_type        = sample(arb_type_codes, dplyr::n(), replace = TRUE,
                               prob = arb_type_weights),
      arb_yrke        = as.character(sample(styrk_codes, dplyr::n(), replace = TRUE,
                                            prob = styrk_weights)),
      arb_arbeidstid  = sample(arb_arbeidstid_codes, dplyr::n(), replace = TRUE,
                               prob = arb_arbeidstid_weights),
      arb_tid_ordning = sample(arb_tid_ordning_codes, dplyr::n(), replace = TRUE,
                               prob = arb_tid_ordning_weights),
      arb_kilde       = sample(arb_kilde_codes, dplyr::n(), replace = TRUE,
                               prob = arb_kilde_weights),
      arb_syss        = sample(arb_syss_codes, dplyr::n(), replace = TRUE,
                               prob = arb_syss_weights),
      arb_arbmark_status = sample(arb_arbmark_status_codes, dplyr::n(),
                                  replace = TRUE,
                                  prob = arb_arbmark_status_weights),

      # arb_hovedarbeid: 1 = main job (primary spell), 0 = additional job.
      arb_hovedarbeid = dplyr::if_else(!is_secondary, 1L, 0L),

      # ---- Working percentage ----
      # Draw from {100, 80, 60, 50, 40, 20}; weight toward full-time.
      stillingspst_num          = sample(c(100, 80, 60, 50, 40, 20), dplyr::n(),
                                          replace = TRUE,
                                          prob = c(55, 15, 10, 10, 5, 5)),
      arb_stillingspst          = sprintf("%.2f", stillingspst_num),
      arb_stillingspst_innrapp  = arb_stillingspst,
      arb_stillingspst_kilde    = sample(c(1L, 2L), dplyr::n(), replace = TRUE),
      arb_heldeltid             = dplyr::if_else(stillingspst_num == 100, 1L, 0L),
      arb_aarsverk              = sprintf("%.4f", stillingspst_num / 100),
      arb_timeant_fulltid       = "37.50",

      # ---- Wages (all stored as VARCHAR numeric strings per real schema) ----
      # lonn_fast: monthly fixed salary, lognormal centred ~50 000 NOK.
      lonn_fast            = lognormal_str(dplyr::n(), log(50000), 0.35),
      # lonn_kontant: total cash pay, slightly above lonn_fast.
      lonn_kontant         = sprintf("%.2f",
                               as.numeric(lonn_fast) *
                               (1 + stats::runif(dplyr::n(), 0, 0.05))),
      # Occasional bonus, overtime, and supplements; zero otherwise.
      lonn_bonus           = dplyr::if_else(
                               stats::runif(dplyr::n()) < 0.10,
                               lognormal_str(dplyr::n(), log(5000), 0.5),
                               "0.00"),
      lonn_overtid         = dplyr::if_else(
                               stats::runif(dplyr::n()) < 0.15,
                               lognormal_str(dplyr::n(), log(2000), 0.4),
                               "0.00"),
      lonn_overtid_timer   = dplyr::if_else(
                               lonn_overtid != "0.00",
                               sprintf("%.2f", stats::runif(dplyr::n(), 1, 30)),
                               "0.00"),
      lonn_fast_tillegg    = dplyr::if_else(
                               stats::runif(dplyr::n()) < 0.10,
                               lognormal_str(dplyr::n(), log(1000), 0.3),
                               "0.00"),
      lonn_ferie               = "0.00",
      lonn_sluttvederlag       = "0.00",
      lonn_fast_tillegg_hia    = "0.00",
      lonn_uregtil_arbeidet    = "0.00",
      lonn_uregtil_uarbeidet   = "0.00",
      lonn_helligdagstillegg   = "0.00",
      lonn_annen_bet           = "0.00",
      lonn_natural             = "0.00",
      lonn_godtgjorelse        = "0.00",
      lonn_bonus_hia           = "0.00",
      lonn_overtid_hia         = "0.00",
      lonn_time                = "0.00",
      lonn_time_antall         = "0.00",
      lonn_ant_mnd_hia         = 1L,

      # ---- Dates of wage change and seniority ----
      arb_lonnsendringsdato = fmt_date(dplyr::if_else(
        stats::runif(dplyr::n()) < 0.40,
        primary_start + sample(0L:365L, dplyr::n(), replace = TRUE),
        as.Date(NA)
      )),
      arb_lonnsansiennitet  = fmt_date(dplyr::if_else(
        stats::runif(dplyr::n()) < 0.60,
        primary_start - sample(0L:1825L, dplyr::n(), replace = TRUE),
        as.Date(NA)
      )),

      # ---- Workplace municipality ----
      arb_komm_nr = virk_komm_nr,

      # ---- Pay grade (arb_lonnstrinn) — relevant mainly for public sector ----
      arb_lonnstrinn = dplyr::if_else(
        frtk_sektor_2014 %in% c(6100L, 6500L) & stats::runif(dplyr::n()) < 0.70,
        as.character(sample(1L:70L, dplyr::n(), replace = TRUE)),
        NA_character_
      ),

      # ---- Time dimensions derived from month string (not hardcoded) ----
      year  = ref_year,
      month = ref_month
    )

  # Compute per-person aggregates (sum of stillingspst across all jobs this month).
  person_totals <- snap |>
    dplyr::group_by(w24_1259_lopenr_person) |>
    dplyr::summarise(
      sum_pst = sum(stillingspst_num, na.rm = TRUE),
      .groups = "drop"
    )

  snap <- snap |>
    dplyr::left_join(person_totals, by = "w24_1259_lopenr_person") |>
    dplyr::mutate(
      pers_sum_stillingspst = sprintf("%.2f", sum_pst),
      pers_sum_arbeidstid   = sprintf("%.2f", sum_pst / 100 * 37.5)
    ) |>
    # Drop intermediate / working columns.
    dplyr::select(-stillingspst_num, -is_secondary,
                  -primary_start, -primary_end, -sum_pst)

  # ---- Final column order (matches data_schema_aord.csv exactly) ----
  snap |>
    dplyr::select(
      w24_1259_lopenr_person, lopenr_virksomhet, lopenr_foretak,
      frtk_nace1_sn07, virk_nace1_sn07,
      frtk_komm_nr, frtk_sektor_2014, frtk_reg_type, frtk_org_form, frtk_status,
      virk_komm_nr,
      pers_alder, pers_kjoenn, pers_komm_nr,
      pers_bosett_status, pers_botid_forst, pers_persontype,
      arb_type, arb_start, arb_slutt, arb_yrke,
      arb_lonnsendringsdato, arb_lonnsansiennitet,
      arb_komm_nr,
      lonn_uregtil_arbeidet, lonn_uregtil_uarbeidet, lonn_helligdagstillegg,
      lonn_bonus, lonn_overtid, lonn_overtid_timer,
      lonn_annen_bet, lonn_kontant, lonn_natural, lonn_godtgjorelse,
      lonn_bonus_hia, lonn_overtid_hia, lonn_ant_mnd_hia,
      pers_komm_nr_kilde,
      lonn_ferie, lonn_sluttvederlag, lonn_fast_tillegg_hia,
      arb_stillingspst_kilde, arb_arbeidstid,
      arb_stillingspst, arb_stillingspst_innrapp, arb_timeant_fulltid,
      lonn_fast_tillegg, lonn_time_antall, lonn_time, lonn_fast,
      arb_tid_ordning, arb_hovedarbeid, arb_syss, arb_arbmark_status,
      arb_heldeltid, arb_aarsverk,
      pers_sum_stillingspst, pers_sum_arbeidstid,
      arb_kilde, arb_lonnstrinn,
      year, month
    )
}


# ==== WRITE OUTPUT ===========================================

output_path <- OUTPUT_DIR
message("\nWriting parquet files to: ", output_path)

dir.create(output_path, recursive = TRUE, showWarnings = FALSE)

for (month_str in MONTHS) {
  p <- parse_month_str(month_str)

  snapshot <- generate_month_snapshot(month_str)

  filename <- sprintf("aord_raw_%04d_%02d.parquet", p$year, p$month)
  filepath <- file.path(output_path, filename)

  arrow::write_parquet(snapshot, filepath)

  message(sprintf(
    "  Written: %s  |  rows: %d  |  unique workers: %d  |  unique firms: %d",
    filename,
    nrow(snapshot),
    dplyr::n_distinct(snapshot$w24_1259_lopenr_person),
    dplyr::n_distinct(snapshot$lopenr_foretak)
  ))
}

if (!grepl("/data/", OUTPUT_DIR) || grepl("synthetic_data", OUTPUT_DIR)) {
  ref_path <- "../server_project/synthetic_data/virk_types.csv"
  readr::write_csv(virk_type_df, ref_path)
  message("  Virksomhet types reference written to: ", ref_path)
}

message("\nDone.")
