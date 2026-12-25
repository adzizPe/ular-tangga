"""Susun tangkapan Flutter menjadi satu PDF luring. Lihat docs/testing.md."""

from collections import Counter
from pathlib import Path

from reportlab import rl_config
from reportlab.lib.colors import HexColor
from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen.canvas import Canvas


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "docs/pratinjau"
OLD = ROOT / ".work/awal"
NEW = ROOT / ".work/shots"
SECTIONS = [(1, "Pemain"), (6, "Giliran"), (15, "Menu"), (25, "Online"), (28, "Layar"), (34, "Absensi")]


def compare(name, before, after):
    return [(OLD / f"{name}.png", f"Sebelum   /   {before}"),
            (NEW / f"{name}.png", f"Sekarang   /   {after}")]


def group(*items):
    return [(NEW / f"{name}.png", label) for name, label in items]


PAIRS = [
    ("empat", "Empat pemain di rimba", "Emote hanya tersedia di kartu pemain. Ketuk karakter untuk memilih reaksi dan balon emas untuk melempar."),
    ("tiga", "Tiga pemain", "Pemain kedua di atas. Pemain pertama dan ketiga berbagi baris di bawah papan."),
    ("dua", "Dua pemain", "Serigala biru tetap di bawah dan rubah merah di atas."),
    ("komputer", "Lawan komputer", "Komputer melempar sendiri saat gilirannya. Pemain memegang kartu di bawah."),
    ("jumlah", "Pilih jumlah pemain", "Pilih dua, tiga atau empat orang untuk bermain pada satu HP."),
    ("dadu", "Dari kartu ke tengah papan", "Dadu bergerak dari kartu yang melempar. Hasil berhenti di tengah dengan sisi angka menghadap ke atas."),
    ("bonus", "Satu kesempatan lagi", "Angka enam memberi kesempatan lagi. Hitungan kembali ke 30 detik setelah gerakan berakhir."),
    ("menang-empat", "Piala juara", "Piala berada di tengah panel. Konfeti transparan berulang di belakang piala, dalam batas panel."),
    ("menang", "Menang berdua", "Karakter pemenang tampil di kaki piala ketika langkah terakhir berhenti tepat di petak 100."),
    ("giliran-1", "Giliran serigala", "Hitung mundur terlihat di kartu aktif. Dadu dilempar otomatis jika 30 detik berlalu tanpa ketukan."),
    ("giliran-2", "Giliran rubah", "Pemain 2 berada di kiri atas. Semua karakter tetap memiliki petak masing-masing."),
    ("giliran-3", "Giliran harimau", "Kartu kanan atas aktif. Beberapa karakter boleh berbagi petak dengan aman."),
    ("giliran-4", "Giliran buaya", "Kartu kanan bawah aktif. Jika tidak menang atau mendapat bonus, giliran kembali ke pemain pertama."),
    ("menu", "Menu utama", "Kalender di kiri atas menunjukkan jumlah hari hadir. Ketuk untuk membuka kembali pop-up absensi."),
    ("pengaturan", "Pengaturan", "Ketuk nama studio di tengah untuk membuka lisensi. Pemeriksaan usia tetap tersedia saat masuk online."),
    ("bantuan", "Cara bermain", "Panel muncul tanpa menunggu animasi transisi. Keterangan gerak menunjukkan karakter baru."),
    ("lanjutkan", "Lanjutkan permainan", "Progres pertandingan lokal tersimpan di perangkat."),
    ("pengaturan-main", "Pengaturan permainan", "Musik otomatis mengecil saat pertandingan dimulai. Volume efek meningkat."),
    ("reset", "Konfirmasi reset", "Pemain dapat membatalkan sebelum semua karakter kembali ke awal."),
    ("emote", "Pilihan emote", "Buka pilihan dari foto pemain untuk mengirim reaksi atas nama pemain tersebut."),
    ("usia", "Usia pemain", "Pengaturan kelompok usia tersedia sebelum masuk ke permainan online."),
    ("tanpa-server", "Tanpa server", "Jika alamat server belum diatur, pemain dapat kembali ke menu dan bermain lokal."),
    ("online", "Masuk ruang", "Simulasi lokal. Pilih nama dan jumlah pemain sebelum membuat ruang."),
    ("lobi", "Lobi penuh", "Simulasi lokal dengan empat pemain. Nama dan kode ruang adalah contoh."),
    ("online-empat", "Giliran online", "Simulasi lokal dari sisi Ayu. Kartu sendiri di kiri bawah dan waktu giliran ada di dalam balon."),
    ("papan-320", "HP kecil", "Ukuran 320 × 568 dengan skala teks 1,7 kali. Nama dan posisi pemain berada di baris yang sama."),
    ("papan-412", "HP tinggi", "Papan tetap di tengah dengan tambahan ruang untuk empat kartu."),
    ("papan-768", "Tablet tegak", "Kartu melebar dan tombol lempar tetap berada di dalam kartu."),
    ("papan-844", "HP mendatar", "Empat kartu mengapit papan. Menu dan pengaturan di kiri. Ketuk karakter untuk mengirim emote."),
    ("papan-568", "Layar pendek", "Setiap kartu menyediakan akses emote lewat karakter pemain."),
    ("papan-1366", "Tablet mendatar", "Ukuran papan mengikuti tinggi layar yang tersedia."),
]
PAGES = [(title, desc, compare(key, "Versi sebelumnya", "Rimba")) for key, title, desc in PAIRS]
PAGES.insert(7, ("Dadu dan reaksi", "Angka enam terlihat dari atas. Emote Pemain 4 muncul di dekat kartunya sendiri.",
                 group(("enam", "Dadu berhenti"), ("reaksi", "Reaksi Pemain 4"))))
