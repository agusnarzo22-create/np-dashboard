# =============================================================================
# config.R  --  Shared constants for the whole project
# Project : U.S. National Parks Access Dashboard
# Run every script from the project root (the folder that contains Data/).
# =============================================================================

PROJECT_ROOT <- normalizePath(".")
RAW_DIR      <- file.path(PROJECT_ROOT, "Data")
CLEAN_DIR    <- file.path(PROJECT_ROOT, "data_clean")
MODEL_DIR    <- file.path(PROJECT_ROOT, "data_clean")
dir.create(CLEAN_DIR, showWarnings = FALSE, recursive = TRUE)

# Study window fixed by the research design: Jan 2016 - Dec 2025
PERIOD_START <- as.Date("2016-01-01")
PERIOD_END   <- as.Date("2025-12-01")

# COVID-19 window used for the dummy variable in Model 1
COVID_START <- as.Date("2020-03-01")
COVID_END   <- as.Date("2021-12-01")

raw_path <- function(f) file.path(RAW_DIR, f)

# ---------------------------------------------------------------------------
# 1. Park-name harmonisation
#    IRMA writes "National Park of American Samoa"; every other source writes
#    "American Samoa".  Without this map that park silently drops out of joins.
# ---------------------------------------------------------------------------
# Characters that appear as apostrophes, or as UTF-8 mojibake, in the source
# files.  They are built at runtime so this file stays pure ASCII: a literal
# curly apostrophe makes R warn "unable to translate ... to native encoding"
# on Windows, which clutters every script run.
CURLY_APOS  <- intToUtf8(0x2019)
STRIP_CHARS <- paste0("[",
                      intToUtf8(c(0x2018, 0x2019, 0x02BB, 0x27, 0xCA, 0xBB, 0xA0)),
                      "]")

PARK_ALIASES <- c(
  "National Park of American Samoa" = "American Samoa",
  "American Samoa National Park"    = "American Samoa",
  "Hawaii Volcanoes"                = "Hawaii Volcanoes",
  "Hawai'i Volcanoes"               = "Hawaii Volcanoes"
)

canonical_park_name <- function(x) {
  x <- trimws(gsub("[[:space:]]+", " ", as.character(x)))
  x <- gsub(CURLY_APOS, "'", x, fixed = TRUE)
  hit <- match(x, names(PARK_ALIASES))
  x[!is.na(hit)] <- unname(PARK_ALIASES[hit[!is.na(hit)]])
  x
}

park_id_of <- function(x) {
  x <- canonical_park_name(x)
  # drop apostrophes rather than turning them into separators, otherwise
  # "Hawai'i Volcanoes" and "Hawaii Volcanoes" become different keys.
  # STRIP_CHARS also covers the mojibake markers from the spending file.
  x <- gsub(STRIP_CHARS, "", x)
  x <- iconv(x, to = "ASCII//TRANSLIT")
  x <- tolower(x)
  x <- gsub("[^a-z0-9]+", "_", x)
  gsub("^_|_$", "", x)
}

# ---------------------------------------------------------------------------
# 2. Numeric parsing that tolerates the mixed formats found in the raw files
# ---------------------------------------------------------------------------
parse_num <- function(x) {
  x <- trimws(as.character(x))
  x <- gsub(",", "", x, fixed = TRUE)      # thousands separators
  x[x == "" | x %in% c("NA", "n/a", "-")] <- NA
  suppressWarnings(as.numeric(x))
}

# "Size (Acres)" is inconsistent: most rows are plain acres with comma as
# thousands separator ("3,373,000" = 3.37 million acres) but some rows were
# written in thousands of acres with a comma as decimal separator
# ("76,68" = 76,680 acres; "48" = 48,000 acres).
parse_park_size <- function(x) {
  x <- trimws(as.character(x))
  out <- numeric(length(x))
  for (i in seq_along(x)) {
    s <- x[i]
    if (is.na(s) || s == "") { out[i] <- NA; next }
    if (grepl(",", s, fixed = TRUE)) {
      parts <- strsplit(s, ",", fixed = TRUE)[[1]]
      grouped <- length(parts) > 1 && all(nchar(parts[-1]) == 3)
      out[i] <- if (grouped) as.numeric(gsub(",", "", s, fixed = TRUE))
                else as.numeric(gsub(",", ".", s, fixed = TRUE)) * 1000
    } else {
      v <- suppressWarnings(as.numeric(s))
      out[i] <- if (!is.na(v) && v < 1000) v * 1000 else v
    }
  }
  out
}

