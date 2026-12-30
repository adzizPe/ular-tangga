"""Kemasan HTML lokal dari render tes Flutter 9.0.0, tanpa permintaan jaringan."""
import base64
import html
from pathlib import Path

root = Path(__file__).resolve().parents[1]
shots = root / ".work/shots"
reference = root / "docs/konsep-rimba-809"
out = root / "play-store/pratinjau-9.0.0.html"
groups = [
    ("Menu & progres", [
        ("lama", "Menu 8.0.8", "Tampilan sebelum pembaruan."),
        ("menu", "Menu 9.0.0", "Profil dan saldo di atas. Buka Ekspedisi dari samping Turnamen."),
        ("profil", "Profil pemain", "Ubah nama dan avatar. Menang memberi 60 EXP, kalah memberi 20 EXP."),
        ("spin", "Spin harian", "Satu putaran gratis setiap hari dan satu bonus opsional lewat video."),
        ("hasil", "Hasil putaran", "Contoh hasil acak pada perangkat uji."),
        ("harian", "Misi harian", "Selesaikan lima misi untuk membuka peti berisi satu Room Card."),
        ("koleksi", "Koleksi", "Pasang kosmetik, pilih latar atau ganti dadu."),
        ("peta", "Ekspedisi Rimba", "Tujuh bab. Gulir peta di game untuk melihat syarat dan tombol mulai."),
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
        ("online", "Cari Lawan", "Gratis tanpa kode. Gambar ini diambil saat server belum tersambung."),
        ("piala", "Turnamen mingguan", "Pilih 8, 16 atau 32 peserta. Pertandingan dimulai setelah bagan penuh."),
    ]),
]
parts = []
for section, cards in groups:
    parts.append(f'<section><h2>{section}</h2><div class="grid">')
    for key, title, text in cards:
        path = reference/"menu-lama.png" if key=="lama" else shots/f"rimba-{key}.png"
        src = "data:image/png;base64,"+base64.b64encode(path.read_bytes()).decode()
        parts.append(f'<button class="card"><img loading="lazy" alt="{html.escape(title)}" src="{src}"><b>{html.escape(title)}</b><span>{html.escape(text)}</span></button>')
    parts.append("</div></section>")
out.write_text("""<!DOCTYPE html><html lang="id"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Ular Tangga 9.0.0 • Galeri Rimba</title>
<style>
*{box-sizing:border-box}body{margin:auto;max-width:1210px;padding:28px 5vw;color:#fef3d4;background:radial-gradient(ellipse at 0 0,#125645,transparent 55%),#041f1c;font:16px/1.55 system-ui}h1,h2{font-family:Georgia,serif;margin:12px 0;color:#ffd779;line-height:1.1}h1{font-size:clamp(38px,8vw,82px);letter-spacing:-.05em}small{letter-spacing:.18em;color:#8ce1bd}h2{margin-top:2em;font-size:32px}p{max-width:700px}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(215px,100%),1fr));gap:22px}
button{background:none;color:inherit;cursor:pointer;border:none;font:inherit}.card{padding:0;text-align:left;align-self:start;max-width:345px}.card img{display:block;width:100%;border-radius:17px;outline:1px solid #b2f6d946;margin:12px 0}.card:hover img,.card:focus-visible img{outline:2px solid #ffd779}b{font-size:18px}span{display:block;color:#b9d8ca;font-size:14px}dialog{padding:0;background:#062a25;color:#fff4d2;border:1px solid #dfa649;border-radius:18px;width:min(95vw,590px);text-align:center}dialog::backdrop{background:#011411ec}dialog img{max-height:71dvh;max-width:100%;border-radius:12px}dialog div{display:flex;justify-content:space-between;padding:10px}dialog button{border:1px solid #8ce1bd66;padding:7px 14px;border-radius:22px}dialog p{font-size:14px;margin:8px 20px 17px}footer{color:#8ce1bd;margin-top:4em}
</style><small>AZURIUM DIGITAL STUDIO</small><h1>Ular Tangga 9.0.0</h1>
<p>Ketuk gambar untuk memperbesar. Galeri ini memuat tampilan aplikasi dari uji Flutter dan menu sebelumnya sebagai pembanding. Angka dan hadiah berasal dari data uji lokal. Arena menunggu pemasangan VPS.</p>
"""+"".join(parts)+"""
<footer>Terpasang di galeri lokal • Tidak perlu menginstal aplikasi</footer>
<dialog><div><button id="prev">←</button><button id="close">Tutup</button><button id="next">→</button></div><img alt=""><p></p></dialog>
<script>
const cards=Array.from(document.querySelectorAll('.card')),box=document.querySelector('dialog')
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
