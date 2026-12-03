# Dasbor Akses Taman Nasional AS
## Spesifikasi Fitur dan Pembahasan

**Periode data:** Januari 2016 – Desember 2025
**Cakupan:** 63 taman nasional (National Park Service), 7.560 observasi taman-bulan
**Bahasa:** Inggris (bawaan) dan Indonesia, dapat diganti dari header
**Teknologi:** R + Shinydashboard, dua model regresi diestimasi terpisah dari aplikasi

---

## 1. Ringkasan

Dasbor ini menjawab satu pertanyaan: **apakah kunjungan ke taman nasional lebih ditentukan oleh kondisi ekonomi atau oleh iklim?** Pertanyaan itu dipecah menjadi tiga lapis yang saling menopang.

1. **Deskriptif.** Apa yang sebenarnya terjadi pada kunjungan 2016–2025, di taman mana, pada bulan apa, dan seberapa dalam guncangan COVID-19.
2. **Kausal-terbatas.** Dua regresi panel: satu untuk penentu kunjungan bulanan, satu untuk nilai ekonomi kunjungan. Keduanya memakai efek tetap taman, sehingga perbandingan terjadi *di dalam* taman yang sama sepanjang waktu, bukan antar taman yang berbeda ukuran.
3. **Terapan.** Angka yang sama dipakai untuk dua mesin rekomendasi: pencari taman sesuai preferensi pengguna, dan daftar ide bisnis yang dipicu oleh kondisi nyata tiap taman.

Hasil utamanya satu kalimat: **setelah musim dan perbedaan antar taman ditahan, iklim menjelaskan hampir seluruh variasi kunjungan yang bisa dijelaskan (99,5%), sedangkan variabel ekonomi nasional tidak lagi signifikan.** Ini bukan klaim bahwa ekonomi tidak penting, melainkan klaim yang lebih sempit dan lebih jujur: dalam desain ini, pada periode ini, fluktuasi ekonomi nasional tidak dapat dipisahkan dari guncangan waktu yang sama.

### Angka kunci

| Indikator | Nilai |
|---|---|
| Total kunjungan 2016–2025 | 885.151.158 |
| Rata-rata per taman-bulan | 117.083 |
| Taman terpadat | Great Smoky Mountains (122,8 juta kunjungan) |
| Taman tersepi | Gates of the Arctic (98.899 kunjungan) |
| Bulan puncak / terendah | Juli / Januari (rasio 4,86) |
| Kunjungan 2020 vs 2019 | −25,36% |
| Kunjungan 2025 vs 2019 | +3,17% |
| Titik terendah agregat | April 2020 (966.279 kunjungan) |
| Belanja wisatawan riil 2024 | USD 13,17 miliar |
| Lapangan kerja didukung 2024 | 126.410 |
| Taman yang belum pulih ke level 2016–2019 | 26 dari 63 |

---

## 2. Sumber data dan audit

Sepuluh berkas sumber dipakai. Sebelum satu grafik pun dibuat, seluruh berkas diaudit untuk duplikat, nilai kosong, satuan, dan ketidakcocokan nama.

| Berkas | Penyedia | Cakupan | Satuan |
|---|---|---|---|
| Data Pengunjung Taman Nasional | NPS recreation visits | 2016–2025 bulanan, 63 taman | kunjungan |
| Data suhu dan curah hujan | Open-Meteo / NASA POWER | 2016–2025 bulanan, 63 taman | °C, mm |
| Data Kebakaran | NASA FIRMS (radius 25 km) | 2016–2025 bulanan | titik api, hari |
| Data Ekonomi Amerika Serikat | FRED / BLS / U. Michigan | 2016–2025 bulanan, nasional | USD, %, indeks |
| Data Spending Effect Visitor | NPS Visitor Spending Effects | 2015–2024 tahunan, 63 taman | **ribuan USD** |
| Data Taman AS | NPS park master | potret per taman | acre |
| Data UNESCO | UNESCO | potret per taman | flag, tahun |
| Data Biaya Taman Nasional | NPS fees | potret per taman | USD/kendaraan |
| Data Covid-19 | CDC provisional deaths | 2016–2025 mingguan, per negara bagian | kematian |
| Data kesehatan mental | CDC BRFSS | 2016–2024 tahunan, per negara bagian | hari, % |
| Wikipedia / Wikimedia Commons | Wikipedia API + Commons API | potret per taman (diambil saat build) | foto + deskripsi |

Dua berkas CDC (COVID-19 dan BRFSS) dibersihkan dan tersedia di `data_clean/`, tetapi tidak masuk ke dua model: yang pertama berisi kematian per negara bagian, bukan kunjungan taman, dan yang kedua berada pada level negara bagian tanpa pemetaan yang bersih ke taman. Keduanya disimpan sebagai lampiran dan bukan dasar klaim apa pun di dasbor.

Foto dan deskripsi taman diambil tanpa API key dari Wikipedia (pageimages + intro) dan Wikimedia Commons (kredit + lisensi). Nama file, kredit, lisensi, dan tautan sumber disimpan di `data_clean/park_media.csv`, sehingga setiap gambar bisa ditelusuri. Deskripsi bersifat informatif, bukan sumber data statistik.

### 2.1 Temuan audit dan perbaikannya

| Masalah yang ditemukan | Dampak jika dibiarkan | Penanganan | Status |
|---|---|---|---|
| `Belanja Wisatawan` dalam **ribuan USD**, bukan USD | Belanja tampak 1.000× terlalu kecil; elastisitas dan peringkat nilai ekonomi salah | Dikonversi ×1.000 sebelum deflasi | Selesai |
| Enam ukuran taman ditulis dalam **ratusan acre** (Capitol Reef, Indiana Dunes, Petrified Forest, Shenandoah, White Sands, Zion) | Luas tampak 100× terlalu kecil; `park_type` dan analisis keterpencilan meleset | Dideteksi dari pita nilai, dikali 100, dicatat per taman; dua yang masih salah (Indiana Dunes, Petrified Forest) diganti luas total NPS 15.349 dan 221.391 acre | Selesai |
| Desimal pada data kesehatan mental hilang (mis. `4.42` menjadi `442`) | Rata-rata hari buruk dan persentase distres tidak masuk akal | Pemisah dibersihkan, posisi desimal dipilih dalam rentang plausibel, tie-break memakai median kolom | Selesai (heuristik) |
| Nama taman tidak seragam: `National Park of American Samoa` vs `American Samoa`, `Hawai’i` vs `Hawaii` | Join gagal diam-diam; taman hilang dari panel | Tabel alias + normalisasi apostrof dan mojibake | Selesai |
| 178 taman-bulan dengan kunjungan nol | `log(0)` tidak terdefinisi | Dipakai `log(1 + kunjungan)` | Selesai |
| `unemployment_pct` dan `cpi_index` kosong pada 2025-10 | Baris hilang dari regresi | Interpolasi linear, ditandai di kolom `*_imputed` | Selesai |
| Tabel biaya masuk hanya **satu potret per taman**, tanpa dimensi tahun | Tidak bisa menjadi regresor bulanan | Diserap efek tetap taman; hanya dummy hari bebas biaya yang diestimasi | Didokumentasikan |
| Data belanja berhenti di 2024 | 2025 tidak bisa dipakai di Model 2 | Seri Model 2 dibatasi 2016–2024 | Didokumentasikan |
| Hari bebas biaya disusun manual dari NPS | Bisa salah tanggal | Disimpan dengan flag `verified = FALSE` dan sumber | **Perlu verifikasi** |

### 2.2 Variabel utama

