# =============================================================================
# recommend.R  --  scoring engines for the Park Finder and the Business Ideas
#
# Both are deterministic functions of the cleaned park_summary table. Nothing
# here estimates a model; the weights are stated in the dashboard so a reader
# can disagree with them and recompute by hand.
# =============================================================================

# percentile rank in [0, 1]; ties share their average rank
norm01 <- function(x) {
  n <- sum(!is.na(x))
  if (n <= 1) return(rep(0.5, length(x)))
  r <- rank(x, ties.method = "average", na.last = "keep")
  (r - 1) / (n - 1)
}

FINDER_FACTORS <- c("quiet", "weather", "dry", "cheap",
                    "steady", "unesco", "near", "value")

FACTOR_LABEL <- list(
  quiet   = c(en = "Low crowding",                 id = "Tidak ramai"),
  weather = c(en = "Comfortable temperature",      id = "Suhu nyaman"),
  dry     = c(en = "Low rainfall",                 id = "Curah hujan rendah"),
  cheap   = c(en = "Cheap or free entrance",       id = "Biaya masuk murah/gratis"),
  steady  = c(en = "Steady year-round access",     id = "Akses stabil sepanjang tahun"),
  unesco  = c(en = "UNESCO recognition",           id = "Pengakuan UNESCO"),
  near    = c(en = "Close to a city",              id = "Dekat kota"),
  value   = c(en = "Local spending per visit",     id = "Belanja lokal per kunjungan")
)

factor_label <- function(key, lang = "en") {
  vapply(key, function(k) {
    if (is.na(k) || is.null(FACTOR_LABEL[[k]])) return("")
    unname(FACTOR_LABEL[[k]][[lang]])
  }, character(1))
}

# ---------------------------------------------------------------------------
# Park Finder
# ---------------------------------------------------------------------------
finder_scores <- function(parks, weights = NULL) {
  if (is.null(weights)) weights <- setNames(rep(1, length(FINDER_FACTORS)), FINDER_FACTORS)
  w <- as.numeric(weights[FINDER_FACTORS])
  w[is.na(w)] <- 0
  if (sum(w) == 0) w <- rep(1, length(w))

  fee_paid_score <- {
    paid <- is.na(parks$fee_vehicle_usd) | parks$fee_status != "paid"
    s <- rep(NA_real_, nrow(parks))
    s[!paid] <- 1 - norm01(parks$fee_vehicle_usd[!paid])
    s
  }

  f <- tibble(
    park_id = parks$park_id,
    f_quiet   = 1 - norm01(log1p(parks$total_visits_period)),
    f_weather = exp(-((parks$mean_temp_c - 18)^2) / (2 * 9^2)),
    f_dry     = 1 - norm01(parks$mean_precip_mm),
    f_cheap   = case_when(
      parks$fee_status == "free"          ~ 1,
      parks$fee_status == "not published" ~ 0.5,
      TRUE                                ~ 0.25 + 0.5 * fee_paid_score
    ),
    f_steady  = 1 - norm01(parks$peak_to_average),
    f_unesco  = as.numeric(parks$unesco),
    f_near    = 1 - norm01(parks$distance_metro_km),
    f_value   = norm01(log1p(parks$spending_per_visit_latest))
  )
  f[is.na(f)] <- 0

  fm <- as.matrix(f[, paste0("f_", FINDER_FACTORS)])
  wm <- matrix(w, nrow = nrow(fm), ncol = length(w), byrow = TRUE)
  contrib <- fm * wm
  score <- rowSums(contrib) / sum(w)

  # the two factors that push this park up most, after the weight
  reason <- lapply(seq_len(nrow(contrib)), function(i) {
    o <- order(contrib[i, ], decreasing = TRUE)
    o <- o[contrib[i, o] > 0][1:2]
    o <- o[!is.na(o)]
    unname(FINDER_FACTORS[o])
  })

  tibble(
    park_id = parks$park_id,
    park_name = parks$park_name,
    score = score,
    score_100 = round(100 * score, 1),
    top1 = vapply(reason, function(x) if (length(x) >= 1) x[1] else NA_character_, character(1)),
    top2 = vapply(reason, function(x) if (length(x) >= 2) x[2] else NA_character_, character(1))
  ) %>%
    bind_cols(as_tibble(f[, paste0("f_", FINDER_FACTORS)])) %>%
    arrange(desc(score))
}

