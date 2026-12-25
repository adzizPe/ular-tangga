# Ular Tangga • Azurium Digital Studio

## Checklist bertahap

- [x] Baca PROMPT.md, instruksi penyimpanan, README dan status Git. Tujuan awal hanya README terlacak dan PROMPT.md belum terlacak. Pertahankan keduanya.
- [x] Audit aturan, layar, aset dinamis, skrip pemeriksaan, autentikasi dan rute. Bandingkan dengan tangkapan permainan sumber.
- [x] Isolasi Flutter dan cache di D, buat Android Kotlin, inventaris aset dan lisensi.
- [x] Port aturan, progres dua mode, giliran otomatis, papan, dadu, audio dan navigasi.
- [x] Implementasikan ruang, sinkronisasi, emote dan suara.
- [x] Integrasikan persetujuan, unit uji dan pembatasan iklan.
- [x] Uji paritas, widget, gambar, layanan dan klien dengan fixture.
- [x] Sesuaikan empat pemain menjadi dua kartu di atas dan dua di bawah. Periksa pergantian giliran dan susun [galeri sebelum dan sesudah](pratinjau/Ular-Tangga.pdf).
- [x] Ganti karakter, antarmuka, audio, konfeti, tempo gerak dan pemeriksaan pembaruan. [Galeri Rimba](pratinjau/Rimba-Baru.pdf).
- [x] Sederhanakan Pengaturan dan uji penghitung 30 detik beserta lemparan otomatis.
- [x] Tambahkan kalender absensi lokal serta lencana Penjaga Rimba. [Pratinjau hadiah](pratinjau/hadiah-14.png).
- [ ] Verifikasi perangkat Android, staging dan kebijakan audiens.
- [x] Pindahkan akses emote sepenuhnya ke kartu pemain. Simpan tiga ID AdMob di konfigurasi produksi lokal dan periksa formatnya.
- [ ] Verifikasi unit di konsol AdMob, izin aset dan signing. Bangun serta verifikasi APK dan AAB.

## Audit baca saja

Website situsmedia_marendal pada 10d0daf56912ada7d321de555a8ae1b4d35b83f4. Backend marendal-merchant pada bd531cca0d191f9a0fb15de3a5505c6eed94002f. Tidak ada perubahan lokal pada berkas permainan yang diperiksa Git. Tidak ada deploy atau akses basis data pengguna.

- games-src/snakes.js, snakes-art.js, snakes-rules.js dan vendor/snakes-ladders-engine.js mengatur menu, lanjutkan, mode komputer, satu HP dan ruang. Pemain sendiri di bawah, lawan di atas. Tombol rumah menghentikan animasi. Lihat gameplay.md.
- snakes-dice.js dan snakes-dice-physics.js memakai Three.js, Cannon dan fallback CSS. Di Flutter gunakan proyeksi Canvas dan AnimationController. Tidak ada dependensi mesin web.
- CSS snakes.css, tiga manifest JSON, README aset dan panduan Rimba Emas menentukan gambar, tipografi, jangkar dan suara. Bandingkan dengan four-players-390.png dan winner-mobile.png dalam test-results/snakes-player-rolls. BGM berasal dari luar folder permainan.
- snakes-social.js, snakes-voice.js serta penghubung lintas modul ludo-online.js memakai HTTP dan WebRTC. Rujukan backend mencakup server/index.mjs, snakes-engine, snakes-rules, snakes-rooms dan snakes-social beserta tesnya. Lihat multiplayer.md.
- Periksa skenario snakes*.test.js dan scripts/check-snakes*.cjs untuk audio, visual, gerakan, dadu, bonus, tombol, koneksi dan suara. Catatan docs/snakes-online-order-audio.md memisahkan audio pesanan yang tidak ikut dibawa.
- marendal_flutter_app hanya acuan versi Flutter 3.38.10 dan Dart 3.10.9. Tidak memindahkan katalog, transaksi, kredensial, signing, SDK iklan lama atau kode situs.
- Ruang awal C 14,53 GiB dan D 9,97 GiB. PATH menunjuk Flutter 3.24.5 di C, Android SDK C:\Android, Java Microsoft 21, TEMP dan TMP C:\Temp. Cache bawaan Pub di LocalAppData dan Gradle di profil pengguna. Gunakan pengaturan proses lokal.
