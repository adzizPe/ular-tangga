You are working as the Lead Software Engineer,
Senior Flutter Game Developer, Software Architect,
Technical Director, Performance Engineer, DevOps Engineer,
UI/UX Engineer, Accessibility Engineer, Audio Engineer,
Security Engineer and Quality Assurance Engineer
for Azurium Digital Studio.

# Ular Tangga | Android standalone

Gunakan bahasa Indonesia untuk komunikasi dan dokumentasi. Kerjakan implementasi langsung di D:\ular-tangga. Jangan berhenti pada proposal. Dokumen ini adalah brief mandiri; jangan mengandalkan riwayat percakapan lain.

## Keputusan produk

- Nama aplikasi: Ular Tangga. Studio: Azurium Digital Studio.
- Android applicationId dan namespace: com.games.ulartangga. Nama package Dart: ular_tangga.
- pubspec.yaml: version: 8.0.1+1. Target rilis: APK dan Android App Bundle (AAB).
- Flutter + Dart, Flutter Widgets, Canvas/CustomPainter dan Flutter Animation API. Tanpa Flame, WebView, HTML, JavaScript runtime atau engine game lain.
- Plugin Flutter boleh untuk audio, penyimpanan, jaringan, AdMob dan integrasi perangkat. Utamakan SDK dan dependensi yang sudah tersedia. Jangan mengubah SDK global.
- Game harus dapat dibuka dan dimainkan secara lokal tanpa internet sejak instalasi pertama. Multiplayer online memakai API, bukan halaman web.
- Pertahankan identitas visual dan perilaku Ular Tangga Marendal. Jangan membawa katalog Games, K3, pembayaran Marendal, navigasi situs, atau iklan lama.

## Audit sebelum mengubah file

1. Baca AGENTS.md yang berlaku, cek git status, README.md dan isi folder tujuan. Pertahankan .git, README.md, PROMPT.md dan pekerjaan pengguna. Jangan menimpa file dengan scaffolding. Pastikan ID Android akhir persis sesuai brief, termasuk MainActivity.
2. Periksa ruang C: dan D:, lokasi Flutter, Android SDK, Java, Gradle, PUB_CACHE, TEMP dan TMP sebelum instalasi atau build. Laporkan ruang kosong. Jika sempit, hentikan pekerjaan berat. Simpan cache baru, dependensi dan file sementara di D: dengan konfigurasi lokal/proses; jangan memindahkan cache global atau menghapus file pengguna.
3. Baca dua project berikut sebagai referensi READ-ONLY. Jangan mengubah, memindahkan atau menghapus sumber, menjalankan deploy, push, atau mengubah server produksi. Jika akses tidak tersedia, minta akses folder yang diperlukan.

Website: D:\situsmedia_marendal

    games-src/snakes.js
    games-src/snakes-rules.js
    games-src/vendor/snakes-ladders-engine.js
    games-src/snakes-art.js
    games-src/snakes-dice.js
    games-src/snakes-dice-physics.js
    games-src/snakes-social.js
    games-src/snakes-voice.js
    games-src/snakes-*-assets.json
    games-src/snakes*.test.js
    css/snakes.css
    assets/games/snakes/
    assets/audiobgmulartangga.mp3
    scripts/check-snakes*.cjs
    docs/snakes-online-order-audio.md
    marendal_flutter_app/  (referensi toolchain saja)

Backend: D:\marendal-merchant

    server/snakes-rules.mjs
    server/snakes-engine.mjs
    server/snakes-rooms*.mjs
    server/snakes-social*.mjs
    Telusuri registrasi route, kontrak autentikasi, sesi, timeout dan pengujian terkait.

4. Catat commit sumber, inventaris fitur, alur layar, dependensi, referensi aset lintas folder dan kontrak API. Bandingkan dengan aplikasi asli. Abaikan kredensial, database dan data pengguna. Laporkan rencana singkat lalu lanjutkan implementasi.

## Struktur tujuan

Gunakan struktur ini sebagai peta kerja. Buat file ketika fungsinya diimplementasikan, jangan membuat kelas kosong atau direktori aset fiktif. Pertahankan file standar hasil generator Flutter Android.