# ---------------------------------------------------------------------------
# Business Ideas
# ---------------------------------------------------------------------------
# Each rule returns NULL (does not apply) or a list with both languages.
# The numbers quoted are the park's own values, so every idea is traceable.

idea_rules <- function(p) {
  out <- list()
  add <- function(...) out[[length(out) + 1]] <<- list(...)

  if (!is.na(p$peak_to_average) && p$peak_to_average >= 1.8) {
    add(
      idea_en = "Shoulder-season travel packages",
      idea_id = "Paket wisata musim peralihan",
      why_en = sprintf("Peak month is %.1fx the annual average, so demand is highly concentrated.",
                       p$peak_to_average),
      why_id = sprintf("Bulan puncak %.1fx rata-rata tahunan, sehingga permintaan sangat terpusat.",
                       p$peak_to_average),
      form_en = "Tour operator bundling lodging + guided hike in May/September",
      form_id = "Operator tur yang menggabungkan penginapan + pendakian berpemandu di Mei/September",
      track_en = "Occupancy in shoulder months; revenue per booking",
      track_id = "Tingkat hunian di bulan peralihan; pendapatan per pemesanan",
      kind = "season"
    )
  }

  if (!is.na(p$distance_metro_km) && p$distance_metro_km >= 150) {
    add(
      idea_en = "Guided multi-day expeditions and gear rental",
      idea_id = "Ekspedisi berpemandu multi-hari dan sewa perlengkapan",
      why_en = sprintf("The nearest metro area is %s km away, so visitors arrive unprepared and stay longer.",
                       fmt_int(p$distance_metro_km)),
      why_id = sprintf("Metro terdekat berjarak %s km, sehingga wisatawan datang tanpa persiapan dan menginap lebih lama.",
                       fmt_int(p$distance_metro_km)),
      form_en = "Local guide cooperative with tents, bear canisters and shuttle",
      form_id = "Koperasi pemandu lokal dengan tenda, tabung makanan dan antar-jemput",
      track_en = "Rental utilisation; average trip length",
      track_id = "Pemakaian sewa; lama perjalanan rata-rata",
      kind = "remote"
    )
  }

  if (!is.na(p$distance_metro_km) && p$distance_metro_km <= 100) {
    add(
      idea_en = "Car-free access service",
      idea_id = "Layanan akses tanpa mobil",
      why_en = sprintf("Only %s km from a metro area: a large day-trip market without parking space.",
                       fmt_int(p$distance_metro_km)),
      why_id = sprintf("Hanya %s km dari kawasan metro: pasar perjalanan sehari yang besar tanpa ruang parkir.",
                       fmt_int(p$distance_metro_km)),
      form_en = "Weekend shuttle + e-bike rental + luggage drop",
      form_id = "Antar-jemput akhir pekan + sewa sepeda listrik + penitipan barang",
      track_en = "Riders per weekend; share of repeat customers",
      track_id = "Penumpang per akhir pekan; porsi pelanggan berulang",
      kind = "urban"
    )
  }

  if (!is.na(p$spending_per_visit_latest) && p$spending_per_visit_latest >= 250) {
    add(
      idea_en = "Premium guided experience",
      idea_id = "Pengalaman berpemandu premium",
      why_en = sprintf("Visitors already spend %s per visit, the market accepts high-ticket offers.",
                       fmt_usd(p$spending_per_visit_latest)),
      why_id = sprintf("Wisatawan sudah membelanjakan %s per kunjungan, pasar menerima tawaran bernilai tinggi.",
                       fmt_usd(p$spending_per_visit_latest)),
      form_en = "Small-group photography, stargazing or wildlife tour with dinner",
      form_id = "Tur fotografi, bintang, atau satwa kelompok kecil dengan makan malam",
      track_en = "Revenue per guest; booking lead time",
      track_id = "Pendapatan per tamu; waktu tunggu pemesanan",
      kind = "premium"
    )
  }

  if (!is.na(p$recovery_ratio) && p$recovery_ratio < 0.95) {
    add(
      idea_en = "Domestic win-back campaign with local partners",
      idea_id = "Kampanye pemulihan pasar domestik bersama mitra lokal",
      why_en = sprintf("Visits are still at %s of the 2016-2019 average, so capacity is underused.",
                       fmt_pct(100 * p$recovery_ratio, 0)),
      why_id = sprintf("Kunjungan masih %s dari rata-rata 2016-2019, sehingga kapasitas belum terpakai.",
                       fmt_pct(100 * p$recovery_ratio, 0)),
      form_en = "Joint discount card with nearby hotels, cafes and outfitters",
      form_id = "Kartu diskon bersama hotel, kafe, dan penyedia perlengkapan sekitar",
      track_en = "Redemption rate; incremental visits in the low season",
      track_id = "Tingkat penukaran; kunjungan tambahan di musim sepi",
      kind = "recovery"
    )
  }

  if (!is.na(p$mean_temp_c) && p$mean_temp_c < 5) {
    add(
      idea_en = "Winter gear rental and heated basecamp cafe",
      idea_id = "Sewa perlengkapan musim dingin dan kafe basecamp berpemanas",
      why_en = sprintf("Average temperature is %s C, and cold is the main barrier for casual visitors.",
                       fmt_num(p$mean_temp_c, 1)),
      why_id = sprintf("Suhu rata-rata %s C, dan dingin adalah hambatan utama bagi wisatawan biasa.",
                       fmt_num(p$mean_temp_c, 1)),
      form_en = "Insulated jackets, boots and crampons by the day; warm waiting room",
      form_id = "Jaket tebal, sepatu bot dan crampon harian; ruang tunggu hangat",
      track_en = "Rental days per visitor; cafe attach rate",
      track_id = "Hari sewa per pengunjung; rasio pembelian di kafe",
      kind = "cold"
    )
  }

  if (!is.na(p$mean_temp_c) && p$mean_temp_c > 22) {
    add(
      idea_en = "Heat-safe early tours and refill stations",
      idea_id = "Tur pagi ramah panas dan stasiun isi ulang air",
      why_en = sprintf("Average temperature is %s C, so midday hiking is uncomfortable and risky.",
                       fmt_num(p$mean_temp_c, 1)),
      why_id = sprintf("Suhu rata-rata %s C, sehingga mendaki siang hari tidak nyaman dan berisiko.",
                       fmt_num(p$mean_temp_c, 1)),
      form_en = "Sunrise tours, shaded rest points, reusable bottle refills",
      form_id = "Tur matahari terbit, titik istirahat teduh, isi ulang botol",
      track_en = "Morning tour fill rate; heat-related incidents",
      track_id = "Tingkat keterisian tur pagi; insiden terkait panas",
      kind = "hot"
    )
  }

  if (!is.na(p$unesco) && p$unesco == 1) {
    add(
      idea_en = "UNESCO heritage storytelling tour",
      idea_id = "Tur narasi warisan UNESCO",
      why_en = "The park holds UNESCO status, an asset most visitors do not hear about on site.",
      why_id = "Taman ini berstatus UNESCO, aset yang jarang diceritakan kepada pengunjung di lokasi.",
      form_en = "Evening ranger talk + audio guide in three languages",
      form_id = "Ceramah ranger malam + pemandu audio tiga bahasa",
      track_en = "Audio-guide downloads; tour attendance",
      track_id = "Unduhan pemandu audio; kehadiran tur",
      kind = "unesco"
    )
  }

  if (!is.na(p$area_km2) && p$area_km2 > 1000) {
    add(
      idea_en = "Multi-day itinerary planning service",
      idea_id = "Layanan perencanaan itinerary multi-hari",
      why_en = sprintf("The park covers %s km2, and first-time visitors cannot judge travel time.",
                       fmt_int(p$area_km2)),
      why_id = sprintf("Taman mencakup %s km2, dan pengunjung pertama kali sulit memperkirakan waktu tempuh.",
                       fmt_int(p$area_km2)),
      form_en = "Paid itinerary + permit assistance + campsite booking",
      form_id = "Itinerary berbayar + bantuan izin + pemesanan lokasi kemah",
      track_en = "Plans sold; average number of nights booked",
      track_id = "Paket terjual; jumlah malam yang dipesan",
      kind = "scale"
    )
  }

  if (!is.na(p$spending_per_visit_latest) && p$spending_per_visit_latest < 120 &&
      !is.na(p$total_visits_period) && p$total_visits_period > 1e6) {
    add(
      idea_en = "Local value-capture kiosk",
      idea_id = "Kios penangkap nilai lokal",
      why_en = sprintf("%s visits but only %s spent per visit: demand exists, local supply does not.",
                       fmt_int(p$total_visits_period), fmt_usd(p$spending_per_visit_latest)),
      why_id = sprintf("%s kunjungan tetapi hanya %s belanja per kunjungan: permintaan ada, pasokan lokal kurang.",
                       fmt_int(p$total_visits_period), fmt_usd(p$spending_per_visit_latest)),
      form_en = "Coffee, snacks and local crafts at the trailhead",
      form_id = "Kopi, camilan dan kerajinan lokal di pintu masuk jalur",
      track_en = "Spend per visitor; share of local suppliers",
      track_id = "Belanja per pengunjung; porsi pemasok lokal",
      kind = "capture"
    )
  }

  if (length(out) == 0) {
    add(
      idea_en = "Seasonal pop-up cafe at the trailhead",
      idea_id = "Kafe musiman di pintu masuk jalur",
      why_en = "No single extreme stands out; a low-cost seasonal stall is the lowest-risk entry.",
      why_id = "Tidak ada kondisi ekstrem; lapak musiman berbiaya rendah adalah pilihan paling aman.",
      form_en = "Container cafe open in the high season only",
      form_id = "Kafe kontainer yang buka hanya di musim ramai",
      track_en = "Sales per open day; payback period",
      track_id = "Penjualan per hari buka; periode balik modal",
      kind = "base"
    )
  }

  out
}

