# Pengujian

Dari root PowerShell gunakan perintah di bawah. Dua variabel referensi hanya digunakan runner tes dan tidak masuk aplikasi. Node 22 dan dependensi better-sqlite3 pada repo backend diperlukan untuk pembandingan. Tanpa direktori tersebut tes referensi dilewati.

~~~powershell
. .\tool\env.ps1
$env:SNAKES_SITE = 'D:\situsmedia_marendal'
$env:SNAKES_BACKEND = 'D:\marendal-merchant'
$env:SNAKES_SHOTS = '1'
.\tool\check.ps1
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --no-pub
flutter test --no-pub --reporter expanded --concurrency=2
~~~

## Cakupan

Pada 24 Desember 2026, 21 tes referensi Node dan 22 tes Flutter lulus. Analisis Flutter bersih. Pemeriksaan SHA-256 lokal cocok untuk 63 berkas. Tes audio memeriksa urutan kejadian dan perintah kanal Android. Tes iklan menyimulasikan muatan terlambat, gagal tampil dan penutupan berulang. Tidak ada tayangan iklan live. Tidak ada perangkat di ADB atau AVD tersedia.

- Perbandingan 100 posisi × 6 dadu × (2 + 3 + 4) kursi dengan kedua mesin. Periksa posisi, giliran, langkah, jenis gerakan, bonus, kemenangan dan pemulihan. Periksa enam orientasi akhir dan 11 jangkar.
- Dua klien Dart, modul server asli dan SQLite dalam memori. Ruang privat, publik, siap, mulai, bonus, pengulangan respons hilang, emote, sambung ulang, timeout, keluar dan rematch host.
- Waktu virtual untuk kebijakan interstitial, gerak ringan, kontak pertama dan ketukan pion. Pengujian tanpa iklan live.
- Semua aset dimuat. Tes menu, bantuan, audio, ketukan ganda, CPU, kemenangan, Main Lagi, penyimpanan, navigasi dan layout. Ukuran 390×844, 320×568, 412×915, 768×1024, 844×390, 568×320, 1366×768. Simulasi inset sistem dan skala teks 1,7. Lihat .work/shots untuk hasil PNG lokal yang diabaikan Git.
- Empat kartu berukuran sama, tidak menutupi papan dan tetap di sudut masing-masing selama satu putaran. Tes memeriksa tombol minimal 48 dp, bonus, kemenangan Pemain 4 dan posisi kartu sendiri di kiri bawah saat pemain online menduduki kursi ketiga.

## Pratinjau tanpa instalasi

Pada 25 Desember 2026, 34 tes Flutter lulus dengan SNAKES_SHOTS=1 dan SNAKES_DEMO=1. Analisis bersih. Kompilasi Kotlin debug dan pemrosesan resource Android berhasil. Pemeriksaan SHA-256 cocok untuk 74 berkas, termasuk sumber dan arsip yang tidak masuk paket. Tes memeriksa reaksi, petak bersama, giliran, pengaturan volume, satu klik, bantuan pada frame pertama, panel pembaruan simulasi, akses emote hanya dari kartu, penggunaan ID iklan uji dan aset. Tes waktu virtual memeriksa batas 29 dan 30 detik, ketukan manual, jeda, giliran bonus, permintaan otomatis dari kursi sendiri dan posisi nama studio di tengah.

Buka [galeri Rimba](pratinjau/Rimba-Baru.pdf), [klip angka enam](pratinjau/Lempar-Enam.mp4) atau [galeri sebelumnya](pratinjau/Ular-Tangga.pdf). PDF baru memuat 31 gambar sebelumnya dan 39 gambar terbaru, termasuk simulasi ruang online dan pembaruan. Klip dimulai saat tersisa tiga detik dan menampilkan lemparan otomatis serta giliran bonus. Klip tanpa audio dibuat dari 240 frame tes dengan waktu virtual. Kecepatan file 30 FPS tidak mengukur performa perangkat.

