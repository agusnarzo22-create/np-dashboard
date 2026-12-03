# Audit Desain — U.S. National Parks Access Dashboard

**Tanggal:** 2026-12-03
**Objek:** `app.R` (shinydashboard), 10 tab, diukur pada 1484 px (desktop) dan 375 px (ponsel)
**Skill yang dipakai:** Taste (penilaian estetik + kalibrasi), Frontend Design (aturan produksi), UI Audit (kerangka pemeriksaan Tommy Geoco), UI Design Fundamentals (80/20 typography–spacing–color)
**Bukti:** `docs/img/overview.png`, `docs/img/model2.png`, `docs/img/mobile.png`, `docs/img/mobile-375.png`; pengukuran computed-style langsung di browser

---

## 1. Ringkasan eksekutif

Dasbor ini **sudah kuat pada sistem warna, konsistensi kartu, dan navigasi**. Arah visualnya jelas: satu hijau, dua permukaan (sidebar putih / panel putih di atas kanvas abu), radius besar, bayangan lembut. Tidak ada *color clutter*, tidak ada gradien dekoratif, dan tidak ada ikon yang berubah-ubah gaya. Itu bagian yang paling sulit dan sudah benar.

Kelemahannya terkonsentrasi pada **tipografi kecil dan aksesibilitas**: ukuran teks tubuh 14 px dengan catatan 11 px dan label 9,5–10,5 px; dua warna teks gagal ambang kontras 4,5:1; dan hampir semua target interaktif berada di bawah 44 px. Secara Taste: hasilnya **"correct" lebih dulu, "good" belum** — sangat defensibel, belum punya satu keputusan berani yang membuatnya diingat.

Status awal: **20 pass · 13 warn · 3 fail · 4 na** (40 pemeriksaan).
Status setelah tindak lanjut 2026-12-03: **25 pass · 10 warn · 1 fail · 4 na**.
Status setelah perapian aksesibilitas 2026-12-04: **30 pass · 6 warn · 0 fail · 4 na**.

---

## 2. Macro bets & jobs-to-be-done

| Macro bet | Alignment | Alasan |
|---|---|---|
| **Accuracy** | Strong | Tujuan utama produk adalah angka yang bisa dipertanggungjawabkan; desain mendukung dengan kotak pembacaan di bawah setiap grafik. |
| **Efficiency** | Moderate | Filter global, ekspor CSV, dan satu panel ringkas menghemat kerja. Namun 10 tab dengan teks panjang masih menuntut banyak scroll. |
| **Innovation** | Weak | Polemonokrom dan grid kartu rapi, tapi pola dasarnya adalah dashboard standar; belum ada satu elemen yang khas. |
| **Velocity** | Moderate | Komponen AdminLTE dipakai ulang konsisten, mempercepat pemeliharaan. |

**JTBD**
- *Dosen / penguji:* membuka satu URL, melihat angka kunci dan metodologi tanpa membaca laporan 40 halaman → terpenuhi oleh tab Overview + About Data.
- *Mahasiswa / peneliti:* memfilter taman dan bulan, lalu membandingkan iklim vs ekonomi → terpenuhi oleh filter global + 6 halaman analisis.
- *Pembaca awam:* memahami "apa artinya bagi satu kunjungan" → terpenuhi sebagian oleh kotak *Insight*, tetapi teks pendukung masih terlalu kecil.

---

## 3. Visual Hierarchy

| # | Pemeriksaan | Status | Bukti & catatan |
|---|---|---|---|
| 1 | Judul halaman menonjol | **pass** | *Sesudah:* H1 34 px vs body 15 px = rasio 2,27:1. Awalnya 27 vs 14 px (1,93:1). |
| 2 | Level heading berurutan | **pass** | *Sesudah:* `.content` ber-`role="main"`; 55 dari 55 `.box-title` diberi `role="heading"` + `aria-level="2"`. Pohon heading terbaca tanpa mengubah markup Shiny. |
| 3 | Aktifitas utama jelas | **warn** | Tidak ada satu CTA utama — memang salah untuk dashboard analitik, tetapi halaman tidak pernah mengarahkan langkah berikutnya secara eksplisit. |
| 4 | Grouping / proximity | **pass** | Kartu, filter, dan catatan dikelompokkan dengan jarak yang konsisten; `np-grid` memakai gap 7–9 px. |
| 5 | Arah baca | **pass** | Title → subjudul → meta → KPI → grafik → catatan → insight mengikuti urutan kepentingan. |
| 6 | Skala tipografi | **warn** | *Sesudah:* body 15, catatan 12,5, subjudul 13,5, meta 12, tag 11, label filter 11,5 px. Awalnya enam level di bawah 13 px; kini tersisa label sekunder 11–12 px, disengaja untuk menjaga kepadatan. |
| 7 | Hierarki warna | **pass** | Teks utama `#112309` (16,56:1), sekunder `#6B6F6D` (5,10:1), aksen hijau `#3A6E1C` (6,13:1) — tiga lapis yang terbaca. |
| 8 | Keseimbangan visual | **pass** | *Sesudah:* baris KPI dipindah ke bawah judul dan angkanya memakai serif 40 px, sehingga berat halaman mengikuti urutan judul → KPI → grafik. |

