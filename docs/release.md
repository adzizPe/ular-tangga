# Menjalankan dan merilis Ular Tangga

Gunakan Flutter 3.38.10, Dart 3.10.9, JDK 21, Android SDK platform 36, NDK 27.0.12077973, CMake 3.22.1 dan minSdk 24. Gradle dan Pub memakai cache proses pada drive D. Di mesin ini PATH awal mengarah ke Flutter 3.24.5. Dot-source tool/env.ps1 agar salinan SDK proyek diprioritaskan. Di mesin lain sediakan Flutter yang sesuai pada PATH. Tidak perlu direktori sumber untuk menjalankan game.

~~~powershell
Set-Location D:\ular-tangga
. .\tool\env.ps1
flutter pub get
.\tool\check.ps1
flutter devices
flutter run -d <ID-ANDROID>
~~~

Ganti tanda kurung sudut dengan ID perangkat. Tambahkan --dart-define=SNAKES_ORIGIN=https://HOST-STAGING untuk menguji jaringan. Gunakan server uji yang disetujui. Tanpa parameter itu mode lokal tetap berfungsi.

## Persiapan lokal khusus produksi

1. Konfirmasikan secara tertulis penggunaan komersial seluruh aset untuk aplikasi ini. Tinjau pengungkapan data, target usia, kebijakan privasi, fitur sosial, SDK iklan dan pesan UMP. Uji alur Android dan staging di testing.md.
2. Jika android/release.properties belum ada, salin android/release.properties.example lalu isi appId, banner dan interstitial. Pertahankan ID yang sudah diisi pada komputer proyek. Untuk rilis ini gunakan gameMode=offline dan origin kosong. Hanya ubah gameMode ke online bila server sudah siap dan origin HTTPS valid tanpa path atau garis miring akhir. Ubah rightsConfirmed, audienceReviewed dan unitsVerified ke true hanya setelah masing-masing diverifikasi. Gradle memeriksa format, penerbit, dua unit berbeda dan menolak penerbit uji. Kesesuaian akun sebenarnya harus diperiksa di konsol.
3. Gunakan kembali keystore upload khusus Ular Tangga. Simpan cadangan terenkripsi. Jika android/key.properties belum ada, gunakan android/key.properties.example sebagai contoh. Isi storeFile dengan path absolut memakai garis miring biasa, storePassword, keyAlias dan keyPassword secara lokal. Jangan mengirim kata sandi atau isi kunci. Jangan gunakan kunci debug atau kunci Marendal. Kedua berkas properti diabaikan Git.
4. Periksa sisa disk sebelum setiap build. Bila rendah, tunda pekerjaan berat. Gradle menahan preReleaseBuild jika konfigurasi belum lengkap. Debug dan profil menggunakan ID contoh.

## Paket uji lokal Google Play

Pada 25 Desember 2026 sudah ada kunci upload khusus `android/ular-tangga-upload.p12` dan `android/key.properties` di komputer pemilik. Jangan buat kunci pengganti. Keduanya diabaikan Git dan perlu cadangan terenkripsi di tempat aman. Hak aset dikonfirmasi hanya untuk pengujian. `android/testing.properties` lokal memuat `rightsConfirmedForTesting=true`. Gunakan `tool/build_testing.ps1` untuk menjalankan build appbundle dengan profil QA. Skrip memulihkan variabel proses setelah build. Profil ini tidak memakai server, menghapus izin mikrofon serta pengenal iklan dari manifest, dan memakai ID aplikasi studio untuk UMP dengan banner dan interstisial uji Google. Verifikasi produksi tetap terpisah. Jangan promosikan AAB QA ke produksi. Lihat `play-store/panduan-rilis.md`.

## Produksi 8.0.3 (3)

Pada 26 Desember 2026 pemilik mengonfirmasi hak penggunaan komersial, kesesuaian ketiga ID, serta peninjauan audiens dan pesan privasi. Versi ini mendukung permainan lokal dengan iklan AdMob asli. Tidak ada ruang online atau izin mikrofon. Skrip mengatur profil produksi secara eksplisit dan memulihkan lingkungan proses. Jalankan dari root proyek.

~~~powershell
.\tool\build_production.ps1
~~~

Sediakan bundletool di `.work/bundletool.jar`. Skrip menjalankan pemeriksaan aset, Android app bundle dan penandatanganan, kemudian memvalidasi versi, izin AD_ID, App ID, unit asli dalam DEX, sertifikat dan pustaka native. Untuk verifikasi ulang gunakan `python tool/verify_testing.py --production`. Hasil tertulis di `docs/verifikasi-aab-produksi.txt`. Opsi tanpa --production hanya untuk profil QA yang sesuai versi pubspec saat ini. Kedua profil menggunakan jalur output Flutter yang sama. Jangan unggah AAB dengan kode versi yang sudah dipakai untuk biner lain.

## Pengujian tertutup

Pantau keikutsertaan penguji melalui Play Console. Untuk akun developer pribadi yang dibuat setelah 13 November 2023, [panduan Google Play](https://support.google.com/googleplay/android-developer/answer/14151465?hl=id) mensyaratkan setidaknya 12 penguji tetap ikut serta selama sedikitnya 14 hari berturut-turut sebelum permohonan akses produksi. Jumlah hari pada kalender di dalam aplikasi hanya menghitung kunjungan dari satu instalasi dan tidak membuktikan status opt-in.

## Periksa pembaruan internal dan tertutup

Versi yang memuat pemeriksaan ini mengecek Google Play saat aplikasi dimulai dan saat kembali aktif. Jika Play menawarkan pembaruan, panel Rimba memblokir interaksi dan membuka halaman aplikasi di Google Play. Tombol Periksa lagi mengulang pemeriksaan. Jika Play belum mengembalikan status atau perangkat sedang offline saat dibuka, permainan lokal tetap bisa diakses. Tidak ada pemberitahuan latar belakang.

Pasang versi awal dari Google Play dengan akun penguji yang memenuhi syarat. Pada rilis berikutnya tingkatkan kode versi di pubspec.yaml dan sesuaikan pemeriksaan identitas tool/check.ps1. Gunakan ID paket dan kunci yang sama. Setelah versi baru tersedia bagi akun penguji, kembali ke aplikasi versi awal, pastikan panel muncul dan arahkan ke toko. Periksa kembali setelah instalasi. Ulangi pada kedua jalur pengujian. Versi yang sudah terpasang tanpa kode pemeriksaan ini membutuhkan pembaruan pertama dari toko. Lihat [panduan pengujian resmi](https://developer.android.com/guide/playcore/in-app-updates/test).
