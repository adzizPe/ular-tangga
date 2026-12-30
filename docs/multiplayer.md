# Multiplayer

Origin HTTPS ditentukan per lingkungan di luar kode. Untuk debug gunakan --dart-define=SNAKES_ORIGIN=https://HOST-STAGING tanpa garis miring akhir. Untuk produksi gunakan properti origin di android/release.properties. Saat tidak tersedia, menu online memberi keterangan dan game lokal tetap aktif. Jangan gunakan kredensial Marendal. Belum ada koneksi ke produksi maupun uji staging.

## Kontrak server

server/index.mjs mendaftarkan registerSnakesRoutes dan konfigurasi TURN. Semua jalur relatif terhadap /api/games/snakes/. JSON memakai nama kolom asli.

| Metode dan jalur | Isi |
|---|---|
| POST rooms | name, capacity, token |
| POST match | Sama, mencari ruang publik kapasitas sama |
| POST rooms/{code}/join | name, token, capacity. Kode heksadesimal kapital 10 karakter |
| GET rooms/{code} | Snapshot dengan revisi, status, seat, hostSeat, anggota, game, deadline, serverTime, expiresAt dan reason |
| POST rooms/{code}/actions | actionId UUID, revision dan action berupa ready, start, roll, leave atau rematch. Tambahkan boolean ready hanya saat ready |
| GET rooms/{code}/social?after=N | events, cursor, voices, rtc dan serverTime |
| POST rooms/{code}/social | eventId UUID dan kind berupa emote, voice atau signal beserta bidang terkait |

Token dibuat lokal dari 24 byte acak kriptografis menjadi 48 digit heksadesimal. Header Authorization Bearer. Tidak ada login situs, cookie, CORS browser, WebView, salinan token atau akses basis data produksi. Flutter Secure Storage menyimpan origin, kode dan token setelah masuk berhasil. HTTPS sistem dengan verifikasi sertifikat, tanpa pengalihan. Respons dibatasi 1 MiB dan kesalahan ditampilkan tanpa isi mentah.

## Sesi

Ruang 6 jam. WebSocket mengirim perubahan papan dan emote. Sinkronisasi HTTPS tiap 9 detik saat tersambung, 850 ms saat WebSocket tidak tersedia, dan 2 detik saat koneksi gagal. Batas waktu jaringan 8 detik, sosial 7 detik. Ulangi sekali untuk gangguan transport atau 5xx dengan ID dan isi yang sama. Abaikan pembacaan yang disusul aksi dan revisi lebih lama. Setelah terputus, aktif kembali atau revisi terlewat gunakan snapshot tanpa memutar suara lama. Keluar menghapus sesi, sedangkan kembali ke menu menghentikan polling dan sesi dapat diakses lagi melalui Main Online.

Dua hingga empat pemain harus siap. Hanya host bisa mulai atau mengulang setelah selesai. Rematch kembali ke lobi dan menghapus status siap. Aplikasi Android yang aktif mengirim aksi roll untuk kursi sendiri setelah hitung mundur 30 detik berakhir. Saat menerima animasi, hitungan baru dimulai setelah animasi berakhir. Saat menyambung kembali, aplikasi memakai sisa waktu server. Hasil dadu tetap ditentukan server. Perangkat lawan tidak bisa melempar untuk kursi lain. Server Marendal tetap melewati giliran tanpa dadu jika tidak menerima aksi dalam 60 detik, misalnya ketika pemain terputus, memakai klien lama atau aplikasi ditutup. Agar lemparan otomatis tetap terjadi tanpa perangkat aktif, diperlukan perubahan backend dengan persetujuan terpisah. Anggota yang keluar dilewati. Host dapat berpindah.

## Emote dan suara

Delapan emote, jeda server 700 ms. Kanal sosial terpisah dari revisi langkah. Obrolan suara khusus Room Teman. Tidak ada isian usia. Pengaturan izin obrolan menggunakan kunci layar Android, lalu disimpan di perangkat. Menonaktifkan izin ini menghentikan sesi suara yang aktif. Pengguna menekan tombol suara dan menyetujui dialog sebelum izin mikrofon sistem. WebRTC audio saja, penawaran dari kursi lebih kecil, SDP setelah pengumpulan ICE, kredensial relay sementara dari backend. Heartbeat 5 detik, sewa 16 detik, sinyal 45 detik. Tersedia bisukan mikrofon, bisukan lawan dan tinggalkan suara. Tidak ada penyimpanan percakapan. Saat obrolan aktif, musik memakai gain 0,065 dan efek 0,22. Saat uji perangkat periksa izin ditolak dan dicabut, panggilan masuk, jeda, pergantian Wi-Fi/seluler dan relay TURN.

Fixture tool/reference.mjs memuat modul asli dalam proses Node lokal dengan SQLite dalam memori. Hanya runner tes yang memanggilnya. Tes ini melewati lapisan HTTP, TLS dan media Android. Tidak ada perubahan backend yang diminta saat audit ini. Perlu persetujuan terpisah untuk setiap perubahan backend.