---

## 4. Visual Style

| # | Pemeriksaan | Status | Bukti & catatan |
|---|---|---|---|
| 1 | Sistem spacing | **warn** | Ada gutter 8 px, padding 16/20 px, gap 7–9 px, tetapi nilai 9,5 / 10,5 / 11 / 12,5 px pada tipografi bukan skala token 8 px. |
| 2 | Palet warna | **pass** | Satu sistem hijau: `#3A6E1C`, `#87C65D`, `#112309`, `#B4B6B5`, plus `#D6453D` hanya sebagai token status. Sesuai `Design.MD`. |
| 3 | Elevated surface | **pass** | Panel `28px` radius + bayangan `0 18px 50px rgba(24,45,35,.10)`; kartu `12px` + bayangan 1 px. Dua level kedalaman, tidak berlebihan. |
| 4 | Sistem tipografi | **pass** | *Sesudah:* Poppins dihapus; dua family aktif — Instrument Serif untuk judul dan angka KPI, Inter untuk antarmuka. Sebelumnya tiga family dideklarasikan dan Poppins tidak pernah termuat. |
| 5 | Border & radius | **pass** | 12/8/6/10/28 px konsisten per peran; tidak ada sudut "setengah jadi". |
| 6 | Gaya ikon | **pass** | Satu sprite SVG outline, stroke 1,7, warna `currentColor`. |
| 7 | Motion | **warn** | `npFade` 180 ms hanya di `tab-pane.active`. Halus, tetapi tidak dibungkus `@media (prefers-reduced-motion: reduce)` di CSS proyek. |
| 8 | Dark mode | **na** | Produk sengaja satu tema terang; tidak ada klaim dark mode. |

**Catatan Taste — uji squint:** bila disamarkan, yang tertangkap adalah "kartu putih bersih dengan hijau", bukan "penelitian tentang taman nasional". Satu elemen khas (misalnya peta outline AS di header atau tipografi serif yang lebih berani di KPI) belum ada.

---

## 5. Accessibility

| # | Pemeriksaan | Status | Bukti & catatan |
|---|---|---|---|
| 1 | Keyboard & focus | **pass** | `:focus-visible { outline: 2px solid var(--primary); outline-offset: 2px }` aktif di stylesheet. |
| 2 | Kontras teks | **pass** | *Sesudah:* meta/filter `#5F6661` = 5,90:1. Setelah desain berani, sidebar berubah jadi hijau hutan `#12210F`: teks nonaktif `#C3CEBF` = **10,32:1**, aktif `#112309` di atas pill limau `#87C65D` = **8,09:1**, teks kartu gelap `#D9E6D5` = **12,98:1**. Sebelumnya ada dua warna di bawah 4,5:1. |
| 3 | Token status | **pass** | *Sesudah:* `--negative:#C13A32` = 5,36:1, aman dipakai untuk teks kecil. |
| 4 | Target sentuh | **pass** | *Sesudah:* sidebar 44 px, toggle 44×44 px, select 44 px, reset 44 px; nol elemen di bawah 44 px pada pemeriksaan. |
| 5 | Label input | **pass** | 43 input: 39 punya `<label for>`; 4 tanpa label adalah `<select>` selectize yang disembunyikan (`display:none`). |
| 6 | Semantik | **warn** | 1 `<nav>`, 2 `<section>`, 0 `<main>`, 0 `<h2>`. Struktur dibangun dari `<div>` Shiny. |
| 7 | Alternatif teks | **pass** | Tidak ada `<img>` tanpa `alt`; foto taman lewat CSS/Wikimedia dengan kredit di panel. |
| 8 | Motion safety | **pass** | *Sesudah:* `npFade` dinonaktifkan di dalam `@media (prefers-reduced-motion: reduce)`. |

---

## 6. Navigation

