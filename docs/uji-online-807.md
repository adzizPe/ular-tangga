# Pengujian Ular Tangga 8.0.7

28 Desember 2026 · Cloudflare Worker `ular-tangga-azurium-test` · versi `870ed2e5-b262-4b43-925d-4f2f5ba0e12d`

## Hasil

Kelima tes Node lulus pada Worker pengujian. Tes meliputi logika papan, sesi dua dan empat pemain, pembatasan sandi, giliran otomatis, keluar, emote, sinyal audio dan WebSocket. Sambungan WebSocket tanpa keanggotaan ditolak. Klien Dart juga menerima pembaruan keanggotaan lewat WebSocket dan memeriksa kecocokan status permainan lewat HTTPS.

Pengukuran tambahan memakai dua token anggota, dua WebSocket dan satu koneksi internet komputer. Waktu dihitung dari awal pengiriman aksi HTTPS sampai klien lawan menerima pesan WebSocket. Seluruh revisi dan isi permainan cocok dengan jawaban server.

| Lemparan | Waktu (ms) |
|---|---:|
| 1 | 173 |
| 2 | 191 |
| 3 | 199 |
| 4 | 162 |
| 5 | 186 |
| 6 | 137 |
| 7 | 193 |
| 8 | 182 |
| 9 | 176 |
| 10 | 217 |

Rata-rata 181,6 ms. Pengukuran ini belum mencakup render dan animasi Android, sambungan operator berbeda, atau beban banyak room. Saat WebSocket gagal, aplikasi mencoba sinkronisasi HTTPS. Jaringan yang memblokir domain workers.dev dapat menghalangi kedua jalur.

## Verifikasi di perangkat

1. Gunakan versi 8.0.7 di kedua HP. Sambungkan satu lewat Wi-Fi dan satu lagi lewat jaringan seluler.
2. Buat room dengan 1 Room Card. Pemain kedua masuk memakai kode serta sandi dengan saldo kartu nol. Pastikan hanya pembuat yang kehilangan satu kartu.
3. Tekan Siap, lalu Mulai. Bandingkan hasil dadu, arah giliran, emote, dan giliran otomatis setelah 30 detik. Coba pindah jaringan dan buka kembali aplikasi.
4. Tutup dan buka game pada tanggal sama. Pastikan koin tidak bertambah lagi dan Room Card yang sudah diklaim tidak dapat diambil ulang. Ulangi pada hari berikutnya.
5. Untuk iklan, lihat [cara membaca panel](admob.md). Hindari klik iklan sendiri.

Server pengujian memakai paket gratis. Saldo mengikuti data aplikasi di perangkat dan belum diverifikasi oleh server. Belum ada pengujian kapasitas untuk peluncuran massal.
