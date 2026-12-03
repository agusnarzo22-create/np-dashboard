# Analisis referensi desain — reel Instagram @felvrabr

**Sumber:** <https://www.instagram.com/reel/DgK0rFYRklT/> — konsep UI bernama **Silvea**, dashboard restorasi hutan oleh [@felvrabr](https://www.instagram.com/felvrabr/). Reel 14,2 detik, caption: *"Click the link in the bio to request a quote! Follow @felvrabr for more UI & UX"*.
**Frame yang dipakai:** `docs/img/reel-25.png` (peta + navigasi), `docs/img/reel-50.png` (KPI overview), `docs/img/reel-75.png` (komponen Forest Mix).
**Tanggal analisis:** 2026-12-04.

## 1. Apa yang sebenarnya ditunjukkan reel itu

Ini adalah **konsep visual**, bukan dashboard produksi dengan data nyata. Karakter utamanya:

- **Latar foto full-bleed.** Citra udara hutan menjadi kanvas seluruh halaman, bukan sekadar header. Panel diletakkan di atas foto dengan lapisan gelap transparan.
- **Palet tiga warna:** hijau hutan sangat gelap (±`#14231A`), **asam limau** (±`#C9F24D`) sebagai aksen aktif, dan putih gading untuk teks. Ada sedikit teal sebagai pendamping.
- **Sidebar mengambang** berisi ikon + label; item aktif adalah **pill limau terang** — kontras tertinggi di layar.
- **Kartu kaca** (translucent, blur, border hairline, radius ~18 px), bukan kartu putih solid.
- **Pin label di atas peta** ("Restoration", "Water management", "Plot 07 · Irrigation") mengubah citra menjadi antarmuka spasial.
- **Komponen khas:** *Forest Mix* — radial gauge bertingkat dengan angka besar "840 HECTARES" di tengah dan legenda persentase di kanan; satu batang limau di diagram Carbon Credits.
- **Tipografi:** sans geometris ringan, tracking agak longgar pada judul, angka tidak terlalu besar, label kecil dan tipis.

Intinya: **satu gambar dominan + satu aksen neon + satu komponen radial yang khas.** Itu sebabnya reel ini terasa langsung dikenali.

## 2. Cocok atau tidak untuk dasbor kita?

| Elemen referensi | Keputusan | Alasan |
|---|---|---|
| Foto full-bleed sebagai latar semua halaman | **Lewati** | Dasbor kita 10 tab, teks panjang, dan dipakai untuk penilaian akademik/cetak. Foto di belakang grafik menurunkan kontras dan menambah beban visual. |
| Foto sebagai **pita hero di Overview saja** | **Adaptasi** | Kita sudah punya 63 foto taman berlisensi di `park_media.csv`. Pita setinggi ~180–220 px dengan foto taman aktif + scrim gelap, judul putih di atasnya — memberi kesan khas tanpa mengganggu tabel/grafik. |
| Aksen limau terang | **Lewati** | Bertabrakan dengan `Design.MD` (satu sistem hijau) dan gagal kontras di atas putih. `#87C65D` kita sudah bisa jadi aksen. |
| Active-nav pill menyala penuh | **Adaptasi ringan** | Tambahkan baris aksen `#87C65D` 3 px di/item aktif, bukan pill penuh. Wayfinding naik, palet tetap. |
| Kartu kaca / blur | **Lewati** | Plotly, Leaflet, dan DT tidak konsisten di atas translucensi; kontras teks sulit dijamin. Kartu putih kita sudah baik. |
| Radial gauge "Forest Mix" | **Adaptasi opsional** | Kita punya komposisi yang sama secara konsep: kontribusi iklim 99,5% dari variasi yang dijelaskan Model 1. Gauge bisa menggantikan salah satu *small card*, tetapi batang saat ini lebih jujur untuk "penurunan R²". |
| KPI dengan badge status kecil | **Adaptasi ringan** | Tambahkan chip kecil (mis. "vs 2016-19") pada dua KPI Overview; ini mirip badge "Reward"/"Flagged" di reel dan memperkuat urutan baca judul → KPI. |
| Pin label spasial di peta | **Sudah ada** | Tab Map memakai gelembung + profil taman; tidak perlu ditambah. |
| Mode gelap penuh | **Lewati dulu** | Perubahan besar, berisiko pada kontras, dan tidak diminta. |

