# =============================================================================
# app.R  --  U.S. National Parks Access Dashboard
#
# Run from the project root:
#   shiny::runApp(".")
#
# English is the default language; the header selector switches to Indonesian
# without resetting any filter (static labels are swapped in the browser,
# dynamic outputs re-render from the server).
# =============================================================================

source(file.path("R", "config.R"))
source(file.path("R", "i18n.R"))
source(file.path("R", "helpers.R"))
source(file.path("R", "recommend.R"))

load_dashboard_data()

CLEANING_LOG <- tryCatch(
  readLines(file.path(CLEAN_DIR, "cleaning_log.txt"), warn = FALSE),
  error = function(e) "cleaning_log.txt not found"
)

fmt_p <- function(p) {
  vapply(as.numeric(p), function(v) {
    if (is.na(v)) return("-")
    if (v < 0.001) return("<0.001")
    formatC(v, format = "f", digits = 3)
  }, character(1))
}

# ---- plain-language reading of a Model 1 coefficient ------------------------
m1_sig_txt <- function(p, lg) {
  if (is.na(p)) return("")
  if (p < 0.05) return(lang_pick("; significant at 5%", "; signifikan pada 5%", lg))
  if (p < 0.10) return(lang_pick("; borderline", "; marginal", lg))
  lang_pick("; not significant", "; tidak signifikan", lg)
}

m1_reading <- function(d, lg) {
  b <- setNames(DATA$m1_coef$estimate, DATA$m1_coef$term)
  mt <- mean(DATA$panel$temp_c, na.rm = TRUE)
  turn <- -b[["temp_c"]] / (2 * b[["temp_sq"]])
  marg <- b[["temp_c"]] + 2 * b[["temp_sq"]] * mt
  pct <- function(x, k = 1) paste0(fmt_signed(100 * (exp(x) - 1), k), "%")
  pct10 <- function(x, k = 1) paste0(fmt_signed(100 * (exp(10 * x) - 1), k), "%")
  pct_inc <- 100 * ((1.10)^b[["log_real_disp_income"]] - 1)

  vapply(seq_len(nrow(d)), function(i) {
    tm <- d$term[i]; est <- d$estimate[i]; p <- d$p_value[i]
    sig <- m1_sig_txt(p, lg)
    if (isTRUE(d$is_month_dummy[i])) {
      m <- as.integer(sub("^m", "", tm))
      return(if (lg == "id")
        paste0(month_name(m, "id"), " vs Januari: ", pct(est), sig)
      else paste0(month.abb[m], " vs January: ", pct(est), sig))
    }
    if (lg == "id") switch(tm,
      temp_c = sprintf("Pada suhu rata-rata %.1f C, +1 C menaikkan kunjungan %s; efeknya mengecil dan berbalik di atas %.1f C%s",
                       mt, pct(marg), turn, sig),
      temp_sq = sprintf("Kelengkungan: tiap derajat tambahan memberi tambahan yang makin kecil; puncaknya di %.1f C", turn),
      precip_mm = paste0("+10 mm hujan: ", pct10(est), " kunjungan", sig),
      gas_usd_gal = paste0("+$1 per galon: ", pct(est), " kunjungan", sig),
      unemployment_pct = paste0("+1 poin pengangguran: ", pct(est), " kunjungan", sig),
      sentiment_index = paste0("+10 poin sentimen: ", pct10(est), " kunjungan", sig),
      log_real_disp_income = paste0("+10% pendapatan riil: ", fmt_signed(pct_inc, 1), "% kunjungan", sig),
      free_dummy = paste0("Bulan bebas biaya vs bulan biasa: ", pct(est), " kunjungan", sig),
      fire_days = paste0("+10 hari kebakaran dalam 25 km: ", pct10(est), " kunjungan", sig),
      paste0("Perubahan satu satuan: ", pct(est), sig))
    else switch(tm,
      temp_c = sprintf("At the average %.1f C, +1 C is associated with %s visits; the effect shrinks and turns negative above %.1f C%s",
                       mt, pct(marg), turn, sig),
      temp_sq = sprintf("Curvature: each extra degree adds less; the peak is at %.1f C", turn),
      precip_mm = paste0("+10 mm of rain: ", pct10(est), " visits", sig),
      gas_usd_gal = paste0("+$1 per gallon: ", pct(est), " visits", sig),
      unemployment_pct = paste0("+1 percentage point: ", pct(est), " visits", sig),
      sentiment_index = paste0("+10 index points: ", pct10(est), " visits", sig),
      log_real_disp_income = paste0("+10% real income: ", fmt_signed(pct_inc, 1), "% visits", sig),
      free_dummy = paste0("Fee-free vs normal month: ", pct(est), " visits", sig),
      fire_days = paste0("+10 fire days within 25 km: ", pct10(est), " visits", sig),
      paste0("One-unit change: ", pct(est), sig))
  }, character(1))
}

# ---------------------------------------------------------------------------
# choices used by the UI
# ---------------------------------------------------------------------------
YEARS   <- sort(unique(DATA$panel$year))
REGIONS <- sort(unique(DATA$parks$region))
PARK_CHOICES <- setNames(DATA$park_summary$park_id, DATA$park_summary$park_name)
PARK_CHOICES <- PARK_CHOICES[order(names(PARK_CHOICES))]