ACRES_TO_KM2 <- 0.0040468564224

# Two rows cannot be repaired by the band heuristic in 01_clean_data.R because
# the source file mixes acres, hundreds of acres and thousands of acres:
#   Indiana Dunes   "2,182"  -> rescaled to 218,200 acres, but the park is 15,349
#   Petrified Forest "146,9" -> read as 146,900 acres, but the park is 221,391
# Values below are the total park area from the NPS fact sheet / Wikipedia
# infobox, checked 2026-12-03.  Overrides are recorded in area_flag so the
# About Data page keeps disclosing every manual correction.
PARK_AREA_OVERRIDE <- c(
  "indiana_dunes"    = 15349,
  "petrified_forest" = 221391
)

# ---------------------------------------------------------------------------
# 3. Reference: 50 largest U.S. metro centroids (approx., decimal degrees)
#    Used only to classify parks as urban-adjacent vs remote.  Threshold in km.
# ---------------------------------------------------------------------------
METRO_CENTROIDS <- data.frame(
  metro = c("New York","Los Angeles","Chicago","Houston","Phoenix","Philadelphia",
            "San Antonio","San Diego","Dallas","San Jose","Austin","Jacksonville",
            "Fort Worth","Columbus","Charlotte","Indianapolis","San Francisco",
            "Seattle","Denver","Washington","Boston","El Paso","Nashville","Detroit",
            "Oklahoma City","Portland OR","Las Vegas","Memphis","Louisville",
            "Baltimore","Milwaukee","Albuquerque","Tucson","Fresno","Sacramento",
            "Kansas City","Atlanta","Miami","Raleigh","Omaha","Minneapolis",
            "Cleveland","New Orleans","Tampa","Pittsburgh","St. Louis","Cincinnati",
            "Salt Lake City","Buffalo","Honolulu"),
  lat = c(40.71,34.05,41.88,29.76,33.45,39.95,29.42,32.72,32.78,37.34,30.27,
          30.33,32.75,39.96,35.23,39.77,37.77,47.61,39.74,38.91,42.36,31.76,
          36.16,42.33,35.47,45.52,36.17,35.15,38.25,39.29,43.04,35.08,32.22,
          36.74,38.58,39.10,33.75,25.76,35.78,41.26,44.98,41.50,29.95,27.95,
          40.44,38.63,39.10,40.76,42.89,21.31),
  lon = c(-74.01,-118.24,-87.63,-95.37,-112.07,-75.17,-98.49,-117.16,-96.80,
          -121.89,-97.74,-81.66,-97.33,-82.99,-80.84,-86.16,-122.42,-122.33,
          -104.99,-77.04,-71.06,-106.49,-86.78,-83.05,-97.52,-122.68,-115.14,
          -90.05,-85.76,-76.61,-87.91,-106.65,-110.97,-119.79,-121.49,-94.58,
          -84.39,-80.19,-78.64,-95.93,-93.27,-81.69,-90.07,-82.46,-79.99,
          -90.20,-84.51,-111.89,-78.88,-157.86),
  stringsAsFactors = FALSE
)

URBAN_THRESHOLD_KM <- 100

haversine_km <- function(lat1, lon1, lat2, lon2) {
  r <- 6371
  to_rad <- function(d) d * pi / 180
  dlat <- to_rad(lat2 - lat1); dlon <- to_rad(lon2 - lon1)
  a <- sin(dlat/2)^2 + cos(to_rad(lat1)) * cos(to_rad(lat2)) * sin(dlon/2)^2
  2 * r * asin(pmin(1, sqrt(a)))
}

distance_to_nearest_metro <- function(lat, lon) {
  if (any(is.na(c(lat, lon)))) return(NA_real_)
  min(haversine_km(lat, lon, METRO_CENTROIDS$lat, METRO_CENTROIDS$lon))
}

