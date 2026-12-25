# Ular Tangga 8.0.1 (1) • 25 Desember 2026

- [x] Audit identitas, konfigurasi dan 74 berkas aset terhadap SHA-256.
- [x] Pisahkan profil pengujian lokal dari produksi. Terapkan izin pengujian yang telah dikonfirmasi dan kunci upload khusus.
- [x] Hilangkan jeda boot 950 ms. Prioritaskan menu, muat tekstur papan sekali, dekode karakter pada 384 piksel dan pakai ulang matriks dadu. Navigasi tidak menunggu penyimpanan lokal.
- [x] Tambahkan informasi privasi dalam pengaturan dan halaman HTML yang dapat diterbitkan terpisah.
- [x] Jalankan flutter analyze tanpa temuan, 33 tes aplikasi dan 3 tes render. Tidak ada perangkat yang terhubung melalui adb.
- [x] Bangun satu AAB rilis QA. Periksa bundletool, identitas, izin, unit iklan di DEX, sertifikat, SHA-256 dan alignment ELF. Lihat verifikasi-aab.txt. Verifikasi ulang dengan python tool/verify_testing.py menggunakan bundletool 1.18.1 di .work/bundletool.jar.
- [x] Periksa dimensi 10 PNG, dua aliran MP4, panjang deskripsi dan catatan, isi ZIP serta HTML di layar 360 dan 1280 piksel.
- [ ] Uji di Android fisik. Bandingkan median dan persentil 95 waktu buka dingin, buka Bantuan, ketuk Lempar, langkah keenam dan perayaan kemenangan. Gunakan perangkat yang sama dan ukur dalam mode profil atau rilis. Uji suara serta pemulihan saat aplikasi kembali aktif.
- [ ] Sebelum versi berikutnya, selaraskan NDK proyek dengan permintaan plugin jni dan integration_test (28.2.13676358). Paket ini berhasil dibangun dengan 27.0.12077973 yang tersedia di mesin.
- [ ] Pemilik perlu mencadangkan kunci, menyetujui kebijakan, menyediakan URL publik, melengkapi deklarasi Play dan mengaktifkan jalur pengujian. Verifikasi notifikasi pembaruan ketika kode berikutnya tersedia. Jangan mengaktifkan iklan asli pada QA.
