# =============================================================================
# 02_run_models.R  --  Estimate the two regressions shown in the dashboard
#
# Run from the project root, after 01_clean_data.R:
#   Rscript scripts/02_run_models.R
#
# MODEL 1  monthly panel, park fixed effects, standard errors clustered by park
#          Dependent: log(1 + recreation visits)
#          Regressors: climate, national economy, access, wildfire
#          SAMPLE: the pandemic months (Mar 2020 - Dec 2021) are excluded.
#          Reason: the national economic series and the pandemic shock are
#          collinear inside a single country.  Including a COVID dummy flips
#          its sign to +0.47 (it absorbs the over-prediction caused by the
#          unemployment spike) and is therefore not interpretable.  Excluding
#          those 22 months leaves all other coefficients stable and lets every
#          hypothesis except H8 be tested.  H8 is answered with observed data
#          on the COVID page.
#
# MODEL 2  annual panel, park AND year fixed effects
#          Dependent: log(real visitor spending, 2024 USD)
#          Regressor: log(visits)  ->  elasticity
#
# The dashboard only reads these files; it never estimates anything.
# =============================================================================

suppressPackageStartupMessages({
  library(readr); library(dplyr); library(tidyr); library(stringr); library(purrr)
  library(plm); library(lmtest); library(sandwich)
})

source(file.path("R", "config.R"))

log_lines <- character(0)
say <- function(...) { l <- paste0(...); log_lines <<- c(log_lines, l); cat(l, "\n", sep = "") }
head2 <- function(x) say("\n", strrep("=", 72), "\n", x, "\n", strrep("=", 72))

write_out <- function(df, name) {
  write_csv(df, file.path(MODEL_DIR, name), na = "")
  say(sprintf("  wrote %-24s %4d rows", name, nrow(df)))
}

panel    <- read_csv(file.path(CLEAN_DIR, "panel_month.csv"),    show_col_types = FALSE, progress = FALSE)
spending <- read_csv(file.path(CLEAN_DIR, "spending_year.csv"),  show_col_types = FALSE, progress = FALSE)

month_dummies <- function(df, keep = 2:12) {
  for (m in keep) df[[paste0("m", m)]] <- as.integer(df$month == m)
  df
}
MONTH_TERMS <- paste0("m", 2:12)

CLIMATE_TERMS <- c("temp_c", "temp_sq", "precip_mm")
ECONOMY_TERMS <- c("gas_usd_gal", "unemployment_pct", "sentiment_index",
                   "log_real_disp_income")
ACCESS_TERMS  <- c("free_dummy")
CONTROL_TERMS <- c("fire_days", MONTH_TERMS)

TERM_META <- tribble(
  ~term, ~group, ~label_en, ~label_id,
  "temp_c",               "Climate", "Mean temperature (\u00b0C)",   "Suhu rata-rata (\u00b0C)",
  "temp_sq",              "Climate", "Temperature squared",           "Suhu kuadrat",
  "precip_mm",            "Climate", "Precipitation (mm)",            "Curah hujan (mm)",
  "gas_usd_gal",          "Economy", "Gasoline price (USD/gal)",      "Harga bensin (USD/gal)",
  "unemployment_pct",     "Economy", "Unemployment rate (%)",         "Tingkat pengangguran (%)",
  "sentiment_index",      "Economy", "Consumer sentiment index",      "Indeks kepercayaan konsumen",
  "log_real_disp_income", "Economy", "Log real disposable income",    "Log pendapatan disposabel riil",
  "free_dummy",           "Access",  "Fee-free month (0/1)",          "Bulan bebas biaya (0/1)",
  "covid_dummy",          "Control", "COVID-19 period (0/1)",         "Periode COVID-19 (0/1)",
  "fire_days",            "Control", "Wildfire days within 25 km",    "Hari kebakaran radius 25 km"
)

rsq_within <- function(m) as.numeric(summary(m)$r.squared["rsq"])

