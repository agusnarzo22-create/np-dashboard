# Design.MD — U.S. National Parks Access Dashboard

Dokumen ini mengunci **gaya visual** yang menjadi target dashboard. Isi, fitur, filter, teks penjelas, angka, dan model **tidak diubah** — yang diubah hanya tampilan: letak, sidebar, header, kartu, tipografi, dan warna aksen.

---

## 1. Sumber referensi

| Sumber | Yang diambil |
|---|---|
| Screenshot dashboard yang dikirimkan pengguna | Struktur umum: header putih setinggi ~50px dengan logo di kiri dan kontrol bahasa di kanan; sidebar putih di kiri; panel konten membulat di sebelahnya; kartu putih di atas latar sangat muda. |
| `reference/Sidebar.jpeg` | Rail ikon di sisi paling kiri berbentuk kotak membulat dengan ikon outline; panel menu kedua dengan kolom pencarian; grup menu bertingkat; baris aktif berupa pill sangat pucat; pemisah tipis. |
| `reference/Layout and minimalism.jpg` (Modulix) | Sidebar dengan label bagian kecil huruf kapital (`MAIN MENU`, `SETTING`), item aktif berupa pill abu/pucat, submenu menjorok dengan garis panduan vertikal tipis; header dengan breadcrumb dan kotak search di kanan; judul halaman serif; kartu border tipis, radius kecil, bayangan hampir tak terlihat; chip "Last Month"; tabel tanpa border vertikal; chip pengguna di bawah. |
| `reference/Color Pallate.jpeg` | Empat aksen hijau: `#112309`, `#3A6E1C`, `#87C65D`, `#E8F6DD`. Aksen gelap/abu pada referensi diganti ke palet ini. |

Catatan: warna netral (latar, permukaan, border, teks sekunder) dipertahankan dari sistem FinPilot karena sudah sesuai dengan kesan "bersih dan lega". Yang diganti adalah **aksen** (hijau primary, hijau muda, tint, dan warna data).

---

## 2. Prinsip

1. **Minimal dan lega** — whitespace banyak, informasi tidak dibungkus bayangan tebal.
2. **Satu sistem hijau** — semua aksen memakai empat warna dari `Color Pallate.jpeg`; tidak ada biru/ungu dari referensi.
3. **Hierarki lewat ukuran dan ketebalan** — angka besar dan tebal, label kecil dan abu.
4. **Pemisah tipis, bukan bayangan** — kartu dibedakan oleh `1px` border dan sedikit bayangan.
5. **Konsisten di seluruh halaman** — satu aturan untuk sidebar, header, kartu, tabel, dan kotak penjelas.

---

## 3. Token desain

### 3.1 Warna

Peran | Hex | Pemakaian
---|---|---
`--ink` | `#112309` | Teks utama, judul, angka besar, aksen paling gelap |
`--primary` | `#3A6E1C` | Menu aktif, tombol utama, garis/data utama, progress |
`--primary-soft` | `#87C65D` | Data pendamping, segmen kedua, badge positif |
`--primary-tint` | `#E8F6DD` | Latar baris aktif, area isi grafik, chip, kotak persamaan |
`--bg-app` | `#F4F4F2` | Kanvas di balik panel |
`--bg-surface` | `#FFFFFF` | Sidebar, header, kartu, panel konten |
`--bg-muted` | `#F3F4F3` | Kolom pencarian, track progress, sel netral |
`--border` | `#E8E9E7` | Border kartu dan pemisah |
`--text-secondary` | `#6B6F6D` | Label, keterangan, caption |
`--negative` | `#D6453D` | Angka negatif/status gagal (bukan aksen hijau) |

**Pemetaan aksen lama → baru**

Lama | Baru
---|---
`#0B5B47` (primary lama) | `#3A6E1C`
`#8DBB9B` (primary-soft lama) | `#87C65D`
`#1F8A5B` (positive lama) | `#3A6E1C`
`#E6F1EB` (primary-tint lama) | `#E8F6DD`
`#111312` (teks utama lama) | `#112309`