| Variabel | Definisi | Satuan | Frekuensi |
|---|---|---|---|
| `recreation_visits` | Kunjungan rekreasi bulanan | kunjungan | bulanan |
| `log_visits` | `log(1 + recreation_visits)` | — | bulanan |
| `temp_c`, `temp_sq` | Suhu rata-rata bulanan dan kuadratnya | °C | bulanan |
| `precip_mm` | Total curah hujan bulanan | mm | bulanan |
| `gas_usd_gal` | Harga bensin eceran rata-rata AS | USD/galon | bulanan |
| `unemployment_pct` | Tingkat pengangguran AS | % | bulanan |
| `sentiment_index` | Indeks kepercayaan konsumen U. Michigan | indeks | bulanan |
| `log_real_disp_income` | Log pendapatan disposabel riil per kapita | log USD | bulanan |
| `free_dummy` | 1 jika bulan memuat hari bebas biaya NPS | 0/1 | bulanan |
| `covid_dummy` | 1 pada Maret 2020–Desember 2021 | 0/1 | bulanan |
| `fire_days` | Hari dengan deteksi api dalam radius 25 km | hari | bulanan |
| `spending_real_usd` | Belanja wisatawan dideflasi ke USD 2024 | USD | tahunan |

---

## 3. Dua model regresi

Kedua model diestimasi di R (`plm`, `sandwich`, `lmtest`), lalu hasilnya disimpan sebagai CSV. Dasbor **tidak menghitung ulang** apa pun; ia hanya menampilkan angka yang tersimpan, sehingga tampilan dan laporan tertulis tidak mungkin berbeda.

### 3.1 Model 1 — Penentu kunjungan bulanan

**Persamaan yang diestimasi:**

```
ln(Visits_it + 1) = β0 + β1·Temp_it + β2·Temp²_it + β3·Precip_it
                   + β4·Gas_t + β5·Unemp_t + β6·Sentiment_t
                   + β7·ln(Income_t) + β8·Free_it + β9·Fire_it
                   + Σγm·Month_m + μi + εit
```

Keterangan: `i` = taman, `t` = bulan, `μi` = efek tetap taman, galat baku dikelompokkan per taman (*cluster-robust*, Arellano HC1).

**Mengapa bulan pandemi dikeluarkan.** Jika 22 bulan pandemi dipertahankan dan dummy COVID dimasukkan, koefisien dummy itu menjadi **positif (+0,483)**. Itu bukan bukti kunjungan melonjak pada 2020; lonjakan pengangguran dan kejatuhan kunjungan bergerak bersamaan, sehingga dummy menyerap kelebihan prediksi dan membalik tandanya. Pada saat yang sama koefisien bensin dan pengangguran membengkak 7–14 kali. Sampel utama karena itu memakai 2016-01–2020-02 dan 2022-01–2025-12. Hipotesis H8 dijawab di halaman COVID dengan data observasi, bukan dengan koefisien yang tandanya salah.

**Hasil estimasi (N = 6.174; 63 taman; 98 bulan; R² within = 0,482):**

| Variabel | Koefisien | SE (taman) | p (taman) | SE (bulan) | p (bulan) |
|---|---:|---:|---:|---:|---:|
| Suhu rata-rata (°C) | +0,1119 | 0,0207 | <0,001 | 0,0062 | <0,001 |
| Suhu kuadrat | −0,003721 | 0,000640 | <0,001 | 0,000191 | <0,001 |
| Curah hujan (mm) | −0,00103 | 0,000634 | 0,104 | 0,000342 | 0,003 |
| Harga bensin (USD/gal) | −0,0242 | 0,0500 | 0,629 | 0,0561 | 0,667 |
| Pengangguran (%) | −0,0541 | 0,0467 | 0,247 | 0,0525 | 0,304 |
| Kepercayaan konsumen | +0,00114 | 0,00190 | 0,546 | 0,00184 | 0,534 |
| Log pendapatan disposabel | −0,0919 | 0,4863 | 0,850 | 0,2782 | 0,741 |
| Bulan bebas biaya (0/1) | +0,1021 | 0,0529 | 0,054 | 0,0293 | <0,001 |
| Hari kebakaran (radius 25 km) | +0,0098 | 0,0077 | 0,203 | 0,0035 | 0,005 |
| Dummy bulan (11 buah) | ya | | | | |

Dua kolom galat baku sengaja ditampilkan, dan keduanya menghasilkan kesimpulan yang berbeda untuk tiga variabel. **SE (taman)** adalah inferensi utama karena observasi di dalam satu taman saling bergantung sepanjang waktu. **SE (bulan)** mengelompokkan semua taman pada bulan kalender yang sama; kolom ini relevan untuk variabel yang bergerak serentak secara nasional, tetapi mengasumsikan taman-taman pada bulan yang sama saling independen — asumsi yang jelas tidak realistis. Karena itu SE per taman dipakai sebagai inferensi utama yang lebih konservatif. Di bawah SE per bulan, curah hujan menjadi signifikan (p = 0,003), hari bebas biaya sangat signifikan (p < 0,001), dan hari kebakaran signifikan (p = 0,005). Perbedaan ini dilaporkan apa adanya, bukan disembunyikan: ia menunjukkan bahwa variabel yang bergerak serentak secara nasional memang rapuh terhadap pilihan dimensi klaster.

**Kontribusi tiap kelompok (kenaikan R² within bila kelompok dikeluarkan):**

| Kelompok | R² tambahan | Porsi variasi terjelaskan |
|---|---:|---:|
| Iklim (suhu, suhu², hujan) | 0,1397 | **99,5%** |
| Ekonomi (bensin, pengangguran, sentimen, pendapatan) | 0,00053 | 0,4% |
| Akses (hari bebas biaya) | 0,00015 | 0,1% |

**Uji spesifikasi:**

| Uji | Statistik | p | Kesimpulan |
|---|---:|---:|---|
| F uji efek individu (pooled vs FE) | 282,52 | <0,001 | Efek tetap dipilih |
| Breusch–Pagan LM (efek acak) | 148.113,19 | <0,001 | Efek panel ada |
| Hausman (FE vs RE) | 1.144,27 | <0,001 | Efek tetap konsisten |
| Wooldridge (autokorelasi) | 276,96 | <0,001 | Autokorelasi ada; SE cluster dipakai |

**Multikolinearitas.** VIF tertinggi 6,51 (indeks sentimen) dan 5,99 (harga bensin), semuanya di bawah ambang 10. Jadi keempat variabel ekonomi tidak saling berlebihan secara statistik; masalahnya bukan kolinearitas sempurna, melainkan tidak cukupnya variasi independen setelah efek tetap dan dummy bulan.

**Perhitungan yang ditampilkan di dasbor:**

| Perubahan | Efek pada kunjungan | Perhitungan |
|---|---:|---|
| +1 °C pada suhu rata-rata sampel (9,26 °C) | **+4,39%** | β1 + 2β2·T̄ = 0,11193 + 2(−0,003721)(9,26) = 0,04299; e^0,04299 − 1 |
| +1 USD/galon bensin | −2,39% | e^(−0,0242) − 1 |
| +1 poin pengangguran | −5,26% | e^(−0,0541) − 1 |
| Bulan bebas biaya vs bulan biasa | +10,75% | e^(0,1021) − 1 |
| +1 poin kepercayaan konsumen | +0,11% | e^(0,00114) − 1 |

Titik balik suhu: −β1 / (2β2) = 0,11193 / (2 × 0,003721) ≈ **15,0 °C**. Di atas suhu itu, tambahan panas justru menurunkan kunjungan.

