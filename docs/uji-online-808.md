# Room dan suara 8.0.8

Worker pengujian Cloudflare versi 82339c86-eb90-40df-9494-2a70787a4252. Enam tes server lulus setelah penerapan. Tes pertama saat transisi sempat menerima nama bawaan. Pengujian ulang memakai room baru dan memeriksa nama setelah mulai.

- Pembuat harus memiliki satu kartu saat membuat room. Dompet lokal memotong satu kartu setelah status permainan pertama diterima. Sesi lama yang sudah dibayar tidak dikenakan biaya kedua. Rematch dalam room yang sama tidak memotong lagi.
- Keluar ruang dari lobi sebagai pembuat menutup room bagi seluruh tamu. Menutup panel saja dapat menyisakan sesi yang bisa dilanjutkan.
- Nama samaran tampil di lobi dan papan. Gunakan nama tanpa identitas pribadi. Ikon mata hanya tampil untuk pembuat pada perangkat yang menyimpan sesi 8.0.8. Sandi room lama tidak dapat diambil dari server.
- WebSocket tetap aktif. Dadu standar 1,9 detik, langkah pion 360 ms. Server menyesuaikan tenggat dengan animasi.
- Pengujian suara memakai pesan simulasi untuk kedua arah. Server mengirim pemberitahuan WebSocket tanpa isi SDP. Hanya peserta tujuan yang dapat membaca tawaran dan jawaban melalui HTTPS.

## Uji suara di HP

Gunakan dua HP dengan versi terbaru dan dua pemain dewasa. Pilih Gabung suara di kedua perangkat, setujui izin mikrofon, lalu periksa suara bergantian, bisukan, aktifkan kembali, dan keluar suara. Ulangi dengan jaringan berbeda. Jangan mengirim sandi, token, atau rekaman suara. Jika hanya satu kombinasi jaringan yang gagal, catat operator dan jenis koneksi. Relay TURN belum aktif.
