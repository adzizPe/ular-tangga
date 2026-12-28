# Ular Tangga • server pengujian

Worker `ular-tangga-azurium-test` berjalan di https://ular-tangga-azurium-test.jangbinam.workers.dev. Status dapat diperiksa melalui [/api/games/snakes/health](https://ular-tangga-azurium-test.jangbinam.workers.dev/api/games/snakes/health). Alamat ini melayani API, tanpa halaman permainan.

## Menjalankan tes

Gunakan Node 22.19 atau lebih baru. Di folder cloudflare, jalankan `npm ci`, lalu `npm run dev`. Di terminal lain gunakan `npm test`. Pengujian empat pemain menunggu sekitar 31 detik untuk melempar otomatis. Jika ingin menguji server pengujian yang sudah diterbitkan, setel `$env:TEST_STAGING='1'` untuk proses tes. Jangan menjalankan pengujian terhadap produksi.

Dari root proyek dengan SDK Flutter proyek, `dart run cloudflare/smoke.dart` menggunakan kelas HttpsApi dan Room aplikasi untuk memeriksa respons server pengujian. Perintah ini membuat lalu menutup room sementara. Perintah `npm run verify` di direktori cloudflare memeriksa bundel tanpa menerbitkan perubahan. Worker memakai secret PIN_PEPPER yang disimpan Cloudflare. Pertahankan saat memperbarui layanan agar room aktif tetap bisa memeriksa sandi. Jangan masukkan nilai secret dalam repositori atau aplikasi.

## Android

Untuk debug, gunakan argumen `--dart-define=SNAKES_ORIGIN=https://ular-tangga-azurium-test.jangbinam.workers.dev`. Untuk profil pengujian Android, gunakan `ULAR_TANGGA_PLAY_TESTING=true` dan properti lokal berikut di android/testing.properties.

```properties
origin=https://ular-tangga-azurium-test.jangbinam.workers.dev
```

Profil ini menggunakan iklan uji dan mengizinkan permintaan mikrofon dalam permainan online. Jika origin kosong, profil pengujian lokal tetap tanpa mikrofon. Saat memeriksa AAB online gunakan opsi `--online` pada tool/verify_testing.py. File AAB lama tidak berubah.

## Batas pengujian

- Uji dengan peserta tepercaya. Saldo dan pemeriksaan kartu masih berada di perangkat. Server belum melakukan verifikasi transaksi dan kepemilikan kartu. Jangan gunakan untuk penjualan.
- Room privat dua sampai empat pemain memakai kode delapan digit dan sandi satu sampai empat digit. Lima sandi salah membatasi percobaan selama satu menit per room. Nama samaran dipilih pemain atau diisi sesuai kursi. Sejak 8.0.8 room ditutup saat pembuat keluar sebelum mulai. Hanya pembuat membayar satu kartu pada awal permainan pertama. Status permainan, pengenal sesi yang di-hash dan bukti sandi dipertahankan sampai room dihapus. Kedaluwarsa enam jam. Keluar saat pertandingan menutup room untuk semua peserta. Kembali ke menu memungkinkan pemulihan sesi.
- Sejak 8.0.7, WebSocket terenkripsi di `rooms/{kode}/live` mengirim status khusus kursi dan emote setelah autentikasi Bearer. Pembuatan room, aksi dan pemulihan sesi tetap melalui HTTPS. Saat tersambung, klien menyelaraskan papan tiap 9 detik dan kanal sosial tiap 3 detik (1 detik saat suara aktif). Jika WebSocket terputus, papan memakai interval 850 ms dan mencoba menyambung kembali. Permainan dapat menggunakan jaringan internet berbeda yang bisa menjangkau Worker. Tidak memerlukan LAN. Pemain memerlukan kode dan sandi. Hanya pembuat room memakai satu kartu mulai versi 8.0.7. Perangkat versi lama masih menggunakan aturan lama sampai diperbarui.
- Sinyal WebRTC bersifat sementara, khusus audio. STUN memungkinkan koneksi langsung bila jaringan mendukung. Peserta dapat mengetahui IP lawan bicara. Server tidak merekam audio. TURN belum diaktifkan. Opsi untuk masa depan memakai secret TURN_KEY_ID dan TURN_API_TOKEN pada Worker setelah tinjauan biaya dan privasi. Jangan mengirimkannya melalui chat.
- Sebelum distribusi, tinjau kebijakan privasi untuk mode daring, perlindungan anak dan mikrofon, penanganan penyalahgunaan, masa simpan data, validasi saldo server, dan pengujian lintas HP.
