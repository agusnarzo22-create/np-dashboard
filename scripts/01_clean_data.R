# =============================================================================
# 01_clean_data.R  --  Build the analysis tables from the raw NPS/FRED/CDC files
#
# Run from the project root:
#   Rscript scripts/01_clean_data.R
#
# Outputs (data_clean/):
#   parks.csv            one row per national park, with metadata
#   park_month.csv       monthly recreation visits (the panel's backbone)
#   macro_month.csv      national monthly economic indicators
#   weather_month.csv    park x month temperature and precipitation
#   fire_month.csv       park x month wildfire activity within 25 km
#   free_days_month.csv  park-month entrance-fee-free indicator
#   spending_year.csv    annual visitor spending and jobs
#   mental_health_year.csv  state x year mental-health indicators (repaired)
#   panel_month.csv      fully merged estimation sample for Model 1
#   park_summary.csv     park-level aggregates for charts and recommendations
#   cleaning_log.txt     everything that was fixed, dropped, or imputed
# =============================================================================

suppressPackageStartupMessages({
  library(readr); library(dplyr); library(tidyr); library(stringr); library(purrr)
})

source(file.path("R", "config.R"))

log_lines <- character(0)
log_msg <- function(...) {
  line <- paste0(...)
  log_lines <<- c(log_lines, line)
  cat(line, "\n", sep = "")
}
section <- function(x) log_msg("\n", strrep("=", 72), "\n", x, "\n", strrep("=", 72))

# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
fix_mojibake <- function(x) {
  x <- gsub("\u00e2\u0080\u0099", "'", x, fixed = TRUE)
  x <- gsub("\u00e2\u0080\u0093", "-", x, fixed = TRUE)
  x <- gsub("\u00e2\u0080\u0094", "-", x, fixed = TRUE)
  x <- gsub("\u00e2\u0080\u009c", "\"", x, fixed = TRUE)
  x <- gsub("\u00e2\u0080\u009d", "\"", x, fixed = TRUE)
  x
}

read_raw <- function(f) {
  df <- read_csv(raw_path(f), show_col_types = FALSE, progress = FALSE,
                 locale = locale(encoding = "UTF-8"))
  names(df) <- fix_mojibake(trimws(names(df)))
  df
}

write_out <- function(df, name) {
  write_csv(df, file.path(CLEAN_DIR, name), na = "")
  log_msg(sprintf("  wrote %-24s %5d rows x %2d cols", name, nrow(df), ncol(df)))
  invisible(df)
}

stopifnot(file.exists(raw_path("Data Pengunjung Taman Nasional Keseluruhan_rows.csv")))

# ===========================================================================
section("1. MONTHLY RECREATION VISITS (NPS IRMA)")
# ===========================================================================
visits_raw <- read_raw("Data Pengunjung Taman Nasional Keseluruhan_rows.csv")

visits <- visits_raw %>%
  transmute(
    park_name         = canonical_park_name(park_name),
    park_id           = park_id_of(park_name),
    year              = as.integer(year),
    month             = as.integer(month),
    recreation_visits = parse_num(recreation_visits)
  )

log_msg("  raw rows: ", nrow(visits_raw))
stopifnot(!any(is.na(visits$recreation_visits)))
stopifnot(!any(is.na(visits$year)), !any(is.na(visits$month)))

dup <- visits %>% count(park_id, year, month) %>% filter(n > 1)
log_msg("  duplicate park-year-month keys: ", nrow(dup))

n_parks  <- n_distinct(visits$park_id)
n_months <- nrow(distinct(visits, year, month))
log_msg(sprintf("  parks: %d | distinct months: %d | rows: %d", n_parks, n_months, nrow(visits)))
stopifnot(n_parks == 63, n_months == 120)

n_zero <- sum(visits$recreation_visits == 0)
log_msg("  zero-visit park-months kept (log1p used in models): ", n_zero)