Sebelum pembaruan tampilan berikutnya, simpan tangkapan pembanding. Galeri ini memakai 31 PNG lokal di .work/awal dan 39 PNG di .work/shots. Jalankan python tool/preview.py dengan ReportLab untuk menyusun PDF saat kedua direktori tersedia. Untuk klip aktifkan $env:SNAKES_DEMO='1' bersama $env:SNAKES_SHOTS='1' sebelum menjalankan tes. Gunakan ffmpeg -framerate 30 -i .work/klip/%d.png -frames:v 240 -c:v libx264 -crf 15 -pix_fmt yuv420p -an .work/demo.mp4.

Uji integrasi offline mencatat performa satu giliran melalui watchPerformance. Untuk profil 120 Hz ukur waktu build dan raster terhadap anggaran 8,33 ms, termasuk saat angka enam. Catat juga waktu ketukan hingga tampilan pertama. Belum tersedia hasil perangkat Android.

## Absensi

Lihat [hari pertama dan hari kedelapan](pratinjau/absensi.png) serta [hadiah hari ke-14](pratinjau/hadiah-14.png). Tes menggunakan tanggal simulasi termasuk pergantian tahun. Periksa penghitungan satu kali per tanggal, dua permintaan serentak, tanggal mundur, tanggal terlewat, pemulihan dari penyimpanan dan satu hadiah setelah 14 kunjungan harian. Uji pop-up saat aplikasi dilanjutkan dan kalender dibuka kembali, juga pada layar 320 × 568 dan 568 × 320 dengan skala teks 1,7 kali. Tidak ada akses ke data tester Google Play.

## Hasil kompilasi Android

Kompilasi Kotlin debug, penggabungan manifest debug dan externalNativeBuildDebug JNI berhasil dengan Gradle 8.14. CMake JNI berhasil untuk arm64-v8a, armeabi-v7a, x86 dan x86_64. Flutter memperingatkan bahwa JNI dan integration_test mendeklarasikan NDK 28.2.13676358. Proyek menyamakan NDK pada 27.0.12077973 yang tersedia di mesin ini. Tidak ada perubahan SDK global. Ada peringatan API Gradle lama dan target Java 8 pada beberapa dependensi. Periksa kembali sebelum meningkatkan toolchain.

Manifest debug akhir mencantumkan com.games.ulartangga, com.games.ulartangga.MainActivity, versi 8.0.1, kode 1, cleartext nonaktif dan App ID uji resmi. Tugas :app:verifyRelease diuji offline dengan konfigurasi kosong dan menolak rilis sebagaimana mestinya. Belum ada APK atau AAB. Belum ada hasil uji penandatanganan atau sertifikat.

Pada akhir pemeriksaan, ruang kosong C 12,56 GiB dan D 6,18 GiB. Sumber dan aset proyek sekitar 9 MB di luar build, salinan SDK dan cache. Log pemeriksaan di .work/verify.log, .work/gate.log dan .work/tests.log bersifat lokal.

## Verifikasi yang masih memerlukan perangkat

Pasang aplikasi pada perangkat Android uji bersih dan gunakan mode pesawat. Jalankan flutter test integration_test/offline_test.dart -d <ID-ANDROID>. Periksa perilaku penghentian paksa, izin mikrofon, kebocoran suara, fokus saat panggilan masuk, TalkBack, orientasi, navigasi gestur, gerak ringan dan konsumsi memori. Gunakan flutter run --profile dan DevTools untuk mengukur durasi frame saat permainan 4 orang, dadu dan kemenangan. Target 60 FPS belum diukur.

Pada staging gunakan dua hingga empat perangkat termasuk satu klien web Marendal. Uji sertifikat HTTPS, kebijakan jaringan, hilang respons, kedaluwarsa ruang, latensi, timeout, berpindah host, emote, mute, deafen, relay TURN dan penghentian trek. Periksa banner hanya di menu, penolakan izin privasi, formulir terlambat, interstitial setelah hasil, tidak siap, gagal tampil, callback ganda, resume dan pemulihan audio. Gunakan unit uji saja.