# ===========================================================================
# UI
# ===========================================================================
np_css <- HTML("
  :root {
    --bg-app:#F4F4F2; --bg-surface:#FFFFFF; --bg-muted:#F3F4F3;
    --border:#E8E9E7; --primary:#3A6E1C; --primary-soft:#87C65D;
    --primary-tint:#E8F6DD; --neutral-chart:#B4B6B5;
    --text-primary:#112309; --text-secondary:#6B6F6D;
    --positive:#3A6E1C; --positive-bg:#E8F6DD; --negative:#C13A32;
    --tooltip-bg:#112309;
    --radius-card:12px; --radius-shell:28px; --radius-chip:8px; --radius-badge:6px;
    --font-serif:'Instrument Serif', Georgia, serif;
    --font-sans:'Inter', 'Segoe UI', sans-serif;
    --font-brand:'Inter', 'Segoe UI', sans-serif;
  }
  body, .wrapper, .content-wrapper, .right-side {
    font-family: var(--font-sans) !important; color: var(--text-primary);
    font-size: 15px; background: var(--bg-app) !important;
  }
  /* solid grey canvas makes the white sidebar and the white main panel
     read as two separate surfaces, as in the reference */
  body { background: #ECEDEA !important; }
  h1, h2, h3, h4, h5, h6, .box-title, .small-box h3 { font-family: var(--font-sans) !important; }
  @keyframes npFade { from { opacity: 0; transform: translateY(4px); } to { opacity: 1; transform: none; } }
  .tab-pane.active { animation: npFade 180ms ease-out; }
  @media (prefers-reduced-motion: reduce) { .tab-pane.active { animation: none; } }
  :focus-visible { outline: 2px solid var(--primary) !important; outline-offset: 2px !important; }

  /* no top bar: the sidebar and the main panel start at the top of the page */
  .main-header { display: none !important; }
  /* brand card lives at the top of the sidebar, like the reference */
  .np-brand-card {
    background: rgba(255,255,255,.07); border-radius: 10px; height: 42px;
    margin: 10px 12px 8px; padding: 0 9px; display: flex; align-items: center;
  }
  .np-brand { display: flex; align-items: center; gap: 8px; width: 100%; }
  .np-brand-mark {
    width: 26px; height: 26px; flex: 0 0 26px; border-radius: 8px;
    background: var(--primary-soft); color: #112309; display: flex; align-items: center;
    justify-content: center; font-family: var(--font-brand) !important;
    font-size: 10px; font-weight: 600; letter-spacing: -.3px;
  }
  .np-brand-text {
    font-family: var(--font-brand) !important; font-weight: 600; font-size: 12.5px;
    color: #F2F6EF !important; white-space: nowrap; letter-spacing: -.25px;
  }
  .main-header .navbar {
    background-color: #fff !important; border-bottom: 1px solid var(--border); height: 50px;
  }
  .main-header .navbar .nav > li > a { color: var(--text-primary) !important; }
  .np-lang span.i18n { color: var(--text-primary) !important; }

  /* project title block: the topic and the period must be readable in the
     first screen, before any chart */
  .np-page-title { padding: 22px 22px 10px; }
  .np-page-title h1 {
    font-family: var(--font-serif) !important; font-size: 34px; font-weight: 400;
    letter-spacing: -.5px; color: var(--text-primary); margin: 0 0 5px; line-height: 1.1;
  }
  .np-page-title p { font-size: 13.5px; color: var(--text-secondary); margin: 0; line-height: 1.55; }
  .np-page-title .np-page-meta {
    font-size: 12px; color: #5F6661; margin-top: 7px; letter-spacing: .01em;
  }
  /* contextual park photograph behind the page title: the one bold move
     borrowed from the reference, kept to a band so charts stay legible */
  .np-hero { position: relative; min-height: 210px; padding: 30px 26px 26px;
             display: flex; flex-direction: column; justify-content: flex-end;
             background-size: cover; background-position: center 45%; color: #FFFFFF; }
  .np-hero::before { content: ''; position: absolute; inset: 0;
    background: linear-gradient(180deg, rgba(10,25,12,.30) 0%, rgba(10,25,12,.90) 100%); }
  .np-hero > * { position: relative; z-index: 1; }
  .np-hero-kicker { font-size: 11px; font-weight: 700; letter-spacing: .14em;
    text-transform: uppercase; color: var(--primary-soft); margin-bottom: 9px; }
  .np-hero h1 { font-family: var(--font-serif) !important; font-size: 40px;
    font-weight: 400; letter-spacing: -.6px; line-height: 1.05;
    margin: 0 0 9px; color: #FFFFFF; }
  .np-hero p { font-size: 14px; color: rgba(255,255,255,.86); margin: 0; line-height: 1.5; }
  .np-hero .np-page-meta { color: rgba(255,255,255,.68); margin-top: 9px; }
  .np-hero-credit { position: absolute; right: 16px; bottom: 12px; z-index: 2;
    font-size: 10px; color: rgba(255,255,255,.62); }
  .np-hero-btn { position: relative; z-index: 2; align-self: flex-start;
    margin-top: 14px; padding: 9px 14px; min-height: 44px;
    border-radius: 8px; border: 1px solid rgba(255,255,255,.45);
    background: rgba(255,255,255,.12); color: #FFFFFF;
    font-family: var(--font-sans); font-size: 12px; font-weight: 600;
    cursor: pointer; transition: background 160ms ease, transform 160ms ease; }
  .np-hero-btn:hover { background: rgba(255,255,255,.22); transform: translateY(-1px); }
  .np-hero-btn .np-icon { width: 14px; height: 14px; margin-right: 6px;
    vertical-align: -2px; stroke: var(--primary-soft); }
  /* staggered entrance and a small counter animation on the KPI row */
  @keyframes npRise { from { opacity: 0; transform: translateY(10px); }
                      to { opacity: 1; transform: none; } }
  .tab-pane.active .box { animation: npRise 300ms ease-out both; }
  .tab-pane.active .row > div:nth-child(1) .box { animation-delay: 30ms; }
  .tab-pane.active .row > div:nth-child(2) .box { animation-delay: 70ms; }
  .tab-pane.active .row > div:nth-child(3) .box { animation-delay: 110ms; }
  .tab-pane.active .row > div:nth-child(4) .box { animation-delay: 150ms; }
  @keyframes npCount { from { opacity: .35; transform: translateY(5px); }
                       to { opacity: 1; transform: none; } }
  .small-box h3.np-count { animation: npCount 380ms cubic-bezier(.2,.7,.2,1); }
  @media (prefers-reduced-motion: reduce) {
    .tab-pane.active .box, .small-box h3.np-count, .np-ring-fg { animation: none !important; }
  }
  /* animated share ring inside the dark feature card */
  .np-ring-wrap { display: flex; align-items: center; gap: 14px; margin-top: 13px; }
  .np-ring { width: 74px; height: 74px; flex: 0 0 74px; transform: rotate(-90deg); }
  .np-ring-bg { fill: none; stroke: rgba(255,255,255,.14); stroke-width: 8; }
  .np-ring-fg { fill: none; stroke: var(--primary-soft); stroke-width: 8;
                stroke-linecap: round; animation: npRing 900ms ease-out; }
  @keyframes npRing { from { stroke-dashoffset: 201.06; } to { stroke-dashoffset: 0; } }
  .np-ring-value { font-family: var(--font-serif); font-size: 30px; line-height: 1;
                   color: var(--primary-soft); }
  .np-ring-label { font-size: 11.5px; color: #AFC0AA; margin-top: 5px; }
  .np-ring-temp { font-size: 12px; color: #AFC0AA; margin: 12px 0 0; }
  .np-ring-temp b { color: var(--primary-soft) !important; }
  /* one dark feature card keeps the lime accent without glassmorphism */
  .np-feature-wrap .box { background: #12210F !important; border-color: #2B4A2E !important; }
  .np-feature-wrap .box .box-header { border-bottom-color: rgba(255,255,255,.12) !important; }
  .np-feature-wrap .box .box-title { color: #F2F6EF !important; }
  .np-feature-wrap .box .box-body, .np-feature-wrap .box .np-note { color: #D9E6D5 !important; }
  .np-feature-wrap .box b, .np-feature-wrap .box strong { color: var(--primary-soft) !important; }
  .np-feature-wrap .box .np-tag { background: var(--primary-soft); color: #112309; }
  .np-tag {
    display: inline-block; font-size: 11px; font-weight: 700; letter-spacing: .06em;
    text-transform: uppercase; color: var(--primary); background: var(--primary-tint);
    border-radius: 5px; padding: 2px 6px; margin-right: 8px; vertical-align: 1px;
  }

  /* content shell */
  .content-wrapper {
    margin: 14px 14px 14px 236px; border-radius: var(--radius-shell);
    box-shadow: 0 18px 50px rgba(24,45,35,.10), 0 1px 2px rgba(0,0,0,.04);
    overflow: hidden; background: #fff !important; position: relative;
  }
  /* thin progress line shown while Shiny recomputes a filter */
  .np-busy { position: absolute; top: 0; left: 0; height: 3px; width: 0;
             background: var(--primary-soft); z-index: 1200;
             transition: width 500ms ease, opacity 200ms ease; opacity: 0; }
  .np-busy.on { width: 100%; opacity: 1; }
  .content { padding: 22px 24px 30px; }
  /* FinPilot card grid: 16px gutters instead of Bootstrap's 30px */
  .content .row { margin-left: -8px; margin-right: -8px; }
  .content .row > div[class*=\"col-\"] { padding: 8px; }

  /* sidebar */
  .main-sidebar { width: 220px !important; background-color: #12210F !important;
                  border-right: 0 !important; padding-top: 0 !important; }
  .sidebar-menu > li > a {
    color: #C3CEBF !important; font-size: 13px; font-weight: 500;
    letter-spacing: -.1px; border-radius: 10px; margin: 2px 10px; padding: 0 11px;
    height: 44px; display: flex; align-items: center; gap: 9px;
    border: 1px solid transparent !important;
    transition: background 160ms ease, color 160ms ease, transform 160ms ease, box-shadow 160ms ease;
  }
  .sidebar-menu a > i { margin-right: 0 !important; }
  /* active = clean white pill with a hairline, green text/icon (reference) */
  .sidebar-menu > li.active > a {
    background: var(--primary-soft) !important; color: #112309 !important;
    border-color: var(--primary-soft) !important; font-weight: 600;
    box-shadow: 0 2px 8px rgba(0,0,0,.22);
    transform: translateX(2px);
  }
  .sidebar-menu > li:hover > a {
    background-color: rgba(255,255,255,.08) !important; color: #FFFFFF !important;
  }
  .sidebar-menu > li > a > i,
  .sidebar-menu > li > a > span .np-icon { color: currentColor; }
  /* section headers and separators, as in the reference sidebar */
  .sidebar-menu .np-menu-head {
    color: #8FA389 !important; font-size: 11.5px; font-weight: 600;
    letter-spacing: .01em; text-transform: none; margin: 14px 19px 3px;
    height: auto; padding: 0;
  }
  .sidebar-menu > li.np-menu-sep {
    height: 1px; margin: 11px 19px 2px; padding: 0;
    border-top: 1px solid rgba(255,255,255,.12); display: block;
  }

  /* cards */
  .box {
    border-radius: var(--radius-card); border: 1px solid var(--border);
    box-shadow: 0 1px 2px rgba(0,0,0,.04); background: #fff; border-top-width: 1px;
    border-top-color: var(--border) !important;
    transition: border-color 150ms ease, box-shadow 150ms ease;
  }
  .box:hover { border-color: #D6DBD8; }
  .box-header { padding: 16px 20px 10px; border-bottom: 1px solid #F3F5F3; }
  .box-title { font-size: 17px !important; font-weight: 600; color: var(--text-primary); }
  .box-body { padding: 20px 22px; }

  /* KPI cards */
  .small-box {
    border-radius: var(--radius-card); border: 1px solid var(--border);
    box-shadow: 0 1px 2px rgba(0,0,0,.04); background: #fff !important;
    color: var(--text-primary) !important;
  }
  .small-box > .inner { padding: 18px 20px; text-align: left !important; }
  /* The serif display number is the one signature element: it echoes the page
     title and deliberately makes the KPI row the second thing the eye lands on. */
  .small-box h3 { color: var(--text-primary); font-family: var(--font-serif) !important;
                  font-size: 40px; font-weight: 400; letter-spacing: -1.1px;
                  line-height: 1.05; margin: 2px 0 7px; }
  .small-box p { color: var(--text-secondary); font-size: 12px; font-weight: 500; margin: 0; }
  .small-box .icon, .small-box .icon-large { color: var(--primary-tint) !important; }
  .small-box .icon-large { right: 16px; top: 14px; font-size: 34px; opacity: .55; }
  /* long park names must wrap instead of being clipped by the narrow KPI card */
  .small-box h3 .np-kpi-name { display: block; white-space: normal; font-family: var(--font-serif) !important;
                               font-size: 22px; font-weight: 400; letter-spacing: -.3px;
                               line-height: 1.15; overflow-wrap: break-word; }
  .small-box > .small-box-footer { background: #F8FAF8; color: var(--primary); font-size: 12px; }

  /* controls */
  .btn { border-radius: var(--radius-chip); font-family: var(--font-sans); font-size: 12px; font-weight: 500; }
  .btn-primary, .btn-success { background: var(--primary) !important; border-color: var(--primary) !important; color: #fff !important; }
  .btn-default { background: #fff; border-color: var(--border); color: var(--text-primary); }
  .form-control, .selectize-input, .selectize-dropdown {
    border-radius: var(--radius-chip) !important; border-color: var(--border) !important;
    font-family: var(--font-sans) !important; font-size: 12px !important;
    color: var(--text-primary) !important; box-shadow: none !important;
  }
  .selectize-control.single .selectize-input { padding: 11px 10px; }
  .main-sidebar .selectize-control.single .selectize-input,
  .main-sidebar .selectize-dropdown { background: #1B2F1A !important;
    border-color: #33513A !important; color: #F2F6EF !important; }
  .main-sidebar .selectize-input input,
  .main-sidebar .selectize-input .item { color: #F2F6EF !important; }
  .main-sidebar .selectize-dropdown .option { color: #E4EEE0 !important; }
  .main-sidebar .selectize-dropdown .active { background: #2A4A2A !important; }
  .checkbox label, .radio label { font-size: 12px; color: var(--text-secondary); }

  /* filters: compact blocks with hairline separators */
  .np-filters { padding: 4px 14px 14px; }
  .np-filter-title { color: #AFC0AA; font-size: 11.5px; font-weight: 600;
                     letter-spacing: .01em; margin: 2px 5px 8px; }
  .np-filter-block { margin-bottom: 2px; }
  .np-filters .form-group { margin-bottom: 10px; }
  .np-filters label { color: #AFC0AA !important; font-size: 11.5px; font-weight: 600;
                      margin-bottom: 2px; text-transform: uppercase; letter-spacing: .5px; }
  /* breathing room between a filter label and the control below it */
  .np-filters label.control-label { display: block; margin-bottom: 10px !important; }
  .np-filters .checkbox label, .np-filters .radio label {
    color: #C3CEBF !important; font-size: 11.5px; text-transform: none; font-weight: 400;
  }
  .np-filters input[type=\"checkbox\"], .np-filters input[type=\"radio\"] {
    accent-color: var(--primary-soft) !important; width: 14px; height: 14px;
  }
  .np-filter-sep { border: 0 !important; border-top: 1px solid rgba(255,255,255,.12) !important;
                   margin: 12px 5px !important; }
  .np-months .shiny-options-group { display: grid; grid-template-columns: repeat(3, 1fr);
                                    gap: 5px 2px; }
  .np-region .shiny-options-group { display: grid; grid-template-columns: repeat(2, 1fr);
                                    gap: 5px 2px; }
  .np-region .shiny-options-group .checkbox:nth-child(5) {
    grid-column: 1 / -1; justify-self: center;
  }
  .np-filters .checkbox, .np-filters .radio { margin: 0 !important; }
  .np-reset .btn { width: 100%; margin: 0 !important; box-sizing: border-box;
                   background: transparent !important; border-color: #33513A !important;
                   color: #E4EEE0 !important;
                   min-height: 44px; padding-left: 4px; padding-right: 4px;
                   font-size: 11.5px; white-space: nowrap; }
  .np-filter-note { color: #AFC0AA; font-size: 11.5px; line-height: 1.5;
                    margin: 10px 5px 0; }
  .np-filters .irs { margin-top: 14px; }
  .np-filters .irs-line { background: #33513A !important; border-color: #33513A !important; }
  .np-filters .irs-bar, .np-filters .irs-bar-edge { background: var(--primary-soft) !important; border-color: var(--primary-soft) !important; }
  /* lift the selected-year bubbles above the track so they never collide with
     the min/max labels on the dark sidebar */
  .np-filters .irs-from, .np-filters .irs-to, .np-filters .irs-single {
    top: -20px !important; background: var(--primary-soft) !important; color: #112309 !important;
  }
  .np-filters .irs-min, .np-filters .irs-max { background: rgba(255,255,255,.08) !important; color: #AFC0AA !important; }
  .np-filters .irs-slider { background: var(--primary-soft) !important; border-color: #112309 !important; }

  /* shared pieces */
  .np-note { color: var(--text-secondary); font-size: 12.5px; margin: 9px 0 0; line-height: 1.6; }
  /* Overview problem statement: prose left, facts right, so the first card
     does not consume half a screen of vertical space. */
  .np-problem { display: grid; grid-template-columns: minmax(0, 1.6fr) minmax(220px, 1fr);
                gap: 22px; align-items: start; }
  .np-problem-side .np-cell { min-height: 56px; display: flex; flex-direction: column;
                              justify-content: center; }
  .np-problem-side > p { margin-top: 10px !important; }
  @media (max-width: 1100px) { .np-problem { grid-template-columns: 1fr; } }
  .np-guide {
    background: #F8FAF9; border: 1px solid var(--border);
    border-left: 3px solid var(--primary-soft); border-radius: 10px;
    padding: 11px 13px; margin: 10px 0 0;
  }
  .np-guide .gi {
    display: block; font-size: 11px; font-weight: 700; letter-spacing: .06em;
    text-transform: uppercase; color: var(--primary); margin-bottom: 4px;
  }
  .np-guide p { font-size: 12px; line-height: 1.62; color: var(--text-secondary); margin: 0 0 7px; }
  .np-guide p:last-child { margin-bottom: 0; }
  .np-guide b, .np-guide strong { color: var(--text-primary); }
  .np-guide ul { margin: 0 0 6px 15px; padding: 0; font-size: 12px; line-height: 1.6; color: var(--text-secondary); }
  .np-guide li { margin-bottom: 3px; }
  .np-guide--key { background: #F4FAF0; border-left-color: var(--primary); }
  .np-kv { display: grid; grid-template-columns: 138px 1fr; gap: 4px 10px; font-size: 11.5px; line-height: 1.55; }
  .np-kv dt { font-weight: 600; color: var(--text-primary); }
  .np-kv dd { margin: 0; color: var(--text-secondary); }
  .eqbox {
    font-family: Consolas, 'Courier New', monospace; font-size: 12px;
    background: var(--primary-tint); border-left: 4px solid var(--primary);
    padding: 12px 14px; border-radius: var(--radius-chip); overflow-x: auto;
    white-space: pre-wrap; line-height: 1.55; color: var(--text-primary);
  }
  .np-card { background: #fff; border: 1px solid var(--border); border-radius: 12px;
             padding: 12px 14px; margin-bottom: 10px; }
  .np-card .big { font-size: 24px; font-weight: 700; color: var(--text-primary); line-height: 1.15; }
  .np-card .lbl { font-size: 12px; color: var(--text-secondary); }
  .np-card .formula { font-family: Consolas, monospace; font-size: 12px; color: var(--text-secondary); margin-top: 4px; }
  .np-grid { display: grid; grid-template-columns: repeat(2, 1fr); gap: 9px; }
  .np-grid3 { display: grid; grid-template-columns: repeat(3, 1fr); gap: 9px; }
  .np-grid2 { display: grid; grid-template-columns: repeat(2, 1fr); gap: 7px; }
  .np-profile-panel { max-height: 430px; overflow-y: auto; padding-right: 3px; }
  .np-photo { width: 100%; height: 145px; object-fit: cover; border-radius: 10px; background: var(--bg-muted); display: block; }
  .np-desc { font-size: 12px; line-height: 1.5; color: var(--text-secondary); margin: 8px 0 6px; }
  .np-credit { font-size: 11.5px; line-height: 1.35; color: var(--text-secondary); margin: 0 0 8px; }
  .np-spark { margin-top: 6px; }
  .np-cell { background: var(--bg-muted); border-radius: var(--radius-badge); padding: 8px 10px; }
  .np-cell span { display: block; font-size: 12px; color: var(--text-secondary); }
  .np-cell b { font-size: 15px; color: var(--text-primary); }
  .np-progress { height: 6px; border-radius: 99px; background: var(--bg-muted); overflow: hidden; margin: 10px 0 4px; }
  .np-progress-fill { height: 100%; border-radius: 99px; background: var(--primary); transition: width 600ms ease-out; }
  .np-dot { display: inline-block; width: 10px; height: 10px; border-radius: 50%; margin-right: 5px; }
  .badge-np { display: inline-block; padding: 3px 9px; border-radius: var(--radius-badge); font-size: 12px; font-weight: 600; }
  .badge-ok { background: var(--positive-bg); color: var(--positive); }
  .badge-partial { background: var(--primary-tint); color: var(--primary); }
  .badge-no { background: var(--bg-muted); color: var(--text-secondary); }
  .badge-info { background: var(--primary-tint); color: var(--text-primary); }
  .np-hyp { font-size: 12px; color: var(--text-secondary); }
  .np-idea { border-left: 4px solid var(--primary); background: #fff; padding: 10px 12px; border-radius: 10px; margin-bottom: 9px; }
  .np-idea h5 { margin: 0 0 4px; font-weight: 600; color: var(--text-primary); font-size: 14px; }
  .np-idea p { margin: 0 0 4px; font-size: 12.5px; color: var(--text-secondary); }
  .np-idea .meta { font-size: 11.5px; color: var(--text-secondary); }
  .navbar .form-group { margin-bottom: 0 !important; }
  .np-lang { padding: 8px 6px 0 0; }
  .np-lang .selectize-control, .np-lang select { min-width: 158px; }
  .dataTables_wrapper { font-size: 12px; font-family: var(--font-sans); }
  table.dataTable thead th { background: var(--primary-tint); color: var(--text-primary); font-weight: 600; }
  table.dataTable tbody td { border-top: 1px solid var(--border); vertical-align: top; line-height: 1.45; }
  pre.np-log { max-height: 420px; overflow: auto; font-size: 11.5px;
               background: #F8FAF8; border: 1px solid var(--border); border-radius: 10px; padding: 10px; }
  .leaflet-popup-content-wrapper { border-radius: 12px; box-shadow: 0 4px 16px rgba(17,35,9,.12); font-family: var(--font-sans); }
  .leaflet-popup-content { font-size: 12px; line-height: 1.5; }
  .leaflet-container a.leaflet-popup-close-button { color: var(--primary); }
  /* icon-only rail when collapsed */
  body.sidebar-collapse .main-sidebar { width: 64px !important; }
  body.sidebar-collapse .content-wrapper { margin-left: 80px !important; }
  body.sidebar-collapse .main-header .logo { width: 64px !important; }
  body.sidebar-collapse .np-brand-card {
    width: 44px !important; margin: 10px auto 8px !important;
    padding: 0 !important; justify-content: center;
  }
  body.sidebar-collapse .np-brand-text { display: none !important; }
  body.sidebar-collapse .np-brand { width: auto; }
  body.sidebar-collapse .sidebar-menu > li > a > span,
  body.sidebar-collapse .sidebar-menu > li > .treeview-menu,
  body.sidebar-collapse .sidebar-menu > li.header,
  body.sidebar-collapse .np-filters,
  body.sidebar-collapse .np-side-lang { display: none !important; }
  body.sidebar-collapse .sidebar-menu > li.np-menu-head,
  body.sidebar-collapse .sidebar-menu > li.np-menu-sep { display: none !important; }
  body.sidebar-collapse .sidebar-menu > li > a {
    justify-content: center !important; padding: 0 !important; margin: 4px 8px !important;
    height: 42px !important; border-radius: 14px !important;
    background: rgba(255,255,255,.07) !important; color: #C3CEBF !important;
  }
  body.sidebar-collapse .sidebar-menu > li.active > a {
    background: var(--primary-soft) !important; color: #112309 !important;
  }
  body.sidebar-collapse .sidebar-menu > li > a .np-icon { color: currentColor; }

  /* collapse arrow is fixed to the viewport so it survives collapsing
     (and the mobile off-canvas state) instead of moving with the sidebar */
  .np-side-toggle {
    position: fixed; top: 12px; left: 198px; z-index: 2000;
    width: 44px; height: 44px; padding: 0; border-radius: 50%;
    background: #1B2F1A; border: 1px solid #33513A;
    box-shadow: 0 1px 4px rgba(0,0,0,.25); cursor: pointer;
    display: flex; align-items: center; justify-content: center;
    transition: left 200ms ease, background 180ms ease;
  }
  body.sidebar-collapse .np-side-toggle { left: 42px; }
  .np-side-toggle:hover { background: #2A4A2A; }
  .np-side-arrow::before {
    content: '\\2039'; font-family: var(--font-sans); font-size: 15px;
    font-weight: 700; color: var(--primary-soft); line-height: 1;
  }
  body.sidebar-collapse .np-side-arrow::before { content: '\\203A'; }

  /* language menu replaces the old search box */
  .np-side-lang { padding: 4px 12px 8px; }
  .np-side-lang-label {
    display: block; color: #AFC0AA; font-size: 11.5px; font-weight: 600;
    letter-spacing: .08em; text-transform: uppercase; margin-bottom: 4px;
  }
  .np-side-lang .selectize-control, .np-side-lang select { width: 100% !important; min-width: 0 !important; }
  .np-icon-wrap { display: inline-flex; align-items: center; justify-content: center;
                  width: 16px; height: 16px; }
  .np-icon { width: 16px; height: 16px; flex: 0 0 16px;
             fill: none; stroke: currentColor; stroke-width: 1.7;
             stroke-linecap: round; stroke-linejoin: round; }

  @media (max-width: 820px) {
    /* below tablet the sidebar becomes an overlay drawer: it slides in from
       the left, dims the page behind it, and closes on a tap outside */
    .main-sidebar {
      width: 240px !important; z-index: 900;
      left: 0 !important; /* AdminLTE parks it at -230px on small screens */
      transform: translateX(-100%); transition: transform 200ms ease;
    }
    body.sidebar-open .main-sidebar { transform: none; }
    .np-veil { display: none; }
    body.sidebar-open .np-veil {
      display: block; position: fixed; inset: 0; z-index: 850;
      background: rgba(17,35,9,.32);
    }
    .content-wrapper,
    body.sidebar-collapse .content-wrapper { margin: 8px !important; border-radius: 18px; }
    .np-side-toggle { left: 4px !important; top: 12px !important; }
    body.sidebar-open .np-side-toggle { left: 196px !important; }
    /* keep the KPI row as a 2x2 block on phones: four stacked cards push the
       first chart below the fold and make the page feel longer than it is */
    .np-kpi-row { display: grid !important; grid-template-columns: 1fr 1fr;
                  gap: 10px; margin-left: 0 !important; margin-right: 0 !important; }
    /* Bootstrap's clearfix pseudo-elements would occupy the first grid cell */
    .np-kpi-row::before, .np-kpi-row::after { display: none !important; }
    .np-kpi-row > div[class*=\"col-\"] { width: auto !important; float: none;
                                       padding: 0 !important; }
    .small-box h3 { font-size: 30px; }
    .small-box h3 .np-kpi-name { font-size: 18px; }
    /* the watermark icon sits under long numbers in a half-width card */
    .small-box .icon-large { display: none !important; }
    .np-page-title h1 { font-size: 24px; }
  }
")

np_js <- HTML("
  function npApplyLang(lang) {
    var sel = lang || document.documentElement.getAttribute('data-lang') || 'en';
    document.documentElement.setAttribute('data-lang', sel);
    document.querySelectorAll('.i18n').forEach(function (el) {
      var t = el.getAttribute('data-' + sel);
      if (t !== null && el.textContent !== t) el.textContent = t;
    });
    document.title = sel === 'id'
      ? 'Taman Nasional AS - Dasbor Akses'
      : 'U.S. National Parks - Access Dashboard';
  }
  $(document).on('shiny:inputchanged', function (e) {
    if (e.name === 'lang') npApplyLang(e.value);
  });

  // Overlay used by the mobile drawer. Created on demand so the handler below
  // never depends on the sidebar being in the DOM yet.
  function npEnsureVeil() {
    if (document.querySelector('.np-veil')) return;
    var veil = document.createElement('div');
    veil.className = 'np-veil';
    veil.addEventListener('click', function () {
      document.body.classList.remove('sidebar-open');
    });
    document.body.appendChild(veil);
  }

  // Screen-reader structure without touching Shiny's generated markup:
  // the content region becomes main, card titles become level-2 headings,
  // and the hidden selects behind selectize receive a readable name.
  function npSemantics() {
    var main = document.querySelector('.content');
    if (main && main.getAttribute('role') !== 'main') main.setAttribute('role', 'main');
    document.querySelectorAll('.box-title').forEach(function (el) {
      if (!el.hasAttribute('role')) {
        el.setAttribute('role', 'heading');
        el.setAttribute('aria-level', '2');
      }
    });
    document.querySelectorAll('select.shiny-input-select').forEach(function (s) {
      var lab = document.querySelector('label[for=' + s.id + ']');
      var name = lab ? lab.textContent.trim() : s.id.replace(/_/g, ' ');
      if (!s.getAttribute('aria-label')) s.setAttribute('aria-label', name);
      var input = s.parentNode && s.parentNode.querySelector
        ? s.parentNode.querySelector('.selectize-input') : null;
      if (input && !input.getAttribute('aria-label')) input.setAttribute('aria-label', name);
    });
  }

  // Replay the small rise animation only when a KPI value actually changes.
  // Shiny replaces the whole valueBox, so this runs from the same observer.
  function npAnimateKpi() {
    document.querySelectorAll('.small-box h3').forEach(function (el, i) {
      var key = i + ':' + el.textContent.trim();
      if (el.getAttribute('data-np-anim') !== key) {
        el.setAttribute('data-np-anim', key);
        el.classList.remove('np-count');
        void el.offsetWidth;
        el.classList.add('np-count');
      }
    });
  }

  // Thin line at the top of the panel while Shiny recomputes a filter.
  function npBusyBar() {
    if (document.querySelector('.np-busy')) return;
    var host = document.querySelector('.content-wrapper');
    if (!host) return;
    var bar = document.createElement('div');
    bar.className = 'np-busy';
    host.appendChild(bar);
    $(document).on('shiny:busy', function () { bar.classList.add('on'); });
    $(document).on('shiny:idle', function () { bar.classList.remove('on'); });
  }

  // Delegated click: works whether the toggle is rendered before or after
  // this script runs, and survives Shiny re-rendering the sidebar.
  document.addEventListener('click', function (e) {
    var btn = e.target && e.target.closest ? e.target.closest('.np-side-toggle') : null;
    if (!btn) return;
    if (window.matchMedia('(max-width: 820px)').matches) {
      npEnsureVeil();
      document.body.classList.toggle('sidebar-open');
    } else {
      document.body.classList.toggle('sidebar-collapse');
    }
  });

  document.addEventListener('DOMContentLoaded', function () {
    npApplyLang('en');
    document.querySelectorAll('.sidebar-menu a').forEach(function (a) {
      a.setAttribute('title', a.innerText.trim());
    });
    npEnsureVeil();
    npSemantics();
    npBusyBar();
    npAnimateKpi();
    new MutationObserver(function () { npApplyLang(); npSemantics(); npAnimateKpi(); })
      .observe(document.body, { childList: true, subtree: true });
  });
")

sidebar_filters <- function() {
  div(class = "np-filters",
    tags$div(class = "np-filter-title", tr("filter.title")),

    tags$div(class = "np-filter-block",
      selectInput("focus_park", txt("Focus on one park", "Fokus pada satu taman"),
                  choices = c("All parks" = "all", PARK_CHOICES), selected = "all",
                  width = "100%")),
    tags$hr(class = "np-filter-sep"),

    tags$div(class = "np-filter-block",
      sliderInput("years", tr("filter.years"), min = min(YEARS), max = max(YEARS),
                  value = range(YEARS), step = 1, sep = "")),
    tags$hr(class = "np-filter-sep"),

    tags$div(class = "np-filter-block np-months",
      checkboxGroupInput("months", tr("filter.months"),
                         choices = setNames(1:12, month.abb),
                         selected = 1:12, inline = FALSE)),
    tags$hr(class = "np-filter-sep"),

    tags$div(class = "np-filter-block np-region",
      checkboxGroupInput("region", tr("filter.region"),
                         choices = REGIONS, selected = REGIONS, inline = FALSE)),
    tags$hr(class = "np-filter-sep"),

    tags$div(class = "np-filter-block",
      radioButtons("ptype", tr("filter.type"),
                   choices = setNames(c("all", "urban", "remote"),
                                      c(L("filter.all"), L("filter.urban"), L("filter.remote"))),
                   selected = "all")),
    tags$hr(class = "np-filter-sep"),

    tags$div(class = "np-filter-block",
      checkboxInput("unesco_only", tr("filter.unesco"), FALSE)),
    tags$hr(class = "np-filter-sep"),

    tags$div(class = "np-filter-block np-reset",
      actionButton("reset_filters", tr("filter.reset"), icon = icon("rotate-left"),
                   class = "btn-default btn-sm")),
    tags$p(class = "np-filter-note", tr("filter.note"))
  )
}

# Thin outline icon set for the sidebar, mirroring the reference's 16px icons.
np_icon_sprite <- HTML("
<svg width='0' height='0' style='position:absolute' aria-hidden='true'>
  <symbol id='np-grid' viewBox='0 0 24 24'><rect x='3' y='3' width='7' height='7' rx='1.6'/><rect x='14' y='3' width='7' height='7' rx='1.6'/><rect x='3' y='14' width='7' height='7' rx='1.6'/><rect x='14' y='14' width='7' height='7' rx='1.6'/></symbol>
  <symbol id='np-map' viewBox='0 0 24 24'><path d='M12 21s7-6.2 7-12a7 7 0 1 0-14 0c0 5.8 7 12 7 12z'/><circle cx='12' cy='9' r='2.4'/></symbol>
  <symbol id='np-cloud' viewBox='0 0 24 24'><path d='M7 18h10a4 4 0 0 0 .6-8A6 6 0 0 0 6 11a3.5 3.5 0 0 0 1 7z'/><path d='M9 14h6'/></symbol>
  <symbol id='np-trend' viewBox='0 0 24 24'><path d='M3 17l6-6 4 4 7-8'/><path d='M16 7h4v4'/></symbol>
  <symbol id='np-virus' viewBox='0 0 24 24'><circle cx='12' cy='12' r='5'/><path d='M12 3v3M12 18v3M3 12h3M18 12h3M6 6l2 2M16 16l2 2M18 6l-2 2M8 16l-2 2'/></symbol>
  <symbol id='np-chart' viewBox='0 0 24 24'><path d='M4 20V11M10 20V5M16 20v-8M22 20H2'/></symbol>
  <symbol id='np-coins' viewBox='0 0 24 24'><ellipse cx='9' cy='7' rx='6' ry='3'/><path d='M3 7v5c0 1.7 2.7 3 6 3s6-1.3 6-3V7'/><path d='M9 15v2c0 1.7 2.7 3 6 3s6-1.3 6-3v-5c0-1.2-1.3-2.2-3.2-2.7'/></symbol>
  <symbol id='np-bulb' viewBox='0 0 24 24'><path d='M9 18h6M10 21h4'/><path d='M8 14a6 6 0 1 1 8 0l-1 3H9z'/></symbol>
  <symbol id='np-info' viewBox='0 0 24 24'><circle cx='12' cy='12' r='9'/><path d='M12 11v6M12 7.5h.01'/></symbol>
  <symbol id='np-search' viewBox='0 0 24 24'><circle cx='11' cy='11' r='7'/><path d='m20 20-4-4'/></symbol>
  <symbol id='np-tag' viewBox='0 0 24 24'><path d='M20 12 12 20 4 12V4h8z'/><circle cx='8.5' cy='8.5' r='1.2'/></symbol>
</svg>
")

ui <- dashboardPage(
  skin = "green",
  title = "U.S. National Parks Access Dashboard",
  dashboardHeader(title = "", titleWidth = 220),
  dashboardSidebar(
    width = 220,
    div(class = "np-brand-card",
        tags$div(class = "np-brand",
                 tags$span(class = "np-brand-mark", "NP"),
                 tags$span(class = "np-brand-text", "U.S. National Parks"))),
    div(class = "np-side-lang",
        tags$span(class = "i18n np-side-lang-label", `data-en` = "Language",
                  `data-id` = "Bahasa", "Language"),
        selectInput("lang", NULL,
                    choices = c("English" = "en", "Bahasa Indonesia" = "id"),
                    selected = "en", width = "100%")),
    sidebarMenu(
      id = "menu",
      tags$li(class = "np-menu-head", txt("Main Menu", "Menu Utama")),
      menuItem(tr("menu.overview"), tabName = "overview", icon = nav_icon("grid")),
      menuItem(tr("menu.map"),      tabName = "map",      icon = nav_icon("map")),
      menuItem(tr("menu.climate"),  tabName = "climate",  icon = nav_icon("cloud")),
      menuItem(tr("menu.economy"),  tabName = "economy",  icon = nav_icon("trend")),
      menuItem(tr("menu.covid"),    tabName = "covid",    icon = nav_icon("virus")),
      menuItem(tr("menu.reg1"),     tabName = "reg1",     icon = nav_icon("chart")),
      menuItem(tr("menu.reg2"),     tabName = "reg2",     icon = nav_icon("coins")),
      tags$li(class = "np-menu-sep"),
      tags$li(class = "np-menu-head", txt("Recommendation", "Rekomendasi")),
      menuItem(tr("menu.finder"),   tabName = "finder",   icon = nav_icon("search")),
      menuItem(tr("menu.business"), tabName = "business", icon = nav_icon("tag")),
      tags$li(class = "np-menu-sep"),
      tags$li(class = "np-menu-head", txt("Reference", "Referensi")),
      menuItem(tr("menu.about"),    tabName = "about",    icon = nav_icon("info"))
    ),
    sidebar_filters()
  ),
  dashboardBody(
    tags$button(type = "button", class = "np-side-toggle", title = "Toggle sidebar",
                `aria-label` = "Toggle sidebar",
                tags$span(class = "np-side-arrow")),
    tags$head(
      np_icon_sprite,
      tags$link(rel = "stylesheet",
                href = "https://fonts.googleapis.com/css2?family=Instrument+Serif:ital@0;1&family=Inter:wght@400;500;600;700&family=Poppins:wght@500;600;700&display=swap"),
      tags$style(np_css), tags$script(np_js)
    ),
    tabItems(

      # ------------------------------------------------------------------ 1
      tabItem(tabName = "overview",
        uiOutput("ov_hero"),
        fluidRow(class = "np-kpi-row",
          valueBoxOutput("ov_kpi_total", 3),
          valueBoxOutput("ov_kpi_avg", 3),
          valueBoxOutput("ov_kpi_busy", 3),
          valueBoxOutput("ov_kpi_change", 3)
        ),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("The problem, and what this dashboard studies",
                          "Masalahnya, dan apa yang diteliti dasbor ini"),
              uiOutput("ov_problem"))
        ),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Monthly visits, 2016-2025", "Kunjungan bulanan, 2016-2025"),
              plotlyOutput("ov_trend", height = 300),
              tags$p(class = "np-note",
                     txt("The shaded band marks the pandemic months (March 2020 - December 2021).",
                         "Pita berwarna menandai bulan pandemi (Maret 2020 - Desember 2021).")))
        ),
        fluidRow(
          box(width = 7, status = "primary",
              title = txt("Visits per year", "Kunjungan per tahun"),
              plotlyOutput("ov_year", height = 300)),
          tags$div(class = "np-feature-wrap",
            box(width = 5, status = "success",
                title = tagList(tags$span(class = "np-tag", txt("Insight", "Intisari")),
                                txt("Main finding", "Temuan utama")),
                uiOutput("ov_finding"))
          )
        ),
        fluidRow(
          box(width = 12, status = "info",
              title = txt("How to use this dashboard", "Cara memakai dasbor ini"),
              uiOutput("ov_intro"))
        )
      ),

      # ------------------------------------------------------------------ 2
      tabItem(tabName = "map",
        tags$div(class = "np-page-title",
          tags$h1(txt("Map & Parks", "Peta & Taman")),
          tags$p(txt("Where the 63 parks are, how crowded each one is, and what a single park looks like up close",
                     "Di mana 63 taman itu, seberapa ramai masing-masing, dan seperti apa satu taman bila dilihat dari dekat"))),
        fluidRow(
          box(width = 8, status = "primary",
              title = txt("Where the parks are, and how busy they are",
                          "Di mana taman-tamannya, dan seberapa ramai"),
              leafletOutput("mp_map", height = 430),
              tags$p(class = "np-note",
                     txt("Bubble size is proportional to total visits 2016-2025. Click a bubble to load that park's profile on the right.",
                         "Ukuran gelembung sebanding dengan total kunjungan 2016-2025. Klik gelembung untuk memuat profil taman di sebelah kanan."))),
          box(width = 4, status = "success",
              title = txt("Park profile", "Profil taman"),
              selectInput("mp_pick", txt("Choose a park", "Pilih taman"),
                          choices = PARK_CHOICES, selected = "great_smoky_mountains",
                          width = "100%"),
              uiOutput("mp_profile"))
        ),
        uiOutput("mp_rank_row"),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Park profile table", "Tabel profil taman"),
              DTOutput("mp_table"))
        )
      ),

      # ------------------------------------------------------------------ 3
      tabItem(tabName = "climate",
        tags$div(class = "np-page-title",
          tags$h1(txt("Climate & Season", "Iklim & Musim")),
          tags$p(txt("Weather is the strongest force behind when people show up: temperature has a comfortable ceiling, rain barely matters",
                     "Cuaca adalah kekuatan terkuat di balik kapan orang datang: suhu punya batas nyaman, hujan hampir tidak berpengaruh"))),
        fluidRow(
          box(width = 7, status = "primary",
              title = txt("Seasonal pattern: average visits by month and year",
                          "Pola musiman: rata-rata kunjungan per bulan dan tahun"),
              plotlyOutput("cl_heat", height = 310),
              tags$p(class = "np-note",
                     txt("Rows are years, columns are months, colour is average visits per park in your filter. Read a row to compare months; read a column to see whether that year was busier than the one before.",
                         "Baris adalah tahun, kolom adalah bulan, warna adalah rata-rata kunjungan per taman pada filter Anda. Baca satu baris untuk membandingkan bulan; baca satu kolom untuk melihat apakah tahun itu lebih ramai dari tahun sebelumnya."))),
          column(5, uiOutput("cl_season_box"))
        ),
        fluidRow(
          box(width = 6, status = "success",
              title = txt("Temperature vs visits", "Suhu vs kunjungan"),
              plotlyOutput("cl_temp", height = 300),
              tags$p(class = "np-note",
                     txt("Each dot is one park-month. The solid line is a simple fit through every dot in your filter. It slopes up, flattens, and turns down at the hottest temperatures - the comfortable ceiling of a park visit.",
                         "Setiap titik adalah satu taman-bulan. Garis padat adalah kecocokan sederhana melalui semua titik pada filter Anda. Garisnya naik, mendatar, lalu menurun pada suhu terpanas - itulah batas nyaman sebuah kunjungan taman."))),
          box(width = 6, status = "success",
              title = txt("Precipitation vs visits", "Curah hujan vs kunjungan"),
              plotlyOutput("cl_precip", height = 300),
              tags$p(class = "np-note",
                     txt("Each dot is one park-month, so the cloud is wide: a wet month in the desert is not the same as a wet month in a rainforest. The line is almost flat, which means rain alone explains very little.",
                         "Setiap titik adalah satu taman-bulan, sehingga sebarannya lebar: bulan basah di gurun tidak sama dengan bulan basah di hutan hujan. Garisnya hampir datar, artinya hujan saja menjelaskan sangat sedikit.")))
        ),
        fluidRow(
          box(width = 12, status = "success",
              title = tagList(tags$span(class = "np-tag", txt("Insight", "Intisari")),
                              txt("What this means for a visit", "Apa artinya untuk sebuah kunjungan")),
              uiOutput("cl_advice"))
        ),
        fluidRow(
          box(width = 12, status = "info",
              title = txt("Reading the climate page", "Membaca halaman iklim"),
              uiOutput("cl_note"))
        )
      ),

      # ------------------------------------------------------------------ 4
      tabItem(tabName = "economy",
        tags$div(class = "np-page-title",
          tags$h1(txt("Economy & Access", "Ekonomi & Akses")),
          tags$p(txt("Gas prices, unemployment, sentiment and income, checked against the visits curve - plus the fee-free days meant to pull people in",
                     "Harga bensin, pengangguran, sentimen dan pendapatan, diuji terhadap kurva kunjungan - ditambah hari bebas biaya yang dimaksudkan menarik orang datang"))),
        fluidRow(
          box(width = 8, status = "primary",
              title = txt("Visits and the national economy", "Kunjungan dan ekonomi nasional"),
              checkboxGroupInput("ec_series", NULL, inline = TRUE,
                choices = setNames(c("gas", "unemp", "sent", "income"),
                                   c(L("ec.gas"), L("ec.unemp"), L("ec.sent"), L("ec.income"))),
                selected = c("gas", "unemp")),
              plotlyOutput("ec_index", height = 330),
              tags$p(class = "np-note",
                     txt("Every line starts at 100 in the first month of the selected range, so the chart compares direction, not level. The black line is visits in the parks you selected; the dotted lines are the national series you ticked. When visits swing without the dotted lines, the national economy is not the main driver.",
                         "Setiap garis mulai dari 100 pada bulan pertama rentang terpilih, sehingga grafik membandingkan arah, bukan level. Garis hitam adalah kunjungan pada taman yang Anda pilih; garis putus-putus adalah seri nasional yang Anda centang. Jika kunjungan berayun tanpa garis putus-putus, ekonomi nasional bukan pendorong utamanya."))),
          box(width = 4, status = "success",
              title = txt("Fee-free months", "Bulan bebas biaya"),
              plotlyOutput("ec_free", height = 300),
              uiOutput("ec_free_note"))
        ),
        fluidRow(
          box(width = 7, status = "primary",
              title = txt("Correlation matrix", "Matriks korelasi"),
              plotlyOutput("ec_corr", height = 390),
              tags$p(class = "np-note",
                     txt("Each cell is the correlation between two series over the selected months: +1 means they move together, -1 means they move in opposite directions, 0 means no straight-line link. Darker green is a stronger link. Correlation is not causation.",
                         "Setiap sel adalah korelasi antara dua seri pada bulan terpilih: +1 berarti bergerak bersama, -1 berarti berlawanan, 0 berarti tidak ada hubungan garis lurus. Hijau lebih gelap berarti hubungan lebih kuat. Korelasi bukan sebab-akibat."))),
          box(width = 5, status = "info",
              title = txt("Entrance fees", "Biaya masuk"),
              plotlyOutput("ec_fee", height = 210),
              tags$p(class = "np-note",
                     txt("Only 63 park-level snapshots exist, with no year dimension, so fees cannot enter a monthly regression. They are described here and absorbed by park fixed effects in Model 1.",
                         "Hanya ada 63 potret biaya per taman tanpa dimensi tahun, sehingga biaya tidak bisa masuk regresi bulanan. Biaya dijelaskan di sini dan diserap oleh efek tetap taman pada Model 1.")))
        ),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Macro series used in the model", "Seri makro yang dipakai model"),
              uiOutput("ec_macro_note"),
              DTOutput("ec_table"))
        )
      ),

      # ------------------------------------------------------------------ 5
      tabItem(tabName = "covid",
        tags$div(class = "np-page-title",
          tags$h1(txt("COVID-19", "COVID-19")),
          tags$p(txt("The shutdown, the rebound, and which kinds of parks came back fastest - the shock that shows how fragile access really is",
                     "Penutupan, pemulihan, dan jenis taman mana yang paling cepat kembali - guncangan yang menunjukkan betapa rapuhnya akses"))),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Average visits across parks, March 2020 marked",
                          "Rata-rata kunjungan seluruh taman, Maret 2020 ditandai"),
              plotlyOutput("cv_curve", height = 300),
              uiOutput("cv_curve_note"))
        ),
        fluidRow(
          box(width = 7, status = "primary",
              title = txt("Visits as % of the same month in 2019",
                          "Kunjungan sebagai % bulan yang sama 2019"),
              plotlyOutput("cv_heat", height = 300),
              uiOutput("cv_heat_note")),
          box(width = 5, status = "success",
              title = txt("Recovery by park type", "Pemulihan menurut jenis taman"),
              plotlyOutput("cv_type", height = 300),
              uiOutput("cv_type_note"))
        ),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Lowest month and months to recovery, per park",
                          "Bulan terendah dan bulan sampai pulih, per taman"),
              uiOutput("cv_table_note"),
              DTOutput("cv_table"))
        )
      ),

      # ------------------------------------------------------------------ 6
      tabItem(tabName = "reg1",
        tags$div(class = "np-page-title",
          tags$h1(txt("Determinants (Model 1)", "Determinan (Model 1)")),
          tags$p(txt("Two-way fixed effects on 7,560 park-months: what moves visits inside a park, once the park and the year are held constant",
                     "Efek tetap dua arah pada 7.560 taman-bulan: apa yang menggerakkan kunjungan di dalam satu taman, setelah taman dan tahun ditahan konstan"))),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Model 1: what determines monthly visits?",
                          "Model 1: apa yang menentukan kunjungan bulanan?"),
              uiOutput("r1_header"))
        ),
        fluidRow(
          box(width = 12, status = "info",
              title = txt("How to read the equation", "Cara membaca rumusnya"),
              uiOutput("r1_eq_guide"))
        ),
        fluidRow(
          box(width = 7, status = "primary",
              title = txt("Coefficient table, with a plain-language reading",
                          "Tabel koefisien, dengan cara membacanya"),
              checkboxInput("r1_show_month",
                            txt("Show month dummies", "Tampilkan dummy bulan"), FALSE),
              uiOutput("r1_coef_guide"),
              DTOutput("r1_coef_table"))
        ),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Coefficients with 95% confidence interval",
                          "Koefisien dengan selang kepercayaan 95%"),
              plotlyOutput("r1_coef_plot", height = 390),
              uiOutput("r1_ci_guide"))
        ),
        fluidRow(
          box(width = 5, status = "success",
              title = txt("Which block explains the variation?",
                          "Kelompok mana yang menjelaskan variasi?"),
              plotlyOutput("r1_contrib", height = 260),
              uiOutput("r1_contrib_guide")),
          box(width = 7, status = "success",
              title = txt("How to read the numbers (worked calculation)",
                          "Cara membaca angkanya (perhitungan)"),
              uiOutput("r1_worked_note"),
              uiOutput("r1_worked"))
        ),
        fluidRow(
          box(width = 12, status = "warning",
              title = txt("Why the pandemic months are excluded",
                          "Mengapa bulan pandemi dikeluarkan"),
              uiOutput("r1_sensitivity"))
        ),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Hypotheses H1-H9 against the estimates",
                          "Hipotesis H1-H9 terhadap hasil estimasi"),
              uiOutput("r1_hyp_note"),
              DTOutput("r1_hyp"))
        ),
        fluidRow(
          box(width = 6, status = "info",
              title = txt("Model selection and specification tests",
                          "Uji pemilihan model dan spesifikasi"),
              uiOutput("r1_tests_note"),
              DTOutput("r1_tests")),
          box(width = 6, status = "info",
              title = txt("Multicollinearity (VIF)", "Multikolinearitas (VIF)"),
              DTOutput("r1_vif"),
              tags$p(class = "np-note",
                     txt("VIF above 10 is the usual warning threshold. All values are below it, so the four economic variables are not redundant within a park.",
                         "VIF di atas 10 adalah ambang peringatan biasa. Semua nilai di bawahnya, sehingga keempat variabel ekonomi tidak berlebihan di dalam satu taman.")))
        ),
        fluidRow(
          box(width = 12, status = "success",
              title = tagList(tags$span(class = "np-tag", txt("Insight", "Intisari")),
                              txt("What Model 1 concludes", "Kesimpulan Model 1")),
              uiOutput("r1_takeaway"))
        )
      ),

      # ------------------------------------------------------------------ 7
      tabItem(tabName = "reg2",
        tags$div(class = "np-page-title",
          tags$h1(txt("Economic Value (Model 2)", "Nilai Ekonomi (Model 2)")),
          tags$p(txt("How much real spending a park's visits support, and whether that value per visit falls as a park gets busier",
                     "Berapa belanja riil yang ditopang kunjungan sebuah taman, dan apakah nilai per kunjungan turun ketika taman makin ramai"))),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Model 2: what is a visit worth to the local economy?",
                          "Model 2: berapa nilai kunjungan bagi ekonomi lokal?"),
              uiOutput("r2_header"))
        ),
        fluidRow(
          box(width = 6, status = "primary",
              title = txt("Coefficient", "Koefisien"),
              uiOutput("r2_coef_note"),
              DTOutput("r2_coef_table")),
          box(width = 6, status = "success",
              title = txt("Worked calculation", "Perhitungan"),
              uiOutput("r2_worked_note"),
              uiOutput("r2_worked"))
        ),
        fluidRow(
          box(width = 7, status = "primary",
              title = txt("Log visits vs log real spending, 2016-2024",
                          "Log kunjungan vs log belanja riil, 2016-2024"),
              plotlyOutput("r2_scatter", height = 300),
              uiOutput("r2_scatter_note")),
          box(width = 5, status = "primary",
              title = txt("Spending per visit by park", "Belanja per kunjungan menurut taman"),
              plotlyOutput("r2_pervisit", height = 300),
              uiOutput("r2_pervisit_note"))
        ),
        fluidRow(
          box(width = 7, status = "primary",
              title = txt("Real visitor spending and supported jobs",
                          "Belanja wisatawan riil dan lapangan kerja"),
              plotlyOutput("r2_trend", height = 300),
              uiOutput("r2_trend_note")),
          box(width = 5, status = "info",
              title = txt("Economic value ranking", "Peringkat nilai ekonomi"),
              uiOutput("r2_rank_note"),
              DTOutput("r2_rank"))
        ),
        fluidRow(
          box(width = 12, status = "success",
              title = tagList(tags$span(class = "np-tag", txt("Insight", "Intisari")),
                              txt("What Model 2 concludes", "Kesimpulan Model 2")),
              uiOutput("r2_takeaway"))
        )
      ),

      # ------------------------------------------------------------------ 8
      tabItem(tabName = "finder",
        tags$div(class = "np-page-title",
          tags$h1(txt("Park Finder", "Pencari Taman")),
          tags$p(txt("Weight what you care about - quiet, weather, cost, distance - and the parks re-rank in front of you",
                     "Beri bobot pada hal yang Anda pedulikan - ketenangan, cuaca, biaya, jarak - dan taman akan berperingkat ulang di depan Anda"))),
        fluidRow(
          box(width = 12, status = "info",
              title = txt("Which park fits what you want?", "Taman mana yang cocok dengan keinginan Anda?"),
              uiOutput("pf_intro"))
        ),
        fluidRow(
          box(width = 4, status = "primary",
              title = txt("How much does each factor matter?", "Seberapa penting tiap faktor?"),
              actionButton("pf_reset", txt("Reset weights", "Atur ulang bobot"),
                           icon = icon("rotate-left"), class = "btn-default btn-sm"),
              tags$div(style = "height:8px;"),
              sliderInput("pf_w_quiet",   txt("Low crowding", "Tidak ramai"), 0, 5, 3, 1),
              sliderInput("pf_w_weather", txt("Comfortable temperature", "Suhu nyaman"), 0, 5, 3, 1),
              sliderInput("pf_w_dry",     txt("Low rainfall", "Curah hujan rendah"), 0, 5, 2, 1),
              sliderInput("pf_w_cheap",   txt("Cheap or free entrance", "Biaya murah/gratis"), 0, 5, 3, 1),
              sliderInput("pf_w_steady",  txt("Steady year-round access", "Akses stabil sepanjang tahun"), 0, 5, 3, 1),
              sliderInput("pf_w_unesco",  txt("UNESCO recognition", "Pengakuan UNESCO"), 0, 5, 1, 1),
              sliderInput("pf_w_near",    txt("Close to a city", "Dekat kota"), 0, 5, 2, 1),
              sliderInput("pf_w_value",   txt("Local spending per visit", "Belanja lokal per kunjungan"), 0, 5, 2, 1)
          ),
          box(width = 8, status = "success",
              title = txt("Ranked parks", "Peringkat taman"),
              plotlyOutput("pf_plot", height = 300),
              DTOutput("pf_table"),
              uiOutput("pf_note"))
        ),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Top 5 matches, with the reason", "5 teratas, beserta alasannya"),
              uiOutput("pf_cards"))
        )
      ),

      # ------------------------------------------------------------------ 9
      tabItem(tabName = "business",
        tags$div(class = "np-page-title",
          tags$h1(txt("Business Ideas", "Ide Bisnis")),
          tags$p(txt("Up to three concrete ideas per park, each traced back to that park's own numbers - a shortlist, not a market study",
                     "Paling banyak tiga ide konkret per taman, masing-masing ditelusuri ke angka taman itu sendiri - daftar pendek, bukan studi pasar"))),
        fluidRow(
          box(width = 12, status = "info",
              title = txt("Where is the business opportunity?", "Di mana peluang bisnisnya?"),
              uiOutput("bz_intro"))
        ),
        fluidRow(
          box(width = 4, status = "primary",
              title = txt("Focus", "Fokus"),
              selectInput("bz_park", txt("Park", "Taman"),
                          choices = c("All parks" = "all", PARK_CHOICES), selected = "all"),
              tags$p(class = "np-note",
                     txt("Opportunity score = 30% seasonality + 25% spending per visit + 20% remoteness + 15% recovery gap + 10% market size. Every component is a percentile within the 63 parks.",
                         "Skor peluang = 30% musiman + 25% belanja per kunjungan + 20% keterpencilan + 15% jarak pemulihan + 10% ukuran pasar. Setiap komponen adalah persentil di antara 63 taman.")),
              downloadButton("bz_download", txt("Download these ideas (CSV)",
                                                "Unduh ide-ide ini (CSV)"),
                             class = "btn-success btn-sm", style = "width:100%;")
          ),
          box(width = 8, status = "success",
              title = txt("Ideas generated from the park's own numbers",
                          "Ide yang dihasilkan dari angka taman itu sendiri"),
              uiOutput("bz_featured"),
              DTOutput("bz_table"),
              uiOutput("bz_note"))
        ),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Where the opportunities cluster", "Di mana peluangnya mengelompok"),
              plotlyOutput("bz_plot", height = 300),
              tags$p(class = "np-note",
                     txt("Only the highest-scoring park per bar is labelled, to keep the chart readable.",
                         "Hanya taman dengan skor tertinggi per batang yang diberi label agar grafik tetap terbaca.")))
        )
      ),

      # ------------------------------------------------------------------ 10
      tabItem(tabName = "about",
        tags$div(class = "np-page-title",
          tags$h1(txt("About the Data", "Tentang Data")),
          tags$p(txt("Where every number comes from, what was cleaned or overridden, and the limits a reader should keep in mind",
                     "Dari mana setiap angka berasal, apa yang dibersihkan atau ditimpa, dan batasan yang perlu diingat pembaca"))),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Can the data carry the claim?", "Apakah datanya layak?"),
              uiOutput("ab_intro"))
        ),
        fluidRow(
          box(width = 12, status = "primary",
              title = txt("Data sources", "Sumber data"),
              DTOutput("ab_sources"))
        ),
        fluidRow(
          box(width = 6, status = "info",
              title = txt("Variable definitions and units", "Definisi operasional dan satuan"),
              DTOutput("ab_vars")),
          box(width = 6, status = "warning",
              title = txt("Limitations", "Keterbatasan"),
              uiOutput("ab_limits"))
        ),
        fluidRow(
          box(width = 12, status = "primary", collapsible = TRUE, collapsed = TRUE,
              title = txt("Data quality and cleaning log", "Kualitas data dan catatan pembersihan"),
              tags$pre(class = "np-log", paste(CLEANING_LOG, collapse = "\n")))
        ),
        fluidRow(
          box(width = 12, status = "success",
              title = txt("Download cleaned data", "Unduh data bersih"),
              fluidRow(
                column(4, downloadButton("dl_panel", txt("Filtered panel (CSV)", "Panel terfilter (CSV)"),
                                         class = "btn-default", style = "width:100%;")),
                column(4, downloadButton("dl_parks", txt("Park summary (CSV)", "Ringkasan taman (CSV)"),
                                         class = "btn-default", style = "width:100%;")),
                column(4, downloadButton("dl_coef", txt("Model 1 coefficients (CSV)", "Koefisien Model 1 (CSV)"),
                                         class = "btn-default", style = "width:100%;"))
              ))
        )
      )
    )
  )
)