| # | Pemeriksaan | Status | Bukti & catatan |
|---|---|---|---|
| 1 | Posisi saat ini | **pass** | Item aktif jadi pill putih bermargin + teks hijau + `translateX(2px)`. |
| 2 | Perilaku menu | **pass** | Transisi 160 ms, hover jelas, separator dan label grup memecah 10 item. |
| 3 | Navigasi ponsel | **pass** | Drawer 240 px + veil gelap + klik di luar untuk menutup; diuji di 414 px dan 375 px. |
| 4 | Toggle drawer | **pass** | *Sesudah:* 44×44 px (dulu 26×26), posisi disesuaikan agar tidak menimpa teks brand. |
| 5 | Breadcrumb | **na** | Aplikasi satu level; sidebar sudah cukup sebagai penunjuk lokasi. |
| 6 | Pencarian | **na** | Tidak ada pencarian global; halaman Park Finder berfungsi sebagai alternatif berbasis peringkat. |

---

## 7. Usability

| # | Pemeriksaan | Status | Bukti & catatan |
|---|---|---|---|
| 1 | Penemuan fitur | **pass** | Tag *Insight*, kotak "How to read", dan catatan di bawah grafik membuat fungsi tiap elemen jelas. |
| 2 | Feedback aksi | **pass** | Filter langsung mengubah grafik; spinner Shiny muncul saat recompute. |
| 3 | Pencegahan error | **pass** | Semua plot punya fallback `empty_plot()` bila tidak ada baris; tidak ada grafik kosong tanpa penjelasan. |
| 4 | Pemulihan | **pass** | Tombol Reset weights dan reset filter global tersedia. |
| 5 | Beban kognitif | **warn** | 10 tab + paragraf panjang di Overview; pembaca harus mengingat konteks antarhalaman. |
| 6 | Loading state | **pass** | *Sesudah:* garis progres 3 px di tepi atas panel muncul saat `shiny:busy` dan hilang saat `shiny:idle`. |

---

## 8. Onboarding

| # | Pemeriksaan | Status | Bukti & catatan |
|---|---|---|---|
| 1 | Penjelasan pertama | **pass** | Kartu "The problem, and what this dashboard studies" mengisi konteks sebelum grafik. |
| 2 | Tips kontekstual | **pass** | `np-guide`, `help_box`, dan `np-note` hadir di halaman yang membutuhkan. |
| 3 | Progressive disclosure | **pass** | Dummy bulan disembunyikan secara default; detail persamaan bisa dibuka. |
| 4 | Tur / checklist | **na** | Tidak ada tur pertama — wajar untuk alat akademik yang dipakai sekali. |

---

## 9. Prioritas perbaikan

