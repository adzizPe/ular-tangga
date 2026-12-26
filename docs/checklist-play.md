# Ular Tangga 8.0.3 (3) • 26 Desember 2026

- [x] Pemilik mengonfirmasi izin komersial seluruh aset, tiga ID dan pengaturan privasi semua umur.
- [x] Rilis produksi dengan permainan lokal, izin AD_ID, tanpa izin mikrofon. Banner di menu dan interstisial pada transisi hasil lokal dibatasi untuk dewasa setelah pemeriksaan UMP.
- [x] Pemeriksaan 74 aset, 37 tes, analisis Flutter, verifikasi Gradle dan [validasi AAB produksi](verifikasi-aab-produksi.txt) lulus. Verifikasi tidak mengirim permintaan iklan asli.
- [x] Paket situs statis dan materi Play Store disusun dengan `python tool/package_store.py`.
- [ ] Publikasi situs dan kebijakan, verifikasi app-ads.txt dan persetujuan AdMob. Tinjau deklarasi Play untuk izin ID iklan dan Keamanan Data. Uji perangkat terdaftar sebelum distribusi produksi.
- [ ] Tinjau peringatan NDK dan kompatibilitas perangkat. Pengujian di HP fisik masih diperlukan.

# Ular Tangga 8.0.2 (2) • 26 Desember 2026

- [x] Gunakan ikon listing untuk launcher dan tema pembuka Android. Beri waktu minimal enam detik pada splash Flutter, bersamaan dengan persiapan papan.
- [x] Rapikan kontrol menu. Tampilkan pop-up Main Online dengan akses dua mode lokal. Pindahkan informasi privasi dan lisensi ke Bantuan. Tampilkan nama studio sebagai teks biasa.
- [x] Sesuaikan gain suara klik menu dengan BGM. Pertahankan indikator hari pada absensi dan hapus centang pada tombol kembali.
- [x] Pindahkan pemeriksaan usia ke menu setelah absensi. Gunakan ID aplikasi studio untuk UMP dan kedua unit contoh Google untuk pengujian. Tetap blokir iklan untuk anak dan usia tidak diketahui.
- [x] Lulus 37 tes lokal termasuk pemeriksaan UMP dan analisis Flutter. Uji dialog wajib dengan hasil Play tiruan. Tinjau gambar perubahan di [galeri](preview-8.0.2/index.html).
- [x] Verifikasi bundle 8.0.2 kode 2 dengan bundletool, sertifikat upload yang sama dan dua unit iklan contoh. Lihat [laporan AAB](verifikasi-aab.txt).
- [ ] Ukur waktu buka, suara, tampilan ikon adaptif dan banner di HP fisik. Uji consent, jeda iklan dan pembaruan kode 1 ke kode 2 melalui Google Play pada kedua jalur.

## Riwayat Ular Tangga 8.0.1 (1) • 25 Desember 2026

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
