# =============================================================================
# 03_fetch_park_media.R  --  Free photos + descriptions from Wikipedia/Commons
#
# No API key is needed. Uses:
#   en.wikipedia.org/w/api.php   (pageimages + intro extract)
#   commons.wikimedia.org/w/api.php (imageinfo/extmetadata for credit & licence)
#
# Run from the project root:
#   Rscript scripts/03_fetch_park_media.R
#
# Output: data_clean/park_media.csv
# =============================================================================

suppressPackageStartupMessages({
  library(readr); library(dplyr); library(jsonlite); library(httr)
})

if (!requireNamespace("readr", quietly = TRUE)) stop("readr is required")

out_dir <- "data_clean"
if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)

parks <- read_csv(file.path(out_dir, "park_summary.csv"),
                  show_col_types = FALSE, progress = FALSE)

# Reuse what a previous run already got right. Wikipedia/Commons occasionally
# time out or rate-limit, so a second run should only fill the gaps.
prev_path <- file.path(out_dir, "park_media.csv")
prev <- if (file.exists(prev_path))
  read_csv(prev_path, show_col_types = FALSE, progress = FALSE) else NULL
have <- function(id, col) {
  if (is.null(prev) || !(id %in% prev$park_id)) return(FALSE)
  v <- prev[[col]][prev$park_id == id][1]
  !is.na(v) && nzchar(as.character(v))
}

UA <- "NPDashboardResearch/1.0 (undergraduate research; local dashboard)"

# Some parks are officially "National Park and Preserve" or have a different
# Wikipedia title. The fallback chain below handles those automatically.
TITLE_OVERRIDE <- c(
  "American Samoa"     = "National Park of American Samoa",
  "Wrangell-St. Elias" = "Wrangell-St. Elias National Park and Preserve"
)

wiki_get <- function(api, params) {
  url <- paste0(api, "?", paste(names(params), params, sep = "=", collapse = "&"))
  for (attempt in 1:5) {
    res <- tryCatch(
      httr::GET(url, httr::user_agent(UA), httr::timeout(20)),
      error = function(e) NULL
    )
    if (!is.null(res) && httr::status_code(res) == 200) {
      txt <- httr::content(res, as = "text", encoding = "UTF-8")
      parsed <- tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE),
                         error = function(e) NULL)
      if (!is.null(parsed)) return(parsed)
    }
    Sys.sleep(0.7 * attempt)
  }
  NULL
}

clean_html <- function(x) {
  if (is.null(x) || length(x) == 0 || is.na(x)) return("")
  x <- gsub("<[^>]+>", " ", x)
  x <- gsub("&amp;", "&", x); x <- gsub("&nbsp;", " ", x)
  x <- gsub("&quot;", "\"", x); x <- gsub("&#39;", "'", x)
  trimws(gsub("[[:space:]]+", " ", x))
}

enc <- function(x) utils::URLencode(x, reserved = TRUE)

# Last resort when a Wikipedia page has no lead image: search Commons directly.
commons_search_photo <- function(nm) {
  q <- wiki_get("https://commons.wikimedia.org/w/api.php", list(
    action = "query", format = "json", generator = "search",
    gsrsearch = paste0(nm, " national park"), gsrnamespace = "6", gsrlimit = "6",
    prop = "imageinfo", iiprop = "url|extmetadata", iiurlwidth = "800"
  ))
  if (is.null(q) || is.null(q$query$pages)) return(NULL)
  for (pg in q$query$pages) {
    ii <- pg$imageinfo[[1]]
    if (is.null(ii) || is.null(ii$thumburl)) next
    if (!grepl("\\.(jpe?g|png)$", pg$title, ignore.case = TRUE)) next
    em <- ii$extmetadata
    return(list(
      url = ii$thumburl,
      file = sub("^File:", "", pg$title),
      credit = clean_html(em$Artist$value),
      licence = clean_html(em$LicenseShortName$value),
      source = ii$descriptionurl
    ))
  }
  NULL
}