**Catatan penting tentang hari bebas biaya.** Rata-rata mentah kunjungan pada bulan bebas biaya justru *lebih rendah* (112.682) daripada bulan biasa (120.450), karena hari bebas biaya NPS jatuh pada bulan sepi (Januari, April, Agustus–September, dan November). Setelah dummy bulan dan efek tetap taman menahan musim, koefisiennya berubah menjadi +10,75% dengan p = 0,054 pada SE per taman — dan p < 0,001 pada SE per bulan. Ini contoh paling jelas mengapa perbandingan mentah tidak boleh dipakai untuk klaim kebijakan, dan mengapa arah kesimpulan perlu dilaporkan bersama pilihan klaster.

### 3.2 Model 2 — Nilai ekonomi kunjungan

**Persamaan:**

```
ln(Spending_it) = α0 + α1·ln(Visits_it) + μi + λt + εit
```

Keterangan: `μi` = efek tetap taman, `λt` = efek tetap tahun (two-way within). Belanja dideflasi ke USD 2024 memakai IHK tahunan.

**Hasil (N = 554; 63 taman; 2016–2024; R² within = 0,845):**

| Variabel | Koefisien | SE (taman) | p | 95% CI |
|---|---:|---:|---:|---|
| Log kunjungan (elastisitas) | **0,9737** | 0,0180 | <0,001 | [0,938; 1,009] |

**Perhitungan:**

- Elastisitas 0,9737 berarti kenaikan kunjungan 1% menaikkan belanja riil sekitar 0,97%.
- Kunjungan +10% → (1,10^0,9737 − 1) = **+9,72%** belanja.
- Pada belanja riil rata-rata USD 175.087.041 per taman-tahun, itu setara **USD 17,0 juta** per taman-tahun.

Elastisitas yang mendekati satu berarti belanja per kunjungan praktis konstan. Pertumbuhan kunjungan tidak otomatis menaikkan nilai per wisatawan; untuk itu diperlukan strategi yang mengubah komposisi belanja, bukan sekadar menambah jumlah orang.

**Batas interpretasi.** Sebagian dari hasil ini melekat pada cara data dibangun. NPS mengestimasi belanja wisatawan dengan mengalikan kunjungan dengan belanja rata-rata per pengunjung (metodologi *Visitor Spending Effects*), sehingga seri belanja dan seri kunjungan tidak independen. Bukti empirisnya: di dalam satu taman, belanja per kunjungan hanya berubah sekitar **8,3%** (median CV antar tahun), dan log kunjungan sendirian menjelaskan **84,4%** variasi within belanja. Karena itu angka 0,9737 sebaiknya dibaca sebagai "hubungan proporsional yang konsisten dengan konstruksi data", bukan sebagai temuan perilaku bahwa setiap kunjungan tambahan membelanjakan uang sebesar itu.

Uji yang lebih tajam karena itu dijalankan pada **belanja per kunjungan**, bukan pada total: regresi `log(belanja per kunjungan)` pada `log(kunjungan)` dengan efek tetap taman dan tahun memberi koefisien **−0,0263** (SE 0,0180; p = 0,144). Secara aljabar koefisien ini identik dengan uji H₀: elastisitas = 1 — jadi bukan bukti independen, melainkan cara membaca yang lebih langsung: tidak ada indikasi bahwa taman kehilangan belanja per kunjungan ketika menjadi lebih ramai. Yang benar-benar informatif adalah **level** belanja per kunjungan (USD 45–1.947, median USD 101), karena sebaran itulah yang bisa diubah oleh kota penyangga.

### 3.3 Sensitivitas: apa yang akan dikatakan sampel penuh

| Spesifikasi | N | R² within | β bensin | β pengangguran | β bebas biaya | β COVID |
|---|---:|---:|---:|---:|---:|---:|
| Utama: bulan pandemi dikeluarkan | 6.174 | 0,482 | −0,024 | −0,054 | +0,102 | — |
| Sampel penuh + dummy COVID | 7.560 | 0,457 | −0,333 | −0,407 | +0,067 | **+0,483** |

Tabel ini ditampilkan apa adanya di dasbor. Tujuannya bukan memamerkan spesifikasi "yang menang", melainkan menunjukkan bahwa kesimpulan tentang ekonomi sangat bergantung pada bagaimana guncangan pandemi diperlakukan.

### 3.4 Hipotesis H1–H9

| ID | Hipotesis | Arah diharapkan | Hasil | Kesimpulan |
|---|---|---|---|---|
| H1 | Suhu berpengaruh, kemungkinan non-linear | Positif lalu negatif | β = 0,112; β² = −0,0037; titik balik 15,0 °C | **Didukung** (U terbalik) |
| H2 | Curah hujan berpengaruh | Negatif | β = −0,00103; p = 0,104 (SE taman); p = 0,003 (SE bulan) | Arah benar, rapuh terhadap klaster |
| H3 | Harga bensin berpengaruh | Negatif | β = −0,024; p = 0,629 | Ditolak |
| H4 | Pengangguran berpengaruh | Negatif | β = −0,054; p = 0,247 | Ditolak |
| H5 | Kepercayaan konsumen berpengaruh | Positif | β = 0,0011; p = 0,546 | Ditolak |
| H6 | Pendapatan disposabel berpengaruh | Positif | β = −0,092; p = 0,850 | Ditolak (tanda berlawanan) |
| H7 | Hari bebas biaya berpengaruh | Positif | β = 0,102; p = 0,054 (SE taman); p < 0,001 (SE bulan) | Didukung lemah |
| H8 | Periode COVID-19 berpengaruh | Negatif | Tidak di model utama; kunjungan 2020 −25,4% vs 2019 | Didukung data observasi |
| H9 | Kunjungan berpengaruh pada belanja dan lapangan kerja | Positif | Elastisitas belanja 0,974; p < 0,001; lapangan kerja bergerak searah (deskriptif) | Didukung untuk belanja; lapangan kerja deskriptif |

---

## 4. Spesifikasi halaman

Dasbor memiliki sepuluh halaman. Filter global (rentang tahun, bulan, wilayah, jenis taman, UNESCO, dan Focus Park) berlaku pada halaman 1–5. Focus Park juga menyaring peta di halaman 2. Halaman 6–7 sengaja **tidak** merespons filter agar hasil selalu sama dengan laporan. Halaman 8–9 memakai periode penuh 2016–2025 dan tetap memberi peringkat seluruh taman.

### 4.0 Kotak pembacaan (lintas halaman)

Setiap grafik atau tabel yang tidak langsung terbaca diberi **kotak pembacaan** server-side (`help_box()` di `R/helpers.R`, gaya `.np-guide` / `.np-guide--key`). Isinya dua bahasa dan bisa menyisipkan angka yang dihitung saat itu (misalnya p-value, efek persen, atau bulan terendah), sehingga teks tidak pernah bertentangan dengan data. Kotak ini menjawab tiga pertanyaan: **apa yang saya lihat**, **bagaimana cara membacanya**, dan **apa yang bisa saya lakukan dengannya**. Daftar lengkap:

