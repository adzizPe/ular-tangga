# Aset Rimba Emas

Sumber relatif terhadap situsmedia_marendal. Pada 25 Desember 2026, pemilik mengonfirmasi hak aset untuk pengujian Google Play. Pada 26 Desember 2026 pemilik juga mengonfirmasi hak penggunaan komersial seluruh aset untuk Azurium Digital Studio. Font OFL dibuka dari WOFF2 ke TTF untuk Android, tanpa mengubah desain. Lisensi dibawa bersama aplikasi. Lihat third-party-notices.md.

Papan sudah memuat bingkai dan nomor. Ular hijau, bingkai terpisah, pratinjau, audio lama dan ekspor PNG ganda tidak dipakai. Ikon Android memakai play-store/ikon.png. Salin berkas asli ke android/app/src/main/res/drawable-nodpi/ic_game.png dan ekspor versi 48, 72, 96, 144 dan 192 piksel ke mipmap-mdpi hingga mipmap-xxxhdpi. Aset pion dan avatar lama disimpan sebagai referensi. Kartu dan papan menggunakan empat kuadran karakter.png tanpa mengubah ilustrasi asli.

Untuk mengganti berkas, pakai karya berizin pada jalur tujuan dengan ukuran, transparansi dan jangkar sama. Jika geometri berubah, sesuaikan board.dart. Perbarui inventaris dan SHA-256 di tool/assets.json lalu jalankan tes aset. Skrip import_assets.py dipakai hanya untuk migrasi awal. Ganti aset baru langsung pada jalur berikut. Jangan impor ulang audio lama.