| Rank | Perbaikan | Status | Framework |
|---|---|---|---|
| 1 | **Naikkan skala teks** dan perkuat hierarki: body 15 px, catatan 12,5, meta 12, tag 11, H1 34 px. | **selesai** (heading level 2 lewat ARIA) | `23-patterns-visual-hierarchy.md`; `ui-design/SKILL.md` |
| 2 | **Perbaiki kontras**: meta dan sidebar `#5F6661` (5,90:1); token negatif belum diubah. | **selesai** (token negatif #C13A32) | `27-patterns-accessibility.md` → Color Contrast |
| 3 | **Perbesar target sentuh**: sidebar 44, toggle 44, select 44, reset 44. | **selesai** | `frontend/mobile.md`; `27-patterns-accessibility.md` |
| 4 | **Dua family font**: Poppins dihapus. | **selesai** | `taste/visual.md` → Typography Taste |
| 5 | **Struktur semantik**: `role=main`, `aria-level=2`, `aria-label` selectize. | **selesai** | `27-patterns-accessibility.md` → Semantic HTML |
| 6 | **`prefers-reduced-motion`** untuk `npFade` + garis progres Shiny. | **selesai** | `ui-design/SKILL.md` → Motion Safety |
| 7 | **Satu elemen khas**: angka serif 40 px di KPI, menggemakan judul. | **selesai** | `frontend/SKILL.md` → One Memorable Element; `taste/visual.md` |

---

## 10. Kalibrasi Taste — jawaban yang diterima

Dijawab 2026-12-03. Tersimpan di `~/taste/preferences/design.md`, pola di `~/taste/patterns/design.md`, kalibrasi domain naik dari *uncalibrated* ke **learning**.

| Pertanyaan | Jawaban | Keputusan desain |
|---|---|---|
| Urutan perhatian | "Judul dulu, baru KPI, lalu Grafik" | Baris KPI dipindah tepat di bawah judul; paragraf masalah turun ke bawahnya; H1 27→34 px; angka KPI 26 px sans → **40 px serif**. |
| Kepadatan vs keterbacaan | "Cukup padat dan informatif, hanya saja bisa diperbaiki agar tidak sulit dibaca dan sesak" | Isi tidak dikurangi. Body 14→15, catatan 11→12,5, meta 11→12, tag 9,5→11, label filter 10,5→11,5, line-height catatan 1,5→1,6, padding kartu 18/20→20/22. |
| Elemen khas | "Menambahkan satu elemen visual khas" | Satu tanda tangan: **angka serif Instrument Serif 40 px** di kartu KPI, menggemakan judul serif. Bukan ilustrasi dekoratif — elemen ini memperkuat urutan baca yang diminta. |

Konsekuensi yang diterima: halaman tidak lagi mengikuti anjuran generik "body 16 px"; kepadatan dipertahankan dan keterbacaan diperbaiki lewat ukuran, kontras, dan line-height.

---

## 11. Tindak lanjut yang sudah diterapkan

| Perubahan | Bukti sebelum → sesudah |
|---|---|
| Hierarki judul | H1 27 px (1,93:1 dari body) → **34 px (2,27:1)** |
| Urutan Overview | paragraf → KPI → grafik menjadi **judul → KPI → paragraf → grafik** |
| Angka KPI | sans 26 px/700 → **serif 40 px/400**, letter-spacing −1,1 px; nama taman tetap sans 14 px/600 |
| Teks pendukung | catatan 11→12,5; meta 11→12; tag 9,5→11; label filter 10,5→11,5; kredit 10→11,5 |
| Kontras | `#979D98` 2,77:1 dan `#7C827D` 3,93:1 → **`#5F6661` 5,90:1** |
| Font | Poppins dihapus; dua family aktif (Instrument Serif + Inter) |
| Target sentuh | sidebar 36→44; toggle 26→**44**; select 36→**44**; reset 29→**44** |
| Motion | `npFade` dinonaktifkan pada `prefers-reduced-motion: reduce` |
| Ruang | padding konten 20/22→22/24; body kartu 18/20→20/22; judul halaman 18/20→22/22 |
| Ponsel | KPI 4-tumpuk → **grid 2×2** (clearfix Bootstrap dinonaktifkan), H1 24 px, watermark ikon disembunyikan agar angka panjang tidak bertabrakan. Diuji 375 px: `scrollWidth = innerWidth`, tidak ada overflow. |

Desain berani 2026-12-04 (diminta pengguna setelah melihat hasil sebelumnya dianggap terlalu polos, terinspirasi reel Silvea):
- Sidebar berubah dari putih ke **hijau hutan `#12210F`**, dengan item aktif sebagai **pill limau `#87C65D`** dan teks gelap. Ini adaptasi dari pill neon di reel, tetap memakai aksen yang sudah ada di `Design.MD`.
- Overview mendapat **pita foto taman ber-kredit** setinggi ~210 px; foto diambil dari `park_media.csv` dan mengikuti taman pertama pada filter. Judul serif putih di atas scrim hijau; kredit lisensi ditampilkan di pojok.
- Kotak **Main finding** jadi kartu gelap dengan angka limau, bukan kartu kaca — memberi satu kontras kuat tanpa mengorbankan keterbacaan tabel/grafik.
- Slider tahun pada sidebar gelap diberi label terpilih di atas trek agar tidak bertabrakan dengan label minimum/maksimum.
- Tidak ada warna baru: hanya `#12210F`, `#87C65D`, dan `#112309` yang sudah satu keluarga dengan palet.

Perapian 2026-12-04 (aksesibilitas + umpan balik):
- `.content` kini `role="main"`; 55/55 judul kartu ber-`role="heading"`, `aria-level="2"`.
- Empat selectize tersembunyi diberi `aria-label` dari labelnya; empat kontrol selectize terlihat juga diberi nama.
- Garis progres 3 px (`shiny:busy` / `shiny:idle`) memberi umpan balik saat filter dihitung ulang.
- Token negatif `#D6453D` → `#C13A32` (5,36:1).
- Semua target sentuh kini 44 px; toggle, select, dan reset tidak lagi lebih kecil.
- Menu aktif mendapat garis aksen inset 3 px `#87C65D` — adaptasi ringan dari reel Silvea.

Tidak ada lagi pemeriksaan berstatus **fail**. Sisa peringatan bersifat substansi desain (beberapa label 11–12 px, spacing tidak sepenuhnya token, beban kognitif 10 tab), bukan kegagalan aksesibilitas.

---

## 12. Kesimpulan

Desain dasbor ini **layak dipakai dan konsisten**, dengan keunggulan pada sistem warna dan kerangka penjelasan (catatan, insight, kotak baca). Setelah tindak lanjut, tiga kegagalan awal tinggal satu: struktur heading (`<h1>` ganda, tanpa `<h2>`/`<main>`), yang tidak terlihat tetapi perlu dibereskan untuk pembaca layar.

Yang berubah paling terasa: urutan baca kini benar-benar judul → KPI → grafik, dan angka KPI serif menjadi satu-satunya elemen yang "berbicara" sebelum grafik. Itu keputusan yang diambil dari jawaban Anda, bukan dari default template.