business_ideas <- function(parks, max_per_park = 3) {
  opp <- 0.30 * norm01(parks$peak_to_average) +
    0.25 * norm01(log1p(parks$spending_per_visit_latest)) +
    0.20 * norm01(parks$distance_metro_km) +
    0.15 * (1 - norm01(pmin(parks$recovery_ratio, 1.5))) +
    0.10 * norm01(log1p(parks$total_visits_period))
  opp[is.na(opp)] <- 0

  rows <- vector("list", nrow(parks))
  for (i in seq_len(nrow(parks))) {
    p <- parks[i, ]
    ideas <- idea_rules(p)
    if (length(ideas) > max_per_park) ideas <- ideas[seq_len(max_per_park)]
    acc <- NULL
    for (idea in ideas) {
      acc <- bind_rows(acc, tibble(
        park_id = p$park_id, park_name = p$park_name,
        opportunity = round(100 * opp[i], 1),
        kind = idea$kind,
        idea_en = idea$idea_en, idea_id = idea$idea_id,
        why_en = idea$why_en, why_id = idea$why_id,
        form_en = idea$form_en, form_id = idea$form_id,
        track_en = idea$track_en, track_id = idea$track_id
      ))
    }
    rows[[i]] <- acc
  }
  bind_rows(rows) %>% arrange(desc(opportunity), park_name)
}
