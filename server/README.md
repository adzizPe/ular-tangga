# Arena Ular Tangga 9.0.3

Paket untuk administrator VPS 129.226.88.24. Konfigurasi disiapkan secara lokal. Belum ada perubahan pada VPS.

## Pembaruan dari Arena 9.0.0

Di PowerShell laptop, jalankan `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tool\update_suara.ps1` ketika tidak ada pertandingan aktif. Gunakan sandi hanya melalui SSH atau sudo. Opsi `-PeriksaSaja` menyiapkan skrip tanpa mengunggahnya. Skrip memeriksa kecocokan dua modul lama, menyimpannya di direktori cadangan pada VPS, memperbarui modul dan memulai ulang layanan rimba. Jika pemeriksaan lokal gagal, skrip memulihkan modul lama. SQLite, Nginx, kunci TURN dan layanan lain tidak diubah. Pastikan endpoint health menampilkan `publicVoice` dan `turn` bernilai benar sebelum mendistribusikan pembaruan. Uji dengan dua HP yang memakai jaringan berbeda.

## Cara pemain masuk

Aplikasi memeriksa `https://rimba.129-226-88-24.sslip.io/api/games/snakes/health` dengan batas dua detik. Domain bawaan tersebut mengarah ke 129.226.88.24. Setelah HTTPS dan layanan aktif, tutup lalu buka Main Online. Pemain tidak perlu mengisi alamat. Untuk mengganti host pada build berikutnya, gunakan `--dart-define=RIMBA_ORIGIN=https://arena.domainstudio.id` saat membangun AAB, siapkan DNS, TLS dan nama virtual host yang sama. Gunakan domain milik studio untuk jangka panjang.

- **Cari Lawan** memasangkan dua pemain secara otomatis. **Tim 2 vs 2** menunggu empat pemain. Keduanya gratis tanpa kode dan tanpa Room Card. Obrolan suara opsional tersedia melalui TURN. Tidak ada bot pengisi antrean.
- **Buat Room** memakai satu Room Card milik tuan rumah ketika permainan dimulai. Tamu memilih Join Room dan mengisi kode delapan digit serta sandi 1–4 digit. Tuan rumah boleh keluar dari lobi tanpa biaya. Semua pemain harus terhubung ke layanan yang sama. Selama Arena belum aktif, room teman masih memakai layanan Cloudflare lama. Sesi lama yang tersimpan tetap mengikuti server asal sampai ditinggalkan.
- **Turnamen** memakai sistem gugur 8, 16 atau 32 peserta. Satu kesempatan setiap pekan mulai Senin 00.00 WIB. Tetap di antrean sampai penuh. Setelah menang, buka Turnamen dan tekan Daftar / Lanjutkan. Pemain baru yang terputus diberi dua menit untuk tersambung lagi setelah pertandingan dimulai. Jika lawan keluar saat laga, periksa status bagan di Rank. Juara mendapat 100 koin dan bingkai. Poin musim dari server diperbarui saat membuka Rank dan setelah kemenangan normal.
- Nama samaran dan peringkat ditautkan ke akun anonim dengan kredensial acak di penyimpanan aman Android. Tidak ada email atau sandi login. Belum ada pemulihan akun lintas perangkat. EXP, saldo, kosmetik, hadiah, validasi Room Card dan progres bab ada di perangkat. Data ini dapat hilang saat data aplikasi dihapus. Untuk kompetisi berhadiah bernilai nyata, pindahkan ekonomi dan pemeriksaan hak milik ke server terlebih dahulu.
- Pertandingan memakai server untuk dadu, giliran, batas waktu, poin dan hasil. Socket.IO memakai WebSocket terenkripsi untuk pembaruan dan aksi. HTTPS menjadi jalur pemulihan. SQLite menyimpan data di satu proses Node, jangan menjalankan beberapa replika.

## Tahap pemasangan nanti

Contoh ini untuk Debian atau Ubuntu dengan systemd, Nginx dan Node.js 22.13 atau lebih baru yang memiliki modul node:sqlite. Pastikan `/usr/bin/node` mengacu ke versi yang benar. Gunakan satu direktori baru dan jangan menimpa konfigurasi layanan lain. Paket ZIP memuat folder server dan cloudflare/game.mjs yang harus tetap berdampingan.