visits <- visits %>%
  mutate(date = as.Date(sprintf("%d-%02d-01", year, month))) %>%
  arrange(park_id, date)

# ===========================================================================
section("2. NATIONAL MONTHLY ECONOMIC INDICATORS (FRED / EIA)")
# ===========================================================================
econ_raw <- read_raw("Data Ekonomi Amerika Serikat_rows.csv")

log_msg("  raw rows: ", nrow(econ_raw), " | expected 120 (12 months x 10 years)")
miss_cells <- econ_raw %>%
  filter(if_any(-c(tanggal, tahun, bulan), ~ is.na(parse_num(.x)) | trimws(.x) == ""))
if (nrow(miss_cells) > 0) {
  log_msg("  rows with missing cells: ",
          paste(sprintf("%s-%s", miss_cells$tahun, miss_cells$bulan), collapse = ", "))
} else {
  log_msg("  rows with missing cells: 0")
}

# simple linear interpolation without extra packages
zoo_like_interp <- function(v) {
  idx <- seq_along(v)
  ok  <- !is.na(v)
  if (all(ok) || !any(ok)) return(v)
  approx(idx[ok], v[ok], xout = idx, rule = 2)$y
}

macro <- econ_raw %>%
  transmute(
    year             = as.integer(tahun),
    month            = as.integer(bulan),
    gas_usd_gal      = parse_num(`harga bensin reguler usd per galon`),
    unemployment_pct = parse_num(`tingkat pengangguran persen`),
    sentiment_index  = parse_num(`indeks kepercayaan konsumen universitas michigan`),
    real_disp_income = parse_num(`pendapatan disposabel riil per kapita usd 2017`),
    cpi_index        = parse_num(`cpi indeks 1982 84 100`)
  ) %>%
  mutate(date = as.Date(sprintf("%d-%02d-01", year, month)),
         unemployment_imputed = is.na(unemployment_pct),
         cpi_imputed          = is.na(cpi_index)) %>%
  arrange(date) %>%
  mutate(across(c(gas_usd_gal, unemployment_pct, sentiment_index,
                  real_disp_income, cpi_index), zoo_like_interp))

log_msg("  imputed -> unemployment: ", sum(macro$unemployment_imputed),
        " month(s); CPI: ", sum(macro$cpi_imputed), " month(s)")

macro <- macro %>%
  mutate(log_real_disp_income = log(real_disp_income))

# ===========================================================================
section("3. PARK x MONTH WEATHER (Open-Meteo / NASA POWER export)")
# ===========================================================================
weather_raw <- read_raw("Data suhu dan curah hujan_rows.csv")

weather <- weather_raw %>%
  transmute(
    park_name = canonical_park_name(taman),
    park_id   = park_id_of(park_name),
    state_code_src = `negara bagian`,
    lat = parse_num(lat), lon = parse_num(lon),
    year = as.integer(tahun), month = as.integer(bulan),
    temp_c    = parse_num(`suhu rata-rata (celcisus)`),
    precip_mm = parse_num(`curah hujan total mm`),
    days_data = parse_num(`jumlah hari data`)
  ) %>%
  mutate(date = as.Date(sprintf("%d-%02d-01", year, month)))

log_msg("  rows: ", nrow(weather), " | parks: ", n_distinct(weather$park_id))
log_msg("  missing temp: ", sum(is.na(weather$temp_c)),
        " | missing precip: ", sum(is.na(weather$precip_mm)))

# coordinates must be unique per park (one centroid per park)
coord_check <- weather %>%
  group_by(park_id) %>%
  summarise(n_lat = n_distinct(lat), n_lon = n_distinct(lon), .groups = "drop") %>%
  filter(n_lat > 1 | n_lon > 1)
log_msg("  parks with inconsistent coordinates: ", nrow(coord_check))

# ===========================================================================
section("4. PARK x MONTH WILDFIRE ACTIVITY (NASA FIRMS, 25 km radius)")
# ===========================================================================
fire_raw <- read_raw("Data Kebakaran_rows.csv")

