# Iklan dan privasi

## 8.0.5 (5)

AAB dari `tool/build_production.ps1` mengambil konfigurasi dari `android/release.properties` lokal. App ID berakhir 1451501124. Banner menu memakai unit 7908635241, interstisial lokal 4903660976 dan video berhadiah 8965218545. Periksa hasil `tool/verify_testing.py --production --online` sebelum membagikan bundle. Debug dan QA tetap menggunakan unit uji.

Semua pemain memakai pengaturan anak, rating G, iklan nonpersonalisasi dan pemeriksaan UMP sebelum permintaan iklan. Manifest menghapus izin AD_ID. Pengaturan menampilkan Pilihan privasi bila diwajibkan UMP. Menu awal tidak meminta usia. Suara online memerlukan pemeriksaan usia dewasa dan izin mikrofon.

Banner berada di bawah menu. Interstisial memerlukan transisi permainan lokal yang memenuhi syarat, setidaknya dua aksi, dan jeda minimal 15 detik sejak penutupan sebelumnya. Di Pengaturan → Misi, pemain memilih menonton video. Hadiah diberikan setelah SDK mengirim onUserEarnedReward. Urutannya 1, 1, 2, 3 koin lalu 1 Room Card.

- Pengujian memakai unit contoh atau perangkat yang sudah didaftarkan di AdMob. Jangan meminta atau berinteraksi dengan iklan asli untuk tes.
- Jika banner tidak tampil, cek koneksi, ketersediaan persetujuan, status aplikasi di AdMob serta Pusat kebijakan. Saat penayangan dibatasi atau tidak ada inventaris, permainan tetap berfungsi.
- File publik untuk situs pengembang adalah `app-ads.txt`, `kebijakan-privasi.html`, `ikon.png`, `gambar-fitur.png`, dan `situs-studio.html` yang dipasang sebagai `index.html`. Gunakan paket Situs-AdMob. Jangan terbitkan folder proyek atau berkas signing.
- Ikuti [panduan verifikasi](https://support.google.com/admob/answer/14538460?hl=id) dan [peninjauan kesiapan aplikasi](https://support.google.com/admob/answer/10564477?hl=id) setelah publikasi oleh pemilik.

## Rujukan resmi yang diperiksa

- [Integrasi Flutter](https://developers.google.com/admob/flutter/quick-start) dan [ID contoh Android](https://developers.google.com/admob/android/quick-start).
- [Iklan uji](https://developers.google.com/admob/flutter/test-ads), [banner adaptif](https://developers.google.com/admob/flutter/banner) dan [penempatan banner](https://support.google.com/admob/answer/6275345).
- [Interstitial](https://developers.google.com/admob/flutter/interstitial) dan [pembatasan penempatan](https://support.google.com/admob/answer/6201362).
- [UMP](https://developers.google.com/admob/flutter/privacy), [pengaturan audiens](https://developers.google.com/admob/flutter/targeting) dan [Google Play Families](https://support.google.com/googleplay/android-developer/answer/9893335).