PAGES.insert(15, ("Dari layar awal ke Google Play", "Contoh panel wajib ketika Google Play menawarkan versi baru. Status pembaruan ini disimulasikan.",
                  group(("splash", "Memuat aset"), ("update", "Pembaruan wajib"))))


PAGES.extend([
    ("Absensi harian", "Satu kehadiran per tanggal di perangkat. Hari yang terlewat tidak menghapus progres.",
     group(("absen-1", "Hari pertama"), ("absen-8", "Pekan kedua"))),
    ("Hadiah hari ke-14", "Lencana emas Penjaga Rimba terbuka otomatis. Ketuk kalender di kiri atas untuk melihat progres.",
     group(("absen-14", "Empat belas hari hadir"), ("lencana", "Lencana di menu"))),
])


def render(pdf, number, title, description, items):
    images = [(path, caption, *ImageReader(str(path)).getSize())
              for path, caption in items]
    stacked = images[0][2] > images[0][3]
    if stacked:
        sizes = [(714, 714 * h / w) for _, _, w, h in images]
    else:
        sizes = [(650 * w / h, 650) for _, _, w, h in images]
    width = 72 + (714 if stacked else sum(w for w, _ in sizes) + 26 * (len(items) - 1))
    height = 184 + (sum(h for _, h in sizes) + 58 if stacked else 650)
    pdf.setPageSize((width, height))
    pdf.bookmarkPage(str(number))
    pdf.addOutlineEntry(f"{number:02}   {title}", str(number))
    pdf.setFillColor(HexColor("#082D27"))
    pdf.rect(0, 0, width, height, fill=1, stroke=0)
    gold, ivory, mint = "#F7CA72", "#FFF3D6", "#BBDCCD"

    def text(x, y, value, font, size, color, limit):
        assert pdfmetrics.stringWidth(value, font, size) <= limit, value
        pdf.setFont(font, size)
        pdf.setFillColor(HexColor(color))
        pdf.drawString(x, y, value)

    text(36, height - 34, "ULAR TANGGA    /    8.0.1", "Barlow", 15, gold, 200)
    active = max(page for page, _ in SECTIONS if page <= number)
    x = width - 36
    for page, name in reversed(SECTIONS):
        size = pdfmetrics.stringWidth(name, "Helvetica-Bold", 11)
        x -= size + 20
        if page == active:
            pdf.setFillColor(HexColor(gold))
            pdf.roundRect(x, height - 40, size + 20, 22, 10, fill=1, stroke=0)
        text(x + 10, height - 33, name, "Helvetica-Bold", 11,
             "#082D27" if page == active else mint, size + 1)
        pdf.linkRect(name, str(page), (x, height - 40, x + size + 20, height - 18))
    text(36, height - 81, title, "Cormorant", 38, ivory, width - 72)
    text(36, height - 104, description, "Helvetica", 12, mint, width - 72)
    x, y = 36, height - 143
    for (path, caption, iw, ih), (w, h) in zip(images, sizes):
        resolution = f"{iw} × {ih}"
        space = pdfmetrics.stringWidth(resolution, "Helvetica", 11)
        text(x, y + 10, caption, "Barlow", 17, mint if path.parent == OLD else gold,
             w - space - 8)
        text(x + w - space, y + 10, resolution, "Helvetica", 11, mint, space + 1)
        pdf.drawImage(str(path), x, y - h, width=w, height=h)
        if stacked:
            y -= h + 58
        else:
            x += w + 26
    text(36, 16, "Azurium Digital Studio    /    Pratinjau Flutter", "Helvetica", 11, mint, 280)
    text(width - 84, 15, f"{number:02}  /  {len(PAGES)}", "Barlow", 14, gold, 48)
    pdf.showPage()


def main():
    expected = Counter(path for folder in [OLD, NEW] for path in folder.glob("*.png"))
    listed = Counter(path for _, _, items in PAGES for path, _ in items)
    if expected != listed:
        raise SystemExit(f"Cek daftar pratinjau. Belum terdaftar {expected - listed}. Kurang {listed - expected}.")
    for name, file in [("Barlow", "barlow-condensed-bold"), ("Cormorant", "cormorant-garamond-bold")]:
        pdfmetrics.registerFont(TTFont(name, str(ROOT / f"assets/fonts/{file}.ttf")))
    rl_config.useA85 = 0
    output = OUTPUT / "Rimba-Baru.pdf"
    pdf = Canvas(str(output), pageCompression=1, invariant=1)
    pdf.setTitle("Ular Tangga | Perbandingan dan pratinjau permainan")
    pdf.setAuthor("Azurium Digital Studio")
    for number, page in enumerate(PAGES, 1):
        render(pdf, number, *page)
    pdf.save()
    print(f"{output}   {len(PAGES)} halaman, {len(listed)} gambar")


if __name__ == "__main__":
    main()