fire <- fire_raw %>%
  transmute(
    park_id   = park_id_of(taman),
    park_name = canonical_park_name(taman),
    year = as.integer(tahun), month = as.integer(bulan),
    radius_km   = parse_num(`radius km`),
    fire_points = parse_num(`jumlah titik api`),
    fire_days   = parse_num(`jumlah hari ada api`),
    frp_mw      = parse_num(`total frp mw`)
  ) %>%
  mutate(date = as.Date(sprintf("%d-%02d-01", year, month)))

log_msg("  rows: ", nrow(fire), " | parks: ", n_distinct(fire$park_id))
log_msg("  park-months with >=1 fire point: ",
        sum(fire$fire_points > 0), sprintf(" (%.1f%%)",
        100 * mean(fire$fire_points > 0)))

# ===========================================================================
section("5. ENTRANCE-FEE-FREE DAYS (compiled manually from NPS)")
# ===========================================================================
free_days <- expand_grid(
  year  = 2016:2025,
  month = 1:12
) %>%
  mutate(
    date = as.Date(sprintf("%d-%02d-01", year, month)),
    n_free_days = vapply(date, function(d) {
      sum(format(FREE_DAY_DATES, "%Y-%m") == format(d, "%Y-%m"))
    }, integer(1)),
    free_dummy = as.integer(n_free_days > 0)
  )

log_msg("  free-entrance dates compiled: ", length(FREE_DAY_DATES))
log_msg("  park-months flagged free: ", sum(free_days$free_dummy),
        " of ", nrow(free_days))
log_msg("  NOTE: this table is compiled by hand and must be verified against nps.gov.")

# ===========================================================================
section("6. ANNUAL VISITOR SPENDING AND JOBS (NPS Visitor Spending Effects)")
# ===========================================================================
spend_raw <- read_raw("Data Spending Effect Visitor_rows.csv")

strip_unit_suffix <- function(x) {
  x <- fix_mojibake(x)
  x <- gsub("[[:space:]]*(NP&PRES|NP & PRES|NP|NHP|NMP|NMEM|NM|NRA|NRES|NHS|NSH|NB|NR|PKWY|WSR|WR)$",
             "", x, ignore.case = TRUE)
  trimws(x)
}

spend_raw <- spend_raw %>%
  mutate(unit_clean = strip_unit_suffix(Taman),
         unit_key   = park_id_of(unit_clean))

# de-duplicate case variants such as "Gates Of The Arctic NP&PRES" /
# "Gates of the Arctic NP&PRES"
spend_raw <- spend_raw %>%
  arrange(Taman) %>%
  distinct(unit_key, Tahun, .keep_all = TRUE)

spending <- spend_raw %>%
  transmute(
    unit_key = unit_key,
    source_unit_name = Taman,
    year = as.integer(Tahun),
    visits = parse_num(`Jumlah Kunjungan`),
    spending_thousand_usd = parse_num(`Belanja Wisatawan`),
    jobs = parse_num(`Lapangan Kerja`),
    worker_income_thousand_usd = parse_num(`Pendapatan Pekerja`),
    value_added_thousand_usd = parse_num(`Nilai Tambah`),
    output_thousand_usd = parse_num(`Total Output`)
  )

log_msg("  raw rows: ", nrow(spend_raw), " | distinct units: ",
        n_distinct(spending$unit_key))

# match onto the 63 national parks
park_keys <- visits %>% distinct(park_id, park_name)
spending <- spending %>%
  inner_join(park_keys, by = c("unit_key" = "park_id")) %>%
  rename(park_id = unit_key) %>%
  relocate(park_id, park_name)

log_msg("  units matched to the 63 national parks: ",
        n_distinct(spending$park_id))
missing_spend <- setdiff(park_keys$park_id, unique(spending$park_id))
if (length(missing_spend) > 0) {
  log_msg("  NO spending data for: ", paste(missing_spend, collapse = ", "))
}

