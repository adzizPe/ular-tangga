#!/usr/bin/env bash
# Diisi oleh update_suara.ps1 dengan dua modul Arena yang sudah diuji.
set -Eeuo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
umask 077
cd /opt/azurium/server
[[ $EUID == 0 && -f /var/lib/azurium-installer/owner ]]
exec 9>/run/lock/azurium-arena.lock
flock -n 9
systemctl is-active --quiet rimba.service
systemctl is-active --quiet rimba-turn.service
health() {
  curl --noproxy '*' -fsS --max-time 3 http://127.0.0.1:3079/api/games/snakes/health |
    python3 -c 'import sys,json; d=json.load(sys.stdin); sys.exit(0 if d.get("arena")==9 and d.get("turn") and d.get("publicVoice") else 1)'
}
backup=$(mktemp -d /var/lib/azurium-installer/audio.XXXXXXXX)
mkdir "$backup/new"
cat >"$backup/new/index.mjs" <<'RIMBA_JS_EOF'
@@INDEX@@
RIMBA_JS_EOF
cat >"$backup/new/arena.mjs" <<'RIMBA_JS_EOF'
@@ARENA@@
RIMBA_JS_EOF
for name in index.mjs arena.mjs; do
  [[ -f "$name" && ! -L "$name" ]]
  node --check "$backup/new/$name"
done
if cmp -s "$backup/new/index.mjs" index.mjs && cmp -s "$backup/new/arena.mjs" arena.mjs; then
  health && echo 'Suara Arena sudah aktif.' && exit 0
  echo 'Periksa layanan rimba dan konfigurasi TURN.'
  exit 1
fi
# Hanya perbarui versi yang dikirim dari laptop ini. Jaga modifikasi di VPS.
sha256sum -c - <<'SUM'
18da2bd580edde136e2e9d13cc990430d72132d6078ea3956c623bcf63344314  index.mjs
dcbf6c908c2d81d6cc2dc86515cf08ecdf3252475dd2fcd5cf3316c8b536570d  arena.mjs
SUM
cp -p index.mjs arena.mjs "$backup/"
echo "Cadangan $backup"
rollback() {
  trap - ERR HUP INT TERM
  echo 'Verifikasi gagal. Mengembalikan dua modul sebelumnya.'
  cp -p "$backup/index.mjs" "$backup/arena.mjs" .
  systemctl restart rimba.service
  exit 1
}
trap rollback ERR HUP INT TERM
install -m 0644 "$backup/new/index.mjs" "$backup/new/arena.mjs" .
systemctl restart rimba.service
for i in {1..15}; do
  sleep 1
  if health 2>/dev/null; then
    trap - ERR HUP INT TERM
    echo 'Arena aktif. Suara publik dan TURN terdeteksi.'
    exit 0
  fi
done
rollback