# ===========================================================================
# SERVER
# ===========================================================================
server <- function(input, output, session) {

  lang <- reactive({
    v <- input$lang
    if (is.null(v) || !v %in% c("en", "id")) "en" else v
  })

  # ---- global filters ------------------------------------------------------
  months_sel <- reactive({
    m <- suppressWarnings(as.integer(input$months))
    m[!is.na(m)]
  })

  # Base filter: region / type / UNESCO. Used by the recommendation pages,
  # which should keep ranking all parks even when one park is in focus.
  parks_base <- reactive({
    p <- DATA$park_summary
    if (length(input$region) == 0) return(p[0, ])
    p <- p[p$region %in% input$region, ]
    if (identical(input$ptype, "urban"))  p <- p[p$park_type == "Urban-adjacent", ]
    if (identical(input$ptype, "remote")) p <- p[p$park_type == "Remote", ]
    if (isTRUE(input$unesco_only))        p <- p[p$unesco == 1, ]
    p
  })

  # Descriptive pages 1-5 follow the optional single-park focus.
  parks_f <- reactive({
    p <- parks_base()
    if (!is.null(input$focus_park) && !identical(input$focus_park, "all"))
      p <- p[p$park_id == input$focus_park, ]
    p
  })

  focused_park <- reactive({
    id <- input$focus_park
    if (is.null(id) || identical(id, "all")) NULL else id
  })

  park_label <- function(id) {
    DATA$park_summary$park_name[match(id, DATA$park_summary$park_id)]
  }

  panel_f <- reactive({
    d <- DATA$panel
    yr <- input$years
    if (is.null(yr)) yr <- range(YEARS)
    d <- d[d$year >= yr[1] & d$year <= yr[2], ]
    d <- d[d$month %in% months_sel(), ]
    d[d$park_id %in% parks_f()$park_id, ]
  })

  observeEvent(input$focus_park, {
    if (!is.null(input$focus_park) && !identical(input$focus_park, "all"))
      updateSelectInput(session, "mp_pick", selected = input$focus_park)
  }, ignoreInit = TRUE)

  observeEvent(input$mp_pick, {
    if (!is.null(input$mp_pick) && !identical(input$focus_park, input$mp_pick))
      updateSelectInput(session, "focus_park", selected = input$mp_pick)
  }, ignoreInit = TRUE)

  # The hero's "See this park on the map" button carries the featured park
  # into the Map tab instead of leaving it as decoration.
  observeEvent(input$hero_to_map, {
    id <- input$hero_to_map
    if (is.null(id)) return(invisible(NULL))
    updateSelectInput(session, "mp_pick", selected = id)
    updateSelectInput(session, "focus_park", selected = id)
    updateTabItems(session, "menu", "map")
  }, ignoreInit = TRUE)

  observeEvent(input$reset_filters, {
    updateSelectInput(session, "focus_park", selected = "all")
    updateSliderInput(session, "years", value = range(YEARS))
    updateCheckboxGroupInput(session, "months", selected = 1:12)
    updateCheckboxGroupInput(session, "region", selected = REGIONS)
    updateRadioButtons(session, "ptype", selected = "all")
    updateCheckboxInput(session, "unesco_only", value = FALSE)
  })

  no_rows_msg <- reactive({
    lang_pick("No park-months match the current filters.",
         "Tidak ada taman-bulan yang cocok dengan filter saat ini.", lang())
  })

  # =========================================================================
  # 1. OVERVIEW
  # =========================================================================
  output$ov_problem <- renderUI({
    lg <- lang()
    ps <- DATA$park_summary
    busiest <- ps$park_name[which.max(ps$total_visits_period)]
    quietest <- ps$park_name[which.min(ps$total_visits_period)]
    total_txt <- fmt_int(sum(ps$total_visits_period))
    mon <- fmt_int(nrow(DATA$panel))

    para_en <- paste0(
      "<p style='font-size:13px;line-height:1.65;margin:0 0 8px;'>",
      "The 63 national parks in this study drew <b>", total_txt, " recreation visits</b> between 2016 and 2025, ",
      "but the demand is extremely uneven. <b>", busiest, "</b> recorded ", fmt_int(max(ps$total_visits_period)),
      " visits in that period; <b>", quietest, "</b> recorded ", fmt_int(min(ps$total_visits_period)),
      ". Park managers have to commit staff, shuttles and maintenance months in advance, and gateway towns ",
      "have to decide how much housing, retail and tour capacity to carry. Both decisions need the same two answers: ",
      "<b>what actually moves visits</b>, and <b>what a visit is worth</b> once it arrives.",
      "</p>",
      "<p style='font-size:13px;line-height:1.65;margin:0;'>",
      "The dashboard uses one monthly panel of <b>", mon, " park-months</b> (63 parks x 120 months) and two fixed-effects ",
      "regressions estimated once in R. Model 1 asks which factors explain monthly visits <i>within</i> a park: temperature, ",
      "rain, fuel price, unemployment, consumer sentiment, real income, fee-free days, wildfire and the calendar. ",
      "Model 2 asks how much real visitor spending rises when visits rise. The screens only display the stored estimates, ",
      "so every number here matches the written report.",
      "</p>")

    para_id <- paste0(
      "<p style='font-size:13px;line-height:1.65;margin:0 0 8px;'>",
      "63 taman nasional dalam studi ini menerima <b>", total_txt, " kunjungan rekreasi</b> antara 2016 dan 2025, ",
      "tetapi permintaannya sangat tidak merata. <b>", busiest, "</b> mencatat ", fmt_int(max(ps$total_visits_period)),
      " kunjungan pada periode itu; <b>", quietest, "</b> hanya ", fmt_int(min(ps$total_visits_period)),
      ". Pengelola taman harus menyiapkan staf, bus antar-jemput, dan perawatan berbulan-bulan sebelumnya, dan kota ",
      "penyangga harus memutuskan berapa banyak hunian, ritel, dan kapasitas tur yang disiapkan. Keduanya membutuhkan ",
      "dua jawaban yang sama: <b>apa yang sebenarnya menggerakkan kunjungan</b>, dan <b>berapa nilai satu kunjungan</b> ",
      "setelah wisatawan datang.",
      "</p>",
      "<p style='font-size:13px;line-height:1.65;margin:0;'>",
      "Dasbor memakai satu panel bulanan berisi <b>", mon, " taman-bulan</b> (63 taman x 120 bulan) dan dua regresi ",
      "efek tetap yang diestimasi sekali di R. Model 1 menanyakan faktor apa yang menjelaskan kunjungan bulanan ",
      "<i>di dalam</i> satu taman: suhu, hujan, harga bensin, pengangguran, sentimen konsumen, pendapatan riil, hari bebas ",
      "biaya, kebakaran hutan, dan kalender. Model 2 menanyakan berapa besar belanja wisatawan riil naik ketika kunjungan naik. ",
      "Layar hanya menampilkan estimasi tersimpan, sehingga setiap angka di sini sama dengan laporan tertulis.",
      "</p>")

    cells <- paste0(
      "<div class='np-grid' style='grid-template-columns:repeat(2,1fr);margin-top:0;'>",
      "<div class='np-cell'><span>", lang_pick("Parks studied", "Taman yang diteliti", lg), "</span><b>63</b></div>",
      "<div class='np-cell'><span>", lang_pick("Monthly records", "Rekaman bulanan", lg), "</span><b>", mon, "</b></div>",
      "<div class='np-cell'><span>", lang_pick("Period", "Periode", lg), "</span><b style='font-size:13px;'>Jan 2016 - Dec 2025</b></div>",
      "<div class='np-cell'><span>", lang_pick("Visits analysed", "Kunjungan dianalisis", lg), "</span><b>", total_txt, "</b></div>",
      "</div>",
      "<p style='font-size:11px;color:#6B6F6D;line-height:1.55;margin:10px 0 0;'>",
      lang_pick("Use <b>Focus on one park</b> in the sidebar to narrow pages 1-5 and the map to a single park. Pages 6-7 always show the population estimates; pages 8-9 always rank all parks.",
           "Gunakan <b>Focus on one park</b> di sidebar untuk mempersempit halaman 1-5 dan peta ke satu taman. Halaman 6-7 selalu menampilkan estimasi populasi; halaman 8-9 selalu memeringkat semua taman.", lg),
      "</p>")

    HTML(paste0(
      "<div class='np-problem'>",
      "<div class='np-problem-main'>", if (lg == "id") para_id else para_en, "</div>",
      "<div class='np-problem-side'>", cells, "</div>",
      "</div>"))
  })

  ov_base <- reactive({
    DATA$panel %>%
      filter(year <= 2019, month %in% months_sel(),
             park_id %in% parks_f()$park_id)
  })

  # The Overview hero uses a real, credited park photograph from the cleaned
  # media table and follows the first park in the current filter.
  output$ov_hero <- renderUI({
    lg <- lang()
    pf <- parks_f()
    pid <- if (nrow(pf)) pf$park_id[1] else "yosemite"
    mm <- DATA$media[DATA$media$park_id == pid, ]
    if (!nrow(mm)) mm <- DATA$media[DATA$media$park_id == "yosemite", ]
    if (!nrow(mm)) mm <- DATA$media[1, ]
    photo <- mm$photo_url[1]
    park <- if (nrow(mm)) mm$park_name[1] else "U.S. National Parks"
    credit <- mm$photo_credit[1]
    lic <- mm$photo_license[1]
    tags$div(
      class = "np-hero",
      style = sprintf("background-image:url('%s');", photo),
      tags$div(class = "np-hero-kicker",
               paste0(lang_pick("Featured park · ", "Taman pilihan · ", lg), park)),
      tags$h1(lang_pick("U.S. National Parks Access Dashboard",
                        "Dasbor Akses Taman Nasional AS", lg)),
      tags$p(lang_pick("Economy, climate and public access to nature, 2016-2025",
                       "Ekonomi, iklim, dan akses publik ke alam, 2016-2025", lg)),
      tags$p(class = "np-page-meta",
             lang_pick("63 national parks · 7,560 park-months · January 2016 - December 2025",
                       "63 taman nasional · 7.560 taman-bulan · Januari 2016 - Desember 2025", lg)),
      tags$button(
        type = "button", class = "np-hero-btn", `data-park` = pid,
        onclick = "Shiny.setInputValue('hero_to_map', this.getAttribute('data-park'), {priority:'event'})",
        tags$svg(class = "np-icon", `aria-hidden` = "true", tags$use(href = "#np-map")),
        lang_pick("See this park on the map", "Lihat taman ini di peta", lg)
      ),
      tags$span(class = "np-hero-credit",
                paste0(lang_pick("Photo: ", "Foto: ", lg), credit, " / ", lic))
    )
  })

  output$ov_kpi_total <- renderValueBox({
    d <- panel_f()
    valueBox(value = fmt_int(sum(d$recreation_visits)),
             subtitle = lang_pick("Total visits in range", "Total kunjungan pada rentang", lang()),
             icon = icon("users"), color = "green")
  })

  output$ov_kpi_avg <- renderValueBox({
    d <- panel_f()
    valueBox(value = fmt_int(if (nrow(d)) mean(d$recreation_visits) else 0),
             subtitle = lang_pick("Average per park-month", "Rata-rata per taman-bulan", lang()),
             icon = icon("calendar-days"), color = "teal")
  })

  output$ov_kpi_busy <- renderValueBox({
    d <- panel_f()
    if (!nrow(d)) return(valueBox("-", lang_pick("No data", "Tidak ada data", lang()),
                                 icon = icon("mountain-sun"), color = "olive"))
    t <- d %>% group_by(park_id) %>% summarise(v = sum(recreation_visits), .groups = "drop") %>%
      arrange(desc(v))
    nm <- DATA$parks$park_name[match(t$park_id[1], DATA$parks$park_id)]
    valueBox(value = tags$span(class = "np-kpi-name", title = nm, nm),
             subtitle = lang_pick("Busiest park", "Taman terpadat", lang()),
             icon = icon("mountain-sun"), color = "olive")
  })

  output$ov_kpi_change <- renderValueBox({
    d <- panel_f(); b <- ov_base()
    ch <- if (nrow(d) && nrow(b) && mean(b$recreation_visits) > 0)
      100 * (mean(d$recreation_visits) / mean(b$recreation_visits) - 1) else NA_real_
    valueBox(value = fmt_signed(ch, 1),
             subtitle = lang_pick("Change vs 2016-2019 average",
                             "Perubahan vs rata-rata 2016-2019", lang()),
             icon = icon("arrow-trend-up"),
             color = if (is.na(ch) || ch >= 0) "green" else "red")
  })

  output$ov_trend <- renderPlotly({
    d <- panel_f()
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    g <- d %>% group_by(date) %>% summarise(visits = sum(recreation_visits), .groups = "drop")
    plot_ly(g, x = ~date, y = ~visits, type = "scatter", mode = "lines",
            line = list(color = unname(PAL["climate"]), width = 2.4),
            hovertemplate = "%{x|%b %Y}<br>%{y:,.0f}<extra></extra>") %>%
      layout(shapes = list(list(type = "rect", xref = "x", yref = "paper",
                                x0 = COVID_START, x1 = COVID_END, y0 = 0, y1 = 1,
                                fillcolor = COVID_FILL,
                                line = list(width = 0))),
             xaxis = list(title = ""),
             yaxis = list(title = "", tickformat = "~s", rangemode = "tozero")) %>%
      plotly_base()
  })

  output$ov_year <- renderPlotly({
    d <- panel_f()
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    g <- d %>% group_by(year) %>% summarise(visits = sum(recreation_visits), .groups = "drop")
    plot_ly(g, x = ~year, y = ~visits, type = "bar",
            marker = list(color = unname(PAL["climate"])),
            text = ~break_compact(visits), textposition = "outside",
            cliponaxis = FALSE,
            hovertemplate = "%{x}: %{y:,.0f}<extra></extra>") %>%
      layout(xaxis = list(title = "", dtick = 1),
             yaxis = list(title = "", tickformat = "~s", rangemode = "tozero")) %>%
      plotly_base()
  })

  output$ov_finding <- renderUI({
    lg <- lang()
    share <- DATA$m1_contrib$share_pct[DATA$m1_contrib$group == "Climate"]
    share_txt <- fmt_num(share, 1)
    temp  <- DATA$m1_coef$estimate[DATA$m1_coef$term == "temp_c"]
    temps <- DATA$m1_coef$estimate[DATA$m1_coef$term == "temp_sq"]
    turn  <- -temp / (2 * temps)
    dash <- 2 * pi * 32 * share / 100
    HTML(sprintf(
      "<p style='font-size:13.5px;line-height:1.6;margin:0;'>%s</p>
       <div class='np-ring-wrap'>
         <svg class='np-ring' viewBox='0 0 80 80' aria-hidden='true'>
           <circle class='np-ring-bg' cx='40' cy='40' r='32'></circle>
           <circle class='np-ring-fg' cx='40' cy='40' r='32' stroke-dasharray='%.2f 201.06'></circle>
         </svg>
         <div><div class='np-ring-value'>%s%%</div>
              <div class='np-ring-label'>%s</div></div>
       </div>
       <p class='np-ring-temp'>%s: <b>%.1f &deg;C</b></p>",
      lang_pick(sprintf("Climate explains <b>%s%%</b> of the within-park variation in monthly visits. Once park fixed effects and seasonality are held constant, the four national economic variables add almost nothing.",
                   share_txt),
           sprintf("Iklim menjelaskan <b>%s%%</b> dari variasi kunjungan bulanan di dalam taman. Setelah efek tetap taman dan musiman ditahan konstan, keempat variabel ekonomi nasional hampir tidak menambah apa pun.", share_txt), lg),
      dash,
      share_txt,
      lang_pick("Share of explained variation from climate", "Porsi variasi terjelaskan dari iklim", lg),
      lang_pick("Visits peak at about", "Kunjungan memuncak pada sekitar", lg),
      turn))
  })

  output$ov_intro <- renderUI({
    lg <- lang()
    items <- if (lg == "id") c(
      "Atur periode, bulan, wilayah, dan fokus taman di sidebar. Halaman 1-5 mengikuti filter itu.",
      "Mulai dari halaman ini untuk melihat besarnya fenomena, lalu buka <b>Peta &amp; Taman</b> untuk mencari satu taman.",
      "Halaman <b>Iklim</b>, <b>Ekonomi</b>, dan <b>COVID-19</b> menguji tiga penjelasan yang paling sering dipakai.",
      "Halaman <b>Penentu Kunjungan</b> dan <b>Nilai Ekonomi</b> menampilkan dua regresi, rumusnya, dan contoh perhitungannya.",
      "Halaman <b>Pencari Taman</b> dan <b>Ide Bisnis</b> mengubah hasil yang sama menjadi rekomendasi.",
      "Halaman <b>Tentang Data</b> mendokumentasikan sumber, definisi, dan keterbatasan."
    ) else c(
      "Set the period, months, region and park focus in the sidebar. Pages 1-5 follow those filters.",
      "Start on this page for the size of the phenomenon, then open <b>Map &amp; Parks</b> to look up one park.",
      "Pages <b>Climate</b>, <b>Economy</b> and <b>COVID-19</b> test the three explanations people reach for first.",
      "Pages <b>Determinants</b> and <b>Economic Value</b> show the two regressions, their formulas and worked calculations.",
      "Pages <b>Park Finder</b> and <b>Business Ideas</b> turn the same results into recommendations.",
      "Page <b>About Data</b> documents every source, definition and limitation."
    )
    HTML(paste0(
      "<ol style='font-size:12.5px;line-height:1.7;margin:0 0 0 18px;padding:0;color:#6B6F6D;'>",
      paste0("<li>", items, "</li>", collapse = ""),
      "</ol>"))
  })

  # =========================================================================
  # 2. MAP AND PROFILES
  # =========================================================================
  map_pal <- colorFactor(c(unname(PAL["urban"]), unname(PAL["remote"])),
                         domain = c("Urban-adjacent", "Remote"))

  output$mp_map <- renderLeaflet({
    d <- parks_f()
    if (!nrow(d)) return(leaflet() %>% addProviderTiles("OpenStreetMap") %>%
                           setView(-98, 39, 3))
    rmax <- max(d$total_visits_period, na.rm = TRUE)
    leaflet(d) %>%
      addProviderTiles("OpenStreetMap") %>%
      addCircleMarkers(
        ~lon, ~lat, layerId = ~park_id,
        radius = ~(3 + 17 * sqrt(total_visits_period / rmax)),
        color = ~map_pal(park_type), stroke = FALSE, fillOpacity = 0.78,
        label = ~park_name,
        popup = ~paste0(
          "<b>", park_name, "</b><br>",
          state_name, " &middot; ", region, "<br>",
          fmt_int(total_visits_period), " ", lang_pick("visits 2016-2025", "kunjungan 2016-2025", lang()), "<br>",
          lang_pick("Recovery: ", "Pemulihan: ", lang()),
          fmt_pct(100 * recovery_ratio, 0), " ", lang_pick("of 2016-2019", "dari 2016-2019", lang()), "<br>",
          ifelse(unesco == 1, lang_pick("UNESCO site", "Situs UNESCO", lang()), ""))
      ) %>%
      addLegend("bottomright",
                colors = c(unname(PAL["urban"]), unname(PAL["remote"])),
                labels = c(lang_pick("Urban-adjacent", "Dekat kota", lang()),
                           lang_pick("Remote", "Terpencil", lang())),
                opacity = 0.85, title = NULL) %>%
      setView(-98, 39, 3)
  })

  observeEvent(input$mp_map_marker_click, {
    id <- input$mp_map_marker_click$id
    if (!is.null(id)) {
      updateSelectInput(session, "mp_pick", selected = id)
      updateSelectInput(session, "focus_park", selected = id)
    }
  }, ignoreInit = TRUE)

  mp_sel <- reactive({
    id <- input$mp_pick
    if (is.null(id) || !id %in% DATA$park_summary$park_id)
      id <- DATA$park_summary$park_id[which.max(DATA$park_summary$total_visits_period)]
    DATA$park_summary[DATA$park_summary$park_id == id, ][1, ]
  })

  output$mp_profile <- renderUI({
    p <- mp_sel(); lg <- lang()
    m  <- DATA$media[DATA$media$park_id == p$park_id, ][1, ]
    rc <- DATA$recovery[DATA$recovery$park_id == p$park_id, ][1, ]
    m_ok <- !is.null(m) && nrow(m) > 0

    fee <- switch(as.character(p$fee_status),
                  free = lang_pick("Free", "Gratis", lg),
                  paid = paste0(fmt_usd(p$fee_vehicle_usd), lang_pick(" per vehicle", " per kendaraan", lg)),
                  `not published` = lang_pick("Not published", "Tidak dipublikasikan", lg),
                  "-")

    photo <- if (m_ok && !is.na(m$photo_url)) {
      tags$img(src = m$photo_url, class = "np-photo",
               alt = paste0(p$park_name, " - Wikimedia Commons"))
    } else {
      tags$div(class = "np-photo",
               style = "display:flex;align-items:center;justify-content:center;
                        color:#9AA39E;font-size:12px;",
               lang_pick("Photo not available", "Foto tidak tersedia", lg))
    }

    desc <- if (m_ok && !is.na(m$description)) m$description else ""
    desc_html <- if (nzchar(desc)) tags$p(class = "np-desc", desc) else NULL
    credit <- if (m_ok && !is.na(m$wiki_url)) {
      tags$p(class = "np-credit",
             "Photo: ",
             if (!is.na(m$photo_credit) && nzchar(m$photo_credit)) m$photo_credit else "Wikimedia Commons",
             if (!is.na(m$photo_license) && nzchar(m$photo_license))
               paste0(" (", m$photo_license, ")") else "",
             tags$br(),
             tags$a(href = m$wiki_url, target = "_blank",
                    lang_pick("Read on Wikipedia", "Baca di Wikipedia", lg)),
             if (!is.na(m$photo_source_url))
               tags$a(href = m$photo_source_url, target = "_blank",
                      paste0(" | ", lang_pick("Image source", "Sumber gambar", lg)))
      )
    } else NULL

    cell <- function(label, value) tags$div(class = "np-cell",
      tags$span(label), tags$b(value))

    rec_txt <- if (nrow(rc) && !is.na(rc$months_to_recover))
      paste0(rc$months_to_recover, " ", lang_pick("months", "bulan", lg)) else
      lang_pick("not yet", "belum", lg)

    tags$div(class = "np-profile-panel",
      photo,
      desc_html,
      credit,
      tags$div(class = "np-grid2",
        cell(lang_pick("State / region", "Negara bagian / wilayah", lg),
             paste0(p$state_name, " / ", p$region)),
        cell(lang_pick("Type", "Jenis", lg),
             if (p$park_type == "Urban-adjacent")
               lang_pick("Urban-adjacent", "Dekat kota", lg)
             else lang_pick("Remote", "Terpencil", lg)),
        cell(lang_pick("Area", "Luas", lg), paste0(fmt_int(p$area_km2), " km2")),
        cell(lang_pick("Established", "Didirikan", lg), p$year_established),
        cell(lang_pick("Total visits 2016-2025", "Total kunjungan 2016-2025", lg),
             fmt_int(p$total_visits_period)),
        cell(lang_pick("Visits in 2025", "Kunjungan 2025", lg), fmt_int(p$visits_latest)),
        cell(lang_pick("Recovery vs 2016-2019", "Pemulihan vs 2016-2019", lg),
             fmt_pct(100 * p$recovery_ratio, 0)),
        cell(lang_pick("Months to recover", "Bulan sampai pulih", lg), rec_txt),
        cell(lang_pick("COVID trough", "Titik terendah COVID", lg),
             if (nrow(rc)) paste0(format(rc$trough_date, "%b %Y"), " (",
                                  fmt_pct(100 * rc$trough_ratio, 0), ")") else "-"),
        cell(lang_pick("Peak month", "Bulan puncak", lg), month_name(p$peak_month, lg)),
        cell(lang_pick("Quietest month", "Bulan tersepi", lg), month_name(p$trough_month, lg)),
        cell(lang_pick("Peak / average", "Puncak / rata-rata", lg),
             paste0(fmt_num(p$peak_to_average, 2), "x")),
        cell(lang_pick("Spending per visit", "Belanja per kunjungan", lg),
             fmt_usd(p$spending_per_visit_latest)),
        cell(lang_pick("Real spending 2024", "Belanja riil 2024", lg),
             fmt_usd(p$spending_usd_latest)),
        cell(lang_pick("Jobs supported", "Lapangan kerja", lg), fmt_int(p$jobs_latest)),
        cell(lang_pick("Entrance fee", "Biaya masuk", lg), fee),
        cell(lang_pick("Distance to metro", "Jarak ke metro", lg),
             paste0(fmt_int(p$distance_metro_km), " km")),
        cell("UNESCO", ifelse(p$unesco == 1,
                              lang_pick("Yes", "Ya", lg), lang_pick("No", "Tidak", lg))),
        cell(lang_pick("Crowd rank", "Peringkat keramaian", lg), p$crowd_rank),
        cell(lang_pick("Value rank", "Peringkat nilai", lg), p$value_rank),
        cell(lang_pick("Coordinates", "Koordinat", lg),
             paste0(fmt_num(p$lat, 2), ", ", fmt_num(p$lon, 2)))
      ),
      tags$div(
        tags$span(style = "font-size:11px;color:var(--text-secondary);",
                  lang_pick("Recovery progress", "Progres pemulihan", lg)),
        tags$div(class = "np-progress",
                 tags$div(class = "np-progress-fill",
                          style = sprintf("width:%s%%",
                                          max(0, min(100, round(100 * p$recovery_ratio))))))
      ),
      tags$div(class = "np-spark",
        tags$span(style = "font-size:11px;color:var(--text-secondary);",
                  lang_pick("Monthly visits 2016-2025", "Kunjungan bulanan 2016-2025", lg)),
        plotlyOutput("mp_spark", height = 70))
    )
  })

  output$mp_spark <- renderPlotly({
    lg <- lang()  # mp_profile is rebuilt on language change, so this output must depend on it too
    p <- mp_sel()
    d <- DATA$panel %>% filter(park_id == p$park_id) %>%
      group_by(date) %>% summarise(v = sum(recreation_visits), .groups = "drop")
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    plot_ly(d, x = ~date, y = ~v, type = "scatter", mode = "lines",
            line = list(color = unname(PAL["climate"]), width = 1.6),
            hovertemplate = lang_pick("%{x|%b %Y}: %{y:,.0f} visits<extra></extra>",
                                      "%{x|%b %Y}: %{y:,.0f} kunjungan<extra></extra>", lg)) %>%
      layout(
        shapes = list(list(type = "rect", xref = "x", yref = "paper",
                           x0 = COVID_START, x1 = COVID_END, y0 = 0, y1 = 1,
                           fillcolor = COVID_FILL, line = list(width = 0))),
        margin = list(l = 1, r = 1, t = 1, b = 1),
        xaxis = list(visible = FALSE), yaxis = list(visible = FALSE),
        showlegend = FALSE) %>%
      config(displayModeBar = FALSE)
  })

  # The ranking pair is meaningless when one park is in focus, so the page
  # swaps it for that park's own month and year profiles.
  output$mp_rank_row <- renderUI({
    lg <- lang(); id <- focused_park()
    if (is.null(id)) {
      fluidRow(
        column(6, box(width = NULL, status = "primary",
          title = lang_pick("Top 10 busiest parks", "10 taman terpadat", lg),
          plotlyOutput("mp_top", height = 300),
          tags$p(class = "np-note",
                 lang_pick("Total recreation visits 2016-2025, all parks that pass the filters. Bubble size on the map uses the same total.",
                           "Total kunjungan rekreasi 2016-2025, semua taman yang lolos filter. Ukuran gelembung di peta memakai total yang sama.", lg)))),
        column(6, box(width = NULL, status = "primary",
          title = lang_pick("Bottom 10 quietest parks", "10 taman tersepi", lg),
          plotlyOutput("mp_bottom", height = 300),
          tags$p(class = "np-note",
                 lang_pick("The quietest parks are remote and huge; low visits do not mean low value. Compare them with the distance to a metro on page 2's profile panel.",
                           "Taman tersepi umumnya terpencil dan luas; kunjungan rendah bukan berarti nilai rendah. Bandingkan dengan jarak ke metro pada panel profil halaman 2.", lg))))
      )
    } else {
      nm <- park_label(id)
      ps <- DATA$park_summary[DATA$park_summary$park_id == id, ][1, ]
      fluidRow(
        column(6, box(width = NULL, status = "primary",
          title = paste0(lang_pick("Visits by month: ", "Kunjungan per bulan: ", lg), nm),
          plotlyOutput("mp_focus_month", height = 300),
          tags$p(class = "np-note",
                 lang_pick(sprintf("One bar per calendar month, averaged over the selected years. The darkest bar is the peak month (%s), about %.1fx an average month.",
                                   month_name(ps$peak_month, lg), ps$peak_to_average),
                          sprintf("Satu batang per bulan kalender, dirata-ratakan pada tahun terpilih. Batang tergelap adalah bulan puncak (%s), sekitar %.1fx bulan biasa.",
                                   month_name(ps$peak_month, lg), ps$peak_to_average), lg)))),
        column(6, box(width = NULL, status = "primary",
          title = paste0(lang_pick("Visits by year: ", "Kunjungan per tahun: ", lg), nm),
          plotlyOutput("mp_focus_year", height = 300),
          tags$p(class = "np-note",
                 lang_pick("Bars are yearly totals. Pandemic years 2020-2021 are grey; the last bar is 2025. The ranking pair returns when you set Focus Park back to All parks.",
                           "Batang adalah total tahunan. Tahun pandemi 2020-2021 berwarna abu; batang terakhir adalah 2025. Pasangan peringkat muncul kembali saat Focus Park diatur ke All parks.", lg))))
      )
    }
  })

  output$mp_focus_month <- renderPlotly({
    id <- focused_park(); if (is.null(id)) return(empty_plot(no_rows_msg()))
    yr <- input$years; if (is.null(yr)) yr <- range(YEARS)
    g <- DATA$panel %>%
      filter(park_id == id, year >= yr[1], year <= yr[2]) %>%
      group_by(month) %>% summarise(v = mean(recreation_visits), .groups = "drop") %>%
      mutate(lab = factor(month.abb[month], levels = month.abb))
    if (!nrow(g)) return(empty_plot(no_rows_msg()))
    top <- g$month[which.max(g$v)]
    cols <- ifelse(g$month == top, unname(PAL["climate"]), "#D9EACB")
    plot_ly(g, x = ~lab, y = ~v, type = "bar",
            marker = list(color = cols),
            text = ~break_compact(v), textposition = "outside", cliponaxis = FALSE,
            hovertemplate = "%{x}: %{y:,.0f}<extra></extra>") %>%
      layout(xaxis = list(title = ""),
             yaxis = list(title = lang_pick("Average visits", "Rata-rata kunjungan", lang()),
                          tickformat = "~s", rangemode = "tozero")) %>%
      plotly_base()
  })

  output$mp_focus_year <- renderPlotly({
    id <- focused_park(); if (is.null(id)) return(empty_plot(no_rows_msg()))
    yr <- input$years; if (is.null(yr)) yr <- range(YEARS)
    g <- DATA$panel %>%
      filter(park_id == id, year >= yr[1], year <= yr[2]) %>%
      group_by(year) %>% summarise(v = sum(recreation_visits), .groups = "drop")
    if (!nrow(g)) return(empty_plot(no_rows_msg()))
    cols <- ifelse(g$year %in% 2020:2021, "#B4B6B5", unname(PAL["climate"]))
    plot_ly(g, x = ~year, y = ~v, type = "bar",
            marker = list(color = cols),
            hovertemplate = "%{x}: %{y:,.0f}<extra></extra>") %>%
      layout(xaxis = list(title = "", dtick = 1),
             yaxis = list(title = lang_pick("Visits", "Kunjungan", lang()),
                          tickformat = "~s", rangemode = "tozero")) %>%
      plotly_base()
  })

  mp_rank <- reactive({
    d <- parks_f()
    if (!nrow(d)) return(NULL)
    d[, c("park_name", "total_visits_period", "park_type")]
  })

  output$mp_top <- renderPlotly({
    lg <- lang()  # mp_rank_row is rebuilt on language change
    d <- mp_rank()
    if (is.null(d) || !nrow(d)) return(empty_plot(no_rows_msg()))
    g <- d %>% arrange(desc(total_visits_period)) %>% head(10)
    plot_ly(g, x = ~total_visits_period, y = ~reorder(park_name, total_visits_period),
            type = "bar", orientation = "h",
            marker = list(color = ~ifelse(park_type == "Urban-adjacent",
                                          unname(PAL["urban"]), unname(PAL["remote"]))),
            hovertemplate = "%{y}: %{x:,.0f}<extra></extra>") %>%
      layout(xaxis = list(title = lang_pick("Total visits 2016-2025",
                                             "Total kunjungan 2016-2025", lg),
                          tickformat = "~s"),
             yaxis = list(title = ""), margin = list(l = 130)) %>%
      plotly_base()
  })

  output$mp_bottom <- renderPlotly({
    lg <- lang()  # mp_rank_row is rebuilt on language change
    d <- mp_rank()
    if (is.null(d) || !nrow(d)) return(empty_plot(no_rows_msg()))
    g <- d %>% arrange(total_visits_period) %>% head(10)
    plot_ly(g, x = ~total_visits_period, y = ~reorder(park_name, -total_visits_period),
            type = "bar", orientation = "h",
            marker = list(color = "#9AA39E"),
            hovertemplate = "%{y}: %{x:,.0f}<extra></extra>") %>%
      layout(xaxis = list(title = lang_pick("Total visits 2016-2025",
                                             "Total kunjungan 2016-2025", lg),
                          tickformat = "~s"),
             yaxis = list(title = ""), margin = list(l = 130)) %>%
      plotly_base()
  })

  output$mp_table <- renderDT({
    lg <- lang()
    d <- parks_f()
    if (!nrow(d)) return(datatable(data.frame(Message = no_rows_msg())))
    out <- data.frame(
      Park = d$park_name,
      State = d$state_code,
      Region = d$region,
      Type = ifelse(d$park_type == "Urban-adjacent",
                    lang_pick("Urban-adjacent", "Dekat kota", lg),
                    lang_pick("Remote", "Terpencil", lg)),
      `Area km2` = fmt_int(d$area_km2),
      `Total visits` = fmt_int(d$total_visits_period),
      `Recovery %` = fmt_pct(100 * d$recovery_ratio, 0),
      `Spending / visit` = fmt_usd(d$spending_per_visit_latest),
      `Peak month` = month_name(d$peak_month, lg),
      UNESCO = ifelse(d$unesco == 1, lang_pick("Yes", "Ya", lg), lang_pick("No", "Tidak", lg)),
      check.names = FALSE
    )
    out <- out[order(-d$total_visits_period), ]
    datatable(out, rownames = FALSE,
              options = list(pageLength = 10, scrollX = TRUE, order = list(list(5, "desc"))))
  })

  # =========================================================================
  # 3. CLIMATE
  # =========================================================================
  output$cl_heat <- renderPlotly({
    d <- panel_f()
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    g <- d %>% group_by(year, month) %>%
      summarise(v = mean(recreation_visits), .groups = "drop")
    mat <- tidyr::pivot_wider(g, names_from = month, values_from = v) %>%
      arrange(year)
    z <- as.matrix(mat[, -1])
    plot_ly(x = month.abb[as.integer(names(mat)[-1])], y = mat$year,
            z = z, type = "heatmap", colorscale = "Greens",
            hovertemplate = "%{x} %{y}<br>%{z:,.0f} avg visits<extra></extra>",
            colorbar = list(title = "")) %>%
      layout(xaxis = list(title = ""), yaxis = list(title = "", dtick = 1)) %>%
      plotly_base()
  })

  output$cl_season <- renderPlotly({
    lg <- lang()  # cl_season_box is rebuilt on language change
    id <- focused_park()
    if (!is.null(id)) {
      yr <- input$years; if (is.null(yr)) yr <- range(YEARS)
      g <- DATA$panel %>%
        filter(park_id == id, year >= yr[1], year <= yr[2]) %>%
        group_by(month) %>% summarise(v = mean(recreation_visits), .groups = "drop") %>%
        mutate(lab = factor(vapply(month, function(m) substr(month_name(m, lg), 1, 3), character(1)),
                            levels = vapply(1:12, function(m) substr(month_name(m, lg), 1, 3), character(1))))
      if (!nrow(g)) return(empty_plot(no_rows_msg()))
      top <- g$month[which.max(g$v)]
      cols <- ifelse(g$month == top, unname(PAL["climate"]), "#D9EACB")
      return(
        plot_ly(g, x = ~lab, y = ~v, type = "bar",
                marker = list(color = cols),
                hovertemplate = "%{x}: %{y:,.0f} avg<extra></extra>") %>%
          layout(xaxis = list(title = ""),
                 yaxis = list(title = lang_pick("Average visits", "Rata-rata kunjungan", lg),
                              tickformat = "~s", rangemode = "tozero")) %>%
          plotly_base())
    }
    d <- parks_f()
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    g <- d %>% arrange(desc(peak_to_average)) %>% head(15)
    plot_ly(g, x = ~peak_to_average, y = ~reorder(park_name, peak_to_average),
            type = "bar", orientation = "h",
            marker = list(color = unname(PAL["climate"])),
            hovertemplate = "%{y}: %{x:.2f}x<extra></extra>") %>%
      layout(xaxis = list(title = lang_pick("Peak month / average month",
                                             "Bulan puncak / bulan biasa", lg)),
             yaxis = list(title = ""), margin = list(l = 140)) %>%
      plotly_base()
  })

  output$cl_season_box <- renderUI({
    lg <- lang(); id <- focused_park()
    if (!is.null(id)) {
      ps <- DATA$park_summary[DATA$park_summary$park_id == id, ][1, ]
      box(width = NULL, status = "primary",
        title = lang_pick("How seasonal is this park?", "Seberapa musiman taman ini?", lg),
        plotlyOutput("cl_season", height = 310),
        tags$p(class = "np-note",
               lang_pick(sprintf("One bar per calendar month, averaged over the selected years. %s is the peak month, at about %.1fx an average month; %s is the quietest.",
                                 month_name(ps$peak_month, lg), ps$peak_to_average, month_name(ps$trough_month, lg)),
                        sprintf("Satu batang per bulan kalender, dirata-ratakan pada tahun terpilih. %s adalah bulan puncak, sekitar %.1fx bulan biasa; %s paling sepi.",
                                 month_name(ps$peak_month, lg), ps$peak_to_average, month_name(ps$trough_month, lg)), lg)))
    } else {
      box(width = NULL, status = "primary",
        title = lang_pick("How seasonal is each park?", "Seberapa musiman tiap taman?", lg),
        plotlyOutput("cl_season", height = 310),
        tags$p(class = "np-note",
               lang_pick("The 15 most seasonal parks in the filter. A bar of 3.0 means the peak month receives three times an average month. A flat park is easier to staff and market year-round.",
                         "15 taman paling musiman pada filter. Batang 3,0 berarti bulan puncak menerima tiga kali bulan biasa. Taman yang datar lebih mudah dikelola dan dipasarkan sepanjang tahun.", lg)))
    }
  })

  output$cl_advice <- renderUI({
    lg <- lang()
    b <- setNames(DATA$m1_coef$estimate, DATA$m1_coef$term)
    july <- exp(b[["m7"]]) - 1
    sep  <- exp(b[["m9"]]) - 1
    turn <- -b[["temp_c"]] / (2 * b[["temp_sq"]])
    free <- exp(b[["free_dummy"]]) - 1
    cells <- paste0(
      "<div class='np-grid' style='grid-template-columns:repeat(4,1fr);margin-bottom:12px;'>",
      "<div class='np-cell'><span>", lang_pick("Peak month", "Bulan puncak", lg), "</span><b>July (~", fmt_num(exp(b[["m7"]]), 1), "x Jan)</b></div>",
      "<div class='np-cell'><span>", lang_pick("Shoulder season", "Musim peralihan", lg), "</span><b>May, Sep, Oct</b></div>",
      "<div class='np-cell'><span>", lang_pick("Comfortable ceiling", "Batas nyaman", lg), "</span><b>", fmt_num(turn, 1), " &deg;C</b></div>",
      "<div class='np-cell'><span>", lang_pick("Fee-free day boost", "Efek hari gratis", lg), "</span><b>+", fmt_num(100 * free, 1), "%</b></div>",
      "</div>")
    body <- if (lg == "id") paste0(
      "<p style='font-size:12.5px;line-height:1.65;margin:0 0 8px;'>",
      "Kalender lebih kuat daripada termometer. Juli menerima sekitar ", fmt_num(100 * july, 0),
      "% kunjungan lebih banyak daripada Januari setelah perbedaan permanen antar taman dihapus; September masih sekitar ",
      fmt_num(100 * sep, 0), "% di atas Januari. Suhu menambah efek berbentuk bukit: kunjungan memuncak sekitar ",
      fmt_num(turn, 1), " &deg;C dan menurun setelahnya, jadi gelombang panas menekan kunjungan lebih dari yang orang duga.",
      "</p>",
      "<ul style='font-size:12.5px;line-height:1.65;margin:0 0 0 16px;padding:0;color:#6B6F6D;'>",
      "<li><b>Untuk pengunjung:</b> Mei, September, dan awal Oktober memberi kondisi mendekati puncak dengan kerumunan lebih kecil. Jika datang Juli-Agustus, mulai saat matahari terbit dan sisakan siang untuk air, teduh, atau pusat pengunjung.</li>",
      "<li><b>Untuk usaha:</b> siapkan staf untuk Juli, tetapi jangan tutup pada September. Tambah bus dan stok pada hari bebas biaya - efeknya sekitar +", fmt_num(100 * free, 1), "% kunjungan - dan jadwalkan perawatan di hari biasa, bukan di hari gratis.</li>",
      "<li><b>Soal hujan:</b> rata-ratanya lemah, tetapi risikonya ada di ekor sebaran - badai petir, banjir bandang, jalan ditutup. Periksa peringatan resmi taman, bukan hanya angka curah hujan bulanan.</li>",
      "</ul>") else paste0(
      "<p style='font-size:12.5px;line-height:1.65;margin:0 0 8px;'>",
      "The calendar is stronger than the thermometer. July receives about ", fmt_num(100 * july, 0),
      "% more visits than January once permanent park differences are removed; September is still about ",
      fmt_num(100 * sep, 0), "% above January. Temperature adds a hump-shaped effect: visits peak near ",
      fmt_num(turn, 1), " &deg;C and fall after that, so a heat wave suppresses visits more than people expect.",
      "</p>",
      "<ul style='font-size:12.5px;line-height:1.65;margin:0 0 0 16px;padding:0;color:#6B6F6D;'>",
      "<li><b>For visitors:</b> May, September and early October give near-peak conditions with smaller crowds. If you go in July-August, start at sunrise and keep midday for water, shade or a visitor centre.</li>",
      "<li><b>For businesses:</b> staff for July, but do not close in September. Add shuttles and stock on fee-free days - the effect is about +", fmt_num(100 * free, 1), "% visits - and schedule maintenance on ordinary days, not free ones.</li>",
      "<li><b>About rain:</b> the average effect is weak, but the risk sits in the tail - thunderstorms, flash floods, closed roads. Check the park's live alerts, not just the monthly rainfall figure.</li>",
      "</ul>")
    HTML(paste0(cells, body))
  })

  scatter_clim <- function(xvar, xtitle) {
    d <- panel_f()
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    dd <- d %>% transmute(x = .data[[xvar]], y = log_visits) %>% filter(!is.na(x), !is.na(y))
    fit <- lm(y ~ x, data = dd)
    xs <- seq(min(dd$x), max(dd$x), length.out = 80)
    line <- data.frame(x = xs, y = predict(fit, newdata = data.frame(x = xs)))
    plot_ly() %>%
      add_markers(data = dd, x = ~x, y = ~y,
                  marker = list(size = 3, opacity = 0.22,
                                color = unname(PAL["climate"])),
                  hovertemplate = "%{x:.1f}<br>log visits %{y:.2f}<extra></extra>") %>%
      add_lines(data = line, x = ~x, y = ~y,
                line = list(color = unname(PAL["accent"]), width = 2.2),
                hoverinfo = "skip") %>%
      layout(xaxis = list(title = xtitle), yaxis = list(title = "log(visits+1)")) %>%
      plotly_base()
  }

  output$cl_temp <- renderPlotly({
    scatter_clim("temp_c", lang_pick("Mean temperature (C)", "Suhu rata-rata (C)", lang()))
  })
  output$cl_precip <- renderPlotly({
    scatter_clim("precip_mm", lang_pick("Precipitation (mm)", "Curah hujan (mm)", lang()))
  })

  output$cl_note <- renderUI({
    lg <- lang()
    b <- setNames(DATA$m1_coef$estimate, DATA$m1_coef$term)
    turn <- -b[["temp_c"]] / (2 * b[["temp_sq"]])
    pr <- 100 * (exp(10 * b[["precip_mm"]]) - 1)
    pv <- DATA$m1_coef$p_value[DATA$m1_coef$term == "precip_mm"]
    focus_line <- if (!is.null(focused_park()))
      lang_pick(" One park is in focus, so the heatmap and both scatter plots now describe that park only. The regression coefficients below (page 6) remain population estimates from all 63 parks.",
                " Satu taman sedang difokuskan, sehingga peta panas dan kedua sebaran hanya menggambarkan taman itu. Koefisien regresi (halaman 6) tetap estimasi populasi dari 63 taman.", lg) else
      lang_pick(" With All parks selected, every chart averages all 63 parks; the coefficients on page 6 are the population estimates.",
                " Dengan All parks, setiap grafik merata-ratakan 63 taman; koefisien di halaman 6 adalah estimasi populasi.", lg)
    HTML(paste0("<p style='font-size:13px;line-height:1.65;margin:0;'>",
      lang_pick(sprintf("Temperature enters as a hump, not a straight line: visits rise until about %.1f &deg;C and fall beyond that. Because the model also holds the calendar constant, this is the effect of an unusually warm or cold month for the same park and season. Ten millimetres of extra rain are associated with %.1f%% fewer visits, but p = %s, so the data cannot separate that from zero.",
                   turn, pr, fmt_p(pv)),
           sprintf("Suhu masuk sebagai kurva, bukan garis lurus: kunjungan naik sampai sekitar %.1f &deg;C lalu menurun. Karena model juga menahan kalender, ini adalah efek bulan yang luar biasa panas atau dingin untuk taman dan musim yang sama. Sepuluh milimeter hujan tambahan berkaitan dengan %.1f%% kunjungan lebih sedikit, tetapi p = %s, sehingga data belum bisa memisahkannya dari nol.",
                   turn, pr, fmt_p(pv)), lg),
      focus_line,
      "</p>"))
  })

  # =========================================================================
  # 4. ECONOMY
  # =========================================================================
  ec_join <- reactive({
    d <- panel_f()
    if (!nrow(d)) return(NULL)
    d %>% group_by(date) %>%
      summarise(visits = sum(recreation_visits),
                temp_c = mean(temp_c), precip_mm = mean(precip_mm),
                .groups = "drop") %>%
      left_join(DATA$macro, by = "date") %>%
      arrange(date)
  })

  output$ec_index <- renderPlotly({
    d <- ec_join()
    if (is.null(d) || !nrow(d)) return(empty_plot(no_rows_msg()))
    sel <- input$ec_series
    if (is.null(sel) || length(sel) == 0) sel <- "gas"
    map <- c(gas = "gas_usd_gal", unemp = "unemployment_pct",
             sent = "sentiment_index", income = "real_disp_income")
    cols <- c(gas = unname(PAL["economy"]), unemp = unname(PAL["accent"]),
              sent = unname(PAL["access"]), income = unname(PAL["season"]))
    p <- plot_ly()
    base_visits <- d$visits[1]
    p <- p %>% add_lines(data = d, x = ~date, y = ~(100 * visits / base_visits),
                         name = lang_pick("Visits", "Kunjungan", lang()),
                         line = list(color = "#112309", width = 2.6),
                         hovertemplate = "%{x|%b %Y}<br>%{y:.1f}<extra></extra>")
    for (s in sel) {
      v <- d[[map[[s]]]]
      p <- p %>% add_lines(data = d, x = ~date, y = ~(100 * v / v[1]),
                           name = L(paste0("ec.", s), lang()),
                           line = list(color = cols[[s]], width = 1.9, dash = "dot"),
                           hovertemplate = paste0("%{x|%b %Y}<br>", L(paste0("ec.", s), lang()),
                                                  " %{y:.1f}<extra></extra>"))
    }
    p %>% layout(xaxis = list(title = ""), yaxis = list(title = lang_pick("Index (first month = 100)", "Indeks (bulan pertama = 100)", lang()))) %>%
      plotly_base()
  })

  output$ec_free <- renderPlotly({
    d <- panel_f()
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    g <- d %>% mutate(grp = if_else(free_dummy == 1, "free", "normal")) %>%
      group_by(grp) %>% summarise(v = mean(recreation_visits), .groups = "drop")
    g$lab <- ifelse(g$grp == "free",
                    lang_pick("Fee-free month", "Bulan bebas biaya", lang()),
                    lang_pick("Normal month", "Bulan biasa", lang()))
    plot_ly(g, x = ~lab, y = ~v, type = "bar",
            marker = list(color = c("#9AA39E", unname(PAL["access"]))),
            text = ~fmt_int(v), textposition = "outside", cliponaxis = FALSE,
            hovertemplate = "%{x}: %{y:,.0f}<extra></extra>") %>%
      layout(xaxis = list(title = ""), yaxis = list(title = "", tickformat = "~s",
                                                    rangemode = "tozero")) %>%
      plotly_base()
  })

  output$ec_free_note <- renderUI({
    d <- panel_f()
    if (!nrow(d)) return(NULL)
    lg <- lang()
    b <- setNames(DATA$m1_coef$estimate, DATA$m1_coef$term)
    pv <- DATA$m1_coef$p_value[DATA$m1_coef$term == "free_dummy"]
    eff <- 100 * (exp(b[["free_dummy"]]) - 1)
    mf <- mean(d$recreation_visits[d$free_dummy == 1], na.rm = TRUE)
    mn <- mean(d$recreation_visits[d$free_dummy == 0], na.rm = TRUE)
    raw <- 100 * (mf / mn - 1)
    ndays <- length(unique(DATA$free_days$date))

    help_box(lg,
      paste0("<p>Grey bar is an ordinary month; the green bar is a month containing at least one of the <b>",
             ndays, " fee-free days</b> in the data. The raw gap is actually <b>", fmt_signed(raw, 1),
             "%</b>: the free days cluster in specific months, several of them low season (January, November), so the raw comparison is contaminated by the calendar.</p>",
             "<p>Model 1 holds park, month and weather constant and puts the effect at <b>",
             fmt_signed(eff, 1), "%</b> (p = ", fmt_p(pv),
             "). That is suggestive, not certain.</p>",
             "<p><b>What to do:</b> treat fee-free days as demand spikes - add shuttles and staff, and avoid scheduling maintenance then. Visitors should arrive before 9am.</p>"),
      paste0("<p>Batang abu adalah bulan biasa; batang hijau adalah bulan yang memuat sedikitnya satu dari <b>",
             ndays, " hari bebas biaya</b> dalam data. Selisih mentahnya justru <b>", fmt_signed(raw, 1),
             "%</b>: hari gratis menumpuk di bulan tertentu, beberapa di musim sepi (Januari, November), sehingga perbandingan mentah itu tercemar kalender.</p>",
             "<p>Model 1 menahan taman, bulan, dan cuaca tetap konstan dan menempatkan efeknya pada <b>",
             fmt_signed(eff, 1), "%</b> (p = ", fmt_p(pv),
             "). Itu petunjuk, bukan kepastian.</p>",
             "<p><b>Yang bisa dilakukan:</b> perlakukan hari bebas biaya sebagai lonjakan permintaan - tambah bus dan staf, dan jangan menjadwalkan perawatan saat itu. Pengunjung sebaiknya datang sebelum pukul 09.00.</p>"),
      title_en = "How to read the bars", title_id = "Cara membaca batang")
  })

  output$ec_macro_note <- renderUI({
    lg <- lang()
    kv <- if (lg == "id") paste0(
      "<dl class='np-kv'>",
      "<dt>Gas USD/gal</dt><dd>Harga bensin eceran rata-rata AS per galon, bulanan (FRED). Masuk Model 1 sebagai &beta;<sub>4</sub>.</dd>",
      "<dt>Unemployment %</dt><dd>Tingkat pengangguran AS, bulanan (BLS). Masuk sebagai &beta;<sub>5</sub>.</dd>",
      "<dt>Sentiment</dt><dd>Indeks kepercayaan konsumen Universitas Michigan (1966 = 100), bulanan. Masuk sebagai &beta;<sub>6</sub>.</dd>",
      "<dt>Real income USD</dt><dd>Pendapatan disposabel riil per kapita, USD, bulanan (BEA). Masuk sebagai &beta;<sub>7</sub> ln(Income).</dd>",
      "<dt>CPI</dt><dd>Indeks harga konsumen. Tidak masuk Model 1; hanya dipakai mengubah belanja wisatawan ke dolar 2024 pada Model 2.</dd>",
      "</dl>") else paste0(
      "<dl class='np-kv'>",
      "<dt>Gas USD/gal</dt><dd>U.S. average retail gasoline price per gallon, monthly (FRED). Enters Model 1 as &beta;<sub>4</sub>.</dd>",
      "<dt>Unemployment %</dt><dd>U.S. unemployment rate, monthly (BLS). Enters as &beta;<sub>5</sub>.</dd>",
      "<dt>Sentiment</dt><dd>University of Michigan consumer sentiment index (1966 = 100), monthly. Enters as &beta;<sub>6</sub>.</dd>",
      "<dt>Real income USD</dt><dd>Real disposable income per capita, USD, monthly (BEA). Enters as &beta;<sub>7</sub> ln(Income).</dd>",
      "<dt>CPI</dt><dd>Consumer price index. Not in Model 1; used only to convert visitor spending into 2024 dollars for Model 2.</dd>",
      "</dl>")
    paras <- if (lg == "id") paste0(
      "<p style='margin-top:8px;'>Grafik di atas menunjukkan <i>arah</i>; tabel ini menunjukkan <i>nilai persisnya</i>. ",
      "Semua kolom adalah seri nasional, jadi mengubah <b>Focus Park</b> mengubah garis kunjungan dan batang hari bebas biaya, ",
      "tetapi tidak mengubah angka di tabel ini. Urutkan lewat judul kolom atau cari bulannya.</p>",
      "<p>Mengapa tabel ini penting: keempat seri ekonomi hampir tidak bergerak dibanding kunjungan. Ketika koefisiennya kecil dan tidak signifikan, ",
      "itu bukan karena datanya buruk, tetapi karena variasi kunjungan bulanan didominasi kalender dan cuaca di dalam taman yang sama.</p>") else paste0(
      "<p style='margin-top:8px;'>The chart above shows <i>direction</i>; this table shows the <i>exact values</i>. ",
      "Every column is a national series, so changing <b>Focus Park</b> changes the visits line and the fee-free bars but leaves these numbers untouched. ",
      "Sort by any column heading or search for a month.</p>",
      "<p>Why the table matters: the four economic series barely move compared with visits. When their coefficients are small and insignificant, ",
      "it is not because the data are poor - monthly visits are dominated by the calendar and by weather within the same park.</p>")
    help_box(lg,
        paste0("<p style='margin-bottom:8px;'>Column definitions, units and where each series enters the regression:</p>", kv, paras),
        paste0("<p style='margin-bottom:8px;'>Definisi kolom, satuan, dan tempat tiap seri masuk ke regresi:</p>", kv, paras),
        title_en = "What each column means", title_id = "Arti setiap kolom")
  })

  output$ec_corr <- renderPlotly({
    d <- ec_join()
    if (is.null(d) || !nrow(d)) return(empty_plot(no_rows_msg()))
    vars <- c("visits", "gas_usd_gal", "unemployment_pct", "sentiment_index",
              "real_disp_income", "temp_c", "precip_mm")
    labs <- c(lang_pick("Visits", "Kunjungan", lang()),
              lang_pick("Gas price", "Harga bensin", lang()),
              lang_pick("Unemployment", "Pengangguran", lang()),
              lang_pick("Sentiment", "Sentimen", lang()),
              lang_pick("Income", "Pendapatan", lang()),
              lang_pick("Temperature", "Suhu", lang()),
              lang_pick("Precipitation", "Curah hujan", lang()))
    m <- cor(d[, vars], use = "pairwise.complete.obs")
    plot_ly(x = labs, y = labs, z = m, type = "heatmap",
            zmin = -1, zmax = 1, colorscale = "Greens",
            hovertemplate = "%{y} / %{x}: %{z:.2f}<extra></extra>",
            colorbar = list(title = "")) %>%
      layout(xaxis = list(title = ""), yaxis = list(title = "")) %>%
      plotly_base()
  })

  output$ec_fee <- renderPlotly({
    d <- parks_f()
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    g <- d %>% count(fee_status)
    g$lab <- c(free = lang_pick("Free", "Gratis", lang()),
               paid = lang_pick("Paid", "Berbayar", lang()),
               `not published` = lang_pick("Not published", "Tidak dipublikasikan", lang()))[g$fee_status]
    plot_ly(g, labels = ~lab, values = ~n, type = "pie", hole = 0.55,
            marker = list(colors = c(unname(PAL["access"]), unname(PAL["climate"]), unname(PAL["season"]))),
            textinfo = "label+value") %>%
      layout(showlegend = FALSE, margin = list(t = 10, b = 10)) %>%
      plotly_base()
  })

  output$ec_table <- renderDT({
    lg <- lang()
    d <- DATA$macro
    out <- data.frame(
      Month = format(d$date, "%Y-%m"),
      `Gas USD/gal` = fmt_num(d$gas_usd_gal, 2),
      `Unemployment %` = fmt_num(d$unemployment_pct, 1),
      `Sentiment` = fmt_num(d$sentiment_index, 1),
      `Real income USD` = fmt_int(d$real_disp_income),
      CPI = fmt_num(d$cpi_index, 1),
      check.names = FALSE
    )
    datatable(out, rownames = FALSE,
              options = list(pageLength = 8, scrollX = TRUE, order = list(list(0, "desc"))))
  })

  # =========================================================================
  # 5. COVID
  # =========================================================================
  output$cv_curve <- renderPlotly({
    d <- panel_f()
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    g <- d %>% group_by(date) %>%
      summarise(v = mean(recreation_visits), .groups = "drop")
    plot_ly(g, x = ~date, y = ~v, type = "scatter", mode = "lines",
            line = list(color = unname(PAL["accent"]), width = 2.4),
            hovertemplate = "%{x|%b %Y}<br>%{y:,.0f}<extra></extra>") %>%
      layout(shapes = list(list(type = "line", xref = "x", yref = "paper",
                                x0 = COVID_START, x1 = COVID_START, y0 = 0, y1 = 1,
                                line = list(color = "#112309", dash = "dash", width = 1.5))),
             xaxis = list(title = ""),
             yaxis = list(title = lang_pick("Average visits per park", "Rata-rata kunjungan per taman", lang()),
                          tickformat = "~s", rangemode = "tozero")) %>%
      plotly_base()
  })

  output$cv_heat <- renderPlotly({
    d <- panel_f()
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    base <- d %>% filter(year == 2019) %>% group_by(month) %>%
      summarise(base = mean(recreation_visits), .groups = "drop")
    g <- d %>% filter(year %in% 2020:2022) %>% group_by(year, month) %>%
      summarise(v = mean(recreation_visits), .groups = "drop") %>%
      left_join(base, by = "month") %>%
      mutate(ratio = 100 * v / base)
    mat <- tidyr::pivot_wider(g[, c("year", "month", "ratio")],
                              names_from = month, values_from = ratio) %>% arrange(year)
    plot_ly(x = month.abb, y = mat$year, z = as.matrix(mat[, -1]),
            type = "heatmap", colorscale = "Greens", zmid = 100,
            hovertemplate = "%{x} %{y}<br>%{z:.0f}% of 2019<extra></extra>",
            colorbar = list(title = "%")) %>%
      layout(xaxis = list(title = ""), yaxis = list(title = "", dtick = 1)) %>%
      plotly_base()
  })

  output$cv_type <- renderPlotly({
    r <- DATA$recovery %>%
      left_join(DATA$parks %>% select(park_id, park_type, park_name), by = "park_id") %>%
      filter(park_id %in% parks_f()$park_id, !is.na(months_to_recover))
    if (!nrow(r)) return(empty_plot(no_rows_msg()))
    r$lab <- ifelse(r$park_type == "Urban-adjacent",
                    lang_pick("Urban-adjacent", "Dekat kota", lang()),
                    lang_pick("Remote", "Terpencil", lang()))
    plot_ly(r, x = ~lab, y = ~months_to_recover, type = "box",
            color = ~lab, colors = c(unname(PAL["urban"]), unname(PAL["remote"])),
            boxpoints = "all", jitter = 0.4, pointpos = 0,
            marker = list(size = 4, opacity = 0.5),
            hovertemplate = "%{y} months<extra></extra>") %>%
      layout(xaxis = list(title = ""),
             yaxis = list(title = lang_pick("Months to recovery", "Bulan sampai pulih", lang())),
             showlegend = FALSE) %>%
      plotly_base()
  })

  output$cv_curve_note <- renderUI({
    d <- panel_f(); lg <- lang()
    if (!nrow(d)) return(NULL)
    g <- d %>% group_by(date) %>% summarise(v = mean(recreation_visits), .groups = "drop") %>% arrange(date)
    tr <- g$date[which.min(g$v)]
    last <- g[nrow(g), ]
    base19 <- d %>% filter(year == 2019) %>% summarise(v = mean(recreation_visits)) %>% pull(v)
    rel <- if (length(base19) && !is.na(base19) && base19 > 0)
      paste0(", or <b>", fmt_pct(100 * last$v / base19, 0), "</b> of the 2019 average") else ""
    who <- if (is.null(focused_park()))
      lang_pick("across the parks in your filter", "pada taman-taman di filter Anda", lg) else
      lang_pick(paste0("in ", park_label(focused_park())), paste0("di ", park_label(focused_park())), lg)
    mlab <- function(x) paste0(month_name(as.integer(format(x, "%m")), lg), " ", format(x, "%Y"))
    HTML(paste0(
      "<p style='font-size:12px;line-height:1.62;color:#6B6F6D;margin:8px 0 0;'>",
      lang_pick(
        paste0("Each point is average monthly visits ", who, ". The dashed line is March 2020. The lowest point is <b>",
               mlab(tr), "</b>; the last point is <b>", mlab(last$date), "</b> at ",
               fmt_int(round(last$v)), " visits per park", rel, ". Use this line for the size of the shock; the heatmap shows which months have actually recovered."),
        paste0("Setiap titik adalah rata-rata kunjungan bulanan ", who, ". Garis putus-putus adalah Maret 2020. Titik terendah adalah <b>",
               mlab(tr), "</b>; titik terakhir <b>", mlab(last$date), "</b> pada ",
               fmt_int(round(last$v)), " kunjungan per taman", rel, ". Gunakan garis ini untuk melihat besarnya guncangan; peta panas menunjukkan bulan mana yang benar-benar sudah pulih."), lg),
      "</p>"))
  })

  output$cv_heat_note <- renderUI({
    lg <- lang()
    help_box(lg,
      paste0("<p><b>100% means the same calendar month in 2019.</b> Dark green is normal or above; pale green is still below. ",
             "Read down a column to compare 2020, 2021 and 2022 for the same month; read across a row to see the seasonal pattern.</p>",
             "<p>The heatmap covers 2020-2022 because that is where the collapse and the first recovery happened. ",
             "Later years are summarised in the table below. Winter months are the palest: a park can look recovered in July ",
             "and still be far below 2019 in January.</p>"),
      paste0("<p><b>100% berarti bulan kalender yang sama pada 2019.</b> Hijau gelap berarti normal atau lebih tinggi; hijau pucat berarti masih di bawah. ",
             "Baca satu kolom untuk membandingkan 2020, 2021, dan 2022 pada bulan yang sama; baca satu baris untuk melihat pola musiman.</p>",
             "<p>Peta panas mencakup 2020-2022 karena di situlah kejatuhan dan pemulihan pertama terjadi. Tahun-tahun berikutnya diringkas di tabel bawah. ",
             "Bulan musim dingin paling pucat: taman bisa tampak pulih pada Juli tetapi masih jauh di bawah 2019 pada Januari.</p>"),
      title_en = "How to read the heatmap", title_id = "Cara membaca peta panas")
  })

  output$cv_type_note <- renderUI({
    lg <- lang()
    help_box(lg,
      paste0("<p>Each dot is one park; the box covers the middle half of parks in that type and the line inside is the median. ",
             "A higher box means slower recovery. Urban-adjacent parks usually recover first because they are closer to where people live.</p>",
             "<p>Only parks that had recovered by December 2025 are plotted. Parks still below 2019 are not omitted from the story - ",
             "they appear as <b>not yet</b> in the table below.</p>"),
      paste0("<p>Setiap titik adalah satu taman; kotak mencakup setengah bagian tengah taman pada jenis itu dan garis di dalamnya adalah median. ",
             "Kotak lebih tinggi berarti pemulihan lebih lambat. Taman dekat kota biasanya pulih lebih dulu karena lebih dekat ke tempat tinggal orang.</p>",
             "<p>Hanya taman yang sudah pulih pada Desember 2025 yang digambar. Taman yang masih di bawah 2019 tidak hilang dari cerita - ",
             "mereka muncul sebagai <b>belum</b> di tabel bawah.</p>"),
      title_en = "How to read the boxes", title_id = "Cara membaca kotak")
  })

  output$cv_table_note <- renderUI({
    lg <- lang()
    help_box(lg,
      paste0("<p><b>Trough month</b> is the park's worst month relative to the same month in 2019, with <b>trough %</b> showing how deep it was. ",
             "<b>Months to recover</b> counts from March 2020 until visits stay at or above the 2019 level for three consecutive months; ",
             "<b>not yet</b> means that had not happened by December 2025. <b>Recovery now</b> compares 2025 visits with the 2016-2019 average.</p>",
             "<p>Sort by any column to find the fastest and slowest parks. A park can have a mild trough but a slow recovery, ",
             "so read the two columns together.</p>"),
      paste0("<p><b>Bulan terendah</b> adalah bulan terburuk taman itu dibanding bulan yang sama pada 2019, dan <b>% terendah</b> menunjukkan seberapa dalam. ",
             "<b>Bulan sampai pulih</b> dihitung dari Maret 2020 sampai kunjungan bertahan pada atau di atas level 2019 selama tiga bulan berturut-turut; ",
             "<b>belum</b> berarti itu belum terjadi sampai Desember 2025. <b>Pemulihan sekarang</b> membandingkan kunjungan 2025 dengan rata-rata 2016-2019.</p>",
             "<p>Urutkan lewat kolom mana pun untuk menemukan taman tercepat dan terlambat. Taman bisa punya titik terendah ringan tetapi pemulihan lambat, ",
             "jadi bacalah kedua kolom bersama.</p>"),
      title_en = "How to read the table", title_id = "Cara membaca tabel")
  })

  output$cv_table <- renderDT({
    lg <- lang()
    r <- DATA$recovery %>%
      left_join(DATA$park_summary, by = "park_id") %>%
      filter(park_id %in% parks_f()$park_id) %>%
      mutate(rec = if_else(is.na(months_to_recover),
                           lang_pick("not yet", "belum", lg),
                           as.character(months_to_recover)))
    if (!nrow(r)) return(datatable(data.frame(Message = no_rows_msg())))
    out <- data.frame(
      Park = r$park_name,
      `Trough month` = format(r$trough_date, "%b %Y"),
      `Trough % of 2019` = fmt_pct(100 * r$trough_ratio, 0),
      `Months to recover` = r$rec,
      `Recovery now %` = fmt_pct(100 * r$recovery_ratio, 0),
      check.names = FALSE
    )
    datatable(out, rownames = FALSE,
              options = list(pageLength = 10, scrollX = TRUE))
  })

  # =========================================================================
  # 6. REGRESSION 1
  # =========================================================================
  r1_b <- reactive(setNames(DATA$m1_coef$estimate, DATA$m1_coef$term))

  output$r1_eq_guide <- renderUI({
    lg <- lang()
    b <- r1_b(); mt <- mean(DATA$panel$temp_c, na.rm = TRUE)
    turn <- -b[["temp_c"]] / (2 * b[["temp_sq"]])
    marg <- b[["temp_c"]] + 2 * b[["temp_sq"]] * mt
    kv <- if (lg == "id") paste0(
      "<dl class='np-kv'>",
      "<dt>Visits<sub>it</sub></dt><dd>kunjungan rekreasi di taman i pada bulan t</dd>",
      "<dt>ln(... + 1)</dt><dd>log natural; tambahan 1 agar bulan tanpa kunjungan tetap terdefinisi</dd>",
      "<dt>&beta;<sub>1</sub> Temp, &beta;<sub>2</sub> Temp&sup2;</dt><dd>suhu dan kuadratnya, pembentuk kurva bukit</dd>",
      "<dt>&beta;<sub>3</sub> Precip</dt><dd>curah hujan bulan itu, milimeter</dd>",
      "<dt>&beta;<sub>4</sub>-&beta;<sub>7</sub></dt><dd>bensin, pengangguran, sentimen, ln(pendapatan): seri nasional bulanan, sama untuk semua taman</dd>",
      "<dt>&beta;<sub>8</sub> Free</dt><dd>1 jika bulan itu memuat hari bebas biaya</dd>",
      "<dt>&beta;<sub>9</sub> Fire</dt><dd>hari kebakaran hutan dalam radius 25 km</dd>",
      "<dt>&Sigma;&gamma; Month</dt><dd>11 dummy bulan; Januari adalah pembanding</dd>",
      "<dt>&mu;<sub>i</sub></dt><dd>efek tetap taman: semua yang permanen dari sebuah taman</dd>",
      "<dt>&epsilon;<sub>it</sub></dt><dd>faktor lain yang tidak diamati</dd>",
      "</dl>") else paste0(
      "<dl class='np-kv'>",
      "<dt>Visits<sub>it</sub></dt><dd>recreation visits in park i and month t</dd>",
      "<dt>ln(... + 1)</dt><dd>natural log; the +1 keeps a zero-visit month defined</dd>",
      "<dt>&beta;<sub>1</sub> Temp, &beta;<sub>2</sub> Temp&sup2;</dt><dd>temperature and its square, which create the hump</dd>",
      "<dt>&beta;<sub>3</sub> Precip</dt><dd>rain in millimetres that month</dd>",
      "<dt>&beta;<sub>4</sub>-&beta;<sub>7</sub></dt><dd>gas, unemployment, sentiment, ln(income): national monthly series, identical for every park</dd>",
      "<dt>&beta;<sub>8</sub> Free</dt><dd>1 if the month contains a fee-free day</dd>",
      "<dt>&beta;<sub>9</sub> Fire</dt><dd>wildfire days within 25 km</dd>",
      "<dt>&Sigma;&gamma; Month</dt><dd>11 month dummies; January is the comparison</dd>",
      "<dt>&mu;<sub>i</sub></dt><dd>park fixed effect: everything permanent about a park</dd>",
      "<dt>&epsilon;<sub>it</sub></dt><dd>everything else, assumed unrelated to the regressors</dd>",
      "</dl>")
    prose <- if (lg == "id") paste0(
      "<p>Baca sisi kiri sebagai yang dijelaskan: log kunjungan rekreasi bulanan taman i pada bulan t. Baca sisi kanan sebagai daftar penjelasan yang diuji. ",
      "Efek tetap taman &mu;<sub>i</sub> menghapus semua perbedaan permanen antar taman - luas, lokasi, ekonomi penyangga, bahkan tarif masuk yang tidak berubah menurut tahun - ",
      "sehingga setiap beta diidentifikasi dari taman yang lebih ramai atau lebih sepi dari kebiasaannya sendiri.</p>",
      "<p>Koefisien dinyatakan dalam poin log. Ubah ke persen dengan exp(b) - 1; kolom <b>Reading</b> pada tabel sudah melakukannya dengan perubahan yang mudah dibayangkan ",
      "(+10 mm hujan, +$1 bensin, +10% pendapatan). Karena suhu masuk dua kali, efek bersihnya bergantung pada suhu awal: pada rata-rata sampel ",
      fmt_num(mt, 1), " &deg;C efeknya ", fmt_signed(100 * (exp(marg) - 1), 1), "% per derajat, dan mencapai nol pada ", fmt_num(turn, 1), " &deg;C.</p>",
      "<p>Galat baku dikelompokkan per taman, sehingga 120 bulan dari taman yang sama tidak diperlakukan sebagai observasi yang saling bebas.</p>") else paste0(
      "<p>Read the left side as what is being explained: the log of monthly recreation visits for park i in month t. Read the right side as the candidate explanations. ",
      "The park fixed effect &mu;<sub>i</sub> removes every permanent difference between parks - size, location, gateway economy, even the entrance fee, which does not change over time - ",
      "so each beta is identified from a park being busier or quieter than its own normal.</p>",
      "<p>A coefficient is in log points. Convert it to a percentage with exp(b) - 1; the <b>Reading</b> column in the table does that using a change a person can picture ",
      "(+10 mm rain, +$1 gas, +10% income). Because temperature enters twice, its net effect depends on the starting temperature: at the sample mean of ",
      fmt_num(mt, 1), " &deg;C it is ", fmt_signed(100 * (exp(marg) - 1), 1), "% per degree, and it reaches zero at ", fmt_num(turn, 1), " &deg;C.</p>",
      "<p>Standard errors are clustered by park, so 120 months from the same park are not treated as independent observations.</p>")
    HTML(paste0("<div style='display:grid;grid-template-columns:1.05fr .95fr;gap:20px;'>",
                "<div>", kv, "</div>",
                "<div style='font-size:12px;line-height:1.62;color:#6B6F6D;'>", prose, "</div>",
                "</div>"))
  })

  output$r1_coef_guide <- renderUI({
    lg <- lang()
    help_box(lg,
      paste0("<p>Each row answers one question: if this variable rises by one unit, what happens to monthly visits <i>in the same park</i>? ",
             "The coefficient is in log points. The <b>Reading</b> column turns it into a percentage for a change you can picture - 10 mm of rain, $1 of gas, 10 index points, 10% more income.</p>",
             "<p><b>p (park)</b> is the probability of seeing an estimate this large if the true effect were zero. Below 0.05 is the usual cut-off; 0.05-0.10 is suggestive. ",
             "<b>SE (park)</b> is the primary uncertainty measure, allowing for correlation within a park over time; <b>SE (month)</b> clusters by calendar month as a check. ",
             "Month dummies compare each month with January.</p>"),
      paste0("<p>Setiap baris menjawab satu pertanyaan: jika variabel ini naik satu satuan, apa yang terjadi pada kunjungan bulanan <i>di taman yang sama</i>? ",
             "Koefisien dinyatakan dalam poin log. Kolom <b>Reading</b> mengubahnya menjadi persen untuk perubahan yang mudah dibayangkan - 10 mm hujan, $1 bensin, 10 poin indeks, pendapatan 10% lebih tinggi.</p>",
             "<p><b>p (park)</b> adalah peluang melihat estimasi sebesar ini jika efek sebenarnya nol. Di bawah 0,05 adalah ambang biasa; 0,05-0,10 sebagai petunjuk. ",
             "<b>SE (park)</b> adalah ukuran ketidakpastian utama, memperbolehkan korelasi di dalam taman sepanjang waktu; <b>SE (month)</b> mengelompokkan per bulan kalender sebagai pemeriksaan. ",
             "Dummy bulan membandingkan tiap bulan dengan Januari.</p>"),
      title_en = "How to read a row", title_id = "Cara membaca satu baris")
  })

  output$r1_ci_guide <- renderUI({
    lg <- lang(); d <- DATA$m1_coef[!DATA$m1_coef$is_month_dummy, ]
    sig <- sum(d$p_value < 0.05, na.rm = TRUE)
    help_box(lg,
      paste0("<p>The dot is the estimate; the horizontal bar is its 95% confidence interval. If the bar crosses the dashed zero line, the data cannot rule out no effect. ",
             "In this model <b>", sig, " of ", nrow(d), "</b> non-month coefficients clear that bar - both temperature terms. Free fee days come close but their interval still touches zero.</p>",
             "<p>Month dummies are left out so the substantive coefficients stay readable; tick <i>Show month dummies</i> above the table to see them.</p>"),
      paste0("<p>Titik adalah estimasi; batang horizontal adalah selang kepercayaan 95%. Jika batang melewati garis putus-putus nol, data belum bisa menyingkirkan kemungkinan tidak ada efek. ",
             "Pada model ini <b>", sig, " dari ", nrow(d), "</b> koefisien non-bulan melewati ambang itu - keduanya suhu. Hari bebas biaya mendekati, tetapi selangnya masih menyentuh nol.</p>",
             "<p>Dummy bulan dihilangkan agar koefisien substantif tetap terbaca; centang <i>Tampilkan dummy bulan</i> di atas tabel untuk melihatnya.</p>"),
      title_en = "How to read the plot", title_id = "Cara membaca grafik")
  })

  output$r1_contrib_guide <- renderUI({
    lg <- lang(); c <- DATA$m1_contrib
    sh <- function(g) fmt_num(c$share_pct[c$group == g], 1)
    pr <- function(g) fmt_num(c$partial_r2[c$group == g], 4)
    help_box(lg,
      paste0("<p>Each bar is how much within-R&sup2; falls when that block is removed from the model. Climate costs ",
             pr("Climate"), " points, or <b>", sh("Climate"), "%</b> of everything the model explains. Economy costs ",
             pr("Economy"), " (", sh("Economy"), "%) and access ", pr("Access"), " (", sh("Access"), "%).</p>",
             "<p>These are shares of the <i>explained</i> variation, not of total variation, which is why they sum to 100%. ",
             "The practical reading: season and weather do almost all the work; the national economy adds almost nothing once a park's own baseline and the calendar are controlled.</p>"),
      paste0("<p>Setiap batang adalah berapa banyak R&sup2;-within turun ketika kelompok itu dikeluarkan dari model. Iklim kehilangan ",
             pr("Climate"), " poin, atau <b>", sh("Climate"), "%</b> dari semua yang dijelaskan model. Ekonomi kehilangan ",
             pr("Economy"), " (", sh("Economy"), "%) dan akses ", pr("Access"), " (", sh("Access"), "%).</p>",
             "<p>Ini adalah porsi dari variasi yang <i>terjelaskan</i>, bukan variasi total, sehingga berjumlah 100%. ",
             "Bacaan praktisnya: musim dan cuaca melakukan hampir semua pekerjaan; ekonomi nasional hampir tidak menambah setelah baseline taman dan kalender dikendalikan.</p>"),
      title_en = "How to read the bars", title_id = "Cara membaca batang")
  })

  output$r1_worked_note <- renderUI({
    lg <- lang()
    tags$p(class = "np-note", style = "margin: 0 0 10px;",
      lang_pick("Each card turns one coefficient into a percentage a reader can act on. The formula line shows the arithmetic; the big number is the answer. These are associations inside a park, not proven causal effects.",
                "Setiap kartu mengubah satu koefisien menjadi persen yang bisa dipakai pembaca. Baris rumus menunjukkan aritmetikanya; angka besar adalah jawabannya. Ini asosiasi di dalam taman, bukan efek kausal yang terbukti.", lg))
  })

  output$r1_hyp_note <- renderUI({
    lg <- lang()
    help_box(lg,
      paste0("<p>Nine hypotheses were written before estimation. <b>Estimate</b> quotes the coefficient or the observed drop; <b>Verdict</b> is green when the sign matches and p &lt; 0.05, ",
             "amber when it holds only at the 10% level or the estimate is too imprecise to decide, and grey when the data do not support it.</p>",
             "<p>H8 is deliberately not answered with a coefficient: page 5 answers it with the observed pandemic path, because a COVID dummy in this model absorbs the collapse and comes out with the wrong sign.</p>"),
      paste0("<p>Sembilan hipotesis ditulis sebelum estimasi. <b>Estimate</b> mengutip koefisien atau penurunan yang diamati; <b>Verdict</b> hijau bila tanda sesuai dan p &lt; 0,05, ",
             "kuning bila hanya bertahan pada taraf 10% atau estimasinya terlalu tidak presisi, dan abu bila data tidak mendukung.</p>",
             "<p>H8 sengaja tidak dijawab dengan koefisien: halaman 5 menjawabnya dengan jalur pandemi yang diamati, karena dummy COVID dalam model ini menyerap kejatuhan dan muncul dengan tanda yang salah.</p>"),
      title_en = "How to read the verdicts", title_id = "Cara membaca putusan")
  })

  output$r1_tests_note <- renderUI({
    lg <- lang()
    help_box(lg,
      paste0("<p>Four checks decide the specification. The <b>F test</b> asks whether park effects exist at all; <b>Breusch-Pagan</b> asks the same for random effects; ",
             "<b>Hausman</b> compares fixed with random effects; <b>Wooldridge</b> tests serial correlation. A p-value below 0.05 means the test's alternative is preferred.</p>",
             "<p>All four point the same way: fixed effects are needed, and the remaining serial correlation is why every standard error is clustered by park.</p>"),
      paste0("<p>Empat uji menentukan spesifikasi. <b>Uji F</b> menanyakan apakah efek taman ada; <b>Breusch-Pagan</b> menanyakan hal yang sama untuk efek acak; ",
             "<b>Hausman</b> membandingkan efek tetap dengan efek acak; <b>Wooldridge</b> menguji korelasi serial. p di bawah 0,05 berarti alternatif uji lebih dipilih.</p>",
             "<p>Keempatnya menunjuk arah yang sama: efek tetap diperlukan, dan sisa korelasi serial itulah alasan semua galat baku dikelompokkan per taman.</p>"),
      title_en = "What each test decides", title_id = "Apa yang diputuskan tiap uji")
  })

  output$r1_takeaway <- renderUI({
    lg <- lang(); b <- r1_b(); c <- DATA$m1_contrib
    mt <- mean(DATA$panel$temp_c, na.rm = TRUE)
    marg <- b[["temp_c"]] + 2 * b[["temp_sq"]] * mt
    turn <- -b[["temp_c"]] / (2 * b[["temp_sq"]])
    free <- 100 * (exp(b[["free_dummy"]]) - 1)
    free_p <- DATA$m1_coef$p_value[DATA$m1_coef$term == "free_dummy"]
    items <- if (lg == "id") c(
      paste0("<b>Iklim, bukan ekonomi, yang menggerakkan kunjungan bulanan.</b> Kelompok iklim menyumbang ",
             fmt_num(c$share_pct[c$group == "Climate"], 1), "% dari variasi yang bisa dijelaskan; ekonomi hanya ",
             fmt_num(c$share_pct[c$group == "Economy"], 1), "%. Ini bukan karena ekonomi tidak penting, tetapi karena efeknya sudah terserap efek tetap taman dan kalender."),
      paste0("<b>Suhu berbentuk bukit.</b> Pada rata-rata ", fmt_num(mt, 1), " &deg;C, satu derajat tambahan berkaitan dengan ",
             fmt_signed(100 * (exp(marg) - 1), 1), "% kunjungan; puncaknya sekitar ", fmt_num(turn, 1),
             " &deg;C dan setelah itu tandanya berbalik. Bulan yang luar biasa panas lebih sepi dari bulan biasa pada musim yang sama."),
      paste0("<b>Hari bebas biaya adalah satu-satunya tuas kebijakan yang terlihat.</b> Efeknya ", fmt_signed(free, 1),
             "% kunjungan dengan p = ", fmt_p(free_p), " - cukup besar untuk diperhitungkan operasional, tetapi belum cukup pasti untuk disebut terbukti."),
      "<b>Bensin, pengangguran, sentimen, dan pendapatan tidak bisa dibedakan dari nol.</b> Keempatnya kecil dan tidak signifikan setelah taman, bulan, dan cuaca ditahan konstan."
    ) else c(
      paste0("<b>Climate, not the economy, moves monthly visits.</b> The climate block accounts for ",
             fmt_num(c$share_pct[c$group == "Climate"], 1), "% of the explainable variation; the economy block accounts for ",
             fmt_num(c$share_pct[c$group == "Economy"], 1), "%. That is not because the economy is unimportant, but because its effect is already absorbed by park fixed effects and the calendar."),
      paste0("<b>Temperature is hump-shaped.</b> At the average ", fmt_num(mt, 1), " &deg;C, one extra degree is associated with ",
             fmt_signed(100 * (exp(marg) - 1), 1), "% visits; the peak is near ", fmt_num(turn, 1),
             " &deg;C and the sign reverses after that. An unusually hot month is quieter than a normal month in the same season."),
      paste0("<b>Fee-free days are the one visible policy lever.</b> The estimate is ", fmt_signed(free, 1),
             "% visits with p = ", fmt_p(free_p), " - large enough to plan around, not precise enough to call proven."),
      "<b>Gas, unemployment, sentiment and income cannot be separated from zero.</b> All four are small and insignificant once park, month and weather are held constant."
    )
    HTML(paste0("<ul style='font-size:12.5px;line-height:1.7;margin:0 0 0 16px;padding:0;color:#6B6F6D;'>",
                paste0("<li style='margin-bottom:6px;'>", items, "</li>", collapse = ""),
                "</ul>",
                "<p class='np-note' style='margin-top:10px;'>",
                lang_pick("Caveats that matter: the estimates describe associations inside a park, not a controlled experiment; the pandemic months are excluded; and entrance fees cannot enter because there is only one fee snapshot per park. Page 10 lists the rest.",
                     "Peringatan penting: estimasi menggambarkan asosiasi di dalam taman, bukan eksperimen terkontrol; bulan pandemi dikeluarkan; dan tarif masuk tidak bisa masuk karena hanya ada satu potret tarif per taman. Halaman 10 memuat daftar lengkapnya.", lg),
                "</p>"))
  })

  output$r1_header <- renderUI({
    lg <- lang(); f <- DATA$m1_fit; eq <- DATA$equations$equation[DATA$equations$model == "Model 1"]
    HTML(paste0(
      "<div class='eqbox'>", eq, "</div>",
      "<p style='font-size:12.5px;color:#6B6F6D;margin:10px 0 0;'>",
      lang_pick("Estimated by the within estimator with park fixed effects, so the coefficients are identified from changes inside a park over time. Standard errors are clustered by park.",
           "Diestimasi dengan estimator within dan efek tetap taman, sehingga koefisien diidentifikasi dari perubahan di dalam taman sepanjang waktu. Galat baku dikelompokkan per taman.", lg),
      "</p>",
      "<div class='np-grid3' style='margin-top:10px;'>",
      "<div class='np-cell'><span>", lang_pick("Observations", "Observasi", lg), "</span><b>", fmt_int(f$n_obs), "</b></div>",
      "<div class='np-cell'><span>", lang_pick("Parks", "Taman", lg), "</span><b>", f$n_parks, "</b></div>",
      "<div class='np-cell'><span>Within R2", "</span><b>", fmt_num(f$r2_within, 3), "</b></div>",
      "<div class='np-cell'><span>F statistic", "</span><b>", fmt_num(f$f_statistic, 1), "</b></div>",
      "<div class='np-cell'><span>", lang_pick("Sample", "Sampel", lg), "</span><b style='font-size:12px;'>", f$sample, "</b></div>",
      "<div class='np-cell'><span>", lang_pick("Excluded", "Dikeluarkan", lg), "</span><b style='font-size:12px;'>", f$excluded, "</b></div>",
      "</div>"))
  })

  r1_coef_filtered <- reactive({
    d <- DATA$m1_coef
    if (!isTRUE(input$r1_show_month)) d <- d[!d$is_month_dummy, ]
    d
  })

  output$r1_coef_table <- renderDT({
    lg <- lang(); d <- r1_coef_filtered()
    out <- data.frame(
      Variable = if (lg == "id") d$label_id else d$label_en,
      Reading = m1_reading(d, lg),
      Coefficient = fmt_num(d$estimate, 4),
      `SE (park)` = fmt_num(d$std_error, 4),
      `p (park)` = fmt_p(d$p_value),
      `SE (month)` = fmt_num(d$std_error_time, 4),
      `p (month)` = fmt_p(d$p_value_time),
      Sig = d$sig,
      check.names = FALSE
    )
    datatable(out, rownames = FALSE,
              options = list(pageLength = 12, scrollX = TRUE, dom = "tp",
                             columnDefs = list(list(width = "17%", targets = 0),
                                               list(width = "38%", targets = 1))))
  })

  output$r1_coef_plot <- renderPlotly({
    lg <- lang(); d <- DATA$m1_coef[!DATA$m1_coef$is_month_dummy, ]
    d$lab <- if (lg == "id") d$label_id else d$label_en
    d$col <- unname(c(Climate = PAL["climate"], Economy = PAL["economy"],
                      Access = PAL["access"], Control = PAL["control"])[d$group])
    p <- ggplot(d, aes(x = estimate, y = reorder(lab, estimate), colour = group)) +
      geom_vline(xintercept = 0, linetype = 2, colour = "grey55") +
      geom_errorbarh(aes(xmin = ci_low, xmax = ci_high), height = 0.18) +
      geom_point(size = 2.7) +
      scale_colour_manual(values = c(Climate = unname(PAL["climate"]),
                                     Economy = unname(PAL["economy"]),
                                     Access = unname(PAL["access"]),
                                     Control = unname(PAL["control"]))) +
      labs(x = lang_pick("Coefficient (log points)", "Koefisien (poin log)", lg), y = NULL) +
      theme_np()
    ggplotly(p, tooltip = c("x")) %>%
      layout(legend = list(orientation = "h", y = -0.2)) %>%
      plotly_base()
  })

  output$r1_contrib <- renderPlotly({
    lg <- lang(); d <- DATA$m1_contrib
    d$lab <- c(Climate = lang_pick("Climate", "Iklim", lg),
               Economy = lang_pick("Economy", "Ekonomi", lg),
               Access = lang_pick("Access", "Akses", lg))[d$group]
    plot_ly(d, x = ~lab, y = ~partial_r2, type = "bar",
            marker = list(color = c(unname(PAL["climate"]), unname(PAL["economy"]),
                                    unname(PAL["access"]))),
            text = ~paste0(fmt_num(share_pct, 1), "%"), textposition = "outside",
            cliponaxis = FALSE,
            hovertemplate = "%{x}: %{y:.4f}<extra></extra>") %>%
      layout(xaxis = list(title = ""),
             yaxis = list(title = lang_pick("Incremental R2", "R2 tambahan", lg),
                          rangemode = "tozero")) %>%
      plotly_base()
  })

  output$r1_worked <- renderUI({
    lg <- lang(); b <- r1_b()
    mt <- mean(DATA$panel$temp_c)
    me <- unname(b[["temp_c"]] + 2 * b[["temp_sq"]] * mt)
    card <- function(title, value, formula) {
      tags$div(class = "np-card",
        tags$div(class = "lbl", title),
        tags$div(class = "big", value),
        tags$div(class = "formula", formula))
    }
    gas <- unname(b[["gas_usd_gal"]]); un <- unname(b[["unemployment_pct"]])
    fr  <- unname(b[["free_dummy"]]);    se <- unname(b[["sentiment_index"]])
    tagList(
      card(lang_pick("+1 °C at the sample mean", "+1 °C pada rata-rata sampel", lg),
           fmt_pct(100 * (exp(me) - 1), 2),
           sprintf("b1 + 2*b2*T = %.5f + 2*(%.6f)*%.2f = %.5f -> e^%.5f - 1", b[["temp_c"]], b[["temp_sq"]], mt, me, me)),
      card(lang_pick("+1 USD per gallon of gas", "+1 USD per galon bensin", lg),
           fmt_pct(100 * (exp(gas) - 1), 2),
           sprintf("e^(%.5f) - 1", gas)),
      card(lang_pick("+1 point of unemployment", "+1 poin pengangguran", lg),
           fmt_pct(100 * (exp(un) - 1), 2),
           sprintf("e^(%.5f) - 1", un)),
      card(lang_pick("Fee-free month vs normal month", "Bulan bebas biaya vs bulan biasa", lg),
           fmt_signed(100 * (exp(fr) - 1), 2),
           sprintf("e^(%.5f) - 1", fr)),
      card(lang_pick("+1 point of consumer sentiment", "+1 poin kepercayaan konsumen", lg),
           fmt_signed(100 * (exp(se) - 1), 2),
           sprintf("e^(%.5f) - 1", se))
    )
  })

  output$r1_sensitivity <- renderUI({
    lg <- lang(); s <- DATA$m1_sens
    HTML(paste0(
      "<p style='font-size:13px;line-height:1.65;margin:0 0 10px;'>",
      lang_pick("If the 22 pandemic months are kept and a COVID dummy is added, that dummy comes out <b>positive</b> (+0.48). It is not measuring a boom: the unemployment spike and the collapse in visits move together, and the dummy absorbs the over-prediction. The economic coefficients inflate by roughly ten times at the same time. The last column shows the two specifications side by side.",
           "Jika 22 bulan pandemi dipertahankan dan dummy COVID ditambahkan, dummy itu menjadi <b>positif</b> (+0,48). Itu bukan mengukur ledakan: lonjakan pengangguran dan kejatuhan kunjungan bergerak bersama, dan dummy menyerap kelebihan prediksi. Koefisien ekonomi membesar sekitar sepuluh kali pada saat yang sama. Kolom terakhir menampilkan kedua spesifikasi berdampingan.", lg),
      "</p>",
      "<div class='np-grid'>",
      sprintf("<div class='np-cell'><span>%s</span><b>%s</b></div>",
              lang_pick("Preferred sample", "Sampel utama", lg),
              paste0(fmt_int(s$n_obs[1]), " obs, R2 ", fmt_num(s$r2_within[1], 3))),
      sprintf("<div class='np-cell'><span>%s</span><b>%s</b></div>",
              lang_pick("Full sample with COVID dummy", "Sampel penuh dengan dummy COVID", lg),
              paste0(fmt_int(s$n_obs[2]), " obs, R2 ", fmt_num(s$r2_within[2], 3))),
      sprintf("<div class='np-cell'><span>%s</span><b>%s</b></div>",
              lang_pick("Gasoline coefficient, preferred vs full", "Koefisien bensin, utama vs penuh", lg),
              paste0(fmt_num(s$beta_gasoline[1], 3), " vs ", fmt_num(s$beta_gasoline[2], 3))),
      sprintf("<div class='np-cell'><span>%s</span><b>%s</b></div>",
              lang_pick("COVID dummy in the full sample", "Dummy COVID pada sampel penuh", lg),
              fmt_num(s$beta_covid[2], 3)),
      "</div>",
      "<p class='np-note'>",
      lang_pick("H8 is therefore answered on page 5 with observed data, not with a coefficient that has the wrong sign.",
           "Karena itu H8 dijawab pada halaman 5 dengan data observasi, bukan dengan koefisien yang tandanya salah.", lg),
      "</p>"))
  })

  output$r1_tests <- renderDT({
    lg <- lang(); d <- DATA$m1_tests
    out <- data.frame(
      Test = d$test,
      Statistic = fmt_num(d$statistic, 2),
      df = d$df,
      `p` = fmt_p(d$p_value),
      Verdict = d$verdict,
      check.names = FALSE
    )
    datatable(out, rownames = FALSE,
              options = list(pageLength = 6, scrollX = TRUE, dom = "t"))
  })

  output$r1_vif <- renderDT({
    lg <- lang(); d <- DATA$m1_vif
    out <- data.frame(
      Variable = if (lg == "id") d$label_id else d$label_en,
      VIF = fmt_num(d$vif, 2),
      Flag = ifelse(d$flag, lang_pick("above 10", "di atas 10", lg), ""),
      check.names = FALSE
    )
    datatable(out, rownames = FALSE, options = list(pageLength = 10, dom = "t"))
  })

  output$r1_hyp <- renderDT({
    lg <- lang()
    d <- hypothesis_rows(lg)
    d$verdict_html <- badge(d$status, d$verdict)
    out <- data.frame(
      ID = d$id,
      Hypothesis = d$hypothesis,
      Expected = d$expected,
      `Estimate` = d$result,
      Verdict = d$verdict_html,
      check.names = FALSE
    )
    datatable(out, rownames = FALSE, escape = FALSE,
              options = list(pageLength = 9, scrollX = TRUE, dom = "t",
                             columnDefs = list(list(width = "30%", targets = 1))))
  })

  # =========================================================================
  # 7. REGRESSION 2
  # =========================================================================
  output$r2_header <- renderUI({
    lg <- lang(); f <- DATA$m2_fit; eq <- DATA$equations$equation[DATA$equations$model == "Model 2"]
    HTML(paste0(
      "<div class='eqbox'>", eq, "</div>",
      "<p style='font-size:12.5px;color:#6B6F6D;margin:10px 0 0;'>",
      lang_pick("Park and year fixed effects remove permanent differences between parks and common national shocks. What remains is whether a park earns more in years when it receives more visits.",
           "Efek tetap taman dan tahun menghapus perbedaan permanen antar taman serta guncangan nasional yang sama. Yang tersisa adalah apakah taman memperoleh lebih banyak pada tahun dengan kunjungan lebih tinggi.", lg),
      "</p>",
      "<div class='np-grid3' style='margin-top:10px;'>",
      "<div class='np-cell'><span>", lang_pick("Observations", "Observasi", lg), "</span><b>", fmt_int(f$n_obs), "</b></div>",
      "<div class='np-cell'><span>", lang_pick("Parks", "Taman", lg), "</span><b>", f$n_parks, "</b></div>",
      "<div class='np-cell'><span>Within R2", "</span><b>", fmt_num(f$r2_within, 3), "</b></div>",
      "<div class='np-cell'><span>", lang_pick("Period", "Periode", lg), "</span><b>", f$sample, "</b></div>",
      "<div class='np-cell'><span>", lang_pick("Estimator", "Estimator", lg), "</span><b style='font-size:12px;'>", f$estimator, "</b></div>",
      "<div class='np-cell'><span>", lang_pick("Standard errors", "Galat baku", lg), "</span><b style='font-size:12px;'>", f$se_method, "</b></div>",
      "</div>"))
  })

  output$r2_coef_note <- renderUI({
    lg <- lang(); d <- DATA$m2_coef[1, ]
    help_box(lg,
      paste0("<p>There is only one coefficient: the <b>elasticity</b>. A 1% increase in recreation visits is associated with a <b>",
             fmt_num(d$estimate, 3), "%</b> increase in real visitor spending. The 95% interval is [", fmt_num(d$ci_low, 3), "; ",
             fmt_num(d$ci_high, 3), "], which contains 1 - so the data are consistent with spending scaling in proportion to visits.</p>",
             "<p>The standard error is clustered by park; p is far below 0.001. Elasticity is not a dollar amount: it says nothing about how big a park is, only how spending moves when its visits move.</p>"),
      paste0("<p>Hanya ada satu koefisien: <b>elastisitas</b>. Kenaikan 1% kunjungan rekreasi berkaitan dengan kenaikan <b>",
             fmt_num(d$estimate, 3), "%</b> belanja wisatawan riil. Selang 95% adalah [", fmt_num(d$ci_low, 3), "; ",
             fmt_num(d$ci_high, 3), "], yang memuat 1 - sehingga data konsisten dengan belanja yang naik sebanding kunjungan.</p>",
             "<p>Galat baku dikelompokkan per taman; p jauh di bawah 0,001. Elastisitas bukan jumlah dolar: ia tidak mengatakan seberapa besar taman, hanya bagaimana belanja bergerak ketika kunjungannya bergerak.</p>"),
      title_en = "How to read the coefficient", title_id = "Cara membaca koefisien")
  })

  output$r2_worked_note <- renderUI({
    lg <- lang()
    tags$p(class = "np-note", style = "margin: 0 0 10px;",
      lang_pick("All figures are in 2024 dollars. The +10% example uses the exact conversion (1.10^elasticity - 1), not 10 x elasticity. The dollar figure is what that percentage is worth at the average park-year.",
                "Semua angka dalam dolar 2024. Contoh +10% memakai konversi persis (1,10^elastisitas - 1), bukan 10 x elastisitas. Angka dolar adalah nilai persentase itu pada taman-tahun rata-rata.", lg))
  })

  output$r2_scatter_note <- renderUI({
    lg <- lang()
    eps <- fmt_num(DATA$m2_coef$estimate[1], 3)
    help_box(lg,
      paste0("<p>Each dot is one park-year; both axes are logs. The <b>dotted line</b> is a plain OLS fit through the whole cloud (slope about 0.72): it mixes differences between parks with differences over time. ",
             "The <b>solid line</b> is the within estimate reported above (slope ", eps, ") after park and year means are removed - that is the elasticity, and it is steeper because it compares a park with itself.</p>",
             "<p>Dots above the solid line earned more spending than their visit count predicts - usually parks with lodging and tours in the gateway economy. Dots below it are day-trip parks where visitors spend less locally.</p>"),
      paste0("<p>Setiap titik adalah satu taman-tahun; kedua sumbu dalam log. <b>Garis titik-titik</b> adalah OLS biasa melalui seluruh sebaran (kemiringan sekitar 0,72): ia mencampur perbedaan antar taman dengan perbedaan antar waktu. ",
             "<b>Garis penuh</b> adalah estimasi within yang dilaporkan di atas (kemiringan ", eps, ") setelah rata-rata taman dan tahun dihapus - itulah elastisitasnya, dan lebih curam karena membandingkan taman dengan dirinya sendiri.</p>",
             "<p>Titik di atas garis penuh memperoleh belanja lebih banyak daripada yang diprediksi jumlah kunjungannya - biasanya taman dengan penginapan dan tur di ekonomi penyangga. Titik di bawahnya adalah taman kunjungan sehari yang belanja lokalnya lebih kecil.</p>"),
      title_en = "How to read the cloud", title_id = "Cara membaca sebaran")
  })

  output$r2_pervisit_note <- renderUI({
    lg <- lang(); med <- median(DATA$park_summary$spending_per_visit_latest, na.rm = TRUE)
    help_box(lg,
      paste0("<p>The 12 parks with the highest spending per visit in 2024. Across all 63 parks the median is <b>$", fmt_num(med, 0),
             "</b>. A high bar means the gateway economy captures more per visitor - lodging, guided tours, restaurants - not that the park is busier.</p>",
             "<p>Use this chart to choose a market, not a destination: the same 100,000 visits are worth very different amounts depending on where they arrive.</p>"),
      paste0("<p>12 taman dengan belanja per kunjungan tertinggi pada 2024. Di antara 63 taman, mediannya <b>$", fmt_num(med, 0),
             "</b>. Batang tinggi berarti ekonomi penyangga menangkap lebih banyak per wisatawan - penginapan, tur berpemandu, restoran - bukan berarti tamannya lebih ramai.</p>",
             "<p>Gunakan grafik ini untuk memilih pasar, bukan destinasi: 100.000 kunjungan yang sama bernilai sangat berbeda tergantung di mana kedatangannya.</p>"),
      title_en = "How to read the bars", title_id = "Cara membaca batang")
  })

  output$r2_trend_note <- renderUI({
    lg <- lang()
    help_box(lg,
      paste0("<p>Bars are total real visitor spending across the parks in the filter; the line is the number of jobs the same spending is estimated to support, read on the right axis. ",
             "The 2020-2021 dip is the pandemic. By 2024 spending is above the 2019 level in most filters.</p>",
             "<p>This is NPS's estimate of visitor spending in gateway communities, not park revenue or ticket sales. Jobs are modelled from that spending, not counted one by one.</p>"),
      paste0("<p>Batang adalah total belanja wisatawan riil pada taman di filter; garis adalah jumlah lapangan kerja yang diperkirakan didukung belanja itu, dibaca pada sumbu kanan. ",
             "Penurunan 2020-2021 adalah pandemi. Pada 2024 belanja sudah di atas level 2019 pada sebagian besar filter.</p>",
             "<p>Ini estimasi NPS atas belanja wisatawan di kota penyangga, bukan pendapatan taman atau penjualan tiket. Lapangan kerja dimodelkan dari belanja itu, bukan dihitung satu per satu.</p>"),
      title_en = "How to read the two axes", title_id = "Cara membaca dua sumbu")
  })

  output$r2_rank_note <- renderUI({
    lg <- lang()
    tags$p(class = "np-note", style = "margin: 0 0 10px;",
      lang_pick("Top 15 parks by real spending in 2024. Jobs are NPS estimates for the gateway region. The last column matters: a park can rank high on total because it is busy, not because each visitor spends a lot.",
                "15 taman teratas menurut belanja riil 2024. Lapangan kerja adalah estimasi NPS untuk wilayah penyangga. Kolom terakhir penting: taman bisa berperingkat tinggi karena ramai, bukan karena setiap wisatawan belanja banyak.", lg))
  })

  output$r2_takeaway <- renderUI({
    lg <- lang(); e <- DATA$m2_coef$estimate[1]; lo <- DATA$m2_coef$ci_low[1]; hi <- DATA$m2_coef$ci_high[1]
    ten <- DATA$m2_worked$effect_value[DATA$m2_worked$id == "ten_pct"]
    dollars <- DATA$m2_worked$effect_value[DATA$m2_worked$id == "dollar"]
    mean_spend <- mean(DATA$spending$spending_real_usd, na.rm = TRUE)
    p_spv <- DATA$m2_spv$p_value[1]
    cv_spv <- 100 * DATA$m2_spv$median_cv_spending_per_visit[1]
    spv <- DATA$park_summary$spending_per_visit_latest
    med_spv <- median(spv, na.rm = TRUE); lo_spv <- min(spv, na.rm = TRUE); hi_spv <- max(spv, na.rm = TRUE)
    items <- if (lg == "id") c(
      paste0("<b>Belanja bergerak hampir sebanding dengan kunjungan.</b> Elastisitas ", fmt_num(e, 3),
             " (95% CI ", fmt_num(lo, 3), "-", fmt_num(hi, 3), "). Intervalnya memuat 1, dan uji ekuivalen pada belanja per kunjungan memberi p = ", fmt_p(p_spv),
             ", jadi keseimbangan proporsional tidak bisa ditolak."),
      paste0("<b>Sebagian itu memang melekat pada data.</b> NPS menyusun seri belanja dari kunjungan dikali belanja rata-rata per pengunjung, dan di dalam satu taman belanja per kunjungan hanya berubah sekitar ",
             fmt_num(cv_spv, 1), "% (median antar tahun). Koefisien mendekati 1 karena itu lebih merupakan sifat data daripada temuan perilaku - jangan dibaca sebagai bukti bahwa setiap kunjungan tambahan otomatis membelanjakan uang sebanyak itu."),
      paste0("<b>Yang informatif adalah levelnya, bukan kemiringannya.</b> Belanja per kunjungan berkisar ", fmt_usd(lo_spv), " sampai ", fmt_usd(hi_spv),
             " dengan median ", fmt_usd(med_spv), ". Sebaran inilah yang bisa diubah kota penyangga - penginapan, pemandu, kuliner - sedangkan elastisitasnya hampir tidak."),
      paste0("<b>Dalam dolar, efeknya besar.</b> Kunjungan 10% lebih tinggi berkaitan dengan belanja ", fmt_signed(ten, 2),
             "% lebih tinggi, sekitar ", fmt_usd(dollars), " per taman-tahun pada rata-rata belanja ", fmt_usd(mean_spend), " (dolar 2024)."),
      "<b>Ini bukan neraca sebab-akibat.</b> Belanja dan kunjungan saling memengaruhi: kapasitas penginapan dan promosi juga menarik kunjungan. Angka ini berguna untuk perencanaan kapasitas, bukan untuk mengklaim bahwa setiap kunjungan tambahan pasti menghasilkan belanja sebesar itu."
    ) else c(
      paste0("<b>Spending moves almost one-for-one with visits.</b> Elasticity ", fmt_num(e, 3),
             " (95% CI ", fmt_num(lo, 3), "-", fmt_num(hi, 3), "). The interval contains 1, and the equivalent test on spending per visit gives p = ", fmt_p(p_spv),
             ", so exact proportionality cannot be rejected."),
      paste0("<b>Part of that is built into the data.</b> NPS derives its spending series from visits times average spending per visitor, and within a single park spending per visit moves by only about ",
             fmt_num(cv_spv, 1), "% (median across years). A coefficient near 1 is therefore mostly a property of how the series is constructed, not a behavioural finding - it is not evidence that every extra visit spends that much."),
      paste0("<b>What is informative is the level, not the slope.</b> Spending per visit runs from ", fmt_usd(lo_spv), " to ", fmt_usd(hi_spv),
             ", with a median of ", fmt_usd(med_spv), ". That spread is what a gateway town can actually change - lodging, guides, food - while the elasticity is almost fixed."),
      paste0("<b>In dollars, that is large.</b> Ten percent more visits go with ", fmt_signed(ten, 2),
             "% more spending, about ", fmt_usd(dollars), " per park-year at the mean ", fmt_usd(mean_spend), " (2024 dollars)."),
      "<b>This is not a causal balance sheet.</b> Spending and visits reinforce each other: lodging capacity and promotion also attract visits. Use the number for capacity planning, not to claim that every extra visit is guaranteed to spend that much."
    )
    HTML(paste0("<ul style='font-size:12.5px;line-height:1.7;margin:0 0 0 16px;padding:0;color:#6B6F6D;'>",
                paste0("<li style='margin-bottom:6px;'>", items, "</li>", collapse = ""),
                "</ul>",
                "<p class='np-note' style='margin-top:10px;'>",
                lang_pick("Sample: 554 park-years, 63 parks, 2016-2024. 2015 is excluded because there is no CPI base to deflate it; 2025 visitor spending was not published when the data were built. Park and year fixed effects mean the estimate comes from a park's own good and bad years, not from comparing big parks with small ones.",
                     "Sampel: 554 taman-tahun, 63 taman, 2016-2024. 2015 dikeluarkan karena tidak ada basis CPI untuk mendeflasi; belanja wisatawan 2025 belum terbit saat data dibangun. Efek tetap taman dan tahun berarti estimasi berasal dari tahun baik dan buruk taman itu sendiri, bukan dari membandingkan taman besar dengan taman kecil.", lg),
                "</p>"))
  })


  output$r2_coef_table <- renderDT({
    lg <- lang(); d <- DATA$m2_coef
    out <- data.frame(
      Variable = if (lg == "id") d$label_id else d$label_en,
      Coefficient = fmt_num(d$estimate, 4),
      `SE (park)` = fmt_num(d$std_error, 4),
      `p` = fmt_p(d$p_value),
      `95% CI` = paste0("[", fmt_num(d$ci_low, 3), "; ", fmt_num(d$ci_high, 3), "]"),
      check.names = FALSE
    )
    datatable(out, rownames = FALSE, options = list(dom = "t"))
  })

  output$r2_worked <- renderUI({
    lg <- lang(); w <- DATA$m2_worked
    e <- w$effect_value[w$id == "elasticity"]
    card <- function(title, value, formula) {
      tags$div(class = "np-card",
        tags$div(class = "lbl", title),
        tags$div(class = "big", value),
        tags$div(class = "formula", formula))
    }
    tagList(
      card(lang_pick("Elasticity of spending to visits", "Elastisitas belanja terhadap kunjungan", lg),
           fmt_num(e, 4),
           lang_pick("1% more visits -> 0.97% more real spending", "1% kunjungan lebih -> 0,97% belanja riil lebih", lg)),
      card(lang_pick("+10% visits, all parks", "+10% kunjungan, semua taman", lg),
           fmt_signed(w$effect_value[w$id == "ten_pct"], 2),
           sprintf("(1.10^%.4f - 1) = %.4f", e, w$effect_value[w$id == "ten_pct"] / 100)),
      card(lang_pick("Same change at the mean park-year", "Perubahan sama pada taman-tahun rata-rata", lg),
           fmt_usd(w$effect_value[w$id == "dollar"]),
           lang_pick("mean real spending x the 10% effect", "belanja riil rata-rata x efek 10%", lg))
    )
  })

  output$r2_scatter <- renderPlotly({
    lg <- lang()
    d <- DATA$spending %>% filter(!is.na(log_visits), !is.na(log_spending_real))
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    fit <- lm(log_spending_real ~ log_visits, data = d)
    xs <- seq(min(d$log_visits), max(d$log_visits), length.out = 60)
    pooled <- data.frame(x = xs, y = predict(fit, newdata = data.frame(log_visits = xs)))
    # within estimate drawn through the centroid of the cloud, so the reader
    # can see how much steeper it is than the pooled fit
    eps <- DATA$m2_coef$estimate[1]
    fe <- data.frame(x = xs, y = mean(d$log_spending_real) + eps * (xs - mean(d$log_visits)))
    plot_ly() %>%
      add_markers(data = d, x = ~log_visits, y = ~log_spending_real,
                  marker = list(size = 4, opacity = 0.35,
                                color = unname(PAL["economy"])),
                  text = ~paste0(park_name, " ", year),
                  hovertemplate = "%{text}<br>log visits %{x:.2f}<br>log spending %{y:.2f}<extra></extra>") %>%
      add_lines(data = pooled, x = ~x, y = ~y,
                name = lang_pick("Simple OLS fit", "OLS sederhana", lg),
                line = list(color = "#9AA39E", width = 1.8, dash = "dot"),
                hoverinfo = "skip") %>%
      add_lines(data = fe, x = ~x, y = ~y,
                name = lang_pick("Within estimate", "Estimasi within", lg),
                line = list(color = "#112309", width = 2.4),
                hoverinfo = "skip") %>%
      layout(xaxis = list(title = "log(visits)"),
             yaxis = list(title = lang_pick("log(real spending)", "log(belanja riil)", lg)),
             legend = list(orientation = "h", x = 0, y = 1.06, font = list(size = 10))) %>%
      plotly_base()
  })

  output$r2_pervisit <- renderPlotly({
    d <- parks_base()
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    d <- d %>% arrange(desc(spending_per_visit_latest)) %>% head(12) %>% arrange(spending_per_visit_latest)
    plot_ly(d, x = ~spending_per_visit_latest, y = ~reorder(park_name, spending_per_visit_latest),
            type = "bar", orientation = "h",
            marker = list(color = unname(PAL["economy"])),
            hovertemplate = "%{y}: $%{x:,.0f}<extra></extra>") %>%
      layout(xaxis = list(title = lang_pick("USD per visit", "USD per kunjungan", lang())),
             yaxis = list(title = ""), margin = list(l = 140)) %>%
      plotly_base()
  })

  output$r2_trend <- renderPlotly({
    d <- DATA$spending %>% filter(year >= 2016, park_id %in% parks_base()$park_id) %>%
      group_by(year) %>%
      summarise(spend = sum(spending_real_usd, na.rm = TRUE),
                jobs = sum(jobs, na.rm = TRUE), .groups = "drop")
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    plot_ly(d, x = ~year) %>%
      add_bars(y = ~spend, name = lang_pick("Real spending", "Belanja riil", lang()),
               marker = list(color = unname(PAL["economy"])),
               hovertemplate = "%{x}: $%{y:,.0f}<extra></extra>") %>%
      add_lines(y = ~jobs, name = lang_pick("Jobs", "Lapangan kerja", lang()),
                yaxis = "y2", line = list(color = "#112309", width = 2.4),
                hovertemplate = "%{x}: %{y:,.0f} jobs<extra></extra>") %>%
      layout(xaxis = list(title = "", dtick = 1),
             yaxis = list(title = lang_pick("Real spending (2024 USD)", "Belanja riil (USD 2024)", lang()),
                          tickformat = "~s"),
             yaxis2 = list(title = lang_pick("Jobs", "Lapangan kerja", lang()),
                           overlaying = "y", side = "right", showgrid = FALSE),
             legend = list(orientation = "h", y = -0.25)) %>%
      plotly_base()
  })

  output$r2_rank <- renderDT({
    d <- DATA$park_summary %>%
      filter(park_id %in% parks_base()$park_id) %>%
      arrange(desc(spending_usd_latest)) %>% head(15)
    if (!nrow(d)) return(datatable(data.frame(Message = no_rows_msg())))
    out <- data.frame(
      Park = d$park_name,
      `Real spending 2024` = fmt_usd(d$spending_usd_latest),
      Jobs = fmt_int(d$jobs_latest),
      `Spending / visit` = fmt_usd(d$spending_per_visit_latest),
      check.names = FALSE
    )
    datatable(out, rownames = FALSE, options = list(pageLength = 8, dom = "t"))
  })

  # =========================================================================
  # 8. PARK FINDER
  # =========================================================================
  pf_weights <- reactive({
    c(quiet = input$pf_w_quiet, weather = input$pf_w_weather,
      dry = input$pf_w_dry, cheap = input$pf_w_cheap,
      steady = input$pf_w_steady, unesco = input$pf_w_unesco,
      near = input$pf_w_near, value = input$pf_w_value)
  })

  # slider defaults, used both by the UI and by the reset button so that
  # "reset" restores the starting ranking instead of flattening every weight
  PF_W_DEFAULT <- c(quiet = 3, weather = 3, dry = 2, cheap = 3,
                    steady = 3, unesco = 1, near = 2, value = 2)

  observeEvent(input$pf_reset, {
    for (k in names(PF_W_DEFAULT))
      updateSliderInput(session, paste0("pf_w_", k), value = unname(PF_W_DEFAULT[k]))
  })

  pf_res <- reactive({
    d <- parks_base()
    if (!nrow(d)) return(NULL)
    finder_scores(d, pf_weights())
  })

  output$pf_intro <- renderUI({
    lg <- lang()
    HTML(paste0("<p style='font-size:13px;line-height:1.65;margin:0 0 8px;'>",
      lang_pick("Each factor is converted to a 0-1 percentile across the parks that pass the region, type and UNESCO filters. The score is a weighted average, so moving a slider to 0 removes that factor entirely. The weights are yours: the dashboard does not claim an objectively best park.",
           "Setiap faktor diubah menjadi persentil 0-1 di antara taman yang lolos filter wilayah, jenis, dan UNESCO. Skor adalah rata-rata berbobot, sehingga menggeser slider ke 0 menghapus faktor itu sepenuhnya. Bobotnya milik Anda: dasbor tidak mengklaim ada taman terbaik secara objektif.", lg),
      "</p><p style='font-size:12px;line-height:1.6;color:#6B6F6D;margin:0;'>",
      lang_pick("<b>Scope:</b> Focus Park in the sidebar does not apply here. This page always compares all parks that pass the region, type and UNESCO filters, because a ranking of one park has nothing to compare.",
           "<b>Cakupan:</b> Focus Park di sidebar tidak berlaku di sini. Halaman ini selalu membandingkan semua taman yang lolos filter wilayah, jenis, dan UNESCO, karena peringkat atas satu taman tidak punya pembanding.", lg),
      "</p>"))
  })

  output$pf_note <- renderUI({
    lg <- lang()
    help_box(lg,
      paste0("<p>The score runs 0-100 relative to the filtered set: 70 means this park beats 70% of the other parks on the weighted mix you chose, not 70% of an absolute standard. ",
             "<b>Main reason</b> and <b>Second reason</b> are the two factors contributing most at the current weights; set a weight to 0 and that factor drops out completely.</p>",
             "<p>Best months are the park's own three busiest months, so they reflect its climate, not the national average. The table is sortable: click any heading.</p>"),
      paste0("<p>Skor 0-100 bersifat relatif terhadap kumpulan yang difilter: 70 berarti taman ini mengalahkan 70% taman lain pada campuran berbobot yang Anda pilih, bukan 70% dari standar absolut. ",
             "<b>Alasan utama</b> dan <b>Alasan kedua</b> adalah dua faktor yang paling berkontribusi pada bobot saat ini; atur bobot ke 0 dan faktor itu hilang sepenuhnya.</p>",
             "<p>Bulan terbaik adalah tiga bulan paling ramai milik taman itu sendiri, jadi mencerminkan iklimnya, bukan rata-rata nasional. Tabel bisa diurutkan: klik judul kolom.</p>"),
      title_en = "How to read the ranking", title_id = "Cara membaca peringkat")
  })

  output$pf_plot <- renderPlotly({
    d <- pf_res()
    if (is.null(d) || !nrow(d)) return(empty_plot(no_rows_msg()))
    g <- head(d, 10) %>% arrange(score)
    plot_ly(g, x = ~score_100, y = ~reorder(park_name, score_100),
            type = "bar", orientation = "h",
            marker = list(color = unname(PAL["climate"])),
            text = ~score_100, textposition = "outside", cliponaxis = FALSE,
            hovertemplate = "%{y}: %{x:.1f}<extra></extra>") %>%
      layout(xaxis = list(title = lang_pick("Score (0-100)", "Skor (0-100)", lang()),
                          range = c(0, 105)),
             yaxis = list(title = ""), margin = list(l = 140)) %>%
      plotly_base()
  })

  output$pf_table <- renderDT({
    lg <- lang(); d <- pf_res()
    if (is.null(d) || !nrow(d)) return(datatable(data.frame(Message = no_rows_msg())))
    out <- data.frame(
      Rank = seq_len(nrow(d)),
      Park = d$park_name,
      Score = fmt_num(d$score_100, 1),
      `Main reason` = factor_label(d$top1, lg),
      `Second reason` = factor_label(d$top2, lg),
      check.names = FALSE
    )
    datatable(out, rownames = FALSE,
              options = list(pageLength = 10, scrollX = TRUE, dom = "tp"))
  })

  output$pf_cards <- renderUI({
    lg <- lang(); d <- pf_res()
    if (is.null(d) || !nrow(d)) return(NULL)
    g <- head(d, 5)
    cards <- lapply(seq_len(nrow(g)), function(i) {
      p <- DATA$park_summary[DATA$park_summary$park_id == g$park_id[i], ]
      bm <- DATA$panel %>% filter(park_id == g$park_id[i]) %>%
        group_by(month) %>% summarise(v = mean(recreation_visits), .groups = "drop") %>%
        arrange(desc(v)) %>% head(3)
      tags$div(class = "np-card",
        tags$div(style = "display:flex;justify-content:space-between;align-items:baseline;",
          tags$b(paste0(i, ". ", g$park_name[i]), style = "font-size:14px;color:#112309;"),
          tags$span(paste0("Score ", fmt_num(g$score_100[i], 1)),
                    style = "font-weight:700;color:#3A6E1C;")),
        tags$p(style = "font-size:12.5px;color:#6B6F6D;margin:6px 0 4px;",
          lang_pick("Why it ranks here: ", "Mengapa di sini: ", lg),
          paste(factor_label(c(g$top1[i], g$top2[i]), lg), collapse = " + "),
          ". ",
          lang_pick("Best months: ", "Bulan terbaik: ", lg),
          paste(month_name(bm$month, lg), collapse = ", "), "."),
        tags$div(class = "meta",
          paste0(fmt_int(p$total_visits_period), " ", lang_pick("visits", "kunjungan", lg), " | ",
                 fmt_pct(100 * p$recovery_ratio, 0), " ", lang_pick("recovery", "pemulihan", lg), " | ",
                 fmt_int(p$distance_metro_km), " ", lang_pick("km to metro", "km ke metro", lg), " | ",
                 fmt_usd(p$spending_per_visit_latest), lang_pick("/visit", "/kunjungan", lg))))
    })
    tagList(cards)
  })

  # =========================================================================
  # 9. BUSINESS IDEAS
  # =========================================================================
  bz_all <- reactive(business_ideas(DATA$park_summary))

  bz_filtered <- reactive({
    d <- bz_all()
    if (!identical(input$bz_park, "all")) d <- d[d$park_id == input$bz_park, ]
    d
  })

  output$bz_intro <- renderUI({
    lg <- lang()
    HTML(paste0("<p style='font-size:13px;line-height:1.65;margin:0 0 8px;'>",
      lang_pick("These are not generic business ideas. Each one is triggered by a threshold this park actually crosses, and the sentence under it quotes the park's own number, so a reader can check it against page 2 or page 5. The score ranks parks, not ideas.",
           "Ini bukan ide bisnis umum. Setiap ide dipicu oleh ambang yang benar-benar dilalui taman ini, dan kalimat di bawahnya mengutip angka taman itu sendiri, sehingga pembaca dapat memeriksanya di halaman 2 atau 5. Skor memeringkat taman, bukan ide.", lg),
      "</p><p style='font-size:12px;line-height:1.6;color:#6B6F6D;margin:0;'>",
      lang_pick("<b>Scope:</b> the sidebar's Focus Park does not filter this page. Use the <i>Park</i> selector on the left to look at one park, or leave it on All parks to see the strongest opportunities first.",
           "<b>Cakupan:</b> Focus Park di sidebar tidak menyaring halaman ini. Gunakan pemilih <i>Taman</i> di kiri untuk melihat satu taman, atau biarkan All parks untuk melihat peluang terkuat lebih dulu.", lg),
      "</p>"))
  })

  output$bz_note <- renderUI({
    lg <- lang()
    help_box(lg,
      paste0("<p><b>Score</b> is 0-100 relative to the 63 parks: 30% seasonality, 25% spending per visit, 20% remoteness, 15% recovery gap, 10% market size. ",
             "<b>Based on</b> quotes the number that triggered the idea, and <b>Form</b> says what to build. Each park shows at most three ideas, so the table is a shortlist, not a market study.</p>",
             "<p>Use the CSV download for sorting and filtering outside the dashboard. Treat the score as a conversation starter: the next step is checking local permits, land status and seasonality on the ground.</p>"),
      paste0("<p><b>Skor</b> adalah 0-100 relatif terhadap 63 taman: 30% musiman, 25% belanja per kunjungan, 20% keterpencilan, 15% jarak pemulihan, 10% ukuran pasar. ",
             "<b>Berdasarkan</b> mengutip angka pemicu ide, dan <b>Bentuk</b> menyebut apa yang dibangun. Setiap taman menampilkan paling banyak tiga ide, jadi tabel ini adalah daftar pendek, bukan studi pasar.</p>",
             "<p>Gunakan unduhan CSV untuk mengurutkan dan menyaring di luar dasbor. Perlakukan skor sebagai pembuka percakapan: langkah berikutnya adalah memeriksa izin lokal, status lahan, dan musiman di lapangan.</p>"),
      title_en = "How to read the ideas", title_id = "Cara membaca ide")
  })

  output$bz_featured <- renderUI({
    lg <- lang(); d <- bz_filtered()
    if (!nrow(d)) return(NULL)
    g <- head(d, 3)
    tagList(lapply(seq_len(nrow(g)), function(i) {
      tags$div(class = "np-idea",
        tags$h5(if (lg == "id") g$idea_id[i] else g$idea_en[i]),
        tags$p(if (lg == "id") g$why_id[i] else g$why_en[i]),
        tags$div(class = "meta",
          tags$b(lang_pick("Form: ", "Bentuk: ", lg)),
          if (lg == "id") g$form_id[i] else g$form_en[i], " | ",
          tags$b(lang_pick("Track: ", "Pantau: ", lg)),
          if (lg == "id") g$track_id[i] else g$track_en[i], " | ",
          tags$b(lang_pick("Park: ", "Taman: ", lg)), g$park_name[i]))
    }))
  })

  output$bz_table <- renderDT({
    lg <- lang(); d <- bz_filtered()
    if (!nrow(d)) return(datatable(data.frame(Message = no_rows_msg())))
    out <- data.frame(
      Park = d$park_name,
      Score = fmt_num(d$opportunity, 1),
      Idea = if (lg == "id") d$idea_id else d$idea_en,
      `Based on` = if (lg == "id") d$why_id else d$why_en,
      Form = if (lg == "id") d$form_id else d$form_en,
      check.names = FALSE
    )
    datatable(out, rownames = FALSE,
              options = list(pageLength = 12, scrollX = TRUE, dom = "tp"))
  })

  output$bz_plot <- renderPlotly({
    d <- bz_all() %>% group_by(park_name) %>%
      summarise(score = max(opportunity), .groups = "drop") %>%
      arrange(desc(score)) %>% head(15) %>% arrange(score)
    if (!nrow(d)) return(empty_plot(no_rows_msg()))
    plot_ly(d, x = ~score, y = ~reorder(park_name, score), type = "bar",
            orientation = "h", marker = list(color = unname(PAL["economy"])),
            text = ~score, textposition = "outside", cliponaxis = FALSE,
            hovertemplate = "%{y}: %{x:.1f}<extra></extra>") %>%
      layout(xaxis = list(title = lang_pick("Opportunity score", "Skor peluang", lang()),
                          range = c(0, 105)),
             yaxis = list(title = ""), margin = list(l = 150)) %>%
      plotly_base()
  })

  output$bz_download <- downloadHandler(
    filename = function() paste0("np_business_ideas_", Sys.Date(), ".csv"),
    content = function(file) {
      d <- bz_filtered() %>%
        select(park_id, park_name, opportunity, kind,
               idea_en, idea_id, why_en, why_id, form_en, form_id, track_en, track_id)
      readr::write_csv(d, file)
    }
  )

  # =========================================================================
  # 10. ABOUT
  # =========================================================================
  output$ab_intro <- renderUI({
    lg <- lang()
    HTML(paste0("<p style='font-size:13px;line-height:1.65;margin:0;'>",
      lang_pick("Ten source files were audited before anything was charted. Three problems changed the analysis: spending is reported in thousands of dollars, four park sizes are written in hundreds of acres, and the mental-health file had its decimals stripped. All three are repaired in code and disclosed in the cleaning log below. The entrance-fee table has no year dimension, which is why fees appear in this documentation but not as a monthly regressor.",
           "Sepuluh berkas sumber diaudit sebelum apa pun digrafikkan. Tiga masalah mengubah analisis: belanja dilaporkan dalam ribuan dolar, empat ukuran taman ditulis dalam ratusan acre, dan berkas kesehatan mental kehilangan desimalnya. Ketiganya diperbaiki di dalam kode dan diungkap pada catatan pembersihan di bawah. Tabel biaya masuk tidak memiliki dimensi tahun, sehingga biaya muncul di dokumentasi ini tetapi tidak sebagai regresor bulanan.", lg),
      "</p>"))
  })

  output$ab_sources <- renderDT({
    d <- data.frame(
      File = c("Data Pengunjung Taman Nasional", "Data suhu dan curah hujan",
               "Data Kebakaran", "Data Ekonomi Amerika Serikat",
               "Data Spending Effect Visitor", "Data Taman AS", "Data Unesco",
               "Data Biaya Taman Nasional", "Data Covid-19", "Data kesehatan mental"),
      Provider = c("NPS recreation visits", "Open-Meteo / NASA POWER", "NASA FIRMS",
                   "FRED / BLS / U. Michigan", "NPS Visitor Spending Effects",
                   "NPS park master", "UNESCO", "NPS fees", "CDC provisional deaths",
                   "CDC BRFSS"),
      Coverage = c("2016-2025 monthly, 63 parks", "2016-2025 monthly, 63 parks",
                   "2016-2025 monthly, 25 km radius", "2016-2025 monthly, national",
                   "2015-2024 annual, 63 parks", "park snapshot", "park snapshot",
                   "park snapshot", "2016-2025 weekly, by state",
                   "2016-2024 annual, by state"),
      Unit = c("visits per park-month", "degrees C, mm", "fire points, days",
               "USD, %, index", "thousand USD", "acres", "flag and year",
               "USD per vehicle", "deaths", "days, %"),
      check.names = FALSE
    )
    datatable(d, rownames = FALSE,
              options = list(pageLength = 10, scrollX = TRUE, dom = "t"))
  })

  output$ab_vars <- renderDT({
    d <- data.frame(
      Variable = c("recreation_visits", "log_visits", "temp_c / temp_sq",
                   "precip_mm", "free_dummy", "gas_usd_gal", "unemployment_pct",
                   "sentiment_index", "log_real_disp_income",
                   "covid_dummy", "fire_days", "spending_real_usd", "log_visits (M2)"),
      Definition = c("Monthly recreation visits to the park",
                     "log(1 + recreation_visits)",
                     "Mean monthly temperature and its square",
                     "Total monthly precipitation",
                     "1 if the month contains an NPS fee-free day",
                     "U.S. average retail gasoline price",
                     "U.S. unemployment rate",
                     "University of Michigan consumer sentiment",
                     "log real disposable income per capita",
                     "1 during March 2020 - December 2021",
                     "Days with a fire detection within 25 km",
                     "Visitor spending deflated to 2024 USD",
                     "log annual recreation visits"),
      check.names = FALSE
    )
    datatable(d, rownames = FALSE,
              options = list(pageLength = 14, scrollX = TRUE, dom = "t"))
  })

  output$ab_limits <- renderUI({
    lg <- lang()
    items <- if (lg == "id") c(
      "Kausalitas terbatas: model within menghapus perbedaan permanen antar taman, tetapi guncangan yang sama di seluruh taman (misalnya resesi) tetap sulit dipisahkan dari tren.",
      "Variabel ekonomi nasional hanya bervariasi menurut waktu. Galat baku per bulan ditampilkan sebagai pembanding, bukan sebagai pengganti.",
      "Biaya masuk adalah potret tunggal tanpa dimensi tahun, sehingga diserap efek tetap taman.",
      "Hari bebas biaya disusun manual dari NPS dan ditandai belum terverifikasi; periksa nps.gov sebelum publikasi.",
      "Data kesehatan mental diperbaiki secara heuristik, bukan dari sumber ulang. Unduh ulang dianjurkan.",
      "Data belanja berakhir 2024 karena laporan NPS 2025 belum terbit.",
      "Empat ukuran taman masih meragukan setelah koreksi (Indiana Dunes, Petrified Forest); periksa ke nps.gov.",
      "Skor pencari taman dan ide bisnis adalah alat bantu keputusan, bukan rekomendasi investasi."
    ) else c(
      "Causality is limited: within estimation removes permanent differences between parks, but nation-wide shocks such as recessions are hard to separate from trend.",
      "The national economic variables vary only over time. Monthly clustered SE are shown as a comparison, not as a replacement.",
      "Entrance fees are a single snapshot with no year dimension, so they are absorbed by park fixed effects.",
      "Fee-free days were compiled manually from NPS and are flagged unverified; check nps.gov before publication.",
      "Mental-health values were repaired heuristically, not re-downloaded. A fresh download is recommended.",
      "Spending data end in 2024 because the 2025 NPS report has not been published.",
      "Four park sizes remain doubtful after correction (Indiana Dunes, Petrified Forest); check nps.gov.",
      "The finder and business scores are decision aids, not investment advice."
    )
    tags$ul(style = "font-size:12.5px;line-height:1.6;padding-left:18px;margin:0;",
            lapply(items, tags$li))
  })

  output$dl_panel <- downloadHandler(
    filename = function() paste0("np_panel_filtered_", Sys.Date(), ".csv"),
    content = function(file) readr::write_csv(panel_f(), file)
  )
  output$dl_parks <- downloadHandler(
    filename = function() "np_park_summary.csv",
    content = function(file) file.copy(file.path(CLEAN_DIR, "park_summary.csv"), file)
  )
  output$dl_coef <- downloadHandler(
    filename = function() "np_model1_coefficients.csv",
    content = function(file) file.copy(file.path(CLEAN_DIR, "model1_coef.csv"), file)
  )
}

