"""Impor sekali dari direktori website baca-saja. Memerlukan Pillow, fontTools, brotli."""
from pathlib import Path
from shutil import copyfile
import hashlib
import json
import sys
from PIL import Image
from fontTools.ttLib import TTFont

root = Path(__file__).resolve().parent.parent
site = Path(sys.argv[1]).resolve(strict=True)
src = site/'assets/games/snakes'
rows = []
hashes = {}
def put(original, target, purpose):
    path = root/'assets'/target
    path.parent.mkdir(exist_ok=True, parents=True)
    assert not original.is_symlink() and not path.is_symlink()
    ext = path.suffix[1:]
    detail = ''
    if ext == 'ttf':
        font = TTFont(original, recalcTimestamp=False)
        font.flavor = None
        font.save(path)
    else:
        copyfile(original, path)
    if ext in ('png','webp'):
        with Image.open(path) as img:
            detail = f'{img.width} × {img.height}'
            img.load()
    hashes[path.relative_to(root).as_posix()] = hashlib.sha256(path.read_bytes()).hexdigest()
    rows.append(f'| {purpose} | {original.relative_to(site).as_posix()} | assets/{target} | {ext} {detail} |')

for manifest in ('menu','dice','audio'):
    data = json.loads((site/f'games-src/snakes-{manifest}-assets.json').read_text())
    if manifest == 'audio':
        data = {**data['music'],**data['effects']}
    for v in data.values():
        original = site/v.split('?')[0].lstrip('/')
        n = original.name
        if manifest == 'audio':
            part = 'bgm' if n.startswith('audio') else 'sfx'
            put(original,'audio/'+part+'/'+n,part.upper())
            continue
        part = ('board' if n.startswith('papan') else 'dice' if manifest=='dice'
                else 'buttons' if 'ukir' in n else 'icons' if n.startswith('tombol') else 'mainmenu')
        put(original,'images/'+part+'/'+n,part)

for part,names in {'backgrounds':['latar-permainan'],'avatars':['avatar-bot'],
    'pawns':['pion-'+k for k in ('biru','merah','kuning','hijau')],
    'emoji':[p.stem for p in sorted(src.glob('emote-*.webp'))],
    'snakes':['ular-merah','ular-ungu'],'ladders':['tangga-kayu']}.items():
    for n in names:
        put(src/(n+'.webp'),f'images/{part}/{n}.webp',part)
for p in sorted((src/'komponen').glob('*.png')):
    put(p,'images/popup/'+p.name,'Panel dan kontrol')
for p in sorted((src/'fonts').glob('*.woff2')):
    put(p,'fonts/'+p.stem+'.ttf','Tipografi')
for p in sorted((src/'fonts').glob('*OFL.txt'))+[src.parent/'licenses/snakes-ladders.txt']:
    put(p,'licenses/'+p.name,'Lisensi')
(root/'tool/assets.json').write_text(json.dumps(hashes,indent=2)+'\n',encoding='utf8')
(root/'docs/assets.md').write_text("""# Aset Rimba Emas

Sumber relatif terhadap situsmedia_marendal. Izin komersial ilustrasi Figma dan keempat MP3 untuk Azurium Digital Studio belum dikonfirmasi. Font OFL dibuka dari WOFF2 ke TTF untuk Android, tanpa mengubah desain. Lisensi dibawa bersama aplikasi. Lihat third-party-notices.md.

Papan sudah memuat bingkai dan nomor. Ular hijau, bingkai terpisah, pratinjau, audio lama dan ekspor PNG ganda tidak dipakai. Ikon Android memakai ekspor pion. Konfeti dan piala digambar di Flutter.

Untuk mengganti berkas, pakai karya berizin pada jalur tujuan dengan ukuran, transparansi dan jangkar sama. Jika geometri berubah, sesuaikan board.dart. Perbarui inventaris dan SHA-256 di tool/assets.json lalu jalankan tes aset. Impor ulang dari sumber resmi dengan python tool/import_assets.py <folder-website> menimpa salinan terdaftar.

| Fungsi | Asal | Tujuan | Format dan piksel |
|---|---|---|---|
""" + '\n'.join(rows)+'\n',encoding='utf8')
print(len(hashes),'berkas aset dan lisensi')
