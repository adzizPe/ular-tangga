# Ular Tangga 9.0.6 (15)

## Satu HP

Letakkan HP di tengah. Lihat posisi dari sisi Pemain 1 saat membuka permainan.

| Jumlah pemain | Sisi bawah | Sisi atas |
| --- | --- | --- |
| 2 | Pemain 1 | Pemain 2 |
| 3 | Pemain 1 dan 2 | Pemain 3 |
| 4 | Pemain 1 dan 2 | Pemain 3 dan 4 |

Kartu pemain tetap menghadap pemiliknya. Papan dan pion berputar bersama sejauh 180° setelah animasi langkah selesai jika giliran berpindah sisi. Putaran berlangsung 340 milidetik. Saat gerak ringan aktif, arah langsung berganti. Dadu dilempar dari tombol pemain. Panel pilihan dadu, kemampuan dan hasil kemenangan menghadap pemain terkait.

Papan tetap diam saat giliran berpindah ke teman di sisi yang sama atau saat mendapat giliran tambahan. Saat permainan dilanjutkan, papan langsung menghadap pemain yang mendapat giliran. Arah papan di Vs Komputer dan Main Online tetap seperti sebelumnya.

## Pemeriksaan di perangkat

- Coba lempar dari kedua sisi, termasuk saat waktu 30 detik habis. Periksa apakah dadu mendarat di tengah dan pion selesai naik tangga atau turun ular sebelum papan berputar.
- Dalam permainan empat orang, periksa bahwa papan hanya berputar pada perpindahan 2 ke 3 dan 4 ke 1 dalam urutan normal.
- Tutup permainan pada giliran pemain di atas, lalu lanjutkan. Coba reset dan pastikan papan kembali menghadap Pemain 1.
- Periksa keterbacaan kartu pemain dan arah layar kemenangan dari kedua sisi.

## Pratinjau lokal

Gunakan PowerShell dari direktori proyek. Pembuatan video membutuhkan FFmpeg.

```powershell
. .\tool\env.ps1
$env:SNAKES_SHOTS='1'
flutter test --no-pub test/widgets/app_test.dart --reporter expanded
Remove-Item Env:SNAKES_SHOTS
python -X utf8 tool/preview_rimba.py --meja
flutter test --no-pub tool/play_capture_test.dart --plain-name 'Video Satu HP berhadapan'
Copy-Item -LiteralPath .work/play/satu-hp.mp4 -Destination build/pratinjau-satu-hp-9.0.6.mp4
```

Video tanpa suara memakai hasil lemparan yang ditentukan untuk demonstrasi. Galeri HTML berisi 12 tampilan. Buka satu gambar lalu pilih **Putar 180°** untuk melihat sudut pandang dari seberang.
