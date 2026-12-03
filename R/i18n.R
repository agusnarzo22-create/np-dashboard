# =============================================================================
# i18n.R  --  bilingual dictionary (English default, Indonesian toggle)
#
# Two access paths:
#   tr("key")  -> HTML span carrying both languages; a small JS observer swaps
#                 the visible text when the header selector changes.  Used for
#                 static UI (menu labels, box titles, help text).
#   L("key")   -> plain string in the currently selected language; used inside
#                 render* functions for charts and tables that must re-render.
# =============================================================================

I18N <- list(

  # ---- app shell ---------------------------------------------------------
  "app.title"      = c(en = "U.S. National Parks Access Dashboard",
                       id = "Dasbor Akses Taman Nasional AS"),
  "app.subtitle"   = c(en = "Economy, climate and public access to nature, 2016-2025",
                       id = "Ekonomi, iklim, dan akses publik ke alam, 2016-2025"),
  "lang.label"     = c(en = "Language", id = "Bahasa"),

  # ---- menu --------------------------------------------------------------
  "menu.overview"  = c(en = "Overview", id = "Ringkasan"),
  "menu.map"       = c(en = "Map & Parks", id = "Peta & Taman"),
  "menu.climate"   = c(en = "Climate & Season", id = "Iklim & Musim"),
  "menu.economy"   = c(en = "Economy & Access", id = "Ekonomi & Akses"),
  "menu.covid"     = c(en = "COVID-19", id = "COVID-19"),
  "menu.reg1"      = c(en = "Determinants", id = "Penentu Kunjungan"),
  "menu.reg2"      = c(en = "Economic Value", id = "Nilai Ekonomi"),
  "menu.finder"    = c(en = "Park Finder", id = "Pencari Taman"),
  "menu.business"  = c(en = "Business Ideas", id = "Ide Bisnis"),
  "menu.about"     = c(en = "About Data", id = "Tentang Data"),
  "menu.reco"      = c(en = "Recommendations", id = "Rekomendasi"),
  "filter.note"    = c(en = "Filters apply to pages 1-5. Regression pages show fixed results; the finder and business pages use the full 2016-2025 period.",
                       id = "Filter berlaku untuk halaman 1-5. Halaman regresi menampilkan hasil tetap; pencari taman dan ide bisnis memakai periode penuh 2016-2025."),

  # ---- global filters ----------------------------------------------------
  "filter.title"   = c(en = "Filters", id = "Filter"),
  "filter.years"   = c(en = "Year range", id = "Rentang tahun"),
  "filter.months"  = c(en = "Months", id = "Bulan"),
  "filter.region"  = c(en = "Region", id = "Wilayah"),
  "filter.type"    = c(en = "Park type", id = "Jenis taman"),
  "filter.unesco"  = c(en = "UNESCO sites only", id = "Hanya situs UNESCO"),
  "filter.reset"   = c(en = "Reset filters", id = "Atur ulang filter"),
  "filter.all"     = c(en = "All", id = "Semua"),
  "filter.urban"   = c(en = "Urban-adjacent", id = "Dekat kota"),
  "filter.remote"  = c(en = "Remote", id = "Terpencil"),
  "filter.rows"    = c(en = "park-months selected", id = "taman-bulan terpilih"),
  "filter.parks"   = c(en = "parks selected", id = "taman terpilih"),

  # ---- shared words ------------------------------------------------------
  "w.visits"       = c(en = "Recreation visits", id = "Kunjungan rekreasi"),
  "w.park"         = c(en = "Park", id = "Taman"),
  "w.state"        = c(en = "State", id = "Negara bagian"),
  "w.region"       = c(en = "Region", id = "Wilayah"),
  "w.area"         = c(en = "Area (km2)", id = "Luas (km2)"),
  "w.unesco"       = c(en = "UNESCO", id = "UNESCO"),
  "w.year"         = c(en = "Year", id = "Tahun"),
  "w.month"        = c(en = "Month", id = "Bulan"),
  "w.total"        = c(en = "Total", id = "Total"),
  "w.mean"         = c(en = "Mean", id = "Rata-rata"),
  "w.rank"         = c(en = "Rank", id = "Peringkat"),
  "w.score"        = c(en = "Score", id = "Skor"),
  "w.note"         = c(en = "Note", id = "Catatan"),
  "w.source"       = c(en = "Source", id = "Sumber"),
  "w.yes"          = c(en = "Yes", id = "Ya"),
  "w.no"           = c(en = "No", id = "Tidak"),
  "w.free"         = c(en = "Free entrance", id = "Gratis"),
  "w.paid"         = c(en = "Paid entrance", id = "Berbayar"),
  "w.notpub"       = c(en = "Fee not published", id = "Biaya tidak dipublikasikan"),
  "w.fee"          = c(en = "Entrance fee (USD/vehicle)", id = "Biaya masuk (USD/kendaraan)"),
  "w.temp"         = c(en = "Mean temperature (C)", id = "Suhu rata-rata (C)"),
  "w.precip"       = c(en = "Precipitation (mm)", id = "Curah hujan (mm)"),
  "w.distance"     = c(en = "Distance to nearest metro (km)", id = "Jarak ke metro terdekat (km)"),
  "w.no_rows"      = c(en = "No park-months match the current filters.",
                       id = "Tidak ada taman-bulan yang cocok dengan filter saat ini."),

  # ---- 1. overview -------------------------------------------------------
  "ov.problem"     = c(en = "Research question",
                       id = "Pertanyaan penelitian"),
  "ov.problem.text" = c(en = "Economy or climate: which one actually determines the public's access to national parks?",
                        id = "Ekonomi atau iklim: mana yang sebenarnya menentukan akses masyarakat ke taman nasional?"),
  "ov.kpi.total"   = c(en = "Total visits in range", id = "Total kunjungan pada rentang"),
  "ov.kpi.avg"     = c(en = "Average per park-month", id = "Rata-rata per taman-bulan"),
  "ov.kpi.busiest" = c(en = "Busiest park", id = "Taman terpadat"),
  "ov.kpi.peak"    = c(en = "Peak month", id = "Bulan puncak"),
  "ov.kpi.vs2019"  = c(en = "Change vs 2016-2019 average", id = "Perubahan vs rata-rata 2016-2019"),
  "ov.trend.title" = c(en = "Monthly visits, 2016-2025", id = "Kunjungan bulanan, 2016-2025"),
  "ov.trend.note"  = c(en = "Shaded band = pandemic months (Mar 2020 - Dec 2021).",
                       id = "Pita berwarna = bulan pandemi (Mar 2020 - Des 2021)."),
  "ov.year.title"  = c(en = "Visits per year", id = "Kunjungan per tahun"),
  "ov.finding"     = c(en = "Main finding", id = "Temuan utama"),

  # ---- 2. map ------------------------------------------------------------
  "map.title"      = c(en = "Where are the parks, and how busy are they?",
                       id = "Di mana taman-tamannya, dan seberapa ramai?"),
  "map.note"       = c(en = "Bubble size is proportional to total visits 2016-2025. Click a park for details.",
                       id = "Ukuran gelembung sebanding dengan total kunjungan 2016-2025. Klik taman untuk detail."),
  "map.top"        = c(en = "Top 10 busiest parks", id = "10 taman terpadat"),
  "map.bottom"     = c(en = "Bottom 10 quietest parks", id = "10 taman tersepi"),
  "map.table"      = c(en = "Park profile table", id = "Tabel profil taman"),
  "map.etiquette"  = c(en = "Book ahead", id = "Pesan lebih awal"),

  # ---- 3. climate --------------------------------------------------------
  "cl.title"       = c(en = "Does weather drive visits?", id = "Apakah cuaca mendorong kunjungan?"),
  "cl.heat"        = c(en = "Seasonal pattern: average visits by month and year",
                       id = "Pola musiman: rata-rata kunjungan per bulan dan tahun"),
  "cl.temp"        = c(en = "Temperature vs visits", id = "Suhu vs kunjungan"),
  "cl.precip"      = c(en = "Precipitation vs visits", id = "Curah hujan vs kunjungan"),
  "cl.season"      = c(en = "How seasonal is each park? (peak month vs annual average)",
                       id = "Seberapa musiman tiap taman? (bulan puncak vs rata-rata tahunan)"),
  "cl.peak"        = c(en = "Peak month", id = "Bulan puncak"),
  "cl.ratio"       = c(en = "Peak / average", id = "Puncak / rata-rata"),

  # ---- 4. economy --------------------------------------------------------
  "ec.title"       = c(en = "Do economic conditions move visits?", id = "Apakah kondisi ekonomi menggerakkan kunjungan?"),
  "ec.index"       = c(en = "All series indexed to the first month = 100",
                       id = "Semua seri diindeks ke bulan pertama = 100"),
  "ec.pick"        = c(en = "Compare visits with", id = "Bandingkan kunjungan dengan"),
  "ec.corr"        = c(en = "Correlation matrix", id = "Matriks korelasi"),
  "ec.free"        = c(en = "Visits in fee-free months vs normal months",
                       id = "Kunjungan pada bulan bebas biaya vs bulan biasa"),
  "ec.gas"         = c(en = "Gasoline price (USD/gal)", id = "Harga bensin (USD/gal)"),
  "ec.unemp"       = c(en = "Unemployment rate (%)", id = "Tingkat pengangguran (%)"),
  "ec.sent"        = c(en = "Consumer sentiment index", id = "Indeks kepercayaan konsumen"),
  "ec.income"      = c(en = "Real disposable income per capita (USD)",
                       id = "Pendapatan disposabel riil per kapita (USD)"),
  "ec.cpi"         = c(en = "CPI (1982-84 = 100)", id = "IHK (1982-84 = 100)"),
  "ec.visits.index" = c(en = "Visits (index)", id = "Kunjungan (indeks)"),
  "ec.normal"      = c(en = "Normal month", id = "Bulan biasa"),
  "ec.freeday"     = c(en = "Fee-free month", id = "Bulan bebas biaya"),

  # ---- 5. covid ----------------------------------------------------------
  "cv.title"       = c(en = "How hard did COVID-19 hit, and who recovered?",
                       id = "Seberapa dalam dampak COVID-19, dan siapa yang pulih?"),
  "cv.heat"        = c(en = "Visits as % of the same month in 2019, 2020-2022",
                       id = "Kunjungan sebagai % bulan yang sama 2019, 2020-2022"),
  "cv.curve"       = c(en = "Average visits across parks, with March 2020 marked",
                       id = "Rata-rata kunjungan seluruh taman, Maret 2020 ditandai"),
  "cv.table"       = c(en = "Lowest month and months to recovery, per park",
                       id = "Bulan terendah dan bulan sampai pulih, per taman"),
  "cv.lowest"      = c(en = "Lowest month", id = "Bulan terendah"),
  "cv.trough"      = c(en = "Drop to (% of 2019)", id = "Penurunan ke (% dari 2019)"),
  "cv.recover"     = c(en = "Months to recover", id = "Bulan sampai pulih"),
  "cv.group"       = c(en = "Recovery by park type", id = "Pemulihan menurut jenis taman"),
  "cv.never"       = c(en = "not yet", id = "belum"),

  # ---- 6/7. regression ---------------------------------------------------
  "rg.primary"     = c(en = "Regression", id = "Regresi"),
  "rg.equation"    = c(en = "Estimated equation", id = "Persamaan yang diestimasi"),
  "rg.method"      = c(en = "Estimation method", id = "Metode estimasi"),
  "rg.coef"        = c(en = "Coefficient table", id = "Tabel koefisien"),
  "rg.coef.note"   = c(en = "SE clustered by park (primary) and by month; * p<0.10, ** p<0.05, *** p<0.01",
                       id = "SE dikelompokkan per taman (utama) dan per bulan; * p<0,10, ** p<0,05, *** p<0,01"),
  "rg.plot"        = c(en = "Coefficients with 95% confidence interval",
                       id = "Koefisien dengan selang kepercayaan 95%"),
  "rg.contrib"     = c(en = "Which block explains the variation?",
                       id = "Kelompok mana yang menjelaskan variasi?"),
  "rg.contrib.note" = c(en = "Incremental within-R2 when the block is removed from the model.",
                        id = "Kenaikan R2-within ketika kelompok tersebut dikeluarkan dari model."),
  "rg.tests"       = c(en = "Model selection and specification tests",
                       id = "Uji pemilihan model dan spesifikasi"),
  "rg.vif"         = c(en = "Multicollinearity (VIF)", id = "Multikolinearitas (VIF)"),
  "rg.worked"      = c(en = "How to read the numbers (worked calculation)",
                       id = "Cara membaca angkanya (perhitungan)"),
  "rg.sensitivity" = c(en = "Sensitivity: what the full sample would have said",
                       id = "Sensitivitas: apa yang dikatakan sampel penuh"),
  "rg.fixed"       = c(en = "Model results are fixed and do not respond to the global filters, so the dashboard matches the written report exactly.",
                       id = "Hasil model bersifat tetap dan tidak merespons filter global, agar dasbor sama persis dengan laporan tertulis."),
  "rg.n"           = c(en = "Observations", id = "Observasi"),
  "rg.parks"       = c(en = "Parks", id = "Taman"),
  "rg.r2"          = c(en = "Within R2", id = "R2 within"),
  "rg.f"           = c(en = "F statistic", id = "Statistik F"),
  "rg.term"        = c(en = "Variable", id = "Variabel"),
  "rg.estimate"    = c(en = "Coefficient", id = "Koefisien"),
  "rg.se"          = c(en = "SE (park)", id = "SE (taman)"),
  "rg.p"           = c(en = "p (park)", id = "p (taman)"),
  "rg.se.time"     = c(en = "SE (month)", id = "SE (bulan)"),
  "rg.p.time"      = c(en = "p (month)", id = "p (bulan)"),
  "rg.test"        = c(en = "Test", id = "Uji"),
  "rg.stat"        = c(en = "Statistic", id = "Statistik"),
  "rg.verdict"     = c(en = "Verdict", id = "Kesimpulan"),
  "rg.block"       = c(en = "Block", id = "Kelompok"),
  "rg.partial"     = c(en = "Incremental R2", id = "R2 tambahan"),
  "rg.share"       = c(en = "Share of explained variation", id = "Porsi variasi terjelaskan"),
  "rg.floor"       = c(en = "Coefficients larger than about 3 in absolute value are truncated in the plot.",
                       id = "Koefisien di atas 3 dalam nilai absolut dipotong pada grafik."),

  # ---- 7. economic value -------------------------------------------------
  "ev.title"       = c(en = "What is a visit worth to the local economy?",
                       id = "Berapa nilai kunjungan bagi ekonomi lokal?"),
  "ev.spend"       = c(en = "Visitor spending and supported jobs, 2016-2024",
                       id = "Belanja wisatawan dan lapangan kerja, 2016-2024"),
  "ev.spend.note"  = c(en = "2025 spending effects have not been published yet, so the series ends in 2024.",
                       id = "Data efek belanja 2025 belum terbit, sehingga seri berakhir pada 2024."),
  "ev.pervisit"    = c(en = "Spending per visit (USD)", id = "Belanja per kunjungan (USD)"),
  "ev.pervisit.t"  = c(en = "Spending per visit by park", id = "Belanja per kunjungan menurut taman"),
  "ev.jobs"        = c(en = "Jobs per million visits", id = "Lapangan kerja per juta kunjungan"),
  "ev.value"       = c(en = "Economic value ranking", id = "Peringkat nilai ekonomi"),
  "ev.elasticity"  = c(en = "Visits elasticity of spending", id = "Elastisitas belanja terhadap kunjungan"),
  "ev.spending"    = c(en = "Visitor spending (USD)", id = "Belanja wisatawan (USD)"),
  "ev.jobs.n"      = c(en = "Supported jobs", id = "Lapangan kerja didukung"),

  # ---- 8. park finder ----------------------------------------------------
  "pf.title"       = c(en = "Which park fits what you want?", id = "Taman mana yang cocok dengan keinginan Anda?"),
  "pf.intro"       = c(en = "Set how much each factor matters to you. The score is a weighted average of normalised factor scores from 0 to 1.",
                       id = "Atur seberapa penting tiap faktor bagi Anda. Skor adalah rata-rata berbobot dari skor faktor ternormalisasi 0 sampai 1."),
  "pf.f.quiet"     = c(en = "Low crowding", id = "Tidak ramai"),
  "pf.f.weather"   = c(en = "Comfortable temperature", id = "Suhu nyaman"),
  "pf.f.dry"       = c(en = "Low rainfall", id = "Curah hujan rendah"),
  "pf.f.cheap"     = c(en = "Cheap or free entrance", id = "Biaya masuk murah/gratis"),
  "pf.f.steady"    = c(en = "Steady year-round access", id = "Akses stabil sepanjang tahun"),
  "pf.f.unesco"    = c(en = "UNESCO recognition", id = "Pengakuan UNESCO"),
  "pf.f.near"      = c(en = "Close to a city", id = "Dekat kota"),
  "pf.f.value"     = c(en = "Strong local spending per visit", id = "Belanja lokal per kunjungan tinggi"),
  "pf.result"      = c(en = "Ranked parks", id = "Peringkat taman"),
  "pf.top"         = c(en = "Top 5 matches", id = "5 teratas"),
  "pf.why"         = c(en = "Why it ranks here", id = "Mengapa peringkatnya di sini"),
  "pf.month"       = c(en = "Best months to visit", id = "Bulan terbaik untuk berkunjung"),

  # ---- 9. business -------------------------------------------------------
  "bz.title"       = c(en = "Where is the business opportunity?", id = "Di mana peluang bisnisnya?"),
  "bz.intro"       = c(en = "Each idea is generated from this park's own numbers, not from a generic list. The opportunity score weights seasonality, spending per visit, remoteness and recovery.",
                       id = "Setiap ide dihasilkan dari angka taman itu sendiri, bukan daftar umum. Skor peluang menimbang musiman, belanja per kunjungan, keterpencilan, dan pemulihan."),
  "bz.pick"        = c(en = "Focus on a park", id = "Fokus pada taman"),
  "bz.all"         = c(en = "All parks (top opportunities)", id = "Semua taman (peluang teratas)"),
  "bz.idea"        = c(en = "Business idea", id = "Ide bisnis"),
  "bz.why"         = c(en = "Based on", id = "Berdasarkan"),
  "bz.form"        = c(en = "Form", id = "Bentuk"),
  "bz.metric"      = c(en = "Track", id = "Pantau"),
  "bz.opp"         = c(en = "Opportunity score", id = "Skor peluang"),
  "bz.download"    = c(en = "Download these ideas (CSV)", id = "Unduh ide-ide ini (CSV)"),

  # ---- 10. about ---------------------------------------------------------
  "ab.title"       = c(en = "Can the data carry the claim?", id = "Apakah datanya layak?"),
  "ab.sources"     = c(en = "Data sources", id = "Sumber data"),
  "ab.vars"        = c(en = "Variable definitions and units", id = "Definisi operasional dan satuan"),
  "ab.clean"       = c(en = "Data quality and cleaning log", id = "Kualitas data dan catatan pembersihan"),
  "ab.limits"      = c(en = "Limitations", id = "Keterbatasan"),
  "ab.download"    = c(en = "Download cleaned data", id = "Unduh data bersih"),
  "ab.dl.panel"    = c(en = "Download current filtered panel (CSV)", id = "Unduh panel terfilter (CSV)"),
  "ab.dl.park"     = c(en = "Download park summary (CSV)", id = "Unduh ringkasan taman (CSV)"),
  "ab.dl.coef"     = c(en = "Download Model 1 coefficients (CSV)", id = "Unduh koefisien Model 1 (CSV)"),
  "ab.accessed"    = c(en = "Access date", id = "Tanggal akses"),

  # ---- footer ------------------------------------------------------------
  "footer"         = c(en = "Undergraduate research dashboard. Regressions are estimated in R; this app only displays the stored results.",
                       id = "Dasbor penelitian sarjana. Regresi dihitung di R; aplikasi ini hanya menampilkan hasil yang tersimpan.")
)

tr <- function(key) {
  v <- I18N[[key]]
  if (is.null(v)) return(htmltools::tags$span(class = "i18n", `data-en` = key,
                                              `data-id` = key, key))
  htmltools::tags$span(class = "i18n",
                       `data-en` = unname(v["en"]),
                       `data-id` = unname(v["id"]),
                       unname(v["en"]))
}

# short alias used inside render functions / ui helpers
L <- function(key, lang = "en") {
  v <- I18N[[key]]
  if (is.null(v)) return(key)
  unname(v[[lang]])
}
