# U.S. National Parks Access Dashboard

Dasbor Shinydashboard (R) untuk penelitian **penentu kunjungan dan nilai ekonomi 63 taman nasional AS, 2016–2025**. Bahasa default **English**; tombol *Language* di kanan atas mengganti seluruh antarmuka ke **Bahasa Indonesia** tanpa mengubah filter.

Dua model regresi diestimasi **sekali di R** dan disimpan sebagai CSV. Dasbor hanya menampilkan hasilnya, sehingga angka di layar selalu sama dengan laporan tertulis.

![Halaman ikhtisar dasbor](docs/img/overview.png)

Tampilan halaman **Economic Value (Model 2)**, termasuk uji belanja per kunjungan:

![Halaman Model 2](docs/img/model2.png)

Tampilan ponsel (sidebar berubah menjadi laci geser):

<img src="docs/img/mobile.png" alt="Tampilan ponsel" width="300">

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

> **Penting:** GitHub dan shinyapps.io adalah dua tempat terpisah. `git push` **tidak** memperbarui aplikasi yang sedang berjalan. Setiap kali kode berubah dan ingin terlihat di URL publik, deploy ulang dengan `rsconnect::deployApp()` — lihat [§7](#7-memperbarui-dasbor-github--shinyappsio).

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

### Komponen yang dinilai

| Komponen | Di mana |
|---|---|
| **KPI summary cards** | Halaman Overview: total kunjungan, rata-rata per taman-bulan, taman terpadat, perubahan vs 2016–2019. Kartu perhitungan di halaman Determinants (5) dan Economic Value (3). |
| **Dynamic filters di sidebar** | *Focus on one park*, rentang tahun, 12 bulan, wilayah, jenis taman, UNESCO, reset. Berlaku pada halaman 1–5 dan peta. |
| **Interactive charts** | 25 grafik Plotly (hover, zoom, legenda, toolbar saat kursor di atas grafik), 1 peta Leaflet (klik marker → profil taman), 13 tabel DataTables (sortir, cari, halaman). |
| **Micro-interactions** | Kartu masuk bertahap saat tab dibuka, angka KPI beranimasi saat filter berubah, tombol hero *See this park on the map*, dan cincin progres 99,5% di kartu Main finding. Semua mengikuti `prefers-reduced-motion`. |
| **Insight & data table** | 16 kotak "How to read…", 4 kotak intisari bertanda **Insight**, tabel koefisien/uji/peringkat, dan 3 unduhan CSV. |

---

## 5. Struktur angka penting

- Model 1: 6.174 taman-bulan, 63 taman, within R² = 0,4824; iklim menyumbang 99,5% dari variasi yang bisa dijelaskan; titik balik suhu ≈ 15,0 °C; efek hari bebas biaya +10,8% (p = 0,054). Bulan Maret 2020–Desember 2021 dikeluarkan.
- Model 2: 554 taman-tahun, 2016–2024; elastisitas belanja terhadap kunjungan = 0,9737 (95% CI 0,9385–1,0089). +10% kunjungan ≈ +9,72% belanja ≈ $17,0 juta per taman-tahun pada belanja rata-rata $175,1 juta. Uji pada belanja per kunjungan: −0,0263 (p = 0,144) — proporsional, dan sebagian melekat pada konstruksi data VSE (lihat `docs/DASHBOARD_SPEC.md` §3.2).

---

## 6. Lisensi dan sumber

Kode dirilis di bawah [MIT](LICENSE). Data dan foto **tidak** ikut lisensi tersebut: kunjungan, biaya, dan belanja milik **U.S. National Park Service**; foto dan deskripsi berasal dari Wikipedia/Wikimedia Commons dengan lisensi masing-masing (CC BY, CC BY-SA, CC0, public domain) dan kreditnya ditampilkan di panel profil setiap taman. Rincian per berkas ada di [`data_clean/park_media.csv`](data_clean/park_media.csv).

Sumber: NPS (kunjungan, belanja, biaya, master taman), Open-Meteo / NASA POWER (cuaca), NASA FIRMS (kebakaran), FRED / BLS / University of Michigan (seri ekonomi), UNESCO, CDC. Hari bebas biaya dikompilasi manual dari pengumuman NPS dan ditandai belum terverifikasi.

---

## 7. Memperbarui dasbor (GitHub → shinyapps.io)

Repo GitHub dan aplikasi yang berjalan adalah **dua hal terpisah**. Alur yang benar setiap kali ada perubahan:

```r
# 0. uji dulu di lokal, jangan deploy kode yang belum jalan
shiny::runApp(".")

# 1. simpan ke GitHub (riwayat + bukti proses)
#    dari root proyek:
#    git add -A && git commit -m "..." && git push

# 2. deploy ulang ke shinyapps.io agar URL publik ikut berubah
rsconnect::deployApp(appDir = ".", appName = "us-np", forceUpdate = TRUE)
```

Tanpa langkah 2, URL `https://npdashboard.shinyapps.io/us-np/` tetap menampilkan versi lama. Deploy butuh 1–3 menit dan hanya mengunggah berkas yang berubah.

**Identitas aplikasi yang sudah terpasang** (dari `rsconnect/shinyapps.io/npdashboard/us-np.dcf`): akun `npdashboard`, nama aplikasi `us-np`, `appId` 18510613. Selama `appName` sama, deploy berikutnya **memperbarui** aplikasi yang sama — URL tidak berubah, `appId` tidak bertambah, dan kuota 5 aplikasi tidak terpakai lagi.

**Kalau `data_clean/` berubah** (setelah menjalankan ulang `scripts/01` atau `02`), deploy ulang juga — CSV ikut terkirim. Aplikasi memuat CSV saat start, jadi versi baru langsung memakai angka baru. Cara cepat memastikan angka baru ikut terkirim: setelah deploy, buka URL dan cek satu angka yang Anda ubah (misalnya luas Indiana Dunes di tab About Data).

**Pindah komputer / clone baru.** Folder `rsconnect/` sengaja masuk `.gitignore` (isinya metadata akun, bukan kredensial), jadi setelah `git clone` folder itu tidak ada. Deploy pertama dari mesin baru akan membuatnya lagi, tetapi Anda perlu menyiapkan kredensial sekali:

```r
rsconnect::setAccountInfo(name = "npdashboard",
                          token = "<token>", secret = "<secret>")
```

Token diambil dari <https://www.shinyapps.io/admin/#/tokens> (boleh dicabut/dibuat ulang kapan saja). Kredensial tersimpan di `~/.rsconnect` pada komputer itu, bukan di repo.

**Cek deploy berhasil.** `deployApp()` mencetak `Application successfully deployed to ...`. Kalau muncul `Error: ... 409`, biasanya ada deploy lain yang sedang berjalan — tunggu satu menit lalu ulangi. Kalau URL masih menampilkan versi lama padahal deploy sukses, lakukan hard refresh (Ctrl/Cmd + Shift + R): aplikasi menyimpan HTML lama di cache browser.

**Kuota gratis shinyapps.io:** 5 aplikasi dan **25 jam aktif per bulan**. Aplikasi tidur setelah tidak dipakai; klik pertama bisa memakan 20–60 detik untuk bangun. Untuk penjurian, buka URL sekali 10 menit sebelum waktu penilaian agar aplikasi sudah panas.

**Alternatif otomatis:** tambahkan GitHub Actions dengan `rsconnect` dan simpan `SHINYAPPS_TOKEN`/`SHINYAPPS_SECRET` sebagai repository secret, sehingga setiap push ke `main` otomatis deploy. Belum dipasang di repo ini karena kredensial harus dibuat sendiri dari dashboard shinyapps.io.