1. Siapkan akses administrator, cadangkan konfigurasi yang sudah ada, periksa pemilik port 80, 443, 3079 dan 3478. Jangan menjalankan coturn bawaan dan rimba-turn pada port yang sama. Jika sudah ada TURN, gunakan instance yang ada dan samakan secret pada konfigurasi Arena. Jika di VPS sudah ada reverse proxy lain, gunakan aturan proxy ekuivalen di sana.
2. Izinkan 80 dan 443 TCP di firewall penyedia serta sistem operasi. Untuk suara, izinkan 3478 TCP dan UDP serta 49160–49259 UDP dua arah untuk relai media. Port 3079 hanya dipakai pada loopback. Pertahankan port SSH yang sudah ada.
3. Pasang dependensi dan ekstrak berkas pada direktori baru. Perintah berikut mengasumsikan Node dan npm sudah tersedia. Jika pemasangan coturn baru otomatis menyalakan unit bawaan, nonaktifkan hanya unit baru yang masih kosong tersebut sebelum memakai rimba-turn.

```sh
sudo apt-get update
sudo apt-get install nginx certbot python3-certbot-nginx coturn unzip openssl
/usr/bin/node --version
/usr/bin/node -e "require('node:sqlite')"
sudo useradd --system --home-dir /var/lib/rimba --shell /usr/sbin/nologin rimba
sudo mkdir -p /opt/azurium
sudo unzip -n Arena-Rimba-9.0.3.zip -d /opt/azurium
cd /opt/azurium/server
sudo npm ci --ignore-scripts
npm test
sudo npm prune --omit=dev --ignore-scripts
ip -4 -o address show scope global
```

4. Gunakan alamat IPv4 lokal yang terpasang di antarmuka VPS. Bila IP publik berada di belakang NAT, pilih IP privat antarmuka yang dipetakan satu banding satu ke 129.226.88.24. Pastikan rentang UDP di atas dipetakan tanpa perubahan nomor port. Script membuat secret di mesin server sekali saja. Jangan unggah berkas rahasia ke Git atau mengirimkannya ke chat.

```sh
read -r -p "IPv4 antarmuka VPS " IP_LOKAL
sudo bash setup-turn.sh "$IP_LOKAL"
sudo install -m 0644 rimba.service rimba-turn.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now rimba-turn rimba
sudo systemctl status rimba rimba-turn
curl -fsS http://127.0.0.1:3079/api/games/snakes/health
```

5. Aktifkan host Nginx terpisah. Pastikan nama ini belum dipakai. Jalankan Certbot pada host yang sudah memiliki DNS sesuai. Jika sertifikat untuk domain bersama tidak tersedia, gunakan subdomain milik studio dan build ulang dengan origin baru. Jangan mematikan validasi TLS.

```sh
sudo install -m 0644 rimba.nginx /etc/nginx/sites-available/rimba
sudo ln -s /etc/nginx/sites-available/rimba /etc/nginx/sites-enabled/rimba
sudo nginx -t && sudo systemctl reload nginx
sudo certbot --nginx --redirect -d rimba.129-226-88-24.sslip.io
sudo certbot renew --dry-run
curl -fsS https://rimba.129-226-88-24.sslip.io/api/games/snakes/health
```

Respons yang diharapkan ialah `{"arena":9,"turn":true,"publicVoice":true}`. Nilai turn menunjukkan adanya konfigurasi kredensial. Uji suara di HP tetap diperlukan.

## Pemeriksaan penerimaan

- Gunakan dua instalasi berbeda. Tekan Cari Lawan, uji lempar manual, lempar otomatis, sambungkan kembali saat berpindah jaringan dan periksa hasil di Rank. Periksa Tim dengan empat perangkat.
- Uji Buat Room dan Join Room privat, lalu aktifkan izin suara lewat kunci layar Android dengan pendampingan orang tua untuk pemain anak. Setiap peserta memilih Gabung suara dan memberikan izin mikrofon. Coba Wi-Fi berbeda dan data seluler. Setiap peserta harus mendengar semua peserta aktif lain. Uji mikrofon, pengeras suara, Bluetooth, latar belakang dan keluar room. Pastikan mikrofon berhenti saat meninggalkan layar.
- Jika audio gagal, periksa status kedua layanan, kesesuaian jam, pemetaan IP publik NAT, rentang UDP, izin Android, volume panggilan, mode bisu dan headset. Jangan menyebarkan log SDP, token, kunci atau sandi. Gunakan `sudo journalctl -u rimba -u rimba-turn --since '10 min ago'` secara lokal.
- Cadangkan SQLite secara konsisten melalui SQLite backup API. Data persisten ada di /var/lib/rimba. Untuk pengembalian versi, pertahankan database dan secret, hentikan unit rimba dan pulihkan berkas server sebelumnya. Matikan situs rimba saja jika perlu mengembalikan trafik baru ke room Cloudflare.
- Uji kapasitas dan konsumsi bandwidth TURN sebelum membuka arena ke publik. Batasi proses dan koneksi di proxy sesuai kapasitas VPS. Jangan gunakan hasil pengujian lokal sebagai angka latensi internet.