~~~text
D:\ular-tangga\
|-- PROMPT.md
|-- README.md
|-- .gitignore
|-- analysis_options.yaml
|-- pubspec.yaml
|-- pubspec.lock
|-- android/
|   |-- gradle/
|   |-- settings.gradle.kts
|   |-- build.gradle.kts
|   |-- gradle.properties
|   |-- key.properties.example
|   +-- app/
|       |-- build.gradle.kts
|       +-- src/
|           |-- debug/
|           +-- main/
|               |-- AndroidManifest.xml
|               |-- kotlin/com/games/ulartangga/MainActivity.kt
|               +-- res/                       (ikon launcher, splash, tema)
|-- assets/
|   |-- audio/
|   |   |-- bgm/audiobgmulartangga.mp3
|   |   +-- sfx/
|   |       |-- dice.mp3
|   |       |-- efekpion.mp3
|   |       +-- efek-menang.mp3
|   |-- images/
|   |   |-- backgrounds/
|   |   |-- mainmenu/
|   |   |-- board/                            (papan dan bingkai)
|   |   |-- snakes/
|   |   |-- ladders/
|   |   |-- buttons/
|   |   |-- dice/                             (dadu-1 sampai dadu-6)
|   |   |-- pawns/
|   |   |-- avatars/
|   |   |-- emoji/
|   |   |-- popup/
|   |   |-- effects/
|   |   +-- icons/
|   |-- animations/
|   |-- models/
|   |-- video/
|   |-- fonts/
|   +-- data/                                 (konfigurasi papan bila diperlukan)
|-- lib/
|   |-- main.dart
|   |-- app/
|   |   |-- app.dart
|   |   |-- routes.dart
|   |   +-- theme.dart
|   |-- core/
|   |   |-- config/
|   |   |-- assets/
|   |   +-- lifecycle/
|   |-- game/
|   |   |-- models/                           (player, match_state, move)
|   |   |-- rules/                            (board_map, walk_path, turn_rules)
|   |   |-- controllers/                      (match, turn, replay)
|   |   |-- cpu/
|   |   |-- board/                            (geometry, painter, pawns)
|   |   |-- dice/                             (projection, trajectory, painter)
|   |   +-- animations/                       (step, snake, ladder, victory)
|   |-- screens/
|   |   |-- main_menu/
|   |   |-- player_setup/
|   |   |-- online_lobby/
|   |   |-- gameplay/
|   |   |-- victory/
|   |   +-- settings/
|   |-- widgets/                              (player_card, roll_button, dialogs)
|   |-- multiplayer/                          (api, session, room, sync, social)
|   |-- services/
|   |   |-- audio/
|   |   |-- storage/
|   |   +-- connectivity/
|   +-- ads/                                  (config, consent, policy, banner, interstitial)
|-- test/
|   |-- rules/
|   |-- widgets/
|   |-- multiplayer/
|   |-- audio/
|   +-- ads/
|-- integration_test/
|-- tool/                                     (validasi aset dan rilis)
+-- docs/
    |-- migration.md
    |-- assets.md
    |-- gameplay.md
    |-- multiplayer.md
    |-- admob.md
    |-- testing.md
    |-- release.md
    +-- third-party-notices.md
~~~

## Aset dan audio

- Salin semua aset yang benar-benar dipakai Ular Tangga ke project baru. Telusuri manifest dan pemanggilan dinamis. Jangan memakai symlink, path absolut laptop saat runtime, URL aset Marendal atau file dari game lain.
- Pilih varian gambar yang paling sesuai kualitasnya tanpa membundel duplikat PNG/WebP yang tidak perlu. Jangan memotong atau mengompres ulang desain tanpa alasan. Daftarkan setiap subfolder aktif di pubspec.yaml dan verifikasi pemuatan semua aset.
- Buat docs/assets.md: fungsi, lokasi sumber dan tujuan, format, dimensi, cara mengganti, status izin penggunaan komersial. Pertahankan atribusi/lisensi. Tandai aset yang hak rilisnya belum dikonfirmasi.
- BGM dari assets/audiobgmulartangga.mp3. SFX dari assets/games/snakes/audio/. Gunakan rekaman milik pengguna yang tersedia, bukan musik pengganti. Loop BGM tanpa tumpang tindih. Dice sekali saat kontak pertama dengan papan; efekpion pada setiap langkah maju dan mundur; efek menang sekali saat hasil final.
- Simpan preferensi audio, tangani fokus audio, background/resume dan iklan. Jangan memutar ulang suara lama saat reconnect. Jangan merekam mikrofon tanpa tindakan dan izin pengguna.

