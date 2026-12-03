# =============================================================================
# helpers.R  --  loading, formatting, plotting theme, shared summaries
# =============================================================================

suppressPackageStartupMessages({
  library(shiny); library(shinydashboard); library(dplyr); library(tidyr)
  library(readr); library(ggplot2); library(plotly); library(DT)
  library(leaflet); library(scales); library(stringr); library(purrr)
  library(tibble); library(htmltools); library(zoo)
})

# ---- formatting -------------------------------------------------------------
fmt_int <- function(x) {
  vapply(as.numeric(x), function(v) {
    if (is.na(v)) return("-")
    formatC(round(v), format = "d", big.mark = ",")
  }, character(1))
}

fmt_num <- function(x, d = 2) {
  vapply(as.numeric(x), function(v) {
    if (is.na(v)) return("-")
    formatC(v, format = "f", digits = d, big.mark = ",")
  }, character(1))
}

fmt_signed <- function(x, d = 1) {
  vapply(as.numeric(x), function(v) {
    if (is.na(v)) return("-")
    paste0(ifelse(v > 0, "+", ""), fmt_num(v, d))
  }, character(1))
}

fmt_usd <- function(x) {
  vapply(as.numeric(x), function(v) {
    if (is.na(v)) return("-")
    if (abs(v) >= 1e9) return(paste0("$", fmt_num(v / 1e9, 2), "B"))
    if (abs(v) >= 1e6) return(paste0("$", fmt_num(v / 1e6, 1), "M"))
    if (abs(v) >= 1e4) return(paste0("$", fmt_num(v / 1e3, 1), "K"))
    paste0("$", fmt_num(v, 0))
  }, character(1))
}

fmt_pct <- function(x, d = 1) {
  vapply(as.numeric(x), function(v) {
    if (is.na(v)) return("-")
    paste0(formatC(v, format = "f", digits = d), "%")
  }, character(1))
}

fmt_date <- function(d) format(as.Date(d), "%b %Y")

break_compact <- function(x) {
  ifelse(abs(x) >= 1e9, paste0(round(x / 1e9, 1), "B"),
         ifelse(abs(x) >= 1e6, paste0(round(x / 1e6, 1), "M"),
                ifelse(abs(x) >= 1e3, paste0(round(x / 1e3), "K"), as.character(x))))
}

# ---- plotting ---------------------------------------------------------------
# Green system taken from reference/Color Pallate.jpeg.
# ink #112309, primary #3A6E1C, soft #87C65D, tint #E8F6DD, neutral #B4B6B5.
PAL <- c(climate = "#3A6E1C", economy = "#87C65D", access = "#112309",
         season = "#B4B6B5", control = "#9AA39E",
         urban = "#87C65D", remote = "#112309",
         accent = "#112309", tint = "#E8F6DD")

# Shaded band that marks March 2020 - December 2021 in the visit charts. Ink at
# 10% opacity keeps it inside the single-hue palette instead of introducing a
# second accent colour.
COVID_FILL <- "rgba(17,35,9,0.10)"

theme_np <- function(base_size = 12) {
  theme_minimal(base_size = base_size, base_family = "Inter") +
    theme(panel.grid.minor = element_blank(),
          panel.grid.major.x = element_blank(),
          plot.title = element_text(face = "bold", size = base_size + 1),
          plot.subtitle = element_text(colour = "grey35", size = base_size - 1),
          axis.title = element_text(colour = "grey30"),
          legend.position = "bottom",
          legend.title = element_blank())
}

plotly_base <- function(p, ...) {
  p %>% layout(font = list(family = "Inter, Segoe UI, Helvetica, Arial", size = 12),
               hoverlabel = list(bgcolor = "#112309", bordercolor = "#112309",
                                 font = list(color = "#FFFFFF", size = 12)),
               margin = list(l = 60, r = 20, t = 30, b = 50),
               hovermode = "closest", ...) %>%
    # The toolbar appears on hover only: it makes the charts visibly
    # interactive without adding permanent chrome to every panel.
    config(displayModeBar = "hover", displaylogo = FALSE,
           modeBarButtonsToRemove = c("select2d", "lasso2d", "autoScale2d",
                                      "toggleSpikelines",
                                      "hoverClosestCartesian",
                                      "hoverCompareCartesian"))
}

empty_plot <- function(msg) {
  plot_ly() %>%
    layout(xaxis = list(visible = FALSE), yaxis = list(visible = FALSE),
           annotations = list(text = msg, showarrow = FALSE,
                              font = list(size = 14, color = "grey45"))) %>%
    config(displayModeBar = FALSE)
}