| Halaman | Kotak pembacaan |
|---|---|
| 1 | Kotak masalah: 63 taman, 7.560 taman-bulan, 885,2 juta kunjungan, 2016–2025; + panduan navigasi |
| 2 | Catatan di bawah peringkat Top 10 / Bottom 10; bila Focus Park aktif, keduanya diganti profil bulan & tahun taman itu |
| 3 | Cara membaca peta panas, sebaran suhu, sebaran hujan, musiman; kotak **"Apa artinya untuk sebuah kunjungan"** |
| 4 | Cara membaca indeks, batang hari bebas biaya, matriks korelasi; kamus kolom makro (satuan, sumber, posisi di regresi) |
| 5 | Cara membaca kurva, peta panas 2019, boxplot pemulihan, dan tabel per taman |
| 6 | Cara membaca persamaan, tabel koefisien (termasuk kolom **Reading**), grafik CI, kontribusi blok, uji, hipotesis; kesimpulan Model 1 |
| 7 | Cara membaca koefisien, perhitungan, sebaran, belanja per kunjungan, tren dua sumbu, peringkat; kesimpulan Model 2 |
| 8 | Skor relatif dan alasan utama; pernyataan eksplisit bahwa Focus Park tidak berlaku |
| 9 | Cara membaca skor peluang, kolom *Based on*, dan *Form*; pernyataan eksplisit bahwa Focus Park tidak berlaku |

### Halaman 1 — Overview

**Tujuan:** memberi jawaban dalam sepuluh detik.

- **Kotak pertama di halaman** berisi pernyataan masalah: besarnya fenomena (885,2 juta kunjungan), ketimpangan antara taman terpadat dan tersepi, keputusan yang harus dibuat pengelola dan kota penyangga, serta dua pertanyaan yang dijawab dasbor (apa yang menggerakkan kunjungan dan apa nilainya). Di bawahnya ada empat sel fakta (63 taman, 7.560 rekaman, Jan 2016–Des 2025, total kunjungan) dan catatan cakupan filter.
- Empat kotak KPI: total kunjungan pada rentang, rata-rata per taman-bulan, taman terpadat, dan perubahan terhadap rata-rata 2016–2019.
- Grafik garis kunjungan bulanan dengan pita COVID (Maret 2020–Desember 2021).
- Grafik batang kunjungan per tahun.
- Kotak **"Main finding"** yang menyebut porsi iklim (99,5%) dan titik balik suhu (15,0 °C) secara dinamis dari file model.
- Kotak **"How to use this dashboard"** berupa enam langkah navigasi: filter, halaman 2, halaman 3–5, halaman 6–7, halaman 8–9, dan halaman 10.

### Halaman 2 — Map & Park Profiles

**Tujuan:** menghubungkan angka dengan tempat.

- Peta Leaflet dengan **OpenStreetMap** sebagai peta dasar (tanpa API key). Ukuran gelembung sebanding dengan akar total kunjungan; warna membedakan *Urban-adjacent* (9 taman) dan *Remote* (54 taman).
- Klik gelembung memuat profil di panel samping yang terlihat tanpa scroll: foto dari Wikimedia Commons, deskripsi Wikipedia, kredit lisensi, dan 21 field — negara bagian/wilayah, jenis, luas, tahun didirikan, total kunjungan, kunjungan 2025, pemulihan, bulan sampai pulih, titik terendah COVID, bulan puncak/tersepi, rasio musiman, belanja per kunjungan, belanja riil 2024, lapangan kerja, biaya masuk, jarak ke metro, UNESCO, peringkat keramaian/nilai, dan koordinat.
- Grafik mini 120 bulan kunjungan dengan pita COVID langsung di bawah profil.
- Dua grafik batang: 10 terpadat dan 10 tersepi. **Bila Focus Park aktif, pasangan ini diganti** oleh dua grafik taman itu saja: kunjungan rata-rata per bulan (bulan puncak disorot) dan total kunjungan per tahun (2020–2021 abu-abu). Bila Focus Park dikembalikan ke *All parks*, peringkat muncul lagi.
- Tabel profil lengkap yang dapat diurutkan dan dicari.

### Halaman 3 — Climate & Season

**Tujuan:** menunjukkan pola musiman dan hubungan suhu–kunjungan.

- Peta panas rata-rata kunjungan per tahun × bulan, dengan catatan cara membaca baris (bulan dalam satu tahun) dan kolom (tahun yang sama).
- Grafik batang 15 taman paling musiman (bulan puncak dibagi rata-rata tahunan). **Bila Focus Park aktif**, grafik ini berubah menjadi 12 batang bulanan taman tersebut lengkap dengan nama bulan puncak dan bulan terseplinya.
- Dua sebaran: suhu vs log kunjungan, curah hujan vs log kunjungan, masing-masing dengan garis OLS sebagai panduan dan catatan pembacaan di bawahnya (titik = satu taman-bulan; kurva suhu naik–datar–turun; sebaran hujan lebar karena gurun ≠ hutan hujan).
- Kotak **"What this means for a visit"**: kalender lebih kuat daripada termometer, suhu memuncak ≈ 15 °C, hari bebas biaya +10,8%; dilengkapi saran konkret untuk pengunjung (Mei/September, mulai saat matahari terbit) dan usaha (staf Juli, jangan tutup September, tambah bus pada hari gratis, cek peringatan resmi saat badai).
- Catatan pembacaan di bawah: efek +10 mm hujan ≈ −1,0% dengan p = 0,104, serta penjelasan bahwa koefisien Model 1 tetap estimasi populasi meskipun satu taman difokuskan.

### Halaman 4 — Economy & Access

**Tujuan:** menguji dugaan umum bahwa ekonomi menggerakkan kunjungan.

- Grafik indeks: kunjungan dan seri makro pilihan (bensin, pengangguran, sentimen, pendapatan), semua diindeks 100 pada bulan pertama rentang. Catatan: ini membandingkan **arah**, bukan level; garis hitam adalah kunjungan pada filter Anda.
- Perbandingan kunjungan bulan bebas biaya vs bulan biasa. Kotak pembacaan menjelaskan bahwa selisih mentahnya justru **−6,4%** karena hari gratis menumpuk di bulan tertentu (Januari, November), sedangkan Model 1 yang menahan taman, bulan, dan cuaca memberi **+10,8%** (p = 0,054); disertai saran operasional.
- Matriks korelasi tujuh variabel dengan panduan membaca sel (+1 / 0 / −1) dan peringatan korelasi ≠ kausalitas.
- Komposisi status biaya masuk: 22 gratis, 40 berbayar, 1 tidak dipublikasikan.
- Tabel seri makro bulanan lengkap. Kotak **"What each column means"** memuat definisi, satuan, sumber (FRED/BLS/U. Michigan/BEA), dan posisi tiap seri sebagai β₄–β₇ di Model 1; CPI tidak masuk Model 1 melainkan dipakai mendeflasi belanja di Model 2. Ditegaskan bahwa Focus Park mengubah garis kunjungan dan batang hari gratis, **tetapi tidak mengubah angka tabel makro nasional**.

### Halaman 5 — COVID-19 & Recovery

**Tujuan:** mengukur guncangan dan pemulihan tanpa dummy yang salah tanda.

- Kurva rata-rata kunjungan per taman dengan garis Maret 2020. Catatan dinamis menyebut titik terendah (April 2020), titik terakhir, dan persentasenya terhadap rata-rata 2019 dalam bahasa yang aktif; nama bulan tidak bergantung pada locale sistem.
- Peta panas kunjungan 2020–2022 sebagai persentase bulan yang sama pada 2019, dengan panduan: 100% = bulan kalender yang sama pada 2019; baca kolom untuk membandingkan tahun, baca baris untuk musiman; bulan musim dingin paling pucat.
- Boxplot bulan sampai pulih menurut jenis taman. Pemulihan didefinisikan sebagai kunjungan bertahan ≥ level 2019 selama tiga bulan berturut-turut, dihitung dari Maret 2020. Panduan menjelaskan titik = satu taman, kotak = setengah bagian tengah, dan bahwa taman yang belum pulih muncul sebagai *not yet* di tabel.
- Tabel per taman: bulan terendah, penurunan terdalam (% dari 2019), bulan sampai pulih, dan rasio pemulihan sekarang, dengan panduan penyortiran dan peringatan bahwa titik terendah ringan tidak selalu berarti pemulihan cepat.