Warna data lain (netral, kontrol) tetap abu-abu hijau agar tidak bersaing dengan aksen baru.

### 3.2 Tipografi

Peran | Font | Ukuran / berat
---|---|---
Logo/brand | Poppins semibold, abu `#4A514A` | 12.5px, 600 |
Judul kartu / menu | Inter | 12–14px, 600 |
Angka metrik | Inter | 26px, 700 |
Label, caption, isi tabel | Inter | 11–12px, 400 |
Kotak penjelas | Inter | 12px, 400, line-height 1.6 |

### 3.3 Spasi, radius, bayangan

- Grid dasar 4px; padding kartu 20px; gap antar kartu 16px.
- Radius: kartu **12px** (mengikuti Modulix, bukan 16px sebelumnya), panel konten 28px, chip 8px, badge 6px, kolom pencarian 10px, rail ikon 14px.
- Bayangan kartu: `0 1px 2px rgba(0,0,0,.04)`; panel konten: bayangan lembut lebih besar.
- Border: `1px solid var(--border)`; tidak ada border vertikal pada tabel.

---

## 4. Spesifikasi tata letak

### 4.1 Header

- **Tidak ada header atas.** Sidebar dan panel konten dimulai dari pinggiran atas halaman, sehingga tidak ada area putih kosong di atasnya.
- Tombol collapse `‹`/`›` berada di **tepi kanan sidebar** (lingkaran kecil putih ber-border), bukan di header. Tombol diposisikan `fixed` terhadap layar (bukan sidebar) agar tetap terlihat saat sidebar diciutkan; posisinya beralih dari `left:208px` ke `left:52px` dengan transisi 200ms.
- Pemilih bahasa dipindah ke sidebar menggantikan kolom pencarian.

### 4.2 Sidebar (lebar 220px, collapse 64px)

- **Kartu brand** ada di **dalam sidebar**, bukan di header: latar abu sangat muda `--bg-muted`, radius 10px, tinggi 42px, berisi kotak logo gelap `26×26` bermonogram “NP” dan teks **“U.S. National Parks”** dengan **Poppins semibold 12,5px berwarna abu tua** `#4A514A`. Tidak ada kata “Agency”.
- Sidebar tidak memakai `padding-top` bawaan AdminLTE, sehingga kartu brand mulai ~10px dari pinggiran atas (tanpa ruang kosong).
- **Expanded:** **menu ganti bahasa** (label kecil + select) menggantikan kolom pencarian, lalu tiga grup yang dipisah garis tipis:
  1. **Main Menu** — tujuh menu pertama (Overview … Economic Value).
  2. **Recommendation / Rekomendasi** — langsung menampilkan **Park Finder** dan **Business Ideas** (tanpa menu induk).
  3. **Reference / Referensi** — About Data.
- Label grup: 10,5px, abu `#979D98`, huruf pertama kapital, bukan huruf kapital semua.
- Item: tinggi 36px, radius 10px, ikon outline 16px + label 12,5px, teks abu `#7C827D`. Item aktif adalah **pill putih** dengan border 1px `--border`, bayangan sangat lembut, teks dan ikon hijau `--primary`, serta pergeseran 2px ke kanan.
- **Filter** berada di bawah menu dengan garis pembatas di antara setiap blok:
  1. **Focus on one park** (paling atas)
  2. **Year range**
  3. **Months** — grid **3 kolom × 4 baris** (Jan–Dec)
  4. **Region** — grid **2–2–1**: Midwest/Northeast, South/Territory, lalu **West** di tengah baris ketiga
  5. **Park type** dan **UNESCO** — hanya warna kontrol yang diselaraskan
  6. **Reset filters** — tombol penuh lebar, tidak meluber
  7. Catatan cakupan filter di paling bawah