| Fungsi | Asal | Tujuan | Format dan piksel |
|---|---|---|---|
| mainmenu | assets/games/snakes/judul-ular-tangga.webp | assets/images/mainmenu/judul-ular-tangga.webp | webp 1000 × 215 |
| mainmenu | assets/games/snakes/ilustrasi-menu.webp | assets/images/mainmenu/ilustrasi-menu.webp | webp 900 × 710 |
| board | assets/games/snakes/papan-ular-tangga-1-100.webp | assets/images/board/papan-ular-tangga-1-100.webp | webp 1024 × 1024 |
| buttons | assets/games/snakes/tombol-komputer-gaya-ukir.webp | assets/images/buttons/tombol-komputer-gaya-ukir.webp | webp 820 × 184 |
| buttons | assets/games/snakes/tombol-komputer-gaya-ukir-tekan.webp | assets/images/buttons/tombol-komputer-gaya-ukir-tekan.webp | webp 820 × 184 |
| buttons | assets/games/snakes/tombol-online-gaya-ukir.webp | assets/images/buttons/tombol-online-gaya-ukir.webp | webp 820 × 184 |
| buttons | assets/games/snakes/tombol-online-gaya-ukir-tekan.webp | assets/images/buttons/tombol-online-gaya-ukir-tekan.webp | webp 820 × 184 |
| buttons | assets/games/snakes/tombol-satu-hp-gaya-ukir.webp | assets/images/buttons/tombol-satu-hp-gaya-ukir.webp | webp 820 × 184 |
| buttons | assets/games/snakes/tombol-satu-hp-gaya-ukir-tekan.webp | assets/images/buttons/tombol-satu-hp-gaya-ukir-tekan.webp | webp 820 × 184 |
| icons | assets/games/snakes/tombol-pengaturan.webp | assets/images/icons/tombol-pengaturan.webp | webp 128 × 128 |
| icons | assets/games/snakes/tombol-suara-aktif.webp | assets/images/icons/tombol-suara-aktif.webp | webp 128 × 128 |
| icons | assets/games/snakes/tombol-suara-mati.webp | assets/images/icons/tombol-suara-mati.webp | webp 128 × 128 |
| icons | assets/games/snakes/tombol-bantuan.webp | assets/images/icons/tombol-bantuan.webp | webp 128 × 128 |
| dice | assets/games/snakes/dadu-1.webp | assets/images/dice/dadu-1.webp | webp 256 × 256 |
| dice | assets/games/snakes/dadu-2.webp | assets/images/dice/dadu-2.webp | webp 256 × 256 |
| dice | assets/games/snakes/dadu-3.webp | assets/images/dice/dadu-3.webp | webp 256 × 256 |
| dice | assets/games/snakes/dadu-4.webp | assets/images/dice/dadu-4.webp | webp 256 × 256 |
| dice | assets/games/snakes/dadu-5.webp | assets/images/dice/dadu-5.webp | webp 256 × 256 |
| dice | assets/games/snakes/dadu-6.webp | assets/images/dice/dadu-6.webp | webp 256 × 256 |
| BGM berulang | Pengguna | assets/audio/bgm/bgmbaru.mp3 | MP3 |
| Klik | Pengguna | assets/audio/sfx/click.wav | WAV |
| Kemenangan | Pengguna | assets/audio/sfx/confetti-pop-sound.mp3 | MP3 |
| Karakter | Pengguna | assets/images/karakter.png | PNG 1254 × 1254 |
| Piala | Pengguna | assets/images/Piala.png | PNG 100 × 256 |
| Konfeti | assets/images/efekconfetti.mp4 | assets/images/piala-confetti.webp | WebP 640 × 308, transparan, 120 gambar, 5 detik |
| Huruf | Google Fonts | assets/fonts/fredoka.ttf dan lilitaone.ttf | TTF, OFL |
| SFX | assets/games/snakes/audio/dice.mp3 | assets/audio/sfx/dice.mp3 | mp3  |
| SFX | assets/games/snakes/audio/efekpion.mp3 | assets/audio/sfx/efekpion.mp3 | mp3  |
| Arsip | assets/games/snakes/audio/efek-menang.mp3 | assets/audio/sfx/efek-menang.mp3 | mp3  |
| backgrounds | assets/games/snakes/latar-permainan.webp | assets/images/backgrounds/latar-permainan.webp | webp 1080 × 1920 |
| avatars | assets/games/snakes/avatar-bot.webp | assets/images/avatars/avatar-bot.webp | webp 256 × 256 |
| pawns | assets/games/snakes/pion-biru.webp | assets/images/pawns/pion-biru.webp | webp 256 × 256 |
| pawns | assets/games/snakes/pion-merah.webp | assets/images/pawns/pion-merah.webp | webp 256 × 256 |
| pawns | assets/games/snakes/pion-kuning.webp | assets/images/pawns/pion-kuning.webp | webp 256 × 256 |
| pawns | assets/games/snakes/pion-hijau.webp | assets/images/pawns/pion-hijau.webp | webp 256 × 256 |
| emoji | assets/games/snakes/emote-bingung.webp | assets/images/emoji/emote-bingung.webp | webp 256 × 256 |
| emoji | assets/games/snakes/emote-kaget.webp | assets/images/emoji/emote-kaget.webp | webp 256 × 256 |
| emoji | assets/games/snakes/emote-keren.webp | assets/images/emoji/emote-keren.webp | webp 256 × 256 |
| emoji | assets/games/snakes/emote-kesal.webp | assets/images/emoji/emote-kesal.webp | webp 256 × 256 |
| emoji | assets/games/snakes/emote-sedih.webp | assets/images/emoji/emote-sedih.webp | webp 256 × 256 |
| emoji | assets/games/snakes/emote-semangat.webp | assets/images/emoji/emote-semangat.webp | webp 256 × 256 |
| emoji | assets/games/snakes/emote-senang.webp | assets/images/emoji/emote-senang.webp | webp 256 × 256 |
| emoji | assets/games/snakes/emote-tertawa.webp | assets/images/emoji/emote-tertawa.webp | webp 256 × 256 |
| snakes | assets/games/snakes/ular-merah.webp | assets/images/snakes/ular-merah.webp | webp 192 × 704 |
| snakes | assets/games/snakes/ular-ungu.webp | assets/images/snakes/ular-ungu.webp | webp 192 × 704 |
| ladders | assets/games/snakes/tangga-kayu.webp | assets/images/ladders/tangga-kayu.webp | webp 768 × 768 |
| Panel dan kontrol | assets/games/snakes/komponen/garis-pemisah.png | assets/images/popup/garis-pemisah.png | png 792 × 16 |
| Panel dan kontrol | assets/games/snakes/komponen/ikon-panah-bawah.png | assets/images/popup/ikon-panah-bawah.png | png 72 × 72 |
| Panel dan kontrol | assets/games/snakes/komponen/input-biasa.png | assets/images/popup/input-biasa.png | png 790 × 84 |
| Panel dan kontrol | assets/games/snakes/komponen/input-fokus.png | assets/images/popup/input-fokus.png | png 790 × 84 |
| Panel dan kontrol | assets/games/snakes/komponen/kartu-status.png | assets/images/popup/kartu-status.png | png 790 × 120 |
| Panel dan kontrol | assets/games/snakes/komponen/panel-kotak.png | assets/images/popup/panel-kotak.png | png 920 × 620 |
| Panel dan kontrol | assets/games/snakes/komponen/pilihan-biasa.png | assets/images/popup/pilihan-biasa.png | png 358 × 84 |
| Panel dan kontrol | assets/games/snakes/komponen/pilihan-terpilih.png | assets/images/popup/pilihan-terpilih.png | png 358 × 84 |
| Panel dan kontrol | assets/games/snakes/komponen/sakelar-aktif.png | assets/images/popup/sakelar-aktif.png | png 136 × 66 |
| Panel dan kontrol | assets/games/snakes/komponen/sakelar-mati.png | assets/images/popup/sakelar-mati.png | png 136 × 66 |
| Panel dan kontrol | assets/games/snakes/komponen/tombol-nonaktif.png | assets/images/popup/tombol-nonaktif.png | png 490 × 96 |
| Panel dan kontrol | assets/games/snakes/komponen/tombol-peringatan.png | assets/images/popup/tombol-peringatan.png | png 490 × 96 |
| Panel dan kontrol | assets/games/snakes/komponen/tombol-salin.png | assets/images/popup/tombol-salin.png | png 96 × 96 |
| Panel dan kontrol | assets/games/snakes/komponen/tombol-sekunder.png | assets/images/popup/tombol-sekunder.png | png 490 × 96 |
| Panel dan kontrol | assets/games/snakes/komponen/tombol-tutup.png | assets/images/popup/tombol-tutup.png | png 96 × 96 |
| Panel dan kontrol | assets/games/snakes/komponen/tombol-utama.png | assets/images/popup/tombol-utama.png | png 490 × 96 |
| Tipografi | assets/games/snakes/fonts/barlow-condensed-bold.woff2 | assets/fonts/barlow-condensed-bold.ttf | ttf  |
| Tipografi | assets/games/snakes/fonts/cormorant-garamond-bold.woff2 | assets/fonts/cormorant-garamond-bold.ttf | ttf  |
| Tipografi | assets/games/snakes/fonts/jost-variable.woff2 | assets/fonts/jost-variable.ttf | ttf  |
| Lisensi | assets/games/snakes/fonts/barlowcondensed-OFL.txt | assets/licenses/barlowcondensed-OFL.txt | txt  |
| Lisensi | assets/games/snakes/fonts/cormorantgaramond-OFL.txt | assets/licenses/cormorantgaramond-OFL.txt | txt  |
| Lisensi | assets/games/snakes/fonts/jost-OFL.txt | assets/licenses/jost-OFL.txt | txt  |
| Lisensi | assets/games/licenses/snakes-ladders.txt | assets/licenses/snakes-ladders.txt | txt  |