### Halaman 6 — Regression: Determinants

**Tujuan:** halaman inti. Semua yang diperlukan untuk memeriksa Model 1 ada di satu tempat.

- Persamaan lengkap dalam kotak monospace, metode estimasi, N, jumlah taman, R² within, statistik F, sampel, dan bulan yang dikeluarkan. Kotak **"How to read the equation"** menjelaskan setiap simbol (μᵢ, εᵢ, β₁–β₉, 11 dummy bulan), alasan penggunaan log(x+1), dan konversi koefisien log ke persen lewat exp(b)−1, termasuk efek suhu pada suhu rata-rata dan titik baliknya.
- Tabel koefisien dengan dua jenis galat baku dan p-value; kotak centang untuk menampilkan 11 dummy bulan. **Kolom `Reading` baru** menerjemahkan setiap koefisien menjadi perubahan yang mudah dibayangkan: +10 mm hujan → −1,0%; +$1 bensin → −2,4%; +1 pp pengangguran → −5,3%; bulan bebas biaya → +10,8%; Juli vs Januari → +313%; +10% pendapatan riil → −0,9% (tidak signifikan). Panduan menjelaskan arti p (park) vs p (month).
- Grafik koefisien dengan selang kepercayaan 95%, diwarnai menurut kelompok (iklim, ekonomi, akses, kontrol), dengan panduan membaca titik, batang, dan garis nol (hanya dua koefisien suhu yang pasti).
- Grafik kontribusi kelompok (99,5% / 0,4% / 0,1%) dengan panduan bahwa ini porsi variasi **yang dijelaskan**, bukan variasi total.
- Lima kartu perhitungan: +1 °C, +1 USD bensin, +1 poin pengangguran, bulan bebas biaya, +1 poin sentimen. Setiap kartu menampilkan nilai persen dan rumus asalnya, dengan catatan bahwa semuanya adalah asosiasi di dalam taman, bukan efek kausal yang terbukti.
- Kotak peringatan: mengapa bulan pandemi dikeluarkan, dengan tabel sensitivitas dua spesifikasi.
- Tabel H1–H9 dengan lencana status (didukung / sebagian / ditolak), disertai panduan membaca putusan dan alasan H8 dijawab di halaman 5 bukan lewat dummy.
- Tabel uji F, Breusch–Pagan, Hausman, Wooldridge; tabel VIF, masing-masing dengan panduan apa yang diputuskan tiap uji.
- Kotak **"What Model 1 concludes"**: iklim 99,5% vs ekonomi 0,38%; suhu berbentuk bukit; hari bebas biaya sebagai satu-satunya tuas kebijakan yang terlihat; empat variabel ekonomi tidak bisa dibedakan dari nol; disertai tiga peringatan (asosiasi, pengecualian pandemi, biaya masuk tidak bisa masuk).

### Halaman 7 — Regression: Economic Value

**Tujuan:** menerjemahkan kunjungan menjadi uang.

- Persamaan Model 2, estimator two-way, N, taman, R² within, periode, dan metode galat baku.
- Tabel koefisien (satu baris) dengan CI, dengan panduan bahwa satu-satunya angka adalah **elastisitas** 0,9737, selang [0,9385; 1,0089] memuat 1, dan ini bukan jumlah dolar.
- Tiga kartu perhitungan: elastisitas, efek +10% kunjungan (+9,72% memakai 1,10^ε, bukan 10×ε), dan nilai dolar pada taman-tahun rata-rata ($17,0 juta). Catatan: semua angka dalam dolar 2024.
- Sebaran log kunjungan vs log belanja riil, dengan **dua garis**: garis titik-titik adalah OLS biasa melalui seluruh sebaran (kemiringan ≈ 0,72, mencampur perbedaan antar taman dan antar waktu), sedangkan garis penuh adalah estimasi within 0,9737 yang digambar melalui titik pusat sebaran. Panduan menjelaskan mengapa keduanya berbeda dan bahwa estimasi sebenarnya menghapus rata-rata taman dan tahun.
- Kotak **"What Model 2 concludes"** menyebut bahwa elastisitas yang mendekati 1 sebagian melekat pada data: NPS menyusun seri belanja dari kunjungan × belanja rata-rata per pengunjung, dan di dalam satu taman belanja per kunjungan hanya bergerak sekitar 8,3% (median antar tahun). Uji ekuivalen pada belanja per kunjungan memberi koefisien −0,026 (p = 0,144), jadi keseimbangan proporsional tidak bisa ditolak. Yang informatif adalah **level** belanja per kunjungan (USD 45–1.947, median 101), bukan kemiringannya.
- 12 taman dengan belanja per kunjungan tertinggi, dengan median 63 taman ≈ $101 per kunjungan; panduan menekankan ini pasar, bukan destinasi.
- Tren belanja riil dan lapangan kerja 2016–2024 (batang + garis pada sumbu kanan) dengan panduan dua sumbu dan penegasan bahwa belanja wisatawan ≠ pendapatan taman.
- Tabel 15 taman dengan belanja riil terbesar, dengan catatan bahwa peringkat tinggi bisa karena ramai, bukan karena belanja per kunjungan tinggi.
- Kotak **"What Model 2 concludes"**: belanja bergerak hampir sebanding dengan kunjungan, efek dolar besar, tidak ada tanda saturasi, dan ini bukan neraca sebab-akibat; disertai rincian sampel (554 taman-tahun, 2015 dikeluarkan, 2025 belum terbit).

### Halaman 8 — Park Finder

**Tujuan:** mengubah preferensi menjadi peringkat.

- Delapan slider 0–5: tidak ramai, suhu nyaman, hujan rendah, biaya murah/gratis, akses stabil sepanjang tahun, UNESCO, dekat kota, belanja lokal per kunjungan.
- Tombol reset bobot.
- Grafik 10 besar dan tabel peringkat lengkap dengan dua alasan utama.
- Lima kartu teratas: skor, alasan, bulan terbaik, dan empat angka pembanding (kunjungan, pemulihan, jarak metro, belanja per kunjungan).
- Penjelasan bahwa skor adalah rata-rata berbobot persentil, bukan klaim taman terbaik, serta pernyataan eksplisit bahwa **Focus Park di sidebar tidak berlaku di halaman ini**.
- Kotak **"How to read the ranking"**: skor 70 berarti mengalahkan 70% taman lain pada kumpulan yang difilter; *Main reason* / *Second reason* berubah saat bobot diubah; bulan terbaik berasal dari musiman taman itu sendiri.

### Halaman 9 — Business Ideas

**Tujuan:** menghasilkan ide yang bisa dilacak ke angka, bukan daftar umum.

- Pemilih taman atau "All parks".
- Tiga kartu ide teratas untuk pilihan tersebut, masing-masing dengan **bentuk usaha**, **metrik yang dipantau**, dan **alasan berisi angka taman itu sendiri**.
- Tabel seluruh ide: taman, skor peluang, ide, dasar, bentuk.
- Grafik 15 taman dengan skor peluang tertinggi.
- Tombol unduh CSV.
- Pernyataan eksplisit bahwa **Focus Park di sidebar tidak menyaring halaman ini** (pakai pemilih *Park* di halaman ini).
- Kotak **"How to read the ideas"**: bobot komponen skor (30/25/20/15/10), arti kolom *Based on* dan *Form*, serta peringatan bahwa ide adalah daftar pendek, bukan studi pasar.

