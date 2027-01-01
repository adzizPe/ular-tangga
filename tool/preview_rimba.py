"""Kemasan HTML lokal dari render tes Flutter, tanpa permintaan jaringan."""
import base64
import html
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
version = next(line.split()[1].split("+")[0] for line in
               (root / "pubspec.yaml").read_text(encoding="utf8").splitlines()
               if line.startswith("version:"))
shots = root / ".work/shots"
reference = root / "docs/konsep-rimba-809"
out = root / f"play-store/pratinjau-{version}.html"
groups = [
    ("Menu & progres", [
        ("lama", "Menu 8.0.8", "Tampilan sebelum pembaruan."),
        ("menu", f"Menu {version}", "Profil dan saldo di atas. Rank dan Turnamen masih menyusul."),
        ("profil", "Profil pemain", "Ubah nama dan avatar. Menang memberi 60 EXP, kalah memberi 20 EXP."),
        ("spin", "Spin harian", "Satu putaran gratis setiap hari dan satu bonus opsional lewat video."),
        ("hasil", "Hasil putaran", "Contoh hasil acak pada perangkat uji."),
        ("harian", "Misi harian", "Bonus masuk otomatis setelah kelima misi selesai."),
        ("koleksi", "Koleksi", "Pasang kosmetik, pilih latar atau ganti dadu."),
        ("gabung-suara", "Gabung suara", "Tersedia di Room Teman setelah izin diberikan."),
    ]),
    ("Mode permainan", [
        ("mode", "Pilihan mode", "Ketuk Klasik di bawah jumlah pemain untuk mengganti aturan."),
        ("blitz", "Blitz", "Papan 6 × 6. Capai petak 36 untuk menang."),
        ("chaos", "Chaos", "Pion yang ditabrak mundur lima petak."),
        ("survival", "Survival", "Waspadai petak merah. Bahaya bertambah setiap delapan lemparan."),
        ("power", "Power Up", "Setiap karakter punya satu kemampuan per pertandingan."),
        ("twin", "Dadu Kembar", "Pilih satu dari dua hasil. Keduanya bisa menunjukkan angka yang sama."),
        ("team", "Tim 2 vs 2", "Satu rekan melewati garis finis, seluruh tim menang."),
    ]),
    ("Arena", [
        ("arena-publik", "Cari Lawan", "Gratis tanpa kode. Pilih Cari Lawan atau Tim 2 vs 2."),
        ("arena-teman", "Room Teman", "Buat atau gabung ke room dengan kode dan sandi."),
    ]),
]
# python tool/preview_rimba.py --pembaruan menghasilkan galeri uji terpisah.
voice = "--suara" in sys.argv
table = "--meja" in sys.argv
latest = "--pembaruan" in sys.argv or voice or table
spin = "--spin" in sys.argv
if latest:
    out = root / "build/pratinjau-pembaruan.html"
    out.parent.mkdir(exist_ok=True)
    groups = [
     ("Hadiah dan menu utama", [
      ("badge-hadiah", "Tanda hadiah", "Spin gratis, misi baru selesai, dan Room Card yang bisa diklaim di Pengaturan."),
      ("misi-dibaca", "Setelah membaca Misi", "Titik Misi hilang sampai ada misi lain yang selesai."),
      ("pengingat", "Pengingat harian", "Aktifkan atau matikan ajakan bermain sekitar pukul 18.00 waktu setempat."),
      ("absen-1", "Absensi harian", "Ringkasan kehadiran dan hadiah hari ke-14."),
      ("rimba-spin", "Spin harian", "Ikon koin, peti, serigala, dan tiket kembali menggunakan ilustrasi awal."),
      ("spin-berhenti", "Petak 5 koin", "Peti di bawah penunjuk merah berisi 5 koin."),
      ("rimba-hasil", "Selamat!", "Saldo bertambah dari 5 menjadi 10 koin."),
      ("spin-zonk-roda", "Petak zonk", "Dua petak merah bergambar wajah sedih."),
      ("spin-zonk", "Belum beruntung", "Putaran terpakai. Saldo, EXP, dan Koleksi tetap sama."),
      ("rimba-harian", "Misi harian", "Bonus satu Room Card masuk otomatis setelah kelima misi selesai."),
     ]),
     ("Main Online", [
      ("arena-publik", "Arena", "Temukan lawan secara otomatis atau bermain Tim 2 vs 2."),
      ("arena-teman", "Room Teman", "Buat room dengan kode atau gabung ke room teman."),
      ("online-empat", "Empat pemain", "Gunakan ikon rumah untuk melihat kode room dan pilihan keluar."),
      ("konfirmasi-room", "Konfirmasi keluar", "Jika satu pemain keluar saat bermain, pertandingan berhenti untuk semua pemain."),
     ]),
     ("Obrolan suara", [
      ("akses-obrolan", "Pilihan awal", "Atur akses untuk Room Teman atau semua mode online."),
      ("verifikasi-suara", "Verifikasi pengelola", "Tanggal lahir diperiksa di perangkat saat mengaktifkan atau memperluas akses."),
      ("mic-arena", "Suara di Arena", "Di Cari Lawan dan Tim 2 vs 2, lawan yang bergabung juga dapat mendengar suaramu."),
      ("gabung-suara", "Room Teman", "Setiap peserta memilih Gabung dan mengizinkan mikrofon."),
      ("mic-aktif", "Menunggu pemain lain", "Kuning saat menunggu. Hijau saat paket audio mengalir dua arah."),
      ("mic-bisu", "Mikrofon dan speaker dibisukan", "Suara pemain dan mikrofon bisa dimatikan secara terpisah."),
      ("kelola-suara", "Pengaturan", "Kelola obrolan suara tersedia setelah akses diaktifkan."),
      ("cabut-suara", "Nonaktifkan obrolan", "Jika izin dicabut saat berbicara, obrolan langsung terputus."),
     ]),
     ("Koleksi", [
      ("koleksi-dadu", "Dadu", "Periksa keenam sisi sebelum membeli."),
      ("koleksi-beli", "Konfirmasi pembelian", "Cek harga dan sisa koin sebelum membeli dan memakai item."),
      ("koleksi-Latar", "Latar", "Lihat tampilan setiap latar permainan."),
      ("koleksi-profil", "Profil", "Pilih bingkai atau gelar pemain."),
      ("koleksi-Efek", "Efek", "Pilih efek untuk dipakai dalam permainan."),
     ]),
     ("Pilihan mode lokal", [
      ("rimba-mode", "Mode Klasik", "Gunakan panah atau geser untuk mengganti mode."),
      ("pilih-blitz", "Mode Blitz", "Deskripsi ikut berubah saat kamu mengganti mode."),
      ("rimba-twin", "Dadu Kembar", "Contoh mode dengan dua dadu. Pilih satu hasil lemparan."),
      ("rimba-blitz", "Blitz", "Contoh mode dengan papan singkat berisi 36 petak."),
      ("rimba-power", "Power Up", "Contoh mode dengan satu kemampuan khusus untuk setiap karakter."),
     ]),
    ]

    seating = [("jumlah", "Satu HP", "Letakkan HP di tengah dan duduk di dua sisi yang berhadapan.")]
    for count in (2, 3, 4):
        for player in range(1, count + 1):
            side = "atas" if player > (1 if count == 2 else 2) else "bawah"
            seating.append((
                f"meja-{count}-p{player}", f"{count} pemain · Giliran Pemain {player}",
                f"Papan menghadap pemain di sisi {side} HP.",
            ))
    seating.extend([
        ("meja-bonus", "Dapat angka 6", "Pemain 2 mendapat giliran tambahan. Papan tetap menghadap ke atas."),
        ("menang-empat", "Pemenang", "Hasil pertandingan menghadap pemain yang menang."),
    ])
    groups.insert(0, ("Bermain berhadapan", seating))