# ---------------------------------------------------------------------------
# hypothesis table, computed from the stored estimates so numbers never drift
# ---------------------------------------------------------------------------
hypothesis_rows <- function(lg) {
  b <- setNames(DATA$m1_coef$estimate, DATA$m1_coef$term)
  p <- setNames(DATA$m1_coef$p_value, DATA$m1_coef$term)
  e <- DATA$m2_coef$estimate[1]
  pe <- DATA$m2_coef$p_value[1]

  v2019 <- sum(DATA$panel$recreation_visits[DATA$panel$year == 2019])
  v2020 <- sum(DATA$panel$recreation_visits[DATA$panel$year == 2020])
  drop20 <- 100 * (v2020 / v2019 - 1)

  st <- function(pv, good_positive = TRUE) {
    if (is.na(pv)) return("partial")
    if (pv < 0.05) return("ok")
    if (pv < 0.10) return("partial")
    "no"
  }

  h_en <- c(
    "Temperature affects visits, probably non-linearly",
    "Precipitation affects visits",
    "Gasoline price affects visits",
    "Unemployment rate affects visits",
    "Consumer confidence affects visits",
    "Disposable income affects visits",
    "Fee-free entrance days affect visits",
    "The COVID-19 period affects visits",
    "Visits affect visitor spending and jobs")
  h_id <- c(
    "Suhu berpengaruh terhadap kunjungan, kemungkinan non-linear",
    "Curah hujan berpengaruh terhadap kunjungan",
    "Harga bensin berpengaruh terhadap kunjungan",
    "Tingkat pengangguran berpengaruh terhadap kunjungan",
    "Kepercayaan konsumen berpengaruh terhadap kunjungan",
    "Pendapatan disposabel berpengaruh terhadap kunjungan",
    "Hari bebas biaya masuk berpengaruh terhadap kunjungan",
    "Periode COVID-19 berpengaruh terhadap kunjungan",
    "Kunjungan berpengaruh terhadap belanja wisatawan dan lapangan kerja")
  ex_en <- c("Positive, then negative", "Negative", "Negative", "Negative",
             "Positive", "Positive", "Positive", "Negative", "Positive")
  ex_id <- c("Positif, lalu negatif", "Negatif", "Negatif", "Negatif",
             "Positif", "Positif", "Positif", "Negatif", "Positif")

  turn <- -b[["temp_c"]] / (2 * b[["temp_sq"]])

  res_en <- c(
    sprintf("b = %.3f (p %s); b2 = %.4f (p %s); turning point %.1f C",
            b[["temp_c"]], fmt_p(p[["temp_c"]]), b[["temp_sq"]], fmt_p(p[["temp_sq"]]), turn),
    sprintf("b = %.4f (p %s)", b[["precip_mm"]], fmt_p(p[["precip_mm"]])),
    sprintf("b = %.3f (p %s)", b[["gas_usd_gal"]], fmt_p(p[["gas_usd_gal"]])),
    sprintf("b = %.3f (p %s)", b[["unemployment_pct"]], fmt_p(p[["unemployment_pct"]])),
    sprintf("b = %.4f (p %s)", b[["sentiment_index"]], fmt_p(p[["sentiment_index"]])),
    sprintf("b = %.3f (p %s), sign opposite", b[["log_real_disp_income"]],
            fmt_p(p[["log_real_disp_income"]])),
    sprintf("b = %.3f (p %s); +%.1f%% visits", b[["free_dummy"]],
            fmt_p(p[["free_dummy"]]), 100 * (exp(b[["free_dummy"]]) - 1)),
    sprintf("Not in preferred model; 2020 visits %.1f%% vs 2019", drop20),
    sprintf("elasticity = %.3f (p %s)", e, fmt_p(pe)))

  res_id <- c(
    sprintf("b = %.3f (p %s); b2 = %.4f (p %s); titik balik %.1f C",
            b[["temp_c"]], fmt_p(p[["temp_c"]]), b[["temp_sq"]], fmt_p(p[["temp_sq"]]), turn),
    sprintf("b = %.4f (p %s)", b[["precip_mm"]], fmt_p(p[["precip_mm"]])),
    sprintf("b = %.3f (p %s)", b[["gas_usd_gal"]], fmt_p(p[["gas_usd_gal"]])),
    sprintf("b = %.3f (p %s)", b[["unemployment_pct"]], fmt_p(p[["unemployment_pct"]])),
    sprintf("b = %.4f (p %s)", b[["sentiment_index"]], fmt_p(p[["sentiment_index"]])),
    sprintf("b = %.3f (p %s), tanda berlawanan", b[["log_real_disp_income"]],
            fmt_p(p[["log_real_disp_income"]])),
    sprintf("b = %.3f (p %s); +%.1f%% kunjungan", b[["free_dummy"]],
            fmt_p(p[["free_dummy"]]), 100 * (exp(b[["free_dummy"]]) - 1)),
    sprintf("Tidak ada di model utama; kunjungan 2020 %.1f%% vs 2019", drop20),
    sprintf("elastisitas = %.3f (p %s)", e, fmt_p(pe)))

  status <- c(st(p[["temp_c"]]) == "ok" && st(p[["temp_sq"]]) == "ok",
              p[["precip_mm"]] < 0.05, p[["gas_usd_gal"]] < 0.05,
              p[["unemployment_pct"]] < 0.05, p[["sentiment_index"]] < 0.05,
              p[["log_real_disp_income"]] < 0.05, p[["free_dummy"]] < 0.10,
              TRUE, pe < 0.05)
  status <- ifelse(status, "ok",
                   ifelse(p[c("temp_c", "precip_mm", "gas_usd_gal",
                              "unemployment_pct", "sentiment_index",
                              "log_real_disp_income", "free_dummy", "temp_c", "log_visits")]
                          [seq_along(status)] < 0.10, "partial", "no"))
  status[7] <- if (p[["free_dummy"]] < 0.10 && p[["free_dummy"]] >= 0.05) "partial" else status[7]

  ver_en <- c("Supported: inverted U", "Direction holds, not significant (primary SE)", "Rejected",
              "Rejected", "Rejected", "Rejected (wrong sign)",
              "Weakly supported (10%)", "Supported by observed data",
              "Supported for spending; jobs descriptive")
  ver_id <- c("Didukung: U terbalik", "Arah sesuai, tidak signifikan (SE utama)", "Ditolak",
              "Ditolak", "Ditolak", "Ditolak (tanda salah)",
              "Didukung lemah (10%)", "Didukung data observasi",
              "Didukung untuk belanja; lapangan kerja deskriptif")

  tibble(
    id = paste0("H", 1:9),
    hypothesis = if (lg == "id") h_id else h_en,
    expected = if (lg == "id") ex_id else ex_en,
    result = if (lg == "id") res_id else res_en,
    status, verdict = if (lg == "id") ver_id else ver_en
  )
}

badge <- function(status, label) {
  cls <- vapply(status, function(s) {
    switch(as.character(s), ok = "badge-ok", partial = "badge-partial",
           no = "badge-no", "badge-info")
  }, character(1))
  paste0("<span class='badge-np ", cls, "'>", label, "</span>")
}

shinyApp(ui, server)
