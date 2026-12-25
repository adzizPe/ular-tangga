# Permainan

Dari menu Rimba Emas pilih Vs Komputer untuk 1 lawan 1, Satu HP untuk 2 hingga 4 orang atau Main Online untuk masuk ke ruang. Ketuk Lanjutkan untuk sesi lokal terakhir yang belum selesai. Memilih ulang mode yang punya progres menawarkan lanjut atau mulai baru. Tombol rumah dan Kembali menuju menu. Pengaturan menyediakan musik, efek, gerak ringan dan reset dengan konfirmasi saat bermain lokal.

## Absensi harian

Kehadiran dicatat saat membuka menu utama, kembali dari permainan atau melanjutkan aplikasi di menu. Pop-up otomatis muncul sekali saat absensi baru tersimpan. Ketuk kalender di kiri atas untuk membuka kembali dua baris hari 1–7 dan 8–14. Satu tanggal lokal hanya dihitung sekali. Melewatkan tanggal tidak menghapus progres. Pada kehadiran ke-14, lencana emas Penjaga Rimba otomatis tampil di kanan atas menu. Hadiah kosmetik ini tidak mengubah aturan permainan.

Kalender berlaku untuk semua pemain di instalasi ini. Data tanggal hanya disimpan di perangkat dan hilang jika data aplikasi dihapus. Kalender tidak membaca akun Google, mendaftarkan penguji, atau mengirim status ke Play Console.

## Waktu giliran

Setiap pemain manusia memiliki waktu 30 detik untuk melempar. Hitung mundur terlihat di balon kartu aktif. Saat habis, aplikasi melempar otomatis. Lemparan manual membatalkan penghitung giliran itu. Setelah gerakan selesai, pemain berikutnya atau penerima bonus enam mendapat 30 detik baru. Pemain komputer tetap melempar setelah 950 ms. Batas waktu lokal dijeda saat membuka Pengaturan atau ketika aplikasi berada di latar belakang. Lemparan otomatis tidak dihitung sebagai tindakan pengguna untuk iklan.

## Aturan

Untuk dua pemain, Pemain 1 di bawah dan Pemain 2 di atas. Untuk tiga pemain, Pemain 2 di atas serta Pemain 1 dan 3 di bawah. Untuk empat pemain, kartu 2 dan 3 ada di atas papan, kartu 1 dan 4 di bawah. Urutan searah jarum jam dari kiri bawah. Pada layar mendatar yang lebar, dua kartu kiri dan dua kartu kanan mengapit papan. Pemain online selalu melihat kartunya sendiri di kiri bawah dan susunan pemain lain mengikuti urutan kursi. Nomor kursi, warna, giliran dan hasil permainan tetap sama.

Biru, merah, kuning, hijau mulai dari posisi 0. Urutan mulai dari kursi pertama. Petak 1 di kiri bawah, petak 100 di kiri atas. Pemain boleh berbagi petak. Hanya akhir lintasan yang memicu satu perpindahan. Peta di lib/game/rules/board_map.dart.

| Tangga | Ular |
|---|---|
| 4 → 25 | 27 → 5 |
| 13 → 46 | 43 → 18 |
| 33 → 49 | 65 → 52 |
| 50 → 69 | 87 → 57 |
| 74 → 92 | 99 → 81 |
| | 79 → 39 |

Dari 96, nilai 5 menempuh 97, 98, 99, 100, 99 lalu turun ke 81. Nilai 6 berakhir di 98 dan pemain melempar lagi. Nilai 4 menang. Enam beruntun tetap memberi bonus sampai menang. CPU menunggu 950 ms dan memanggil sumber acak yang sama dengan pemain lokal, Random.secure().nextInt(6) + 1. Server memilih dadu online.

## Pemutaran dan suara

Keadaan final disimpan sebelum animasi ke SharedPreferences, kunci v1.local dan v1.cpu, dengan versi, posisi, giliran, pemenang, jumlah lemparan dan gerakan terakhir. Pemulihan memvalidasi struktur dan hasil. Saat latar belakang, animasi dibatalkan dan sesi kembali ke hasil yang sudah diputuskan. Penyimpanan asinkron tetap perlu diuji dengan penghentian paksa pada Android.

Papan 1024 × 1024 memakai bidang 780 × 780. Jangkar seni mengikuti snakes-art.js. Pion naik turun mengikuti garis tengah ilustrasi yang didekati dari titik sampel. Dadu berupa proyeksi perspektif enam tekstur dengan rotasi dan lintasan parabola terprogram. Ini berbeda dari simulasi benda tegar Cannon pada web. Dadu berangkat dari balon kartu aktif, menyentuh papan pada 900 ms dan berhenti di tengah hingga 1.900 ms. Satu langkah berdurasi 360 ms dengan ketukan pada 280 ms. Durasi ini mengatur tempo gerak, terpisah dari waktu render satu frame. Gerak ringan menghilangkan putaran panjang, lompatan dan konfeti.

Satu MediaPlayer Android memutar BGM berulang. SoundPool memuat klik, lemparan, ketukan dan konfeti. Gain musik menu 0,80 dan saat bermain 0,24. Gain efek menu 0,72 dan saat bermain 1,00. Kontak pertama, setiap langkah termasuk mundur dan kemenangan memiliki kejadian masing-masing. Fokus hilang, latar belakang, percakapan dan iklan menghentikan audio game. Bekas efek tidak dilanjutkan. Artefak audio asli tidak diubah. Tidak ada efek sintetis tambahan untuk tangga atau emote.

Ketuk karakter di kartu pemain untuk memilih emote. Kontrol suara online tetap terpisah dari kartu. Pada satu HP, setiap karakter memiliki pilihan sendiri. Pada permainan online, setiap perangkat hanya bisa mengirim emote untuk pemilik kursi. Ketuk balon emas untuk melempar. Pita bintang menandai bonus. Karakter yang menempati petak sama digambar berdampingan tanpa saling menendang.
