# Ular Tangga • Azurium Digital Studio

## Identitas listing Indonesia

| Kolom | Isian |
|---|---|
| Nama | Ular Tangga |
| Pengembang | Azurium Digital Studio |
| Paket | com.games.ulartangga |
| Versi | 8.0.3, kode 3 |
| Dukungan dan masukan | azuriumstudio@gmail.com |
| Jenis dan kategori | Game, Papan |
| Bahasa teks | Indonesia. Gunakan lokal yang tersedia di Play Console. |
| Sasaran | Keluarga dan pemain berbagai usia. Tinjau tiap kelompok usia di konsol, lalu isi kuesioner rating berdasarkan isi aplikasi. |
| Mode tersedia | Offline melawan komputer atau 2–4 pemain di satu HP |
| Android | Minimum API 24. Target API 36. |
| Akses peninjau | Tidak ada akun. Tutup kalender dan isi usia atau pilih Lewati, lalu pilih Vs Komputer atau Satu HP. |
| Monetisasi produksi | Banner dan interstisial AdMob nonpersonalisasi untuk pemain dewasa yang memenuhi syarat. Tidak ada penjualan dalam aplikasi. |

Salin judul, deskripsi singkat dan panjang dari berkas TXT masing-masing. Pakai ikon 512 × 512, gambar fitur 1024 × 500 dan screenshot dari folder ponsel. Urutan yang disarankan adalah 03, 04, 05, 02, 08, 06, 07 dan 01. Setiap PNG ponsel berukuran 1080 × 1920. Video MP4 berdurasi 31 detik menampilkan permainan dari posisi pertengahan. Untuk pratinjau Play, unggah video ke YouTube dengan visibilitas publik atau tidak publik, iklan dinonaktifkan dan tanpa batasan usia. Tempel URL video langsung. Periksa hak penggunaan publik musik serta gambar sebelum mengunggah. [Panduan visual Google Play](https://support.google.com/googleplay/android-developer/answer/9866151?hl=id)

## Rilis produksi 8.0.3 • kode 3

Gunakan AAB produksi hanya untuk distribusi produksi. Gunakan catatan `catatan-produksi.txt`. Pastikan kode 3 belum pernah digunakan untuk artefak lain. Periksa ketersediaan akses produksi di akun Play Console. Gunakan AAB 8.0.2 kode 2 dengan unit contoh untuk pengujian, atau daftarkan perangkat pengujian di AdMob sebelum menjalankan versi dengan ID asli.

1. Buka Konten aplikasi di Play Console dan pilih **Ya** pada **Berisi iklan**. [Panduan peninjauan aplikasi](https://support.google.com/googleplay/android-developer/answer/9859455?hl=id)
2. Pada **ID iklan**, deklarasikan **Ya** untuk paket produksi 8.0.3. Tinjau tujuan **Iklan atau pemasaran**, **Analytics**, dan **Pencegahan penipuan, keamanan, dan kepatuhan** sesuai penggunaan SDK Google. Periksa pula semua artefak lama yang masih aktif jika konsol melaporkan ketidaksesuaian izin. Jangan menonaktifkan pemeriksaan secara global. [ID iklan Android](https://support.google.com/googleplay/android-developer/answer/6048248?hl=id) dan [data SDK Google](https://developers.google.com/admob/android/privacy/play-data-disclosure).
3. Publikasikan isi ZIP Situs-AdMob di akar hosting HTTPS, bukan ZIP-nya. Jika sudah memiliki app-ads.txt, gabungkan baris AdMob dengan daftar yang ada. Cocokkan baris dengan cuplikan resmi dari akun AdMob milik studio. Isi situs web developer di listing Play dengan alamat publik situs. Gunakan alamat halaman `/kebijakan-privasi.html` di kolom kebijakan privasi. [Panduan app-ads.txt](https://support.google.com/admob/answer/9363762?hl=id)
4. Di AdMob, tautkan aplikasi ke listing dengan paket `com.games.ulartangga`. Pastikan file `/app-ads.txt` berhasil diverifikasi dan tinjau status kesiapan serta Pusat kebijakan. Penayangan penuh bergantung pada verifikasi dan persetujuan Google. [Verifikasi aplikasi](https://support.google.com/admob/answer/14538460?hl=id) dan [kesiapan aplikasi](https://support.google.com/admob/answer/10564477?hl=id).
5. Perbarui Keamanan Data, kelompok usia, rating, serta pesan Privasi & pesan di AdMob. Tinjau deklarasi kembali jika menggunakan SDK atau fitur baru. Setelah pengguna berusia minimal 18 tahun dan UMP mengizinkan, aplikasi meminta iklan nonpersonalisasi dengan batas konten G. Ketersediaan iklan tidak dijamin untuk setiap sesi.

## 1. Pengujian internal 8.0.2

- Nama rilis yang disarankan **8.0.2 (2) • Internal • Rimba**. Berkas catatan adalah `catatan-internal.txt`.
- Di aplikasi yang sesuai di Play Console, buka Pengujian internal. Tambahkan daftar akun penguji atau Google Group serta alamat masukan. Batas internal 100 penguji. [Panduan jalur pengujian](https://support.google.com/googleplay/android-developer/answer/9845334?hl=id)
- Buat rilis. Aktifkan Play App Signing sesuai konfigurasi akun. Untuk jalur uji, gunakan kembali artefak kode 2 yang ada di pustaka Play. Jika belum pernah diunggah, gunakan `build/releases/Ular-Tangga-8.0.2-QA.aab`. Simpan kunci upload dan informasi akses secara terenkripsi. Jangan mengirim berkas kunci atau ZIP listing ke penguji.
- Masukkan catatan sesuai tag bahasa yang dihasilkan konsol. Periksa versi, laporan kompatibilitas dan semua peringatan. Setelah persetujuan pemilik, mulai rilis dan bagikan tautan keikutsertaan dari konsol.
- Uji pemasangan baru, mode pesawat, kalender, cepat buka Bantuan dari menu, audio setelah pindah aplikasi, giliran 30 detik, dadu enam, dua pion pada petak yang sama, menang, rematch dan pemulihan progres. Catat waktu buka dingin dan jeda frame pada ponsel lama serta perangkat 60 dan 120 Hz. Periksa ANR dan crash di laporan pra-peluncuran dan Android vitals.
- Untuk menguji pembaruan wajib, pasang 8.0.1 (1) dari Google Play. Tawarkan 8.0.2 (2) kepada akun yang sama pada jalur yang sesuai. Buka ulang aplikasi lama atau kembali dari latar belakang. Ketika Play melaporkan pembaruan, panel game harus menghalangi interaksi hingga diperbarui. Setelah pembaruan, periksa versi dan progres. Untuk tes berikutnya gunakan kode lebih tinggi. [Panduan pengujian Google Play](https://developer.android.com/guide/playcore/in-app-updates/test)

## 2. Pengujian tertutup 8.0.2

- Nama rilis yang disarankan **8.0.2 (2) • Tertutup • Rimba**. Berkas catatan adalah `catatan-tertutup.txt`.
- Lengkapi informasi aplikasi, formulir kebijakan, rating, iklan, target audiens, Keamanan Data, negara dan URL kebijakan privasi. Buat jalur tertutup, pilih penguji yang sesuai, atur alamat umpan balik lalu promosikan rilis internal yang lolos atau pilih kode 2 dari pustaka bundle. Jika ada perubahan biner, naikkan kode versi dan uji dahulu.
- Tinjau rilis dan kirim untuk pemeriksaan. Setelah aktif, bagikan tautan ikut serta. Penguji internal yang pindah harus keluar dari jalur internal lalu ikut jalur tertutup. [Alur pengujian Google](https://support.google.com/googleplay/android-developer/answer/9845334?hl=id)
- Untuk akun personal yang dibuat setelah 13 November 2023, syarat mengajukan akses produksi mencakup sedikitnya 12 penguji tertutup yang tetap ikut selama minimal 14 hari berturut-turut. Periksa status sebenarnya di dasbor. Kalender di game hanya menyimpan tanggal di HP. Simpan masukan, temuan masalah, dan bukti perbaikan. [Syarat pengujian akun personal](https://support.google.com/googleplay/android-developer/answer/14151465?hl=id)
- Kumpulkan tipe HP, versi Android, mode permainan dan langkah mengulang masalah. Hindari laporan berisi identitas anak, nomor telepon, atau akun pribadi.

## Catatan privasi untuk pengujian

1. Baca dan setujui isi `kebijakan-privasi.html`, khususnya penanganan surel dukungan dan retensi. Terbitkan hanya berkas tersebut pada hosting statis HTTPS publik, tanpa login atau pembatasan wilayah, dan uji dari luar akun. Tempel tautan halaman di konsol. [Kebijakan data pengguna](https://support.google.com/googleplay/android-developer/answer/10144311?hl=id)
2. Setelah kalender, pemain dapat memasukkan usia atau memilih Lewati. Game tidak meminta iklan bagi pemain di bawah 18 tahun atau yang melewati pertanyaan. Pada perangkat penguji dewasa, periksa koneksi dan pesan persetujuan di AdMob. Profil uji memakai ID aplikasi studio untuk UMP dan dua unit iklan contoh resmi Google. Banner tersedia di menu utama. Interstisial hanya dapat muncul saat meninggalkan hasil pertandingan lokal, setelah minimal dua aksi dan 15 detik sejak iklan terakhir ditutup. Jika belum siap, layar langsung berlanjut. Periksa deklarasi iklan sesuai perilaku versi yang didistribusikan. Jangan klik iklan asli dalam pengujian. [Iklan pengujian](https://developers.google.com/admob/flutter/test-ads)
3. Sebelum pengujian tertutup, audit lalu lintas seluruh SDK. Cocokkan deklarasi data lokasi perkiraan dari IP, diagnostik, interaksi, pengenal, tujuan, enkripsi, pengumpulan dan pembagian dengan perilaku sebenarnya. Periksa akun Play, pembaruan dan dukungan surel secara terpisah. Aktivitas lokal, absensi dan progres disimpan di perangkat. Jangan menyatakan aplikasi bebas pengumpulan data hanya karena permainan offline. [Formulir Keamanan Data](https://support.google.com/googleplay/android-developer/answer/10787469?hl=id) dan [panduan SDK iklan](https://developers.google.com/admob/android/privacy/play-data-disclosure).
4. Jika sasaran mencakup anak, periksa kepatuhan terhadap [kebijakan Keluarga](https://support.google.com/googleplay/android-developer/answer/9893335?hl=id), klasifikasi konten, SDK dan penanganan usia. Verifikasi kepemilikan ketiga ID produksi di AdMob, formulir persetujuan dan konfigurasi pemisahan usia sebelum membuka iklan. Verifikasi hak distribusi komersial.
