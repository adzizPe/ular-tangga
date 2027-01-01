# Ular Tangga 9.0.3 (12)

## Urutan pemasangan

1. Pilih waktu sepi. Skrip pembaruan memulai ulang layanan Arena sehingga sambungan aktif bisa terputus.
2. Jalankan perintah berikut di PowerShell laptop. Masukkan sandi di terminal SSH dan sudo bila diminta. Skrip ini khusus untuk memperbarui Arena 9.0.0 yang sudah terpasang.

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File "D:\ular-tangga\tool\update_suara.ps1"
   ```

3. Periksa [status Arena](https://rimba.129-226-88-24.sslip.io/api/games/snakes/health). Pastikan `turn` dan `publicVoice` sama-sama bernilai `true`. Jika pemeriksaan versi berkas gagal, periksa perubahan di server sebelum mencoba lagi. Cadangan dua modul tersimpan di VPS. Skrip memulihkan keduanya jika layanan baru gagal saat pemeriksaan lokal.
4. Unggah AAB ke pengujian internal. Perbarui kedua HP. Sebelum distribusi, tinjau juga kebijakan privasi dan jawaban rating konten Play Console tentang komunikasi antar pemain.

## Uji dua HP

- Pakai Wi-Fi pada satu HP dan data seluler pada HP lain. Masuk Room Teman dan mulai permainan. Ulangi dengan Cari Lawan. Gunakan empat pemain untuk Tim 2 vs 2.
- Pilih ikon mikrofon lalu **Gabung** pada setiap HP. Persetujuan lewat kunci layar berlaku untuk pertandingan tersebut. Izinkan mikrofon Android jika diminta. Jangan bagikan PIN, rekaman suara pemain lain atau sandi room.
- Ketika baru satu pemain ikut, mikrofon berwarna kuning. Setelah paket audio mengalir dua arah, indikator menjadi hijau. Perhatikan jumlah pemain yang terhubung. Indikator ini tidak mengukur apakah speaker fisik benar-benar berbunyi.
- Ucapkan kata yang berbeda secara bergantian, kemudian uji bisu, speaker, keluar dari obrolan dan bergabung lagi. Selama obrolan, periksa volume panggilan dan perangkat keluaran Bluetooth. Pastikan suara game mengecil dan kembali normal saat meninggalkan obrolan.
- Jika suara gagal, catat mode permainan, versi Android, jenis jaringan, waktu, warna ikon dan tulisan status di kedua HP. Jangan mengirim data sesi, kredensial TURN atau isi SDP.

## Pemeriksaan lainnya

- Cocokkan petak tepat di bawah penunjuk Spin dengan ikon, angka di pop-up dan perubahan saldo atau Koleksi. Jika pemain sudah memiliki item permanen, roda menampilkan 25 koin sebagai gantinya. Dadu Kraken sementara berlaku 24 jam dan dapat diperpanjang.
- Periksa pilihan mode dengan kedua panah dan gestur geser di Vs Komputer serta Satu HP. Tim 2 vs 2 menggunakan empat pemain.
- Periksa kolom Nickname di profil dan Main Online, teks ringkas Absensi dan Pengaturan. Periksa logo besar serta ikon kecil setelah notifikasi harian muncul. Android menentukan tata letak notifikasi.

## Pengujian teknis

Jalankan dari folder proyek dengan Node.js dan Playwright yang sudah terpasang.

```powershell
node --test server/arena.test.mjs
python -X utf8 tool/test_arena_media.py --relay tcp --arena-local ranked
python -X utf8 tool/test_arena_media.py --relay udp --arena-local team
```

Kedua pengujian media memakai audio sintetis Chromium dan layanan TURN dari room privat uji di VPS. Pencarian dan pertukaran informasi koneksi dilakukan pada Arena lokal. Pengujian ini tidak memasangkan pemain nyata dan tidak memeriksa perangkat audio fisik.