### Halaman 10 — About the Data

**Tujuan:** membuat klaim dapat diperiksa.

- Ringkasan tiga masalah data yang mengubah analisis.
- Tabel sepuluh sumber: penyedia, cakupan, satuan.
- Kamus variabel.
- Delapan keterbatasan eksplisit.
- Catatan pembersihan lengkap (`cleaning_log.txt`) dalam panel yang bisa dibuka.
- Tiga tombol unduh: panel terfilter, ringkasan taman, koefisien Model 1.

---

## 5. Mesin rekomendasi

### 5.1 Park Finder

Setiap faktor diubah menjadi persentil 0–1 di antara taman yang lolos filter, lalu digabung dengan bobot pengguna:

```
Skor = Σ (w_f × f_i) / Σ w_f
```

| Faktor | Cara skor dibentuk |
|---|---|
| Tidak ramai | 1 − persentil `log(1 + total kunjungan)` |
| Suhu nyaman | Kurva lonceng berpusat 18 °C, lebar 9 °C: `exp(−(T−18)² / (2·9²))` |
| Hujan rendah | 1 − persentil curah hujan rata-rata |
| Biaya murah | Gratis = 1; tidak dipublikasikan = 0,5; berbayar = 0,25 + 0,5 × (1 − persentil biaya) |
| Akses stabil | 1 − persentil rasio puncak/rata-rata |
| UNESCO | 1 jika situs UNESCO, 0 jika tidak |
| Dekat kota | 1 − persentil jarak ke metro terdekat |
| Belanja lokal | Persentil `log(1 + belanja per kunjungan)` |

Dua faktor dengan kontribusi terbesar (`w_f × f_i`) ditampilkan sebagai alasan. Bila semua bobot nol, sistem memakai bobot sama agar tidak menghasilkan skor kosong. Skor bukan ukuran mutu objektif: ia hanya mencerminkan bobot yang dipilih pengguna.

### 5.2 Business Ideas

Skor peluang memeringkat **taman**, bukan ide:

```
Peluang = 30% musiman + 25% belanja per kunjungan + 20% keterpencilan
        + 15% jarak pemulihan + 10% ukuran pasar
```

Semua komponen adalah persentil di antara 63 taman. Setiap taman maksimal menampilkan tiga ide, dipilih oleh aturan berikut.

| Pemicu | Ide | Bentuk usaha |
|---|---|---|
| Rasio puncak ≥ 1,8 | Paket wisata musim peralihan | Operator tur: penginapan + pendakian berpemandu |
| Jarak metro ≥ 150 km | Ekspedisi multi-hari + sewa perlengkapan | Koperasi pemandu lokal |
| Jarak metro ≤ 100 km | Layanan akses tanpa mobil | Antar-jemput akhir pekan + sepeda listrik |
| Belanja per kunjungan ≥ USD 250 | Pengalaman berpemandu premium | Tur kelompok kecil + makan malam |
| Rasio pemulihan < 0,95 | Kampanye pemulihan pasar domestik | Kartu diskon bersama mitra lokal |
| Suhu rata-rata < 5 °C | Sewa perlengkapan dingin + kafe basecamp | Penyewaan harian + ruang tunggu hangat |
| Suhu rata-rata > 22 °C | Tur pagi ramah panas + isi ulang air | Titik istirahat teduh + botol isi ulang |
| Situs UNESCO | Tur narasi warisan | Ceramah ranger + pemandu audio |
| Luas > 1.000 km² | Perencanaan itinerary multi-hari | Itinerary berbayar + bantuan izin |
| Belanja < USD 120 dan kunjungan > 1 juta | Kios penangkap nilai lokal | Kopi, camilan, kerajinan di pintu masuk |

Contoh keluaran: **Katmai** mendapat skor 89,3 dengan tiga ide sekaligus — paket musim peralihan (bulan puncak 4,8× rata-rata), ekspedisi berpemandu (metro terdekat 2.462 km), dan pengalaman premium (belanja USD 1.947 per kunjungan). Semua angka itu bisa dicek di halaman 2.

---

## 6. Fitur lintas halaman

**Filter global.** Rentang tahun (slider), bulan (12 kotak centang), wilayah, jenis taman, "hanya UNESCO", dan **Focus Park** (semua / satu taman). Focus Park menyaring halaman 1, 3, 4, 5 dan tersinkron dua arah dengan pemilih di halaman 2 — klik marker peta juga mengubah fokus. Halaman 6–7 tetap memakai koefisien populasi, halaman 8–9 terus memberi peringkat seluruh taman. Tombol reset mengembalikan fokus ke "All parks". Pilihan kosong tidak menyebabkan error: grafik menampilkan pesan "tidak ada taman-bulan yang cocok".

**Dwibahasa.** Bahasa Inggris adalah bawaan. Label statis ditukar di browser melalui atribut `data-en` / `data-id` dan `MutationObserver`, sehingga filter dan posisi halaman tidak hilang saat bahasa diganti. Teks dinamis (tabel, grafik, kartu) dirender ulang di server memakai reaktif `lang()`. Nama bulan juga diterjemahkan.

**Hasil regresi tetap.** Halaman 6–7 tidak merespons filter global. Ini keputusan desain, bukan kelalaian: dosen pembimbing atau teman yang membaca laporan harus melihat angka yang sama persis dengan yang tertulis.

**Unduhan.** Panel terfilter, ringkasan taman, koefisien Model 1, dan seluruh ide bisnis dapat diunduh sebagai CSV.

**Warna.** Satu sistem hijau sesuai `Design.MD`: `#112309` (tinta, kontrol, guncangan COVID), `#3A6E1C` (iklim dan elemen utama), `#87C65D` (ekonomi dan data pendamping), `#B4B6B5` (musiman). Tidak ada biru, oranye, atau merah pada lapisan data; satu-satunya warna non-hijau adalah `#D6453D` untuk status negatif. Warna konsisten antara grafik, lencana, dan kartu.

**Keterbacaan.** Setiap grafik punya catatan satu-dua kalimat yang menjelaskan cara membacanya, termasuk peringatan bila pola visual menyesatkan (misalnya perbandingan mentah hari bebas biaya).

---

## 7. Pembahasan

### 7.1 Ekonomi atau iklim?

Jawaban yang paling akurat bukan "iklim menang". Yang lebih tepat: **dalam desain efek tetap taman, variasi ekonomi nasional tidak dapat diidentifikasi terpisah dari variasi waktu bersama.** Efek tetap taman menghapus perbedaan permanen antar taman (Grand Canyon selalu lebih ramai daripada Gates of the Arctic). Dummy bulan menghapus pola musiman yang sama di semua taman. Yang tersisa adalah anomali cuaca dan anomali ekonomi *di dalam* taman.

Iklim bertahan karena cuaca benar-benar bervariasi antar bulan di taman yang sama: Juli yang lebih hangat di Acadia berbeda dari Juni yang dingin. Variabel ekonomi nasional, sebaliknya, bergerak hampir identik untuk semua taman pada bulan yang sama. Setelah dummy bulan menyerap sebagian besar gerak bersama itu, dan setelah pandemi dikeluarkan, tersisa sangat sedikit variasi independen. Koefisiennya kecil dan tidak presisi — bukan karena ekonomi pasti tidak penting, tetapi karena desain ini tidak punya cukup variasi untuk membuktikannya.

Konsekuensi retorisnya penting. Klaim "iklim 99,5%" harus selalu diikuti kalimat "dari variasi yang bisa dijelaskan dalam model ini". Tanpa kualifikasi itu, angka tersebut membesar-besarkan apa yang sebenarnya diukur.

