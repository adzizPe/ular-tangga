from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]
out = root / 'build/releases/Arena-Rimba-9.0.3.zip'
out.parent.mkdir(exist_ok=True,parents=True)
names = ['README.md','arena.mjs','arena.test.mjs','index.mjs','package-lock.json','package.json',
         'rimba-turn.service','rimba.nginx','rimba.service','setup-turn.sh']
with ZipFile(out,'w',compression=ZIP_DEFLATED) as z:
    for file in ['cloudflare/game.mjs']+['server/'+n for n in names]:
        z.writestr(file,(root/file).read_text(encoding='utf-8-sig'))
with ZipFile(out) as z:
    assert z.testzip() is None
    assert len(z.namelist()) == 11
print(out,out.stat().st_size)