# deflate to constant 2024 USD using the annual CPI average
cpi_year <- macro %>%
  group_by(year) %>% summarise(cpi = mean(cpi_index), .groups = "drop")
cpi_2024 <- cpi_year$cpi[cpi_year$year == 2024]

spending <- spending %>%
  left_join(cpi_year, by = "year") %>%
  mutate(
    spending_usd        = spending_thousand_usd * 1000,
    spending_real_usd   = spending_usd * cpi_2024 / cpi,
    worker_income_usd   = worker_income_thousand_usd * 1000,
    value_added_usd     = value_added_thousand_usd * 1000,
    output_usd          = output_thousand_usd * 1000,
    spending_per_visit  = spending_usd / visits,
    jobs_per_million_visits = jobs / (visits / 1e6),
    log_spending_real   = log(spending_real_usd),
    log_visits          = log(visits)
  ) %>%
  arrange(park_id, year)

log_msg("  years covered: ", paste(range(spending$year), collapse = "-"))
log_msg("  NOTE: 2025 spending effects not yet published; series ends 2024.")

# ===========================================================================
section("7. STATE MENTAL HEALTH (CDC BRFSS) -- numeric repair")
# ===========================================================================
mh_raw <- read_raw("Data kesehatan mental_rows.csv")

# The two indicator columns were exported with a custom number format that
# inserted a "." every three digits inside the decimal part and dropped the
# decimal point itself, e.g. 4.48122703316614 -> "4.481.227.033.166.140".
# Repair: strip separators, then place the decimal point so the value falls in
# the physically plausible range, resolving ties with the column median.
repair_scaled <- function(x, lo, hi) {
  digits <- gsub("[^0-9]", "", as.character(x))
  n <- nchar(digits)
  cand <- vector("list", length(n))
  for (i in seq_along(digits)) {
    if (is.na(n[i]) || n[i] < 2) { cand[[i]] <- numeric(0); next }
    ks <- seq_len(min(3, n[i] - 1))
    vals <- vapply(ks, function(k) {
      as.numeric(paste0(substr(digits[i], 1, k), ".",
                        substr(digits[i], k + 1, n[i])))
    }, numeric(1))
    cand[[i]] <- vals[vals > lo & vals <= hi]
  }
  pick <- vapply(cand, function(v) if (length(v) == 1) v else NA_real_, numeric(1))
  anchor <- median(pick, na.rm = TRUE)
  vapply(seq_along(cand), function(i) {
    v <- cand[[i]]
    if (length(v) == 0) return(NA_real_)
    if (length(v) == 1) return(v)
    v[which.min(abs(v - anchor))]
  }, numeric(1))
}

mental <- mh_raw %>%
  transmute(
    state = trimws(`negara bagian`),
    year  = as.integer(tahun),
    avg_bad_mental_days = repair_scaled(`Rata-Rata Hari Mental Buruk`, 0.5, 30),
    pct_frequent_distress = repair_scaled(`Persen Distres Mental Sering`, 5, 45),
    respondents = parse_num(responden)
  )

log_msg("  rows: ", nrow(mental), " | years: ",
        paste(range(mental$year), collapse = "-"),
        " | states: ", n_distinct(mental$state))
log_msg(sprintf("  repaired avg_bad_mental_days: min %.2f  median %.2f  max %.2f",
                min(mental$avg_bad_mental_days, na.rm = TRUE),
                median(mental$avg_bad_mental_days, na.rm = TRUE),
                max(mental$avg_bad_mental_days, na.rm = TRUE)))
log_msg(sprintf("  repaired pct_frequent_distress: min %.2f  median %.2f  max %.2f",
                min(mental$pct_frequent_distress, na.rm = TRUE),
                median(mental$pct_frequent_distress, na.rm = TRUE),
                max(mental$pct_frequent_distress, na.rm = TRUE)))