### 7.2 Mengapa suhu berbentuk hump masuk akal

Titik balik 15 °C rendah bila dibandingkan suhu nyaman manusia (sekitar 18–22 °C). Ada dua penjelasan yang masuk akal. Pertama, kunjungan memuncak pada musim panas ketika sekolah libur, dan suhu rata-rata bulanan taman-taman utara pada Juli berada di sekitar 15–18 °C; di atas itu, taman-taman gurun menjadi terlalu panas. Kedua, sebagian taman berada di ketinggian atau lintang tinggi, sehingga suhu rata-rata 15 °C sudah merupakan bulan terbaik mereka.

Yang tidak boleh dilakukan adalah membaca titik balik itu sebagai anjuran "pemanasan global menaikkan kunjungan". Hubungan ini bersifat musiman dan diamati dalam rentang 2016–2025; ia tidak mengidentifikasi respons jangka panjang terhadap perubahan iklim.

### 7.3 Hari bebas biaya: efek nyata tetapi rapuh

Koefisien +10,75% dengan p = 0,054 adalah temuan yang paling mudah disalahgunakan. Tiga hal harus disebut bersama angka itu. Pertama, perbandingan mentah justru negatif karena hari bebas biaya jatuh di bulan sepi. Kedua, signifikansinya hanya pada ambang 10%, bukan 5%. Ketiga, hari bebas biaya dikompilasi manual dan belum diverifikasi.

Kebijakan yang jujur: hari bebas biaya tampaknya menaikkan kunjungan pada bulan yang sama sekitar 10%, tetapi bukti ini cukup untuk diuji lebih lanjut, belum cukup untuk dijadikan dasar utama perluasan program.

### 7.4 Nilai ekonomi: elastisitas mendekati satu

Elastisitas 0,974 berarti belanja per kunjungan hampir konstan. Ini punya implikasi bisnis yang jelas: menambah kunjungan menambah belanja secara proporsional, tetapi tidak meningkatkan nilai per orang. Untuk menaikkan pendapatan lokal per wisatawan, intervensinya harus mengubah komposisi belanja — misalnya penginapan, pemandu, atau kuliner — bukan sekadar promosi jumlah kunjungan.

Dengan belanja riil 2024 sebesar USD 13,17 miliar dan 126.410 lapangan kerja, rata-rata satu kunjungan bernilai sekitar USD 140 bagi ekonomi lokal. Angka ini berguna sebagai patokan, tetapi tidak boleh diterapkan pada satu taman tanpa memperhatikan komposisi pengunjungnya.

### 7.5 Siapa yang pulih?

Agregat nasional sudah melampaui 2019 sejak 2021 (+1,36%), tetapi 26 dari 63 taman masih di bawah rata-rata 2016–2019. Pemulihan agregat digerakkan oleh taman-taman besar yang justru mengalami lonjakan pasca-pandemi, sementara taman kecil dan terpencil tertinggal. Ini alasan lain mengapa rata-rata nasional saja menyesatkan, dan mengapa halaman COVID menampilkan tabel per taman.

### 7.6 Keterbatasan

1. **Kausalitas terbatas.** Efek tetap taman menghapus perbedaan permanen, tetapi guncangan nasional yang sama sulit dipisahkan dari tren.
2. **Variabel ekonomi hanya bervariasi menurut waktu.** Galat baku per bulan ditampilkan sebagai pembanding, bukan pengganti.
3. **Biaya masuk tanpa dimensi tahun.** Diserap efek tetap taman; hanya dummy hari bebas biaya yang diestimasi.
4. **Hari bebas biaya belum terverifikasi.** Perlu dicek ke nps.gov sebelum publikasi.
5. **Kesehatan mental diperbaiki heuristik.** Bukan pengganti unduhan ulang dari sumber.
6. **Belanja berakhir 2024.** Laporan NPS 2025 belum terbit.
7. **Dua ukuran taman masih meragukan** dari enam yang dikoreksi: Indiana Dunes dan Petrified Forest masih tampak tidak wajar.
8. **Skor rekomendasi adalah alat bantu keputusan**, bukan rekomendasi investasi.
9. **Kunjungan rekreasi bukan total pengunjung.** Definisi NPS hanya menghitung kunjungan rekreasi, sehingga acara, lewat jalan, dan kunjungan non-rekreasi tidak tercakup.
10. **63 taman bukan sampel acak.** Kesimpulan berlaku untuk taman nasional yang dianalisis, bukan untuk seluruh sistem taman di AS.
11. **Lapangan kerja tidak dimodelkan.** Model 2 hanya mengestimasi belanja; hubungan kunjungan–lapangan kerja ditampilkan deskriptif di halaman 7.
12. **Deskripsi taman bersifat informatif.** Teks Wikipedia bukan sumber statistik dan hanya tersedia dalam bahasa Inggris; angka tetap berasal dari data NPS yang sudah dibersihkan.
13. **Kebijakan tile OpenStreetMap.** Peta aman untuk penggunaan lokal, tetapi untuk publikasi dengan traffic tinggi perlu mematuhi *tile usage policy* OSM atau memakai provider berbayar.

### 7.7 Agenda lanjutan

- Verifikasi 68 tanggal hari bebas biaya dan enam ukuran taman yang dikoreksi.
- Unduh ulang data BRFSS mentah untuk mengganti perbaikan heuristik.
- Uji model dengan efek tetap tahun (two-way) untuk melihat apakah hasil iklim bertahan terhadap guncangan nasional.
- Tambahkan variabel harga lokal atau biaya perjalanan regional bila tersedia, karena variabel nasional terlalu kasar.
- Uji heterogenitas: apakah efek suhu berbeda antara taman urban dan taman terpencil.

---

## 8. Status implementasi dan cara menjalankan

### Struktur berkas

```
NPDashboard/
├─ app.R                     aplikasi Shiny (UI + server)
├─ R/
│  ├─ config.R               konstanta, alias nama, parser, hari bebas biaya
│  ├─ i18n.R                 kamus dwibahasa untuk menu dan label umum
│  ├─ helpers.R              pemuatan data, format angka, tema grafik
│  └─ recommend.R            mesin skor Park Finder dan Business Ideas
├─ scripts/
│  ├─ 01_clean_data.R        pipeline pembersihan (10 berkas → 12 CSV bersih)
│  ├─ 02_run_models.R        estimasi dua model → CSV hasil
│  └─ 03_fetch_park_media.R  foto + deskripsi Wikipedia/Commons ( tanpa key )
├─ Data/                     berkas mentah (tidak diubah)
├─ data_clean/               keluaran bersih + hasil model + log
└─ docs/
   └─ DASHBOARD_SPEC.md      dokumen ini
```

### Menjalankan

```r
# sekali saja, dari root proyek
source("scripts/01_clean_data.R")   # atau: Rscript scripts/01_clean_data.R
source("scripts/02_run_models.R")
source("scripts/03_fetch_park_media.R")   # opsional, hanya jika ingin menyegarkan foto/deskripsi

# menjalankan dasbor
shiny::runApp(".")
```

Paket R yang dipakai: `shiny`, `shinydashboard`, `dplyr`, `tidyr`, `readr`, `ggplot2`, `plotly`, `DT`, `leaflet`, `scales`, `stringr`, `purrr`, `tibble`, `htmltools`, `zoo`, `plm`, `sandwich`, `lmtest`, `jsonlite`, `httr`.

