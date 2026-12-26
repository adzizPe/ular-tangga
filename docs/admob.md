# Iklan dan privasi

Target umum semua umur. Sebelum memakai nama sendiri atau suara online, pemain dapat memasukkan usia melalui layar netral. Kelompok usia disimpan lokal, angka usia tidak dikirim. Tombol usia di Pengaturan telah dihapus. Mulai 8.0.2, pemeriksaan usia dapat diakses tanpa koneksi ke server permainan. Saat kategori belum tersimpan, menu menampilkan pertanyaan setelah absensi. Lewati menyimpan pilihan terbatas di perangkat. Menutup panel tanpa memilih membuat usia tetap tidak diketahui. Tanpa jawaban atau di bawah 18 tahun tidak ada permintaan iklan dan mikrofon tidak tersedia. Permainan lokal tetap bisa digunakan. Ambang 18 adalah keputusan implementasi konservatif. Tinjau ulang alur usia pada perangkat bersama, klasifikasi konten, persetujuan, deklarasi data dan perlindungan fitur sosial sebelum distribusi.

Untuk dewasa, minta pembaruan UMP saat membuka menu pertama, tampilkan formulir bila diperlukan dan periksa canRequestAds sebelum inisialisasi. Pilihan privasi tersedia dari Pengaturan saat diwajibkan UMP. Iklan diminta nonpersonalisasi dengan batas rating G. Siapkan pesan privasi untuk aplikasi yang benar di AdMob. Perlu uji pada perangkat dan wilayah yang relevan.

Pada AAB uji 8.0.2, ID aplikasi studio dipakai untuk mengambil pengaturan UMP. Banner dan interstisial memakai unit uji resmi Google. Debug dan profil memakai ID aplikasi contoh. Izin AD_ID dan mikrofon dikeluarkan dari manifest AAB pengujian. Banner adaptif hanya berada di SafeArea bawah menu dengan jarak terpisah dan dilepas saat navigasi atau membuka dialog. Iklan layar penuh hanya setelah hasil pertandingan lokal terlihat dan pemain memilih Main Lagi atau Menu Utama. Tidak ada interstitial online. Minimal dua aksi pemain dan 15 detik setelah penutupan terakhir. Tidak ada pemicu timer. Muatan kedaluwarsa, gagal atau terlambat tidak memblokir navigasi. Ketersediaan iklan belum diuji dengan SDK Android nyata.

App ID, banner dan interstitial yang diberikan pemilik sudah diisi di android/release.properties lokal yang diabaikan Git. Pemeriksaan format dan kesamaan penerbit lulus. Debug dan QA tidak boleh meminta iklan live. Jangan klik iklan live. Verifikasi pemilik dan keterkaitan semua unit di konsol sebelum menyetel unitsVerified.

## Produksi 8.0.3 (3)

Untuk permainan lokal, profil produksi menggabungkan manifest `src/offline` dengan manifest utama. Izin AD_ID aktif dan RECORD_AUDIO dihapus. ID aplikasi dan dua ID unit diperoleh dari properti lokal. Pemeriksaan akun, audiens dan pesan privasi dikonfirmasi pemilik pada 26 Desember 2026. Verifikasi distribusi Google dan penerimaan iklan di perangkat nyata masih terpisah.

- Pengujian memakai unit contoh atau perangkat yang sudah didaftarkan di AdMob. Jangan meminta atau berinteraksi dengan iklan asli untuk tes.
- Jika banner tidak tampil, cek koneksi, kategori usia yang tersimpan, ketersediaan persetujuan, status aplikasi di AdMob serta Pusat kebijakan. Saat penayangan dibatasi atau tidak ada inventaris, permainan tetap berfungsi.
- File publik untuk situs pengembang adalah `app-ads.txt`, `kebijakan-privasi.html`, `ikon.png`, `gambar-fitur.png`, dan `situs-studio.html` yang dipasang sebagai `index.html`. Gunakan paket Situs-AdMob. Jangan terbitkan folder proyek atau berkas signing.
- Ikuti [panduan verifikasi](https://support.google.com/admob/answer/14538460?hl=id) dan [peninjauan kesiapan aplikasi](https://support.google.com/admob/answer/10564477?hl=id) setelah publikasi oleh pemilik.

## Rujukan resmi yang diperiksa

- [Integrasi Flutter](https://developers.google.com/admob/flutter/quick-start) dan [ID contoh Android](https://developers.google.com/admob/android/quick-start).
- [Iklan uji](https://developers.google.com/admob/flutter/test-ads), [banner adaptif](https://developers.google.com/admob/flutter/banner) dan [penempatan banner](https://support.google.com/admob/answer/6275345).
- [Interstitial](https://developers.google.com/admob/flutter/interstitial) dan [pembatasan penempatan](https://support.google.com/admob/answer/6201362).
- [UMP](https://developers.google.com/admob/flutter/privacy), [pengaturan audiens](https://developers.google.com/admob/flutter/targeting) dan [Google Play Families](https://support.google.com/googleplay/android-developer/answer/9893335).