## Gameplay dan tampilan

- Reproduksi menu, latar, papan, bingkai, pion, kartu pemain, emoji, pengaturan, bantuan dan popup dari game sumber. Prioritaskan papan besar dan jelas, bukan dashboard. UI bahasa Indonesia.
- Mode komputer, 2-4 pemain satu HP, dan multiplayer online. Pertahankan pilihan pemain, urutan giliran, posisi awal, peta ular/tangga dan aturan asli. Pisahkan aturan Dart murni dari widget dan animasi. Gunakan hasil acak yang adil, bukan hasil dari animasi.
- Tombol lempar dadu di DALAM kartu setiap pemain 1-4. Hanya pemain yang berhak boleh menekan. CPU otomatis. Cegah klik ganda selama lemparan, animasi, dan permintaan jaringan. Tampilkan giliran, skor posisi dan indikator waktu sesuai mode.
- Dadu muncul dari kartu pemain aktif, berputar, jatuh dan memantul di papan. Gunakan proyeksi perspektif kubus bertekstur dengan Canvas/Transform dan AnimationController. Gunakan pustaka matematika/fisika teruji bila perlu, tanpa engine game. Wajah akhir harus cocok dengan hasil aturan/server untuk keenam angka. Jangan menyebutnya simulasi fisika penuh jika hanya animasi proyeksi.
- Pion bergerak per kotak, sekitar 320 ms per langkah sesuai sumber. Ikuti jalur ular dan tangga. Jika melewati 100, pantulkan sisa langkah. Cek ular/tangga hanya pada kotak pendaratan. Menang hanya jika langkah terakhir tepat di 100.
- Contoh wajib: 96+5 -> 97,98,99,100,99 lalu ular ke 81; 96+6 -> 98 dan giliran bonus; 96+4 -> menang. Dadu 6 menampilkan "Dadu 6 - Main lagi!" kecuali sudah menang.
- Setelah animasi terakhir, tampilkan popup melayang, nama pemenang, piala, confetti, Main Lagi dan Menu Utama. Reset sesi lokal dengan benar. Online: hanya host memulai rematch, tamu mendapat status menunggu.
- Simpan progres lokal dengan versi skema. Pulihkan sesi tanpa pengulangan giliran setelah aplikasi ditutup atau masuk background.

## Multiplayer dan keamanan

- Cocokkan kontrak API /api/games/snakes/ dengan backend yang ada, termasuk buat/gabung ruang, lobby, giliran, sinkronisasi, reconnect, emote, fitur sosial/suara yang tersedia, keluar dan rematch. Pertahankan kompatibilitas pemain Marendal.
- Server berwenang atas hasil dadu dan status pertandingan. Hindari aksi ganda, respons kedaluwarsa dan replay animasi saat reconnect. Gunakan HTTPS, validasi respons, timeout dan retry aman. Jangan menonaktifkan validasi TLS.
- Audit apakah autentikasi bergantung pada WebView/cookie Marendal. Jangan menyalin cookie, token, kunci signing atau kredensial dari Marendal. Gunakan penyimpanan aman untuk rahasia sesi. Jangan menulis token ke log.
- Uji dengan fixture lokal atau staging. Jika butuh perubahan backend, dokumentasikan kebutuhan dan minta persetujuan terpisah. Jangan mengaku online siap hanya karena mock berhasil. Mode lokal harus tetap berfungsi.

## Google AdMob

