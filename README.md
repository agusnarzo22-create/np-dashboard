# U.S. National Parks Access Dashboard

Dasbor Shinydashboard (R) untuk penelitian **penentu kunjungan dan nilai ekonomi 63 taman nasional AS, 2016–2025**. Bahasa default **English**; tombol *Language* di kanan atas mengganti seluruh antarmuka ke **Bahasa Indonesia** tanpa mengubah filter.

Dua model regresi diestimasi **sekali di R** dan disimpan sebagai CSV. Dasbor hanya menampilkan hasilnya, sehingga angka di layar selalu sama dengan laporan tertulis.

---

## 1. Menjalankan di komputer lokal

### Prasyarat

- R ≥ 4.2 (dibangun dengan R 4.5.2).
- Paket R: `shiny`, `shinydashboard`, `dplyr`, `tidyr`, `readr`, `ggplot2`, `plotly`, `DT`, `leaflet`, `scales`, `stringr`, `purrr`, `tibble`, `htmltools`, `zoo`.

Semua paket bisa dipasang sekaligus:

```r
install.packages(c(
  "shiny", "shinydashboard", "dplyr", "tidyr", "readr", "ggplot2",
  "plotly", "DT", "leaflet", "scales", "stringr", "purrr",
  "tibble", "htmltools", "zoo"
))
```

### Menjalankan

Dari **root proyek** (folder yang berisi `app.R` dan `Data/`):

```r
shiny::runApp(".", host = "127.0.0.1", port = 3838)
```

Lalu buka `http://127.0.0.1:3838`. Data bersih sudah tersedia, jadi tidak perlu menjalankan skrip apa pun untuk sekadar membuka dasbor.

### Membangun ulang data dan model (opsional)

Jalankan berurutan dari root proyek:

```r
source("scripts/01_clean_data.R")       # Data/ -> data_clean/
source("scripts/02_run_models.R")       # data_clean/ -> CSV koefisien & uji
source("scripts/03_fetch_park_media.R") # foto + deskripsi Wikipedia -> park_media.csv
```

Skrip 03 memerlukan koneksi internet. Skrip 01 dan 02 berjalan offline. Setelah itu, **restart Shiny** agar file CSV termuat ulang (Shiny menyimpan hasil `source()` dalam sesi yang masih hidup).

---

## 2. Apakah semua dependensi harus digabung ke `app.R`?

**Tidak.** `shinyapps.io` mengunggah **seluruh direktori aplikasi**, bukan satu berkas. Path di `app.R` bersifat relatif terhadap direktori kerja aplikasi, sehingga struktur ini sudah benar:

```
NPDashboard/
├── app.R                    # UI + server + CSS
├── R/
│   ├── config.R             # konstanta, peta nama taman, hari bebas biaya
│   ├── i18n.R               # kamus bilingual
│   ├── helpers.R            # loader data, format angka, help_box(), palet
│   └── recommend.R          # mesin Park Finder & Business Ideas
├── data_clean/              # 12+ CSV + cleaning_log.txt + park_media.csv
├── Data/                    # data mentah (tidak dipakai saat runtime)
├── scripts/                 # pipeline + model + pengambilan media
├── docs/                    # spesifikasi & mockup desain
└── README.md
```

Yang **wajib** ikut ter-upload: `app.R`, seluruh `R/*.R`, dan seluruh isi `data_clean/`. Folder `Data/`, `scripts/`, dan `docs/` tidak diperlukan oleh aplikasi yang berjalan, tetapi mengunggahnya tidak merusak apa pun. Total proyek ± 8 MB, jauh di bawah batas shinyapps.io.

Jangan menggabungkan semuanya ke `app.R`: itu hanya membuat file lebih sulit dirawat dan tidak memberi keuntungan apa pun di shinyapps.io.

---

## 3. Deploy ke shinyapps.io

1. Buat akun di <https://www.shinyapps.io/> dan ambil token dari **Account → Tokens**.
2. Di R:

```r
install.packages("rsconnect")
rsconnect::setAccountInfo(name = "<account>",
                          token = "<token>",
                          secret = "<secret>")
```

3. Dari root proyek:

```r
rsconnect::deployApp(appDir = ".",
                     appName = "np-dashboard",
                     forceUpdate = TRUE)
```

Atau di RStudio: **Publish → Publish Application…** dengan `app.R` terbuka dan working directory di root proyek.

Dasbor ini sudah di-deploy di:

**https://npdashboard.shinyapps.io/us-np/**

(Deploy dengan `appName = "us-np"` pada akun `npdashboard`. File sementara berisi kredensial sudah dihapus; kredensial tersimpan hanya di `~/.rsconnect` pada komputer lokal.)

### Yang harus dilakukan teman untuk membuka dasbor

**Cukup membuka URL di browser.** Tidak perlu memasang R, tidak perlu paket, tidak perlu mengunduh CSV, dan tidak perlu login. Yang diperlukan hanyalah koneksi internet, karena:

- peta dasar diambil dari OpenStreetMap,
- foto dan deskripsi taman diambil dari Wikipedia/Wikimedia Commons,
- font **Instrument Serif**, **Inter**, dan **Poppins** dimuat dari Google Fonts.

Jika koneksi terputus, teks dan angka tetap tampil; hanya peta, foto, dan font yang tidak termuat.

### Kirim file ke dosen (Google Drive)

Jika dosen meminta "full file", unggah **folder `NPDashboard` utuh** (zip folder tersebut, jangan hanya membongkar isinya ke dalam Drive). Struktur folder wajib tetap karena `app.R` memakai path relatif `R/` dan `data_clean/`.

**Wajib ada agar dasbor bisa dijalankan:**

```
NPDashboard/
├── app.R
├── R/                 (config.R, helpers.R, i18n.R, recommend.R)
├── data_clean/        (semua CSV + cleaning_log.txt + model_log.txt)
├── README.md
├── Design.MD
└── docs/DASHBOARD_SPEC.md
```

**Tambahkan untuk berkas riset lengkap (disarankan):**

```
├── Data/              (10 CSV mentah — sumber asli)
├── scripts/           (01_clean_data.R, 02_run_models.R, 03_fetch_park_media.R)
├── docs/mockup-finpilot.html
├── reference/         (Sidebar.jpeg, Layout and minimalism.jpg, Color Pallate.jpeg)
└── .gitignore
```

Total seluruh proyek ≈ **8 MB**. Tidak perlu menyertakan token/secret shinyapps.io, folder `.git`, atau file sementara. Versi minimal (tanpa `Data/`, `scripts/`, `reference/`) sudah cukup untuk `shiny::runApp(".")`, tetapi versi lengkap memungkinkan dosen menjalankan ulang pipeline `01 → 02 → 03` dari data mentah.

**Laporan dan skrip presentasi tidak disertakan di repositori.** Berkas `.docx` (laporan ringkas 16 halaman, laporan lengkap 36 halaman, laporan penelitian PDS, dan skrip presentasi) diabaikan lewat `.gitignore` dan dikirim terpisah — bukan bagian dari kode dasbor. Alasannya: isinya dokumen akademik yang tidak diperlukan untuk menjalankan aplikasi, dan versi cetak sering diperbarui tanpa perubahan kode.

---

## 4. Isi dasbor (ringkas)

| # | Halaman | Respons terhadap **Focus Park** |
|---|---------|---------------------------------|
| 1 | Overview | Ya — KPI dan grafik mengikuti filter |
| 2 | Map & Parks | Ya — peta satu gelembung; pasangan peringkat diganti profil bulan/tahun taman itu |
| 3 | Climate & Season | Ya — peta panas, sebaran, dan musiman mengikuti satu taman |
| 4 | Economy & Access | Ya — garis kunjungan & batang hari gratis; seri makro tetap nasional |
| 5 | COVID-19 | Ya — kurva & peta panas mengikuti satu taman |
| 6 | Determinants (Model 1) | Tidak — estimasi populasi, selalu 63 taman |
| 7 | Economic Value (Model 2) | Tidak — estimasi populasi, selalu 63 taman |
| 8 | Park Finder | Tidak — selalu memberi peringkat semua taman yang lolos filter region/jenis/UNESCO |
| 9 | Business Ideas | Tidak — memakai pemilih *Park* di halaman itu sendiri |
| 10 | About Data | Tidak |

Setiap grafik dan tabel yang sulit dibaca dilengkapi kotak penjelas **“How to read…”** yang juga tersedia dalam Bahasa Indonesia. Model 1 memuat kolom **Reading** yang menerjemahkan tiap koefisien menjadi persen untuk perubahan yang mudah dibayangkan (+10 mm hujan, +$1 bensin, +10% pendapatan).

Detail lengkap ada di [`docs/DASHBOARD_SPEC.md`](docs/DASHBOARD_SPEC.md).

---

## 5. Struktur angka penting

- Model 1: 6.174 taman-bulan, 63 taman, within R² = 0,4824; iklim menyumbang 99,5% dari variasi yang bisa dijelaskan; titik balik suhu ≈ 15,0 °C; efek hari bebas biaya +10,8% (p = 0,054). Bulan Maret 2020–Desember 2021 dikeluarkan.
- Model 2: 554 taman-tahun, 2016–2024; elastisitas belanja terhadap kunjungan = 0,9737 (95% CI 0,9385–1,0089). +10% kunjungan ≈ +9,72% belanja ≈ $17,0 juta per taman-tahun pada belanja rata-rata $175,1 juta.

---

## 6. Lisensi dan sumber

Data kunjungan, biaya, dan belanja: **U.S. National Park Service**. Cuaca: Open-Meteo / NASA POWER. Kebakaran: NASA FIRMS. Seri ekonomi: FRED, BLS, University of Michigan. Hari bebas biaya: dikompilasi manual dari pengumuman NPS dan ditandai sebagai belum terverifikasi. Foto/deskripsi: Wikipedia/Wikimedia Commons dengan kredit dan lisensi yang ditampilkan di panel profil.