# ---------------------------------------------------------------------------
# 4. Reference: NPS entrance-fee-free days 2016-2025
#    COMPILED MANUALLY from NPS announcements.  Treated as unverified source
#    data: check each year against nps.gov before publication.
# ---------------------------------------------------------------------------
FREE_DAY_DATES <- as.Date(c(
  # 2016
  "2016-01-18",
  "2016-04-16","2016-04-17","2016-04-18","2016-04-19","2016-04-20",
  "2016-04-21","2016-04-22","2016-04-23","2016-04-24",
  "2016-08-25","2016-08-26","2016-08-27","2016-08-28",
  "2016-09-24","2016-11-11",
  # 2017
  "2017-01-16","2017-02-20","2017-04-15","2017-04-16",
  "2017-04-22","2017-04-23","2017-08-25","2017-09-30",
  "2017-11-11","2017-11-12",
  # 2018
  "2018-01-15","2018-04-21","2018-09-22","2018-11-11",
  # 2019
  "2019-01-21","2019-04-20","2019-08-25","2019-09-28","2019-11-11",
  # 2020
  "2020-01-20","2020-04-18","2020-08-25","2020-09-26","2020-11-11",
  # 2021
  "2021-01-18","2021-04-17","2021-08-04","2021-08-25","2021-09-25","2021-11-11",
  # 2022
  "2022-01-17","2022-04-16","2022-08-04","2022-09-24","2022-11-11",
  # 2023
  "2023-01-16","2023-04-22","2023-08-04","2023-09-23","2023-11-11",
  # 2024
  "2024-01-15","2024-04-20","2024-06-19","2024-08-04","2024-09-28","2024-11-11",
  # 2025
  "2025-01-20","2025-04-19","2025-06-19","2025-08-04","2025-09-27","2025-11-11"
))

# ---------------------------------------------------------------------------
# 5. State name <-> code
# ---------------------------------------------------------------------------
STATE_CODES <- c(
  Alabama="AL", Alaska="AK", Arizona="AZ", Arkansas="AR", California="CA",
  Colorado="CO", Connecticut="CT", Delaware="DE", Florida="FL", Georgia="GA",
  Hawaii="HI", Idaho="ID", Illinois="IL", Indiana="IN", Iowa="IA", Kansas="KS",
  Kentucky="KY", Louisiana="LA", Maine="ME", Maryland="MD", Massachusetts="MA",
  Michigan="MI", Minnesota="MN", Mississippi="MS", Missouri="MO", Montana="MT",
  Nebraska="NE", Nevada="NV", `New Hampshire`="NH", `New Jersey`="NJ",
  `New Mexico`="NM", `New York`="NY", `North Carolina`="NC",
  `North Dakota`="ND", Ohio="OH", Oklahoma="OK", Oregon="OR", Pennsylvania="PA",
  `Rhode Island`="RI", `South Carolina`="SC", `South Dakota`="SD",
  Tennessee="TN", Texas="TX", Utah="UT", Vermont="VT", Virginia="VA",
  Washington="WA", `West Virginia`="WV", Wisconsin="WI", Wyoming="WY",
  `District of Columbia`="DC", `Puerto Rico`="PR",
  `American Samoa`="AS", `A. Samoa`="AS", `Virgin Islands`="VI",
  `U.S. Virgin Islands`="VI", `US Virgin Islands`="VI", Guam="GU", `Northern Mariana Islands`="MP"
)

state_code <- function(x) {
  x <- trimws(as.character(x))
  out <- unname(STATE_CODES[x])
  # values that are already two-letter codes pass through
  two <- nchar(x) == 2 & !is.na(x)
  out[is.na(out) & two] <- toupper(x[is.na(out) & two])
  out
}

REGION_MAP <- c(
  AL="South",AK="West",AZ="West",AR="South",CA="West",CO="West",CT="Northeast",
  DE="South",FL="South",GA="South",HI="West",ID="West",IL="Midwest",IN="Midwest",
  IA="Midwest",KS="Midwest",KY="South",LA="South",ME="Northeast",MD="South",
  MA="Northeast",MI="Midwest",MN="Midwest",MS="South",MO="Midwest",MT="West",
  NE="Midwest",NV="West",NH="Northeast",NJ="Northeast",NM="West",NY="Northeast",
  NC="South",ND="Midwest",OH="Midwest",OK="South",OR="West",PA="Northeast",
  RI="Northeast",SC="South",SD="Midwest",TN="South",TX="South",UT="West",
  VT="Northeast",VA="South",WA="West",WV="South",WI="Midwest",WY="West",
  DC="South",PR="Territory",AS="Territory",VI="Territory",GU="Territory",
  MP="Territory"
)