log_msg("  values that could not be repaired: ",
        sum(is.na(mental$avg_bad_mental_days)), " (days), ",
        sum(is.na(mental$pct_frequent_distress)), " (percent)")

# ===========================================================================
section("8. PARK MASTER TABLE")
# ===========================================================================
parks_meta <- read_raw("Data Taman AS_rows.csv")
unesco_raw <- read_raw("Data Unesco_rows.csv")
fees_raw   <- read_raw("Data Biaya Taman Nasional_rows.csv")

meta <- parks_meta %>%
  transmute(
    park_name = canonical_park_name(`Park Name`),
    park_id   = park_id_of(park_name),
    state_name_src = State,
    year_established = as.integer(`Year Created`),
    area_acres = parse_park_size(`Size (Acres)`),
    area_km2   = area_acres * ACRES_TO_KM2
  ) %>%
  mutate(area_flag = NA_character_)

# Four rows of the source file are written in hundreds of acres rather than
# acres (Shenandoah "1,992" = 199,200 acres, not 1,992).  Detect that band and
# rescale, recording what happened so the About Data page can disclose it.
hundred_acres <- which(!is.na(meta$area_acres) &
                       meta$area_acres >= 1000 & meta$area_acres < 2500)
meta$area_flag[hundred_acres] <- "rescaled x100 (source mixed acres/hundreds of acres)"
meta$area_acres[hundred_acres] <- meta$area_acres[hundred_acres] * 100

# Two parks are still wrong after the band rule; replace with the verified NPS
# total acreage and keep the audit trail in area_flag.
area_ov <- PARK_AREA_OVERRIDE[meta$park_id]
area_hit <- !is.na(area_ov)
if (any(area_hit)) {
  meta$area_acres[area_hit] <- as.numeric(area_ov[area_hit])
  meta$area_flag[area_hit] <- "overridden with NPS total acreage (source units mixed)"
}
meta$area_km2 <- meta$area_acres * ACRES_TO_KM2

unesco <- unesco_raw %>%
  transmute(
    park_id = park_id_of(taman),
    unesco = as.integer(`status unesco`),
    unesco_property = na_if(trimws(`nama properti unesco`), ""),
    unesco_year = suppressWarnings(as.integer(`tahun inskripsi`))
  ) %>%
  distinct(park_id, .keep_all = TRUE)

fees <- fees_raw %>%
  transmute(
    park_id = park_id_of(taman),
    fee_status = recode(trimws(`status biaya`),
                        "berbayar" = "paid",
                        "gratis" = "free",
                        "tidak dipublikasikan" = "not published",
                        .default = trimws(`status biaya`)),
    fee_vehicle_usd    = parse_num(`Kendaraan pribadi`),
    fee_person_usd     = parse_num(`Per orang`),
    fee_annual_usd     = parse_num(`Kartu masuk tahunan taman`),
    fee_nonresident_usd = parse_num(`Biaya penduduk non-AS`),
    fee_note = na_if(trimws(catatan), "")
  ) %>%
  distinct(park_id, .keep_all = TRUE)

coords <- weather %>%
  group_by(park_id) %>%
  summarise(lat = first(lat), lon = first(lon), .groups = "drop")

parks <- visits %>%
  distinct(park_id, park_name) %>%
  left_join(meta %>% select(-park_name), by = "park_id") %>%
  left_join(coords, by = "park_id") %>%
  left_join(unesco, by = "park_id") %>%
  left_join(fees,   by = "park_id") %>%
  mutate(
    state_code = state_code(state_name_src),
    state_name = names(STATE_CODES)[match(state_code, STATE_CODES)],
    region     = unname(REGION_MAP[state_code]),
    unesco     = replace_na(unesco, 0L),
    fee_status = if_else(is.na(fee_status), "not published", fee_status),
    # distance to the nearest of the 50 largest metro centroids
    distance_metro_km = mapply(distance_to_nearest_metro, lat, lon),
    park_type = if_else(distance_metro_km <= URBAN_THRESHOLD_KM,
                        "Urban-adjacent", "Remote")
  )

