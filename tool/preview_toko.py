"""Galeri mandiri dari hasil tes widget SNAKES_SHOTS=1."""
from pathlib import Path
from base64 import b64encode

root=Path(__file__).resolve().parents[1]
gallery="""<!doctype html><html lang="id"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Ular Tangga • Pratinjau</title>
<style>
body{background:#08211e;color:#fff6d4;font:16px system-ui;margin:0 auto;max-width:1160px;padding:5vw}
h1{font-size:clamp(2rem,6vw,4rem);margin:0}h2{margin-top:2em;border-top:1px solid #496757;padding-top:1em}
p{line-height:1.6;color:#c6d9cc}strong{color:#ffcc75;letter-spacing:.16em;font-size:.8rem}
main{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(230px,100%),1fr));gap:24px}
figure{margin:0;max-width:390px}img{width:100%;height:auto;border-radius:18px;box-shadow:0 6px 24px #0006}
figcaption{font-weight:700;margin-bottom:12px;color:#f6ce87}
</style><strong>AZURIUM DIGITAL STUDIO</strong><h1>Ular Tangga</h1>
<p>Pratinjau dari tes Flutter. Ruang banner dibiarkan kosong. Room memakai server pengujian Cloudflare. Pembelian koin berbayar belum aktif.</p>"""
for heading,items in [
 ("Pembaruan 8.0.8",[("menu-banner","Menu utama"),("turnamen","Turnamen"),("gratis","Gabung tanpa kartu"),("status-iklan","Status iklan • simulasi tanpa SDK")]),
 ("Menu dan absensi",[("menu-banner","Ruang banner tetap"),("absen-14","Hadiah hari ke-14"),("pengaturan","Pengaturan"),("splash","Pembuka 3 detik")]),
 ("Vs Komputer",[("cpu-pilih","Pilih jumlah pemain"),("cpu-2","2 pemain"),("cpu-3","3 pemain"),("cpu-4","4 pemain")]),
 ("Toko dan misi",[("toko","Room Card"),("toko-Latar","Latar"),("toko-Dadu","Dadu"),("misi","Misi berulang")]),
 ("Koleksi latar",[("tema-1","Festival Lampion"),("tema-2","Istana Aurora"),("tema-3","Menara Gerhana"),("tema-main","Tampilan papan")]),
 ("Room online",[("online","Pembuat room"),("gratis","Tamu"),("lobi","Sandi contoh di HP pembuat"),("online-empat","Nama pemain dan mikrofon")]),
 ("Bermain bersama",[("online","Buat Room dengan Room Card"),("room-locked","Room Card belum ada"),("reaksi","Emote pemain 4"),("empat","Empat pemain")]),
 ("Hadiah, keluar dan emote",[("awal/pengaturan-805","Pengaturan sebelumnya (8.0.5)"),("klaim","Sesudah klaim"),("keluar","Konfirmasi keluar"),("reaksi-atas","Emote di bawah pemain atas")]),
 ("Arsip desain awal",[("awal/menu","Menu awal"),("awal/pengaturan","Pengaturan awal"),("awal/bantuan","Bantuan awal"),("awal/empat","Empat pemain awal")])
]:
 gallery+=f"<h2>{heading}</h2><main>"
 for key,label in items:
  path=root/".work"/(key if "/" in key else "shots/"+key)
  file=path.with_suffix(".png")
  if not file.exists() and "/" in key:
   continue
  data=b64encode(file.read_bytes()).decode()
  gallery+=f'<figure><figcaption>{label}</figcaption><img loading="lazy" alt="{label}" src="data:image/png;base64,{data}"></figure>'
 gallery+="</main>"
(root/"play-store"/"pratinjau-toko.html").write_text(gallery+"</html>",encoding="utf8")
