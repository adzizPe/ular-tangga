# Ular Tangga • Azurium Digital Studio

## Identitas listing Indonesia

| Kolom | Isian |
|---|---|
| Nama | Ular Tangga |
| Pengembang | Azurium Digital Studio |
| Paket | com.games.ulartangga |
| Versi | 8.0.1, kode 1 |
| Dukungan dan masukan | azuriumstudio@gmail.com |
| Jenis dan kategori | Game, Papan |
| Bahasa teks | Indonesia. Gunakan lokal yang tersedia di Play Console. |
| Sasaran | Keluarga dan pemain berbagai usia. Tinjau tiap kelompok usia di konsol, lalu isi kuesioner rating berdasarkan isi aplikasi. |
| Mode tersedia | Offline melawan komputer atau 2–4 pemain di satu HP |
| Android | Minimum API 24. Target API 36. |
| Akses peninjau | Tidak ada akun. Tutup kalender, lalu pilih Vs Komputer atau Satu HP. |
| Monetisasi uji | Unit contoh Google. Tidak ada penjualan dalam aplikasi. |

Salin judul, deskripsi singkat dan panjang dari berkas TXT masing-masing. Pakai ikon 512 × 512, gambar fitur 1024 × 500 dan screenshot dari folder ponsel. Urutan yang disarankan adalah 03, 04, 05, 02, 08, 06, 07 dan 01. Setiap PNG ponsel berukuran 1080 × 1920. Video MP4 berdurasi 31 detik menampilkan permainan dari posisi pertengahan. Untuk pratinjau Play, unggah video ke YouTube dengan visibilitas publik atau tidak publik, iklan dinonaktifkan dan tanpa batasan usia. Tempel URL video langsung. Periksa hak penggunaan publik musik serta gambar sebelum mengunggah. [Panduan visual Google Play](https://support.google.com/googleplay/android-developer/answer/9866151?hl=id)

## 1. Pengujian internal

- Nama rilis yang disarankan **8.0.1 (1) • Internal • Rimba**. Berkas catatan adalah `catatan-internal.txt`.
- Di aplikasi yang sesuai di Play Console, buka Pengujian internal. Tambahkan daftar akun penguji atau Google Group serta alamat masukan. Batas internal 100 penguji. [Panduan jalur pengujian](https://support.google.com/googleplay/android-developer/answer/9845334?hl=id)
- Buat rilis. Aktifkan Play App Signing sesuai konfigurasi akun. Unggah `build/app/outputs/bundle/release/app-release.aab` sekali. Simpan kunci upload dan informasi akses secara terenkripsi. Jangan mengirim berkas kunci atau ZIP listing ke penguji.
- Masukkan catatan sesuai tag bahasa yang dihasilkan konsol. Periksa versi, laporan kompatibilitas dan semua peringatan. Setelah persetujuan pemilik, mulai rilis dan bagikan tautan keikutsertaan dari konsol.
- Uji pemasangan baru, mode pesawat, kalender, cepat buka Bantuan dari menu, audio setelah pindah aplikasi, giliran 30 detik, dadu enam, dua pion pada petak yang sama, menang, rematch dan pemulihan progres. Catat waktu buka dingin dan jeda frame pada ponsel lama serta perangkat 60 dan 120 Hz. Periksa ANR dan crash di laporan pra-peluncuran dan Android vitals.
- Untuk tes pembaruan wajib, pasang kode 1 dari Play. Siapkan kode 2 atau lebih tinggi dengan kunci yang sama untuk penguji yang berhak. Pastikan Google Play menawarkan pembaruan, dialog game menghalangi permainan dan berhenti setelah diperbarui. Promosi kode 1 ke jalur lain tidak memicu pembaruan versi.

## 2. Pengujian tertutup

- Nama rilis yang disarankan **8.0.1 (1) • Tertutup • Rimba**. Berkas catatan adalah `catatan-tertutup.txt`.
- Lengkapi informasi aplikasi, formulir kebijakan, rating, iklan, target audiens, Keamanan Data, negara dan URL kebijakan privasi. Buat jalur tertutup, pilih penguji yang sesuai, atur alamat umpan balik lalu promosikan rilis internal yang lolos atau pilih kode 1 dari pustaka bundle. Jika ada perubahan biner, naikkan kode versi dan uji dahulu.
- Tinjau rilis dan kirim untuk pemeriksaan. Setelah aktif, bagikan tautan ikut serta. Penguji internal yang pindah harus keluar dari jalur internal lalu ikut jalur tertutup. [Alur pengujian Google](https://support.google.com/googleplay/android-developer/answer/9845334?hl=id)
- Untuk akun personal yang dibuat setelah 13 November 2023, syarat mengajukan akses produksi mencakup sedikitnya 12 penguji tertutup yang tetap ikut selama minimal 14 hari berturut-turut. Periksa status sebenarnya di dasbor. Kalender di game hanya menyimpan tanggal di HP. Simpan masukan, temuan masalah, dan bukti perbaikan. [Syarat pengujian akun personal](https://support.google.com/googleplay/android-developer/answer/14151465?hl=id)
- Kumpulkan tipe HP, versi Android, mode permainan dan langkah mengulang masalah. Hindari laporan berisi identitas anak, nomor telepon, atau akun pribadi.

## Privasi, iklan dan kesiapan produksi

1. Baca dan setujui isi `kebijakan-privasi.html`, khususnya penanganan surel dukungan dan retensi. Terbitkan hanya berkas tersebut pada hosting statis HTTPS publik, tanpa login atau pembatasan wilayah, dan uji dari luar akun. Tempel tautan halaman di konsol. [Kebijakan data pengguna](https://support.google.com/googleplay/android-developer/answer/10144311?hl=id)
2. Instalasi baru versi uji ini tidak meminta iklan karena kategori usia belum diketahui dan tidak ada alur online. Aplikasi membawa SDK Google Mobile Ads dengan unit uji resmi. Periksa deklarasi iklan sesuai perilaku versi yang didistribusikan. Jangan klik iklan asli dalam pengujian. [Iklan pengujian](https://developers.google.com/admob/flutter/test-ads)
3. Sebelum pengujian tertutup, audit lalu lintas seluruh SDK. Cocokkan deklarasi data lokasi perkiraan dari IP, diagnostik, interaksi, pengenal, tujuan, enkripsi, pengumpulan dan pembagian dengan perilaku sebenarnya. Periksa akun Play, pembaruan dan dukungan surel secara terpisah. Aktivitas lokal, absensi dan progres disimpan di perangkat. Jangan menyatakan aplikasi bebas pengumpulan data hanya karena permainan offline. [Formulir Keamanan Data](https://support.google.com/googleplay/android-developer/answer/10787469?hl=id) dan [panduan SDK iklan](https://developers.google.com/admob/android/privacy/play-data-disclosure).
4. Jika sasaran mencakup anak, periksa kepatuhan terhadap [kebijakan Keluarga](https://support.google.com/googleplay/android-developer/answer/9893335?hl=id), klasifikasi konten, SDK dan penanganan usia. Verifikasi kepemilikan ketiga ID produksi di AdMob, formulir persetujuan dan konfigurasi pemisahan usia sebelum membuka iklan. Verifikasi hak distribusi komersial.
5. Jangan promosikan paket uji ini ke produksi. Siapkan kode versi yang lebih tinggi. Produksi saat ini tetap memerlukan origin HTTPS yang valid. Bila produk akan dirilis sepenuhnya offline, tetapkan konfigurasi produksi offline dan tinjau ulang kebijakan privasi sebelum rilis. Tinjau kembali [persyaratan API](https://support.google.com/googleplay/android-developer/answer/11926878?hl=id) saat mengirim.