# integrity checks ---------------------------------------------------------
chk <- parks %>% filter(is.na(area_km2) | is.na(lat) | is.na(state_code))
log_msg("  parks with missing area/coordinate/state: ", nrow(chk),
        if (nrow(chk) > 0) paste0(" -> ", paste(chk$park_name, collapse = ", ")) else "")

log_msg("  park_type split: ",
        paste(names(table(parks$park_type)), table(parks$park_type),
              sep = "=", collapse = " | "))
log_msg("  UNESCO parks: ", sum(parks$unesco))

# Area sanity check: the smallest true U.S. national park is ~26,000 acres
# (Pinnacles). Anything below 2,000 acres is a source error worth flagging.
suspect_area <- parks %>% filter(!is.na(area_flag)) %>%
  select(park_name, area_acres, area_flag)
if (nrow(suspect_area) > 0) {
  log_msg("  AREA RESCALED from source: ",
          paste(suspect_area$park_name, format(suspect_area$area_acres, big.mark = ","),
                sep = "=", collapse = ", "))
  log_msg("  -> verify these against nps.gov before publication; Indiana Dunes")
  log_msg("     and Petrified Forest still look doubtful after rescaling.")
}

# ===========================================================================
section("9. BUILD THE MONTHLY PANEL FOR MODEL 1")
# ===========================================================================
panel <- visits %>%
  left_join(macro %>% select(-date), by = c("year", "month")) %>%
  left_join(weather %>% select(park_id, year, month, temp_c, precip_mm, days_data),
            by = c("park_id", "year", "month")) %>%
  left_join(fire %>% select(park_id, year, month, fire_points, fire_days, frp_mw),
            by = c("park_id", "year", "month")) %>%
  left_join(free_days %>% select(year, month, n_free_days, free_dummy),
            by = c("year", "month")) %>%
  left_join(parks %>% select(park_id, state_code, region, park_type, area_km2,
                             unesco, fee_status),
            by = "park_id")

panel <- panel %>%
  mutate(
    log_visits = log1p(recreation_visits),
    covid_dummy = as.integer(date >= COVID_START & date <= COVID_END),
    free_dummy  = replace_na(free_dummy, 0L),
    fire_days   = replace_na(fire_days, 0),
    temp_sq     = temp_c^2
  )

log_msg("  panel rows: ", nrow(panel))
log_msg("  missing after merge -> temp: ", sum(is.na(panel$temp_c)),
        " | precip: ", sum(is.na(panel$precip_mm)),
        " | gas: ", sum(is.na(panel$gas_usd_gal)))

complete_share <- mean(complete.cases(panel[, c("log_visits","temp_c","precip_mm",
                                                "gas_usd_gal","unemployment_pct",
                                                "sentiment_index","real_disp_income",
                                                "free_dummy","covid_dummy","fire_days")]))
log_msg(sprintf("  share of rows complete for Model 1: %.1f%%", 100 * complete_share))

# ===========================================================================
section("10. PARK-LEVEL SUMMARY (charts, park finder, business ideas)")
# ===========================================================================
park_year <- panel %>%
  group_by(park_id, year) %>%
  summarise(visits = sum(recreation_visits), .groups = "drop")

pre_covid  <- park_year %>% filter(year %in% 2016:2019) %>%
  group_by(park_id) %>% summarise(visits_pre = mean(visits), .groups = "drop")
post_covid <- park_year %>% filter(year %in% 2022:2025) %>%
  group_by(park_id) %>% summarise(visits_post = mean(visits), .groups = "drop")
peak_year  <- park_year %>% filter(year == 2019) %>%
  group_by(park_id) %>% summarise(visits_2019 = sum(visits), .groups = "drop")
latest     <- park_year %>% filter(year == max(year)) %>%
  group_by(park_id) %>% summarise(visits_latest = sum(visits), .groups = "drop")

