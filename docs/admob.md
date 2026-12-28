# Iklan dan privasi

## 8.0.7 (7)

AAB dari `tool/build_production.ps1` mengambil konfigurasi dari `android/release.properties` lokal. App ID berakhir 1451501124. Banner menu memakai unit 7908635241, interstisial lokal 4903660976 dan video berhadiah 8965218545. Periksa hasil `tool/verify_testing.py --production --online` sebelum membagikan bundle. Debug dan QA tetap menggunakan unit uji.

Semua pemain memakai pengaturan anak, rating G, iklan nonpersonalisasi dan pemeriksaan UMP sebelum permintaan iklan. Manifest menghapus izin AD_ID. Pengaturan menampilkan Pilihan privasi bila diwajibkan UMP. Menu awal tidak meminta usia. Suara online memerlukan pemeriksaan usia dewasa dan izin mikrofon.

Banner berada di bawah menu. Interstisial memerlukan transisi permainan lokal yang memenuhi syarat, setidaknya dua aksi, dan jeda minimal 15 detik sejak penutupan sebelumnya. Di Pengaturan → Misi, pemain memilih menonton video. Hadiah diberikan setelah SDK mengirim onUserEarnedReward. Urutannya 1, 1, 2, 3 koin lalu 1 Room Card.

- Jika video gagal, periksa pesan pada panel Misi. UMP menandai kegagalan pemeriksaan persetujuan Google. Kode Android Google Ads 1 berarti permintaan tidak valid, 2 gangguan jaringan dan 3 tidak ada iklan yang tersedia untuk permintaan tersebut. Kode terakhir banner atau interstisial dapat ikut muncul. Periksa status aplikasi, pembatasan penayangan dan laporan permintaan per unit di AdMob. Jangan menganggap keberhasilan validasi AAB sebagai bukti penayangan.
- Pengujian memakai unit contoh atau perangkat yang sudah didaftarkan di AdMob. Jangan meminta atau berinteraksi dengan iklan asli untuk tes.
- Jika banner tidak tampil, cek koneksi, ketersediaan persetujuan, status aplikasi di AdMob serta Pusat kebijakan. Saat penayangan dibatasi atau tidak ada inventaris, permainan tetap berfungsi.
- File publik untuk situs pengembang adalah `app-ads.txt`, `kebijakan-privasi.html`, `ikon.png`, `gambar-fitur.png`, dan `situs-studio.html` yang dipasang sebagai `index.html`. Gunakan paket Situs-AdMob. Jangan terbitkan folder proyek atau berkas signing.
- Ikuti [panduan verifikasi](https://support.google.com/admob/answer/14538460?hl=id) dan [peninjauan kesiapan aplikasi](https://support.google.com/admob/answer/10564477?hl=id) setelah publikasi oleh pemilik.

## Rujukan resmi yang diperiksa

- [Integrasi Flutter](https://developers.google.com/admob/flutter/quick-start) dan [ID contoh Android](https://developers.google.com/admob/android/quick-start).
- [Iklan uji](https://developers.google.com/admob/flutter/test-ads), [banner adaptif](https://developers.google.com/admob/flutter/banner) dan [penempatan banner](https://support.google.com/admob/answer/6275345).
- [Interstitial](https://developers.google.com/admob/flutter/interstitial) dan [pembatasan penempatan](https://support.google.com/admob/answer/6201362).
- [UMP](https://developers.google.com/admob/flutter/privacy), [pengaturan audiens](https://developers.google.com/admob/flutter/targeting) dan [Google Play Families](https://support.google.com/googleplay/android-developer/answer/9893335).

## Panel Status iklan

Tutup absensi dan biarkan menu utama terbuka sekitar 30 detik. Tekan lama judul Ular Tangga. Panel menampilkan jenis unit, ID setelah garis miring, izin UMP, respons pemuatan terakhir dan jumlah tayangan yang dikonfirmasi SDK sejak aplikasi dibuka. Identitas produksi tidak menjamin bahwa Google mengirim materi iklan berbayar. Perangkat uji dapat menerima iklan uji.

Periksa lagi mengecek kesiapan SDK serta memuat interstisial dan video jika diperlukan. Pemeriksaan manual dibatasi sekali per 30 detik. Video disimpan hingga 55 menit dan hanya diputar atas pilihan pengguna di Misi. Banner diminta saat kembali ke menu. Untuk memeriksa hasil banner, tutup panel, tunggu dan buka lagi. Tayangan dan hadiah adalah dua peristiwa berbeda. Penghitung lokal tidak menunjukkan pendapatan.