## 3. Rekomendasi

**Jangan salin keseluruhan.** Reel itu kuat karena satu foto + satu aksen + satu komponen khas. Dasbor kita sudah punya satu komponen khas (angka KPI serif) dan sudah memenuhi preferensi Anda: judul → KPI → grafik, padat tapi tidak sesak.

Yang **paling masuk** dan murah:

1. **Pita hero foto di Overview** — satu taman yang sedang difilter, scrim hijau gelap 55–65%, judul serif putih, subtitle tetap di bawahnya. Ini menggantikan peran "foto full-bleed" tanpa mengorbankan keterbacaan.
2. **Baris aksen pada menu aktif** — 3 px `#87C65D` di sisi kiri pill aktif.
3. **Chip kecil pada KPI** — label perbandingan dengan baseline, memakai `--primary-tint`.

Yang **tidak saya sarankan** sekarang: kartu kaca, aksen neon, dark mode, dan mengganti batang kontribusi dengan gauge. Semua itu menambah keputusan visual tanpa menambah kejelasan angka.

## 4. Catatan Taste

Ini adalah konsep "berani" — dan itu tepat seperti yang Anda minta saat memilih "menambahkan satu elemen visual khas". Tetapi cara reel itu mencapai keberanian (menjadikan foto sebagai kanvas) berbeda dengan cara kita (menjadikan tipografi sebagai tanda tangan). Keduanya sah; pilih mana yang lebih cocok dengan konteks penilaian akademik.

Belum ada kode yang diubah dari analisis ini. Konfirmasi dulu apakah pita hero foto ingin diterapkan — setelah itu saya ukur kontras judul di atas foto sebelum memutuskan warna teksnya.

## 5. Tindak lanjut — 2026-12-04

Setelah melihat hasil awal, pengguna meminta desain yang **lebih unik** dan menyerahkan keputusan visual kepada asisten. Rekomendasi konservatif di §3 diperbarui: yang diterapkan adalah **chrome hijau hutan gelap + pill aktif limau + pita foto taman ber-kredit di Overview + satu kartu gelap "Main finding"**. Kartu kaca, neon baru, dan dark mode penuh tetap tidak dipakai. Kontras sidebar gelap terukur 8,09–15,36:1; detail ada di `docs/DESIGN_AUDIT.md` §11.

## 6. Interaksi bergaya reel — 2026-12-04

Permintaan berikutnya: **"Bisa buat lebih interaktif lagi seperti reel yang kukirimkan?"** Adaptasi yang dipakai bukan transisi penuh ala reel, melainkan empat gerakan kecil yang tidak mengganggu analisis:

1. **Kartu masuk bertahap** — `.tab-pane.active .box` naik 10 px dengan jeda 30–150 ms per kolom saat tab dibuka.
2. **Angka KPI berdenyut saat nilai berubah** — `npAnimateKpi()` membandingkan `data-np-anim` dengan teks KPI, lalu memutar animasi hanya ketika filter mengubah angka.
3. **Hero bisa diklik** — tombol *See this park on the map* mengirim `hero_to_map` lewat `Shiny.setInputValue()`, mengisi `mp_pick` dan `focus_park`, lalu membuka tab **Map & Parks**.
4. **Cincin progres 99,5%** — kartu gelap Main finding memakai SVG `stroke-dasharray` yang terisi saat halaman dimuat; angka tetap tersedia sebagai teks untuk pembaca layar.

Semua animasi dimatikan dengan `prefers-reduced-motion: reduce`. Verifikasi headless di 1500×1100 dan 375×812: 10 tab tanpa error, hero button memindahkan tab dan selector ke `acadia`, tidak ada horizontal overflow, serta console bersih.