cluster_ct <- function(m) {
  ct_park <- as.matrix(coeftest(m, vcov = vcovHC(m, method = "arellano",
                                                  type = "HC1", cluster = "group")))
  ct_time <- as.matrix(coeftest(m, vcov = vcovHC(m, method = "arellano",
                                                  type = "HC1", cluster = "time")))
  data.frame(term = rownames(ct_park),
             estimate        = as.numeric(ct_park[, 1]),
             std_error       = as.numeric(ct_park[, 2]),
             t_value         = as.numeric(ct_park[, 3]),
             p_value         = as.numeric(ct_park[, 4]),
             std_error_time  = as.numeric(ct_time[, 2]),
             p_value_time    = as.numeric(ct_time[, 4]),
             stringsAsFactors = FALSE)
}

decorate <- function(coefs) {
  coefs %>%
    mutate(
      ci_low  = estimate - 1.96 * std_error,
      ci_high = estimate + 1.96 * std_error,
      sig = case_when(p_value < 0.01 ~ "***", p_value < 0.05 ~ "**",
                      p_value < 0.10 ~ "*", TRUE ~ ""),
      is_month_dummy = term %in% MONTH_TERMS,
      group = case_when(term %in% CLIMATE_TERMS ~ "Climate",
                        term %in% ECONOMY_TERMS ~ "Economy",
                        term %in% ACCESS_TERMS  ~ "Access",
                        term %in% MONTH_TERMS   ~ "Seasonality",
                        term == "covid_dummy"   ~ "Control",
                        TRUE ~ "Control")
    ) %>%
    left_join(TERM_META %>% select(term, label_en, label_id), by = "term") %>%
    mutate(
      month_no = suppressWarnings(as.integer(sub("^m", "", term))),
      label_en = if_else(is_month_dummy & !is.na(month_no),
                         paste0("Month dummy: ", month.name[month_no]), label_en),
      label_id = if_else(is_month_dummy & !is.na(month_no),
                         paste0("Dummy bulan: ", month.name[month_no]), label_id),
      label_en = if_else(is.na(label_en), term, label_en),
      label_id = if_else(is.na(label_id), term, label_id)
    ) %>%
    select(term, group, label_en, label_id, estimate, std_error, t_value, p_value,
           std_error_time, p_value_time, ci_low, ci_high, sig, is_month_dummy) %>%
    arrange(match(group, c("Climate", "Economy", "Access", "Seasonality", "Control")), term)
}

# ===========================================================================
head2("MODEL 1 -- determinants of monthly visits (park fixed effects)")
# ===========================================================================

is_pandemic <- function(d) d >= COVID_START & d <= COVID_END

d_all <- panel %>%
  select(park_id, year, month, date, log_visits,
         all_of(c(CLIMATE_TERMS, ECONOMY_TERMS, ACCESS_TERMS,
                  "covid_dummy", "fire_days"))) %>%
  month_dummies()

d1 <- d_all %>% filter(!is_pandemic(date))

say("  full panel rows: ", nrow(d_all), " | pandemic months excluded: ",
    nrow(d_all) - nrow(d1), " rows (", length(seq(COVID_START, COVID_END, by = "month")),
    " months x 63 parks)")
say("  estimation sample: ", nrow(d1), " rows | parks: ", n_distinct(d1$park_id),
    " | months: ", n_distinct(d1$date))

rhs_full <- c(CLIMATE_TERMS, ECONOMY_TERMS, ACCESS_TERMS, CONTROL_TERMS)
f_full   <- as.formula(paste("log_visits ~", paste(rhs_full, collapse = " + ")))
f_no_cl  <- as.formula(paste("log_visits ~",
  paste(c(ECONOMY_TERMS, ACCESS_TERMS, CONTROL_TERMS), collapse = " + ")))
f_no_ec  <- as.formula(paste("log_visits ~",
  paste(c(CLIMATE_TERMS, ACCESS_TERMS, CONTROL_TERMS), collapse = " + ")))
f_no_acc <- as.formula(paste("log_visits ~",
  paste(c(CLIMATE_TERMS, ECONOMY_TERMS, CONTROL_TERMS), collapse = " + ")))