if table:
    groups = groups[:1]
    out = root / f"build/pratinjau-satu-hp-{version}.html"
if voice:
    groups = [group for group in groups if group[0] == "Obrolan suara"]
    out = root / f"build/pratinjau-suara-{version}.html"
if spin:
    out = root / f"build/pratinjau-spin-{version}.html"
    out.parent.mkdir(exist_ok=True)
    groups = [
        ("Spin Harian", [
            ("rimba-spin", "Roda klasik", "Satu putaran gratis per hari. Saldo awal pada contoh ini 5 koin."),
            ("putaran-2", "Peti berisi 5 koin", "Penunjuk berhenti di petak 5 koin. Saldo menjadi 10 koin."),
            ("rimba-hasil", "Hadiah masuk", "Ikon peti dan jumlah koin sama dengan petak yang terpilih."),
        ]),
        ("Saat zonk", [
            ("putaran-1", "Petak merah", "Dua petak zonk menggunakan ikon wajah sedih yang sama."),
            ("spin-zonk", "Belum beruntung", "Saldo tetap 5 koin. Tidak ada suara kemenangan atau konfeti."),
        ]),
        ("Hadiah lainnya", [
            ("putaran-7", "1 koin", "Saldo menjadi 6 koin."),
            ("putaran-4", "2 koin", "Saldo menjadi 7 koin."),
            ("putaran-6", "10 koin", "Peti terbesar membuat saldo menjadi 15 koin."),
            ("putaran-3", "10 EXP", "Progres level di profil bertambah. Saldo koin tetap."),
            ("putaran-0", "1 Room Card", "Satu tiket ditambahkan untuk membuat Room Teman."),
        ]),
    ]

parts = []
if table:
    parts.append('<p>Pilih gambar lalu tekan <b>Putar 180°</b> untuk melihat layar dari kursi seberang.</p>')