## Efek kemenangan

Video 4K asli, confetti-loop.webp dan efek-menang.mp3 disimpan di proyek di luar paket Flutter. Piala tampil di depan animasi transparan. Setelah mengganti video dengan latar hitam, jalankan perintah berikut untuk membuat versi ringan dengan nama baru lalu periksa hasil sebelum mengganti piala-confetti.webp.

~~~powershell
ffmpeg -i assets/images/efekconfetti.mp4 -an -vf "fps=24,scale=640:360:flags=lanczos,crop=640:308,format=rgba,colorkey=0x000000:0.055:0.1,format=yuva420p" -c:v libwebp_anim -lossless 0 -quality 78 -compression_level 3 -loop 0 .work/konfeti.webp
~~~

## Toko

Bahan tambahan dari pemilik proyek berada di assets/images/Phoenix-Gerhana-dan-3-Latar dan assets/images/roomcard.png. Periksa hak komersial tambahan sebelum rilis. Tiga latar WebP 1080 × 1920 digunakan langsung. Folder store berisi Kartu Room hijau dari sisi kanan dan 18 wajah WebP berukuran 256 × 256. Urutan d1, d2 dan d3 adalah Kitsune, Kraken dan Phoenix Gerhana, dengan akhiran 1 sampai 6 sesuai jumlah mata. Ganti wajah dengan tetap menjaga nomor dan perbarui tool/assets.json. Lembar sumber PNG tidak dibundel ke aplikasi.