pd <- pdata.frame(d1, index = c("park_id", "date"))

m1    <- plm(f_full,   data = pd, model = "within", effect = "individual")
m1_nc <- plm(f_no_cl,  data = pd, model = "within", effect = "individual")
m1_ne <- plm(f_no_ec,  data = pd, model = "within", effect = "individual")
m1_na <- plm(f_no_acc, data = pd, model = "within", effect = "individual")

r2_full <- rsq_within(m1); r2_nc <- rsq_within(m1_nc)
r2_ne   <- rsq_within(m1_ne); r2_na <- rsq_within(m1_na)
say(sprintf("  within R2: full %.4f | without climate %.4f | without economy %.4f | without access %.4f",
            r2_full, r2_nc, r2_ne, r2_na))

coefs <- decorate(cluster_ct(m1))
write_out(coefs, "model1_coef.csv")

# --- contribution of each block to explained within-variation -------------
contrib <- tibble(
  group = c("Climate", "Economy", "Access"),
  partial_r2 = c(r2_full - r2_nc, r2_full - r2_ne, r2_full - r2_na)
) %>%
  mutate(share_pct = 100 * partial_r2 / sum(partial_r2))

std_vars <- c(CLIMATE_TERMS, ECONOMY_TERMS, "log_visits")
d1_std <- d1
d1_std[std_vars] <- lapply(d1_std[std_vars], function(v) as.numeric(scale(v)))
m1_std <- plm(f_full, data = pdata.frame(d1_std, index = c("park_id", "date")),
              model = "within", effect = "individual")
std_by_group <- tibble(term = names(coef(m1_std)),
                       std_beta = as.numeric(coef(m1_std))) %>%
  mutate(group = case_when(term %in% CLIMATE_TERMS ~ "Climate",
                           term %in% ECONOMY_TERMS ~ "Economy",
                           term %in% ACCESS_TERMS  ~ "Access",
                           term %in% MONTH_TERMS   ~ "Seasonality",
                           TRUE ~ "Control")) %>%
  group_by(group) %>%
  summarise(sum_abs_std_beta = sum(abs(std_beta)), .groups = "drop")
contrib <- contrib %>% left_join(std_by_group, by = "group")
write_out(contrib, "model1_contrib.csv")

# --- model selection and specification tests ------------------------------
pooled <- plm(f_full, data = pd, model = "pooling")
tests <- list()

chow <- tryCatch(pFtest(m1, pooled), error = function(e) NULL)
if (!is.null(chow)) tests[[length(tests) + 1]] <- tibble(
  test = "F test for individual effects (pooled vs fixed effects)",
  statistic = as.numeric(chow$statistic),
  df = paste(chow$parameter, collapse = " / "),
  p_value = chow$p.value,
  verdict = if_else(chow$p.value < 0.05, "fixed effects preferred", "pooled OLS acceptable"))

bp <- tryCatch(plmtest(pooled, effect = "individual", type = "bp"), error = function(e) NULL)
if (!is.null(bp)) tests[[length(tests) + 1]] <- tibble(
  test = "Breusch-Pagan LM test for random effects",
  statistic = as.numeric(bp$statistic), df = "1", p_value = bp$p.value,
  verdict = if_else(bp$p.value < 0.05, "panel effects present", "pooled OLS acceptable"))

hausman <- tryCatch({
  re <- plm(f_full, data = pd, model = "random", effect = "individual")
  phtest(m1, re)
}, error = function(e) { say("  Hausman not run: ", conditionMessage(e)); NULL })
if (!is.null(hausman)) tests[[length(tests) + 1]] <- tibble(
  test = "Hausman test (fixed vs random effects)",
  statistic = as.numeric(hausman$statistic), df = as.character(hausman$parameter),
  p_value = hausman$p.value,
  verdict = if_else(hausman$p.value < 0.05,
                    "fixed effects preferred", "random effects preferred"))