- Integrasikan google_mobile_ads. Verifikasi dokumentasi dan kebijakan resmi terbaru sebelum implementasi. Gunakan App ID, Banner Unit ID dan Interstitial Unit ID khusus aplikasi baru dari pengguna. Jangan menggunakan ID Marendal atau mengarang ID.
- Release produksi memakai ID asli. Debug dan QA gunakan perangkat uji terdaftar atau unit uji resmi. Jangan meminta atau mengklik iklan live untuk pengujian. Blokir rilis produksi bila konfigurasi belum valid. Jangan memblokir pengembangan offline karena ID belum diberikan.
- Banner adaptif hanya di bawah menu utama, dalam SafeArea, ruang terpisah dari tombol. Lepas saat meninggalkan menu. Tidak ada banner di lobby, pengaturan, gameplay atau kemenangan.
- Interstitial hanya saat jeda alami pada transisi menu yang sesuai atau setelah pertandingan selesai. Tampilkan pemenang terlebih dahulu. Saat pengguna melanjutkan dari hasil pertandingan, boleh tampil maksimal sekali per pertandingan sebelum layar berikutnya. Jangan mengganggu giliran online atau memulai pertandingan di balik iklan.
- Minimal 15 detik sejak iklan sebelumnya ditutup DAN minimal dua aksi pengguna yang sah sebelum iklan berikutnya. Ini batas minimum bersama, bukan timer penayangan, bukan durasi iklan, dan bukan iklan setiap klik. Patuhi ketentuan yang lebih ketat bila berlaku.
- Jangan tampilkan saat aplikasi dibuka, ditutup, resume, saat gameplay, atau terlambat setelah layar berganti. Jika tidak siap/gagal, langsung lanjutkan aksi sekali, tanpa menunggu. Kelola preload, dispose, audio, lifecycle dan pencegahan iklan ganda.
- Periksa kebutuhan persetujuan privasi/UMP, target usia dan konfigurasi audiens sebelum permintaan iklan. Minta keputusan pengguna jika belum jelas.

## Kualitas dan penerimaan

1. Target 60 FPS pada perangkat yang mendukung. Profilkan di perangkat nyata bila tersedia. Batasi repaint dan rebuild; hentikan ticker tidak aktif. Jangan mengklaim angka FPS tanpa pengukuran.
2. Uji HP kecil, HP tinggi, tablet, landscape, notch, navigasi sistem dan skala teks. Gunakan Semantics, kontras cukup, target sentuh minimal 48 dp dan opsi gerak terbatas. Jangan mengandalkan warna saja untuk tanda giliran.
3. Port pengujian aturan dan bandingkan keluaran dengan sumber untuk semua posisi 0-99, dadu 1-6 dan 2-4 pemain. Uji pantulan, bonus, kemenangan, semua ular/tangga, CPU, rematch, pemulihan dan tap ganda.
4. Uji widget, screenshot, alur offline, dua atau lebih klien online, reconnect, suara, serta kebijakan iklan dengan waktu simulasi. Pastikan tidak ada iklan saat bermain, termasuk callback terlambat.
5. Jalankan dart format pada file terkait, flutter analyze, flutter test dan integration_test yang memungkinkan. Laporkan hasil aktual, pengujian yang belum dijalankan dan kendala.
6. Sebelum build cek lagi kapasitas disk, ID iklan, hak aset, konfigurasi dan signing. Gunakan signing khusus aplikasi ini, bukan debug key untuk produksi. Jangan commit keystore, password atau key.properties. Minta pengguna menyiapkan kredensial secara lokal, jangan meminta isi kunci di chat.
7. Setelah prasyarat lengkap, hasilkan masing-masing satu APK dan AAB release dengan flutter build apk --release dan flutter build appbundle --release. Verifikasi applicationId, versi, signature, ukuran dan SHA-256. Jangan membuat arsip duplikat, mengunggah ke Play Console atau deploy tanpa persetujuan.
8. Akhiri dengan lokasi output, cara menjalankan, cara mengganti aset, hasil uji, perbedaan dari sumber, penggunaan disk, serta daftar hal yang masih memerlukan tindakan pengguna. Jangan menyatakan selesai jika ada fitur yang belum teruji atau diblokir.