Peta memakai **OpenStreetMap**, sehingga tidak memerlukan API key. Skrip media memakai API Wikipedia dan Wikimedia Commons yang juga terbuka tanpa key; hasilnya sudah disimpan di `data_clean/park_media.csv`, jadi dasbor tidak melakukan permintaan jaringan saat dijalankan (kecuali peta dasar, foto, dan font saat pengguna benar-benar membuka halaman).

Instruksi lengkap untuk menjalankan lokal, alasan mengapa **tidak perlu** menggabungkan `R/` dan `data_clean/` ke dalam `app.R`, langkah deploy ke shinyapps.io, dan yang harus dilakukan teman untuk membuka dasbor ada di [`README.md`](../README.md).

### Status

| Bagian | Status |
|---|---|
| Pembersihan data dan log | Selesai |
| Model 1 dan Model 2 | Selesai, hasil tersimpan |
| Sepuluh halaman dan filter global | Selesai secara fungsional |
| Dwibahasa Inggris/Indonesia | Selesai |
| Mesin Park Finder dan Business Ideas | Selesai |
| Unduhan CSV | Selesai |
| Peta dasar OpenStreetMap tanpa API key | Selesai |
| Profil taman: foto, deskripsi, kredit, 21 field, sparkline | Selesai |
| Kotak pembacaan untuk semua grafik/tabel sulit + kolom `Reading` | Selesai (lihat §4.0) |
| Perilaku Focus Park pada eksekutif, peta, dan rekomendasi | Selesai |
| Penyempurnaan desain visual | Selesai: sistem FinPilot (serif + Inter, token desain.md, sidebar label pendek + pill aktif) |
| README lokal + panduan deploy | Selesai |

### Sistem desain

Desain terkunci di [`Design.MD`](../Design.MD), yang diturunkan dari screenshot referensi pengguna dan tiga file di `reference/` (`Sidebar.jpeg`, `Layout and minimalism.jpg`, `Color Pallate.jpeg`). Aksen warna mengikuti palet hijau pada `Color Pallate.jpeg`; struktur dan perilaku tidak berubah. Mockup lama ada di `docs/mockup-finpilot.html` (arsip).

| Token | Warna | Pemakaian |
|---|---|---|
| `--bg-app` | `#F4F4F2` | Latar kanvas |
| `--bg-surface` | `#FFFFFF` | Kartu, sidebar, header |
| `--bg-muted` | `#F3F4F3` | Track progress, chip, sel netral |
| `--border` | `#E8E9E7` | Border kartu dan pemisah |
| `--primary` | `#3A6E1C` | Menu aktif, data utama, progress, tooltip |
| `--primary-soft` | `#87C65D` | Data pendamping |
| `--primary-tint` | `#E8F6DD` | Area fill, badge, kotak persamaan, header tabel |
| `--neutral-chart` | `#B4B6B5` | Segmen ketiga, data musiman |
| `--text-primary` | `#112309` | Judul dan angka |
| `--text-secondary` | `#6B6F6D` | Label dan keterangan |
| `--positive` / `--negative` | `#3A6E1C` / `#D6453D` | Status naik/turun |

- **Font:** Instrument Serif (logo, italic) + Inter (data dan UI), dari Google Fonts dengan fallback Georgia/system-ui.
- **Sidebar:** putih, lebar 220px, mulai dari pinggiran atas (header atas dihapus). Kartu brand (logo gelap + “U.S. National Parks” Poppins semibold abu) berada di dalam sidebar; di bawahnya **menu ganti bahasa** menggantikan kolom *Search menu*. Tiga grup menu dipisah garis tipis: Main Menu (7 item), Recommendation (Park Finder + Business Ideas, tanpa menu induk), Reference (About Data). Item aktif = pill putih ber-border dengan teks hijau `#3A6E1C`. Tombol collapse berupa panah `‹`/`›` di **tepi kanan sidebar**. Saat collapsed, sidebar jadi rail ikon 64px, kartu brand menyusut jadi kotak logo, menu bahasa disembunyikan. Sidebar dan panel konten dipisah jalur abu `#ECEDEA` selebar 16px (offset konten 236px / 80px). Detail di `Design.MD`.
- **Shell:** latar dekoratif dengan panel membulat radius 28px dan bayangan lembut; kartu radius 12px, padding 20px, gap 16px, border 1px. Gap 16px diwujudkan dengan margin baris `-8px` dan padding kolom `8px` (bukan default Bootstrap 30px).
- **Ukuran kartu:** tinggi plot diperkecil ~10% (grafik utama 300px, heatmap 310px, matriks/CI 390px, peta tetap 430px) supaya satu layar memuat lebih banyak konteks. Kotak KPI rata kiri dengan ikon besar transparan di kanan (tinggi ~82px). Kotak masalah Overview memakai grid dua kolom: narasi di kiri, empat fakta + catatan cakupan di kanan; pada layar < 1100px keduanya ditumpuk.
- **Grafik:** monokrom hijau. Iklim = primary, ekonomi = primary-soft, akses = positive, musiman = neutral-chart, kontrol = abu hijau, COVID = ink. Heatmap `Greens`; tooltip hijau tua dengan teks putih.
- **Komponen adaptasi:** progress bar 6px dipakai pada indikator pemulihan profil taman; donut biaya masuk memakai tiga segmen primary/soft/neutral; tabel hanya memakai garis horizontal; badge status memakai teks + warna.
- **Aksesibilitas:** fokus keyboard ring 2px primary, status tidak hanya bergantung pada warna.

Catatan: peta dasar OpenStreetMap tetap membawa warna aslinya; yang monokrom adalah lapisan data (marker, legenda, popup).

### Berkas keluaran model

| Berkas | Isi |
|---|---|
| `model1_coef.csv` | 20 koefisien, dua jenis SE, p, CI |
| `model1_fit.csv` | N, taman, bulan, R², F, metode |
| `model1_contrib.csv` | Kontribusi iklim/ekonomi/akses |
| `model1_tests.csv` | F, Breusch–Pagan, Hausman, Wooldridge |
| `model1_vif.csv` | VIF sembilan regresor |
| `model1_sensitivity.csv` | Sampel utama vs sampel penuh |
| `model1_worked.csv` | Nilai efek untuk kartu perhitungan |
| `model2_coef.csv`, `model2_fit.csv`, `model2_worked.csv` | Hasil Model 2 |
| `model2_pervisit_test.csv` | Uji belanja per kunjungan terhadap kunjungan (H₀: elastisitas = 1) + median CV belanja per kunjungan |
| `model_equations.csv` | Teks persamaan yang ditampilkan |
| `park_media.csv` | 63 foto + deskripsi + kredit lisensi + tautan sumber |

---

## 9. Daftar periksa sebelum publikasi

- [ ] Verifikasi 68 tanggal hari bebas biaya di nps.gov; ubah `verified = TRUE` bila cocok.
- [x] Periksa ulang luas Indiana Dunes dan Petrified Forest (dikoreksi 2026-12-03: 15.349 dan 221.391 acre, sumber NPS).
- [ ] Unduh ulang data BRFSS 2016–2024 dan bandingkan dengan hasil perbaikan heuristik.
- [ ] Pastikan laporan NPS 2025 belum terbit; bila sudah, perbarui Model 2.
- [ ] Cek kembali kredit dan lisensi foto di `park_media.csv`, terutama jika dasbor dipakai di luar ruang kelas.
- [ ] Jalankan ulang `01_clean_data.R` dan `02_run_models.R` setelah perubahan apa pun.
- [ ] Cek bahwa angka di halaman 6–7 sama dengan tabel di laporan tertulis.
- [ ] Uji dasbor di layar 1366×768 dan ponsel; sidebar panjang perlu dipertimbangkan.