serial <- tryCatch(pwartest(m1, order.by = ~ date, data = pd), error = function(e) NULL)
if (!is.null(serial)) tests[[length(tests) + 1]] <- tibble(
  test = "Wooldridge test for serial correlation",
  statistic = as.numeric(serial$statistic), df = "1", p_value = serial$p.value,
  verdict = if_else(serial$p.value < 0.05,
                    "serial correlation present; clustered SE used", "no serial correlation"))

write_out(bind_rows(tests), "model1_tests.csv")

# --- variance inflation on within-transformed substantive regressors ------
vif_vars <- c(CLIMATE_TERMS, ECONOMY_TERMS, ACCESS_TERMS, "fire_days")
Xw <- d1 %>%
  select(park_id, all_of(vif_vars)) %>%
  group_by(park_id) %>%
  mutate(across(all_of(vif_vars), ~ .x - mean(.x))) %>%
  ungroup() %>%
  select(-park_id) %>%
  as.data.frame()
vif_manual <- vapply(seq_along(vif_vars), function(j) {
  s <- summary(lm(Xw[[j]] ~ as.matrix(Xw[, -j, drop = FALSE])))$r.squared
  if (is.na(s) || s >= 1 - 1e-12) Inf else 1 / (1 - s)
}, numeric(1))
vif_tbl <- tibble(term = vif_vars, vif = vif_manual) %>%
  left_join(TERM_META %>% select(term, label_en, label_id), by = "term") %>%
  mutate(flag = vif > 10)
write_out(vif_tbl, "model1_vif.csv")

fit1 <- tibble(
  model = "Model 1",
  dependent = "log(1 + monthly recreation visits)",
  n_obs = nobs(m1),
  n_parks = n_distinct(d1$park_id),
  n_months = n_distinct(d1$date),
  n_terms = length(coef(m1)),
  r2_within = r2_full,
  r2_without_climate = r2_nc,
  r2_without_economy = r2_ne,
  f_statistic = as.numeric(summary(m1)$fstatistic["statistic"]),
  se_method = "cluster-robust by park (Arellano, HC1)",
  estimator = "within estimator with park fixed effects",
  sample = "2016-01 to 2020-02 and 2022-01 to 2025-12",
  excluded = "pandemic months 2020-03 to 2021-12"
)
write_out(fit1, "model1_fit.csv")

# --- sensitivity: what the full sample would have said --------------------
d_alt <- d_all %>% month_dummies()
pd_alt <- pdata.frame(d_alt, index = c("park_id", "date"))
f_alt <- as.formula(paste("log_visits ~", paste(c(rhs_full, "covid_dummy"), collapse = " + ")))
m_alt <- plm(f_alt, data = pd_alt, model = "within", effect = "individual")
alt <- cluster_ct(m_alt)
sens <- tibble(
  specification = c("Preferred: pandemic months excluded",
                    "Full sample with COVID dummy"),
  n_obs = c(nobs(m1), nobs(m_alt)),
  r2_within = c(r2_full, rsq_within(m_alt)),
  beta_gasoline = c(coefs$estimate[coefs$term == "gas_usd_gal"],
                    alt$estimate[alt$term == "gas_usd_gal"]),
  beta_unemployment = c(coefs$estimate[coefs$term == "unemployment_pct"],
                        alt$estimate[alt$term == "unemployment_pct"]),
  beta_free_days = c(coefs$estimate[coefs$term == "free_dummy"],
                     alt$estimate[alt$term == "free_dummy"]),
  beta_covid = c(NA_real_, alt$estimate[alt$term == "covid_dummy"])
)
write_out(sens, "model1_sensitivity.csv")
say(sprintf("  full sample would give a POSITIVE covid coefficient (%+.3f): %s",
            alt$estimate[alt$term == "covid_dummy"],
            "collinearity with the unemployment spike, so it is not used."))