# ---- 1. Wikipedia summary per park ----------------------------------------
cat("Fetching Wikipedia summaries for", nrow(parks), "parks...\n")
rows <- vector("list", nrow(parks))
for (i in seq_len(nrow(parks))) {
  nm <- parks$park_name[i]
  id <- parks$park_id[i]
  if (have(id, "photo_url") && have(id, "description") && have(id, "photo_credit")) {
    rows[[i]] <- prev[prev$park_id == id, ][1, ]
    next
  }
  base <- if (nm %in% names(TITLE_OVERRIDE)) TITLE_OVERRIDE[[nm]] else nm
  candidates <- unique(c(paste(base, "National Park"),
                         paste(base, "National Park and Preserve"),
                         base))
  rec <- NULL
  for (title in candidates) {
    q <- wiki_get("https://en.wikipedia.org/w/api.php", list(
      action = "query", format = "json", redirects = "1",
      prop = "pageimages|extracts", exintro = "1", explaintext = "1",
      exsentences = "2", pithumbsize = "800", titles = enc(title)
    ))
    if (is.null(q) || is.null(q$query) || is.null(q$query$pages)) next
    pg <- q$query$pages[[1]]
    if (is.null(pg$missing) && !is.null(pg$pageid)) { rec <- pg; break }
    Sys.sleep(0.05)
  }
  if (is.null(rec)) {
    cat("  NO PAGE:", nm, "\n")
    rows[[i]] <- tibble(park_id = parks$park_id[i], park_name = nm,
                        wiki_title = NA_character_, wiki_url = NA_character_,
                        photo_url = NA_character_, photo_file = NA_character_,
                        photo_credit = NA_character_, photo_license = NA_character_,
                        photo_source_url = NA_character_, description = NA_character_)
  } else {
    thumb <- if (!is.null(rec$thumbnail)) rec$thumbnail$source else NA_character_
    file  <- if (!is.null(rec$pageimage)) rec$pageimage else NA_character_
    cred  <- NA_character_; lic <- NA_character_; src <- NA_character_
    if (is.na(thumb)) {
      alt <- commons_search_photo(nm)
      if (!is.null(alt)) {
        thumb <- alt$url; file <- alt$file
        cred <- alt$credit; lic <- alt$licence; src <- alt$source
      }
    }
    title_final <- rec$title
    rows[[i]] <- tibble(
      park_id = parks$park_id[i], park_name = nm,
      wiki_title = title_final,
      wiki_url = paste0("https://en.wikipedia.org/wiki/", enc(gsub(" ", "_", title_final))),
      photo_url = thumb,
      photo_file = file,
      photo_credit = cred, photo_license = lic,
      photo_source_url = if (!is.na(src)) src else
        if (!is.na(file))
          paste0("https://commons.wikimedia.org/wiki/File:", enc(gsub(" ", "_", file)))
        else NA_character_,
      description = if (!is.null(rec$extract)) rec$extract else NA_character_
    )
    cat(sprintf("  %-32s %s\n", nm,
                if (!is.na(thumb)) "photo + text" else "text only"))
  }
  Sys.sleep(0.06)
}
media <- bind_rows(rows)

# ---- 2. Wikimedia credit & licence ----------------------------------------
cat("\nFetching credits and licences from Wikimedia Commons...\n")
files <- media$photo_file[!is.na(media$photo_file)]
file_info <- list()
batches <- split(files, ceiling(seq_along(files) / 20))
for (b in batches) {
  titles <- paste0("File:", b)
  q <- wiki_get("https://commons.wikimedia.org/w/api.php", list(
    action = "query", format = "json",
    prop = "imageinfo", iiprop = "extmetadata|url", iiurlwidth = "800",
    titles = enc(paste(titles, collapse = "|"))
  ))
  if (is.null(q) || is.null(q$query$pages)) next
  for (pg in q$query$pages) {
    ii <- pg$imageinfo[[1]]
    if (is.null(ii)) next
    em <- ii$extmetadata
    # Commons returns titles with spaces while Wikipedia's pageimage uses
    # underscores; normalise both sides to the same key.
    key <- gsub(" ", "_", pg$title)
    file_info[[key]] <- list(
      credit = clean_html(em$Artist$value),
      licence = clean_html(em$LicenseShortName$value),
      thumb = ii$thumburl
    )
  }
  Sys.sleep(0.15)
}

for (i in seq_len(nrow(media))) {
  f <- media$photo_file[i]
  if (is.na(f)) next
  key <- paste0("File:", gsub(" ", "_", f))
  inf <- file_info[[key]]
  if (!is.null(inf)) {
    media$photo_credit[i] <- inf$credit
    media$photo_license[i] <- inf$licence
    if (is.na(media$photo_url[i]) && !is.null(inf$thumb)) media$photo_url[i] <- inf$thumb
  }
}

# ---- 3. save ---------------------------------------------------------------
readr::write_csv(media, file.path(out_dir, "park_media.csv"), na = "")
cat("\nWrote", nrow(media), "rows to", file.path(out_dir, "park_media.csv"), "\n")
cat("with photo:", sum(!is.na(media$photo_url)), "| with text:",
    sum(!is.na(media$description)), "| with credit:",
    sum(!is.na(media$photo_credit)), "\n")
if (any(is.na(media$photo_url)))
  cat("Missing photo:", paste(media$park_name[is.na(media$photo_url)], collapse = ", "), "\n")
if (any(is.na(media$description)))
  cat("Missing text:", paste(media$park_name[is.na(media$description)], collapse = ", "), "\n")
