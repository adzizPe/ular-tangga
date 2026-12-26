# Pengujian toko dan room

## Aplikasi lokal

- Satu siklus berisi lima kemenangan melawan komputer untuk 5 koin atau dua permainan Satu HP sampai ada pemenang untuk 3 koin. Setiap misi berulang secara independen.
- Lima iklan sukarela yang selesai memberikan 1, 1, 2, 3 koin, lalu satu Kartu Room. Setelah itu siklus baru dimulai. Iklan yang dilewati tidak menambah progres.
- Absensi ke-14 memberi satu Kartu Room satu kali, termasuk untuk instalasi yang sudah mencapai 14 hari sebelum pembaruan.
- Saldo, kepemilikan dan pilihan disimpan lokal. Hapus data atau copot aplikasi menghapus progres. Penyimpanan lokal tidak menjamin perlindungan dari manipulasi. Jangan mengaktifkan penjualan sebelum tersedia pencatatan transaksi dan validasi kartu di server.
- UMP dan pengaturan anak berlaku bagi semua pemain. Banner menu adaptif menggunakan ruang tetap 114 dp termasuk jarak pemisah. Jika ukuran adaptif terlalu tinggi atau tidak tersedia, gunakan 320 × 50. Interstisial hanya pada jeda lokal yang memenuhi batas dua aksi dan 15 detik sejak iklan layar penuh ditutup. Uji dengan unit contoh dan perangkat uji. Periksa kode kegagalan AdMob lewat log perangkat.
- Versi ini menghapus izin AD_ID. Periksa kembali deklarasi Play Console dan semua artefak aktif sebelum rilis. Gunakan kebijakan privasi yang sesuai versi. AAB sebelumnya tetap memakai konfigurasi lama.

## Integrasi yang menunggu layanan HTTPS

- Endpoint mengikuti /api/games/snakes/ di docs/multiplayer.md. POST rooms membuat kode acak unik delapan digit berupa string. POST rooms/{code}/join memeriksa password. Kedua permintaan membawa password berupa string satu sampai empat angka. Pertahankan angka nol di depan. Batasi percobaan, simpan hash sandi, jangan catat sandi atau token. Kembalikan snapshot lobby yang valid. Token pemain yang sama pada retry harus memulihkan hasil yang sama. Kontrak lama masih dibaca untuk pemulihan sesi.
- Klien memeriksa saldo dan mengurangi satu kartu setelah snapshot valid. Sebelum publikasi online, kaitkan pemain dengan saldo di server dan tegakkan pengurangan kartu secara atomik untuk setiap percobaan masuk yang sukses. Verifikasi hadiah bernilai melalui SSV. Tambahkan perlindungan suara untuk keluarga dan uji WebRTC, izin mikrofon dan TURN pada dua perangkat nyata. Belum ada layanan yang diterbitkan.
- Google Play Billing dinonaktifkan secara default. Usulan produk sekali beli adalah coin_100, coin_500 dan coin_1000 dengan harga dari Play Console. Aktivasi memerlukan origin HTTPS, produk aktif, pengujian lisensi dan opsi build --dart-define=PLAY_COINS=true.
- POST purchases/google menerima product dan purchaseToken dengan Bearer ID instalasi acak dari penyimpanan aman. Validasi paket com.games.ulartangga, identitas instalasi, produk, jumlah satu dan status PURCHASED melalui Google Play Developer API. Simpan token pembelian secara unik, ikat dengan instalasi dan cegah replay. Jawaban sukses memuat verified true, product, coins dan receiptId stabil 12–100 karakter alfanumerik, garis bawah atau tanda hubung. Retry wajib mengembalikan bukti yang sama untuk pemilik yang sama. Klien mencatat bukti dan saldo bersama sebelum konsumsi via Play. Siapkan rekonsiliasi pembatalan dan pemulihan akun sebelum menjual koin.
- Perbarui kebijakan privasi dan formulir Keamanan Data sebelum mengaktifkan pembelian, layanan daring atau suara.