# --- worked example -------------------------------------------------------
b <- setNames(coef(m1), names(coef(m1)))
mean_temp <- mean(d1$temp_c)
me_temp <- unname(b["temp_c"] + 2 * b["temp_sq"] * mean_temp)
worked1 <- tibble(
  id = c("temp", "gas", "unemployment", "free", "sentiment"),
  effect_value = c(100 * (exp(me_temp) - 1),
                   100 * (exp(unname(b["gas_usd_gal"])) - 1),
                   100 * (exp(unname(b["unemployment_pct"])) - 1),
                   100 * (exp(unname(b["free_dummy"])) - 1),
                   100 * (exp(unname(b["sentiment_index"])) - 1)),
  basis = c(sprintf("+1 \u00b0C at mean %.2f \u00b0C: b1 + 2*b2*T = %.5f + 2*(%.6f)*%.2f = %.5f",
                    mean_temp, b["temp_c"], b["temp_sq"], mean_temp, me_temp),
            sprintf("+1 USD/gallon: exp(%.4f) - 1", b["gas_usd_gal"]),
            sprintf("+1 percentage point: exp(%.4f) - 1", b["unemployment_pct"]),
            sprintf("fee-free vs normal month: exp(%.4f) - 1", b["free_dummy"]),
            sprintf("+1 index point: exp(%.5f) - 1", b["sentiment_index"]))
)
write_out(worked1, "model1_worked.csv")

say("\n  key coefficients (clustered SE):")
for (t in c("temp_c", "precip_mm", "gas_usd_gal", "unemployment_pct",
            "sentiment_index", "log_real_disp_income", "free_dummy", "fire_days")) {
  r <- coefs[coefs$term == t, ]
  say(sprintf("    %-22s %+8.4f  se %7.4f  p %6.3f %s", t, r$estimate, r$std_error,
              r$p_value, r$sig))
}
say("\n  contribution to within R2:")
for (i in seq_len(nrow(contrib))) say(sprintf("    %-8s partial R2 = %.4f (%.1f%%)",
                                              contrib$group[i], contrib$partial_r2[i],
                                              contrib$share_pct[i]))
say("  VIF > 10: ", paste(vif_tbl$term[vif_tbl$flag], collapse = ", "),
    if (!any(vif_tbl$flag)) "(none)" else "")

# ===========================================================================
head2("MODEL 2 -- economic value of visits (park and year fixed effects)")
# ===========================================================================

d2 <- spending %>%
  filter(!is.na(log_spending_real), !is.na(log_visits), visits > 0) %>%
  select(park_id, park_name, year, log_spending_real, log_visits, visits,
         spending_usd, spending_real_usd, spending_per_visit)

say("  rows: ", nrow(d2), " | parks: ", n_distinct(d2$park_id),
    " | years: ", paste(range(d2$year), collapse = "-"))

pd2 <- pdata.frame(d2, index = c("park_id", "year"))
m2 <- plm(log_spending_real ~ log_visits, data = pd2, model = "within", effect = "twoways")

coefs2 <- decorate(cluster_ct(m2)) %>%
  mutate(group = "Economic value",
         label_en = "Log recreation visits (elasticity)",
         label_id = "Log kunjungan rekreasi (elastisitas)")
write_out(coefs2, "model2_coef.csv")

fit2 <- tibble(
  model = "Model 2",
  dependent = "log(real visitor spending, 2024 USD)",
  n_obs = nobs(m2),
  n_parks = n_distinct(d2$park_id),
  n_months = NA_integer_,
  n_terms = length(coef(m2)),
  r2_within = rsq_within(m2),
  r2_without_climate = NA_real_,
  r2_without_economy = NA_real_,
  f_statistic = as.numeric(summary(m2)$fstatistic["statistic"]),
  se_method = "cluster-robust by park (Arellano, HC1)",
  estimator = "two-way within estimator (park and year fixed effects)",
  sample = paste0(min(d2$year), "-", max(d2$year)),
  excluded = "2015 (no CPI base) and park-years without spending data"
)
write_out(fit2, "model2_fit.csv")

