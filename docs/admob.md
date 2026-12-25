# Iklan dan privasi

Target umum semua umur. Sebelum memakai nama sendiri atau suara online, pemain dapat memasukkan usia melalui layar netral. Kelompok usia disimpan lokal, angka usia tidak dikirim. Tombol usia di Pengaturan telah dihapus. Pemeriksaan usia tetap muncul sebelum masuk online pertama kali. Tanpa jawaban atau di bawah 18 tahun tidak ada permintaan iklan dan mikrofon tidak tersedia. Permainan lokal tetap bisa digunakan. Ambang 18 adalah keputusan implementasi konservatif. Tinjau ulang alur usia pada perangkat bersama, klasifikasi konten, persetujuan, deklarasi data dan perlindungan fitur sosial sebelum distribusi.

Untuk dewasa, minta pembaruan UMP saat membuka menu pertama, tampilkan formulir bila diperlukan dan periksa canRequestAds sebelum inisialisasi. Pilihan privasi tersedia dari Pengaturan saat diwajibkan UMP. Iklan diminta nonpersonalisasi dengan batas rating G. Siapkan pesan privasi untuk aplikasi yang benar di AdMob. Perlu uji pada perangkat dan wilayah yang relevan.

Unit uji resmi Android untuk debug dan profil memakai penerbit contoh Google. Banner adaptif hanya berada di SafeArea bawah menu dengan jarak terpisah dan dilepas saat navigasi atau membuka dialog. Iklan layar penuh hanya setelah hasil pertandingan lokal terlihat dan pemain memilih Main Lagi atau Menu Utama. Tidak ada interstitial online. Minimal dua aksi pemain dan 15 detik setelah penutupan terakhir. Tidak ada pemicu timer. Muatan kedaluwarsa, gagal atau terlambat tidak memblokir navigasi. Ketersediaan iklan belum diuji dengan SDK Android nyata.

App ID, banner dan interstitial yang diberikan pemilik sudah diisi di android/release.properties lokal yang diabaikan Git. Pemeriksaan format dan kesamaan penerbit lulus. Debug dan QA tidak boleh meminta iklan live. Jangan klik iklan live. Verifikasi pemilik dan keterkaitan semua unit di konsol sebelum menyetel unitsVerified.

## Rujukan resmi yang diperiksa

- [Integrasi Flutter](https://developers.google.com/admob/flutter/quick-start) dan [ID contoh Android](https://developers.google.com/admob/android/quick-start).
- [Iklan uji](https://developers.google.com/admob/flutter/test-ads), [banner adaptif](https://developers.google.com/admob/flutter/banner) dan [penempatan banner](https://support.google.com/admob/answer/6275345).
- [Interstitial](https://developers.google.com/admob/flutter/interstitial) dan [pembatasan penempatan](https://support.google.com/admob/answer/6201362).
- [UMP](https://developers.google.com/admob/flutter/privacy), [pengaturan audiens](https://developers.google.com/admob/flutter/targeting) dan [Google Play Families](https://support.google.com/googleplay/android-developer/answer/9893335).
