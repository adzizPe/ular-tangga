# Ular Tangga 9.0.0 · Azurium Digital Studio

Satu pembaruan dengan kode versi 9. [Buka galeri versi lama dan baru](../play-store/pratinjau-9.0.0.html) tanpa instalasi. Galeri berisi render uji Flutter dan satu gambar menu versi sebelumnya.

## Isi pembaruan

| Fitur | Cara mencoba |
| --- | --- |
| Profil | Ketuk potret di kiri atas untuk mengubah nama dan karakter. Profil menampilkan EXP, statistik, rekor kemenangan serta lencana. Setiap 200 EXP menaikkan level. Menang memberi 60 EXP dan kalah memberi 20 EXP. |
| Spin | Satu putaran gratis setiap tanggal lokal. Setelah itu pemain dapat memilih satu video berhadiah. Hadiah virtual meliputi 5–100 koin, Room Card, Bingkai Aurora, Emote berkilau, Kraken 24 jam dan Phoenix permanen. Barang duplikat diganti 25 koin. |
| Mode | Pilih Vs Komputer atau Satu HP, lalu buka pemilih Klasik. Chaos memundurkan lawan lima petak. Blitz berakhir di 36. Survival menambah bahaya. Dadu Kembar menawarkan dua hasil. Tim memerlukan empat pemain. Klasik tidak menendang pion. |
| Power Up | Pilih mode Power Up. Serigala melewati giliran lawan, rubah melempar ulang, harimau mendapat perisai ular dan buaya bertukar posisi. Setiap pemain punya satu penggunaan per pertandingan. |
| Cari Lawan | Main Online menyediakan duel tanpa kode serta Tim 2 vs 2. Room privat bersandi tetap tersedia dengan biaya satu Room Card bagi tuan rumah saat mulai. |
| Ekspedisi | Tujuh bab berurutan dari Hutan Tropis hingga Gerhana Abadi memakai kombinasi aturan, pemain, latar dan rute papan. Menang membuka bab berikutnya. Satu bintang baru bernilai lima koin. Bab terakhir membuka gelar Penjaga Kuil. |
| Menu | Potret, saldo, Absen, Rank, Spin, Misi, Main Online, Vs Komputer, Satu HP, Turnamen, Ekspedisi, Koleksi, Toko, Pengaturan dan Bantuan. Diagnostik iklan tetap dapat dibuka dengan menahan judul. |
| Koleksi | Latar dan dadu dari Toko, efek jejak, aura dadu, bingkai, efek kemenangan, emote, warna nama serta gelar. Kosmetik tidak mengubah hasil dadu. |
| Misi | Main 3 kali, naik 3 tangga, dapat 5 angka enam, menang online dan bermain dengan teman. Misi memberi total 45 koin per hari. Buka peti untuk satu Room Card tambahan. Misi video lama tersedia lewat tombol di bawahnya. |
| Musim dan turnamen | Rank bulanan dari Bronze sampai Mythic. Poin duel, tim dan turnamen ditentukan server. Piala mingguan untuk 8, 16 atau 32 pemain memakai sistem gugur. Juara mendapat 100 koin dan bingkai Mahkota. Riwayat dan bagan tampil di Rank. |

## Hasil pemeriksaan VPS pada 30 Desember 2026