elasticity <- unname(coef(m2)["log_visits"])
mean_spend <- mean(d2$spending_real_usd)
worked2 <- tibble(
  id = c("elasticity", "ten_pct", "dollar"),
  effect_value = c(elasticity, 100 * ((1.10^elasticity) - 1),
                   mean_spend * ((1.10^elasticity) - 1)),
  basis = c(sprintf("elasticity = %.4f: a 1%% increase in visits raises real spending by %.2f%%",
                    elasticity, elasticity),
            sprintf("+10%% visits: (1.10^%.4f - 1) = %.2f%%", elasticity,
                    100 * ((1.10^elasticity) - 1)),
            sprintf("at mean real spending %s USD -> %s USD per park-year",
                    format(round(mean_spend), big.mark = ","),
                    format(round(mean_spend * ((1.10^elasticity) - 1)), big.mark = ",")))
)
write_out(worked2, "model2_worked.csv")

# --- saturation check: does spending per visit fall as visits rise? ---------
# The headline elasticity is close to 1 partly by construction: NPS builds the
# spending series as visits x average spending per visitor.  The informative
# question is therefore whether spending PER VISIT responds to volume.  If the
# coefficient below is indistinguishable from zero, the elasticity is a
# proportional relationship rather than evidence of a behavioural response.
d2b <- d2 %>%
  filter(!is.na(spending_per_visit), spending_per_visit > 0) %>%
  mutate(log_spv = log(spending_per_visit))

m2b <- plm(log_spv ~ log_visits, data = pdata.frame(d2b, index = c("park_id", "year")),
           model = "within", effect = "twoways")
cb2 <- cluster_ct(m2b)

cv_by_park <- d2b %>%
  group_by(park_id) %>%
  summarise(cv = sd(spending_per_visit) / mean(spending_per_visit), .groups = "drop")

spv_test <- tibble(
  term = "log_visits",
  estimate = cb2$estimate[cb2$term == "log_visits"],
  std_error = cb2$std_error[cb2$term == "log_visits"],
  p_value = cb2$p_value[cb2$term == "log_visits"],
  n_obs = nobs(m2b),
  r2_within = rsq_within(m2b),
  median_cv_spending_per_visit = median(cv_by_park$cv, na.rm = TRUE)
)
write_out(spv_test, "model2_pervisit_test.csv")

say(sprintf("  spending per visit on visits: b = %.4f (se %.4f, p = %.3f)",
            spv_test$estimate, spv_test$std_error, spv_test$p_value))
say(sprintf("  median within-park CV of spending per visit: %.2f%%",
            100 * spv_test$median_cv_spending_per_visit))

say(sprintf("  elasticity = %.4f (se %.4f, p = %.2e)", elasticity,
            coefs2$std_error[1], coefs2$p_value[1]))
say(sprintf("  within R2 = %.4f | N = %d | parks = %d", rsq_within(m2), nobs(m2),
            n_distinct(d2$park_id)))

# ===========================================================================
head2("EQUATION TEXT (rendered verbatim in the dashboard)")
# ===========================================================================
eqs <- tibble(
  model = c("Model 1", "Model 1 note", "Model 2"),
  equation = c(
    paste0("ln(Visits_it + 1) = \u03b2\u2080 + \u03b2\u2081Temp_it + \u03b2\u2082Temp\u00b2_it + ",
           "\u03b2\u2083Precip_it + \u03b2\u2084Gas_t + \u03b2\u2085Unemp_t + \u03b2\u2086Sentiment_t + ",
           "\u03b2\u2087ln(Income_t) + \u03b2\u2088Free_it + \u03b2\u2089Fire_it + ",
           "\u03a3\u03b3_m Month_m + \u03bc_i + \u03b5_it"),
    "i = park, t = month; \u03bc_i = park fixed effect; SE clustered by park; pandemic months excluded",
    "ln(Spending_it) = \u03b1\u2080 + \u03b1\u2081 ln(Visits_it) + \u03bc_i + \u03bb_t + \u03b5_it"
  )
)
write_out(eqs, "model_equations.csv")

writeLines(log_lines, file.path(MODEL_DIR, "model_log.txt"), useBytes = TRUE)
say("\nDone. Model outputs written to ", MODEL_DIR)