# ---- data loading -----------------------------------------------------------
# Every object below is read once at app start.
DATA <- new.env(parent = emptyenv())

load_dashboard_data <- function() {
  rd <- function(f) read_csv(file.path(CLEAN_DIR, f), show_col_types = FALSE,
                             progress = FALSE)
  DATA$panel        <- rd("panel_month.csv") %>% mutate(date = as.Date(date))
  DATA$parks        <- rd("parks.csv")
  DATA$park_summary <- rd("park_summary.csv")
  DATA$media        <- rd("park_media.csv")
  DATA$macro        <- rd("macro_month.csv") %>% mutate(date = as.Date(date))
  DATA$spending     <- rd("spending_year.csv")
  DATA$free_days    <- rd("nps_free_days.csv")
  DATA$m1_coef      <- rd("model1_coef.csv")
  DATA$m1_contrib   <- rd("model1_contrib.csv")
  DATA$m1_fit       <- rd("model1_fit.csv")
  DATA$m1_tests     <- rd("model1_tests.csv")
  DATA$m1_vif       <- rd("model1_vif.csv")
  DATA$m1_sens      <- rd("model1_sensitivity.csv")
  DATA$m2_coef      <- rd("model2_coef.csv")
  DATA$m2_fit       <- rd("model2_fit.csv")
  DATA$m2_worked    <- rd("model2_worked.csv")
  DATA$m2_spv       <- rd("model2_pervisit_test.csv")
  DATA$equations    <- rd("model_equations.csv")

  # month names, both languages, indexed by month number
  DATA$month_en <- month.name
  DATA$month_id <- c("Januari", "Februari", "Maret", "April", "Mei", "Juni",
                     "Juli", "Agustus", "September", "Oktober", "November",
                     "Desember")

  # recovery path per park, computed from the monthly panel
  DATA$recovery <- recovery_table(DATA$panel)

  invisible(TRUE)
}

# For each park: the trough of the pandemic and how long until visits were
# back at the same calendar month's 2019 level (sustained for 3 months).
recovery_table <- function(panel) {
  base <- panel %>%
    filter(year == 2019) %>%
    select(park_id, month, base_2019 = recreation_visits)

  d <- panel %>%
    filter(date >= as.Date("2020-03-01"), date <= as.Date("2025-12-01")) %>%
    left_join(base, by = c("park_id", "month")) %>%
    mutate(ratio = if_else(base_2019 > 0, recreation_visits / base_2019, NA_real_))

  trough <- d %>%
    group_by(park_id) %>%
    slice_min(ratio, n = 1, with_ties = FALSE) %>%
    ungroup() %>%
    transmute(park_id, trough_date = date, trough_ratio = ratio)

  recovered <- d %>%
    arrange(park_id, date) %>%
    group_by(park_id) %>%
    mutate(ok = !is.na(ratio) & ratio >= 1,
           ok3 = ok & lead(ok, 1) & lead(ok, 2)) %>%
    filter(ok3) %>%
    slice(1) %>%
    ungroup() %>%
    transmute(park_id, recover_date = date,
              months_to_recover = as.numeric(round(
                (as.yearmon(date) - as.yearmon(as.Date("2020-03-01"))) * 12)) + 1)

  trough %>% left_join(recovered, by = "park_id")
}

# ---- small ui helpers -------------------------------------------------------
# Explainer block shown under a chart or a table. Bodies are HTML strings so a
# page can bold the exact number it is explaining. `lg` comes from lang().
help_box <- function(lg, en, id, title_en = "How to read this",
                     title_id = "Cara membaca ini", key = FALSE) {
  tags$div(class = if (key) "np-guide np-guide--key" else "np-guide",
           tags$span(class = "gi", lang_pick(title_en, title_id, lg)),
           HTML(if (identical(lg, "id")) id else en))
}

# inline bilingual text for one-off sentences (avoids a huge dictionary)
txt <- function(en, id) {
  tags$span(class = "i18n", `data-en` = en, `data-id` = id, en)
}

# choose a plain string on the server, for render* functions
# (named lang_pick to avoid masking dplyr::pick inside mutate())
lang_pick <- function(en, id, lang = "en") if (identical(lang, "id")) id else en

# Thin outline icon used by the sidebar (definitions live in app.R's SVG sprite)
nav_icon <- function(name) {
  # shinydashboard's menuItem() asserts that icon is an <i> tag, so wrap the SVG
  tags$i(class = "np-icon-wrap",
    tags$svg(class = "np-icon", `aria-hidden` = "true",
             tags$use(href = paste0("#np-", name))))
}

month_name <- function(m, lang = "en") {
  if (lang == "id") DATA$month_id[m] else DATA$month_en[m]
}