- [Arena pada VPS](https://rimba.129-226-88-24.sslip.io/api/games/snakes/health) menjawab HTTP 200 dengan `{"arena":9,"turn":true}`. Sertifikat HTTPS valid dan koneksi WebSocket menerima paket pembuka Engine.IO. Alamat ini sudah ada dalam ketiga varian prosesor di AAB 9.0.0.
- Dua pemain simulasi membuat dan memasuki room privat melalui internet. Keduanya menerima hasil lemparan yang sama. Aksi dan pembacaan ulang memerlukan 136 ms dalam satu percobaan. Waktu ini mencakup dua permintaan HTTP.
- Dua sesi WebRTC di satu komputer bertukar nada sintetis berbeda melalui relai VPS. Satu sisi diwajibkan memakai TURN. Kedua sisi menerima nada yang sesuai, baik saat menggunakan UDP maupun TCP ke relai. Room sudah ditutup. Kedua profil uji anonim tidak mengikuti peringkat.
- Untuk memeriksa ulang HTTPS dan WebSocket dari PowerShell laptop, jalankan `& "D:\ular-tangga\tool\pasang_arena.ps1" -CekPublik`. Opsi ini tidak memasang ulang layanan atau menguji audio. Panduan pemasangan manual dalam arsip ZIP dibuat sebelum pemasangan.
- Uji lanjutan menggunakan dua HP dengan versi 9.0.0, satu memakai Wi-Fi dan satu memakai data seluler. Keluar dari room lama lalu buka kembali Main Online di kedua HP. Buat room privat baru, mulai permainan, lalu setiap pemain dewasa mengetuk ikon mikrofon dan memilih **Gabung** serta memberi izin mikrofon. Coba saling berbicara, bisukan dan aktifkan kembali mikrofon, lalu keluar dari suara.

## Batas pengujian

- Akun Arena adalah akun anonim per instalasi. Pemulihan lintas HP belum tersedia. Progres lokal, inventaris, koin dan pemotongan Room Card masih disimpan di perangkat.
- Aplikasi memilih Arena otomatis untuk sesi baru jika server terjangkau. Room privat dapat menggunakan Cloudflare saat Arena tidak terjangkau. Sesi lama tetap menggunakan layanan asal. Semua pemain harus terhubung ke layanan yang sama. Uji publik kali ini hanya memakai room privat.
- Mikrofon hanya di room privat. Setiap pemain dewasa perlu ikut suara secara aktif. Pengujian WebRTC lokal memakai empat peserta simulasi dan nada berbeda untuk mengenali 12 jalur masuk. Belum ada uji speaker atau mikrofon Android lintas operator dengan TURN.
- Belum ada pengukuran latensi lintas operator, FPS HP, ketersediaan iklan langsung atau pengujian beban produksi. Galeri menunjukkan layar pengujian. Uji instalasi melalui jalur internal sebelum distribusi lebih luas.
- [Catatan internal](../play-store/catatan-internal.txt), [catatan tertutup](../play-store/catatan-tertutup.txt) dan [kebijakan privasi lokal](../play-store/kebijakan-privasi.html) tersedia. Dokumen belum dipublikasikan.

## Verifikasi lokal

- Analisis Dart bersih. 59 tes Flutter lulus. 108 berkas aset sesuai daftar SHA-256.
- 8 tes server lulus setelah ekstraksi ZIP dan npm ci, termasuk verifikasi pencarian, otorisasi, retry tanpa aksi ganda, sinyal suara, kredensial TURN sementara, tim, pergantian musim dan tiga ukuran bagan.
- Tes peramban membuka 17 gambar dan mendeteksi tiga sumber audio yang benar pada tiap peserta. Jalankan kembali dengan `python tool/test_arena_media.py` setelah memasang dependensi server dan Chromium Playwright.
- Bangun ulang galeri lewat `python tool/preview_rimba.py` setelah tes Flutter dengan variabel SNAKES_SHOTS bernilai 1. Bangun ZIP dari daftar berkas yang diizinkan lewat `python tool/package_arena.py`.

- Tes integrasi klien Dart dengan Node.js lokal melalui Socket.IO lulus. Dua pemain bertemu dan status setelah lemparan pertama dapat dibaca oleh model Room di aplikasi. Jalankan kembali dengan `dart tool/test_socket_rimba.dart`.
- Bundle produksi berukuran 87.105.511 byte. Tanda tangan upload, pemeriksaan bundletool, tiga ABI, izin mikrofon, ketiga unit AdMob produksi, ketiga ilustrasi dan alamat Arena di setiap libapp.so sudah diverifikasi. Lihat [laporan AAB](verifikasi-aab-produksi.txt). Build memberi peringatan NDK 27 karena jni dan integration_test meminta NDK 28.2.13676358. Build dan validasi berhasil menggunakan alat yang sudah terpasang.