for section, cards in groups:
    parts.append(f'<section><h2>{section}</h2><div class="grid">')
    for key, title, text in cards:
        path = reference/"menu-lama.png" if key=="lama" else shots/f"rimba-{key}.png"
        if latest or spin or key in {"gabung-suara", "arena-teman", "arena-publik"}:
            path = shots/f"{key}.png"
        src = "data:image/png;base64,"+base64.b64encode(path.read_bytes()).decode()
        parts.append(f'<button class="card"><img loading="lazy" alt="{html.escape(title)}" src="{src}"><b>{html.escape(title)}</b><span>{html.escape(text)}</span></button>')
    parts.append("</div></section>")
out.write_text("""<!DOCTYPE html><html lang="id"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Ular Tangga """+version+""" • Galeri Rimba</title>
<style>
*{box-sizing:border-box}body{margin:auto;max-width:1210px;padding:28px 5vw;color:#fef3d4;background:radial-gradient(ellipse at 0 0,#125645,transparent 55%),#041f1c;font:16px/1.55 system-ui}h1,h2{font-family:Georgia,serif;margin:12px 0;color:#ffd779;line-height:1.1}h1{font-size:clamp(38px,8vw,82px);letter-spacing:-.05em}small{letter-spacing:.18em;color:#8ce1bd}h2{margin-top:2em;font-size:32px}p{max-width:700px}.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(215px,100%),1fr));gap:22px}
button{background:none;color:inherit;cursor:pointer;border:none;font:inherit}.card{padding:0;text-align:left;align-self:start;max-width:345px}.card img{display:block;width:100%;border-radius:17px;outline:1px solid #b2f6d946;margin:12px 0}.card:hover img,.card:focus-visible img{outline:2px solid #ffd779}b{font-size:18px}span{display:block;color:#b9d8ca;font-size:14px}dialog{padding:0;background:#062a25;color:#fff4d2;border:1px solid #dfa649;border-radius:18px;width:min(95vw,590px);text-align:center}dialog::backdrop{background:#011411ec}dialog img{max-height:71dvh;max-width:100%;border-radius:12px}dialog div{display:flex;justify-content:space-between;padding:10px}dialog button{border:1px solid #8ce1bd66;padding:7px 14px;border-radius:22px}dialog p{font-size:14px;margin:8px 20px 17px}footer{color:#8ce1bd;margin-top:4em}
dialog div{gap:5px;flex-wrap:wrap;align-items:center}dialog button{padding:7px 11px}#rotate[aria-pressed=true]{background:#ffda87;color:#062a25}
dialog[open]{display:flex;flex-direction:column;align-items:center;max-height:94dvh}dialog div{width:100%}dialog img{object-fit:contain;min-height:0;flex-shrink:1}dialog p{flex:none}
</style><small>AZURIUM DIGITAL STUDIO</small><h1>Ular Tangga """+version+"""</h1>
<p>Ketuk gambar untuk memperbesar. Gambar berasal dari beberapa sesi uji Flutter. Saldo, hasil, dan pemain memakai data simulasi. Gunakan panah untuk berpindah gambar.</p>
"""+"".join(parts)+"""
<footer>Pratinjau offline • Tidak perlu menginstal aplikasi</footer>
<dialog><div><button id="prev" aria-label="Sebelumnya">←</button><button id="rotate" aria-pressed="false">Putar 180°</button><button id="close">Tutup</button><button id="next" aria-label="Berikutnya">→</button></div><img alt=""><p></p></dialog>
<script>
const cards=Array.from(document.querySelectorAll('.card')),box=document.querySelector('dialog')
const rotate=document.getElementById('rotate')
function faceTop(top){
 rotate.setAttribute('aria-pressed',String(top))
 box.querySelector('img').style.transform=top?'rotate(180deg)':'none'
}
rotate.onclick=()=>faceTop(rotate.getAttribute('aria-pressed')!=='true')
box.addEventListener('close',()=>faceTop(false))
let current=0
function openAt(i){
 current=(i+cards.length)%cards.length
 const card=cards[current]
 box.querySelector('img').src=card.querySelector('img').src
 box.querySelector('img').alt=card.querySelector('b').innerText
 box.querySelector('p').innerText=card.querySelector('b').innerText+' • '+card.querySelector('span').innerText
 if(!box.open)box.showModal()
}
cards.forEach((card,i)=>card.onclick=()=>openAt(i))
document.getElementById('close').onclick=()=>box.close()
document.getElementById('prev').onclick=()=>openAt(current-1)
document.getElementById('next').onclick=()=>openAt(current+1)
document.onkeydown=e=>{if(box.open&&e.key==='ArrowRight')openAt(current+1)
 if(box.open&&e.key==='ArrowLeft')openAt(current-1)}
</script></html>""",encoding="utf8")
print(out, out.stat().st_size)