- Semua checkbox/radio memakai aksen hijau `--primary` (`accent-color`).
- **Collapsed:** hanya rail ikon; kartu brand menyusut jadi kotak logo saja, menu bahasa ikut disembunyikan, tiap ikon dalam kotak membulat `--bg-muted`, ikon aktif kotak putih ber-border dengan ikon hijau. Tombol panah tetap berada di tepi kanan sidebar. Label grup dan garis pembatas disembunyikan.
- **Pemisah:** kanvas abu `#ECEDEA` tampil sebagai jalur **16px** antara sidebar putih dan panel konten putih; sidebar tidak memakai border kanan. Panel konten mengikuti offset **236px** (expanded) / **80px** (collapsed).
- **Animasi:** transisi 160ms untuk background/warna/transform pada item menu, dan fade-in 180ms saat berpindah tab konten.

### 4.3 Panel konten dan kartu

- Panel konten: margin 14px, radius 28px, latar putih, bayangan lembut.
- Kartu: radius 12px, border 1px, header padding `16px 20px 10px`, body padding `18px 20px`.
- Grid 12 kolom dengan **gap 16px** (margin baris −8px, padding kolom 8px).
- Judul kartu 14px/600 rata kiri; tidak ada warna latar pada header kartu.
- Kartu KPI: angka rata kiri 26px/700, label 11px di bawahnya, ikon besar transparan di kanan, tinggi ~82px. Nama taman panjang (mis. `Great Smoky Mountains`) dibungkus dengan font 17px dan atribut `title` berisi nama lengkap agar tidak terpotong pada kartu sempit.

### 4.4 Grafik, tabel, dan penjelas

- Grafik memakai palet hijau: utama `--primary`, pendamping `--primary-soft`, akses `--ink`, musiman/control abu hijau. Tooltip hijau tua dari palet (`--ink`) dengan teks putih.
- Tabel: hanya garis horizontal `--border`, header `--primary-tint`, tinggi baris rapat, font 11px.
- Kotak penjelas (`help_box`): latar `--primary-tint` yang sangat pucat atau putih dengan border kiri `--primary-soft`; label kecil huruf kapital `--primary`.
- Tombol primary memakai `--primary`; tombol default putih border `--border`.

---

## 5. Rencana penerapan (tanpa mengubah fungsi)

1. **Token CSS di `app.R`** — ganti nilai `--primary`, `--primary-soft`, `--positive`, `--primary-tint`, dan warna teks utama sesuai palet baru. Perbarui juga warna tooltip, progress, badge, dan header tabel yang mengacu ke token lama.
2. **Palet grafik di `R/helpers.R`** — `PAL` disesuaikan ke `#3A6E1C`, `#87C65D`, `#112309`, plus netral. Warna hardcoded (`#0B5B47`, `#8DBB9B`, `#E6F1EB`, `#1F8A5B`, `#B4B6B5`) diganti mengikuti token baru.
3. **Sidebar** — tambah label bagian dan garis panduan submenu lewat CSS/HTML statis; rapikan rail ikon saat collapsed.
4. **Kartu** — radius 16px → 12px; bayangan dan border disesuaikan; KPI rata kiri (sudah diterapkan).
5. **Header** — tidak ditambah elemen baru; cukup pastikan high-contrast dan rapi.
6. **Verifikasi** — parse `app.R`, jalankan ulang Shiny, cek 10 halaman di dua bahasa, focus mode, dan screenshot tampilan.

---

## 6. Yang TIDAK diubah

- Semua teks penjelas, narasi, `help_box`, hipotesis, dan kesimpulan.
- Filter global, Focus Park, peta, profil taman, unduhan CSV, dan dua model regresi.
- Nama menu, urutan halaman, dan perilaku toggle bahasa.
- Struktur data dan file CSV hasil model.

---

## 7. Checklist verifikasi

- [ ] `parse("app.R")` sukses.
- [ ] 10 halaman terbuka tanpa `shiny-output-error`.
- [ ] Bahasa Inggris/Indonesia tetap berganti tanpa mengosongkan grafik.
- [ ] Focus Park tetap menyaring halaman 1–5 dan peta.
- [ ] Warna aksen hanya memakai `#112309`, `#3A6E1C`, `#87C65D`, `#E8F6DD`.
- [ ] Screenshot tampilan sesuai `reference/Color Pallate.jpeg` dan `reference/Layout and minimalism.jpg`.