season <- panel %>%
  group_by(park_id, month) %>%
  summarise(mean_visits_month = mean(recreation_visits), .groups = "drop") %>%
  group_by(park_id) %>%
  mutate(season_index = mean_visits_month / max(mean(mean_visits_month), 1e-9)) %>%
  summarise(
    peak_month   = month[which.max(mean_visits_month)],
    trough_month = month[which.min(mean_visits_month)],
    peak_to_average   = max(season_index),
    trough_to_average = min(season_index),
    peak_share  = max(season_index) / sum(season_index),
    .groups = "drop"
  )

climate <- panel %>%
  group_by(park_id) %>%
  summarise(mean_temp_c = mean(temp_c, na.rm = TRUE),
            mean_precip_mm = mean(precip_mm, na.rm = TRUE),
            total_fire_days = sum(fire_days, na.rm = TRUE), .groups = "drop")

spend_latest <- spending %>%
  filter(year == max(year)) %>%
  group_by(park_id) %>%
  summarise(spending_usd_latest = sum(spending_usd),
            jobs_latest = sum(jobs),
            spending_per_visit_latest = sum(spending_usd) / sum(visits),
            .groups = "drop")

covid_low <- panel %>%
  filter(year %in% 2020:2021) %>%
  group_by(park_id) %>%
  summarise(covid_min_visits = min(recreation_visits), .groups = "drop")

period_total <- panel %>%
  group_by(park_id) %>%
  summarise(total_visits_period = sum(recreation_visits), .groups = "drop")

park_summary <- parks %>%
  left_join(pre_covid,  by = "park_id") %>%
  left_join(post_covid, by = "park_id") %>%
  left_join(peak_year,  by = "park_id") %>%
  left_join(latest,     by = "park_id") %>%
  left_join(season,     by = "park_id") %>%
  left_join(climate,    by = "park_id") %>%
  left_join(spend_latest, by = "park_id") %>%
  left_join(covid_low,  by = "park_id") %>%
  left_join(period_total, by = "park_id") %>%
  mutate(
    recovery_ratio   = visits_latest / visits_2019,
    growth_pre_post  = visits_post / visits_pre,
    covid_drop_ratio = covid_min_visits / (visits_2019 / 12),
    crowd_rank       = rank(-total_visits_period, ties.method = "first"),
    value_rank       = rank(-spending_usd_latest, ties.method = "first")
  )

log_msg("  park_summary rows: ", nrow(park_summary))
log_msg("  parks missing spending data: ", sum(is.na(park_summary$spending_usd_latest)),
        if (any(is.na(park_summary$spending_usd_latest)))
          paste0(" -> ", paste(park_summary$park_name[is.na(park_summary$spending_usd_latest)],
                               collapse = ", ")) else "")

# ===========================================================================
section("WRITING OUTPUTS")
# ===========================================================================
write_out(parks, "parks.csv")
write_out(visits %>% select(-park_name), "park_month.csv")
write_out(macro, "macro_month.csv")
write_out(weather %>% select(-park_name, -state_code_src, -date), "weather_month.csv")
write_out(fire %>% select(-park_name, -date), "fire_month.csv")
write_out(free_days, "free_days_month.csv")
write_out(free_days_dates <- tibble(date = FREE_DAY_DATES,
                                    year = as.integer(format(FREE_DAY_DATES, "%Y")),
                                    month = as.integer(format(FREE_DAY_DATES, "%m")),
                                    verified = FALSE,
                                    source = "NPS press releases (manual compile)"),
          "nps_free_days.csv")
write_out(spending, "spending_year.csv")
write_out(mental, "mental_health_year.csv")
write_out(panel %>% select(-park_name), "panel_month.csv")
write_out(park_summary, "park_summary.csv")

log_msg("\nDone. Tables written to ", CLEAN_DIR)
writeLines(log_lines, file.path(CLEAN_DIR, "cleaning_log.txt"), useBytes = TRUE)
