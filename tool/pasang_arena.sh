#!/usr/bin/env bash
# Installer khusus untuk ZIP Arena yang sudah ada di akun ubuntu.
set -Eeuo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export LC_ALL=C
umask 022
ZIP_SHA=513afd5bad2d8e4e8f8e53afbb948d5f6cf9b81afc317776496520a8f3e9f777
zip=/home/ubuntu/Arena-Rimba-9.0.3.zip
domain=rimba.129-226-88-24.sslip.io
public=129.226.88.24
lan=172.22.0.3
site=/etc/nginx/sites-available/azurium-rimba
link=/etc/nginx/sites-enabled/azurium-rimba
root=/opt/azurium
state=/var/lib/azurium-installer
web=/var/www/azurium-rimba
endpoint=/api/games/snakes/health
die() { echo "BERHENTI - $*" >&2; exit 1; }
step() { echo; echo "== $* =="; }
verify_archive() {
    printf '%s  %s\n' "$ZIP_SHA" "$1" | sha256sum -c -
}
render_site() {
    cat <<HTTP
# Arena Rimba 9.0.3 - dikelola oleh pasang_arena.sh
server {
    listen 80;
    server_name $domain;
    location ^~ /.well-known/acme-challenge/ { root $web; }
    location / { return 404; }
}
HTTP
    if [[ $1 == tls ]]; then
        sed -e 's/listen 80;/listen 443 ssl;/' \
            -e "/server_name /a\\    ssl_certificate /etc/letsencrypt/live/$domain/fullchain.pem;\\n    ssl_certificate_key /etc/letsencrypt/live/$domain/privkey.pem;\\n    ssl_protocols TLSv1.2 TLSv1.3;" \
            "$root/server/rimba.nginx"
    fi
}
use_site() {
    local phase=$1 old=no
    render_site "$phase" > "$state/new-site"
    if [[ -f $site ]]; then
        cp -p "$site" "$state/before-site"
        old=yes
    fi
    install -m 0644 "$state/new-site" "$site"
    if [[ ! -L $link ]]; then ln -s "$site" "$link"; fi
    if ! nginx -t || ! systemctl reload nginx; then
        if [[ $old == yes ]]; then
            cp -p "$state/before-site" "$site"
        else
            unlink "$link"
            unlink "$site"
        fi
        die 'Nginx gagal diuji atau dimuat ulang. Perubahan situs Arena dikembalikan.'
    fi
    cp "$state/new-site" "$state/active-site"
}
ensure_free() {
    local port=$1 unit=$2
    if ! systemctl is-active --quiet "$unit" && [[ -n $(ss -H -lntu "sport = :$port") ]]; then
        die "Port $port sudah dipakai. Layanan yang ada tetap berjalan."
    fi
}
check_ready() {
    local result
    for _ in {1..12}; do
        if result=$(curl --noproxy '*' --max-time 3 -fsS "$@" 2>/dev/null) &&
            [[ $result == '{"arena":9,"turn":true}' || $result == '{"arena":9,"turn":true,"publicVoice":true}' ]]; then
            echo "$result"
            return 0
        fi
        sleep 1
    done
    return 1
}
configure() {
    trap 'echo "Langkah gagal pada baris $LINENO. Kirim pesan kegagalan tanpa informasi rahasia." >&2' ERR
    [[ $EUID == 0 ]] || die 'Perlu akses sudo.'
    cd /
    exec 9>/run/lock/azurium-arena.lock
    flock -n 9 || die 'Ada pemasangan Arena yang sedang berjalan.'
    step '1/6 Memeriksa paket dan lingkungan'
    [[ -f $zip && ! -L $zip ]] || die "ZIP tidak ditemukan di $zip"
    verify_archive "$zip"
    ip -o -4 address show dev eth0 scope global | awk '{print $4}' | cut -d/ -f1 | grep -Fx "$lan" >/dev/null ||
        die "IP lokal $lan tidak ditemukan di eth0."
    getent ahostsv4 "$domain" | awk '{print $1}' | grep -Fx "$public" >/dev/null ||
        die "Periksa DNS untuk $domain."
    for cmd in /usr/bin/node npm python3 nginx certbot curl openssl runuser; do
        command -v "$cmd" >/dev/null || die "Program $cmd belum tersedia."
    done
    /usr/bin/node -e "require('node:sqlite'); console.log('Node dan SQLite tersedia', process.version)"
    systemctl is-active --quiet nginx || die 'Nginx belum aktif.'
    nginx -t
    [[ -d /etc/nginx/sites-enabled && -d /etc/nginx/sites-available ]] || die 'Lokasi situs Nginx berbeda.'
    if [[ ! -f $state/owner ]]; then
        for f in "$site" "$link" "$root/server" "$root/cloudflare" /etc/azurium /var/lib/rimba /var/lib/rimba-turn "$web" /etc/letsencrypt/live/"$domain"; do
            if [[ -e $f || -L $f ]]; then die "$f sudah ada. Tidak ditimpa."; fi
        done
        if [[ -L $root ]] || id rimba >/dev/null 2>&1 || getent group rimba >/dev/null; then
            die 'Direktori atau pengguna rimba sudah digunakan.'
        fi
        for unit in rimba.service rimba-turn.service rimba-renew.service rimba-renew.timer; do
            [[ $(systemctl show -p LoadState --value "$unit") == not-found ]] || die "Unit $unit sudah ada."
        done
        if nginx -T 2>/dev/null | grep -F "$domain" >/dev/null; then die "Host $domain sudah ada."; fi
        if command -v turnserver >/dev/null; then die 'Coturn sudah terpasang. Periksa layanan yang ada sebelum menambah relai.'; fi
        ensure_free 3079 rimba
        ensure_free 3478 rimba-turn
        install -d -m 0700 "$state"
        printf '%s\n' "$ZIP_SHA" > "$state/owner"
    fi
    [[ $(cat "$state/owner") == "$ZIP_SHA" ]] || die 'Sudah ada pemasangan lama. Gunakan update_suara.ps1 untuk Arena 9.0.0.'
    if [[ -e $site || -L $link || -e $link ]]; then
        [[ ! -L $site && $(readlink "$link") == "$site" ]] && cmp -s "$site" "$state/active-site" ||
            die 'Konfigurasi situs telah diubah. Tidak ditimpa.'
    fi
    ensure_free 3079 rimba
    ensure_free 3478 rimba-turn
    step '2/6 Menguji dan menyiapkan server Node.js'
    if ! id rimba >/dev/null 2>&1; then
        useradd --system --user-group --home-dir /var/lib/rimba --shell /usr/sbin/nologin rimba
    fi
    if [[ ! -f $state/node-ok ]]; then
        install -m 0600 "$zip" "$state/arena.zip"
        verify_archive "$state/arena.zip"
        if [[ ! -d $root ]]; then install -d -m 0755 "$root"; fi
        [[ ! -e $root/server && ! -e $root/cloudflare ]] || die 'Lokasi aplikasi sudah terisi.'
        stage=$(mktemp -d "$root/build.XXXXXXXX")
        python3 -m zipfile -e "$state/arena.zip" "$stage"
        chown -R rimba:rimba "$stage"
        (
          cd "$stage/server"
          runuser -u rimba -- env HOME="$stage" npm ci --ignore-scripts --no-audit --no-fund
          runuser -u rimba -- env HOME="$stage" npm test
          runuser -u rimba -- env HOME="$stage" npm prune --omit=dev --ignore-scripts --no-audit --no-fund
        )
        chown -R root:root "$stage"
        mv -T "$stage/server" "$root/server"
        mv -T "$stage/cloudflare" "$root/cloudflare"
        touch "$state/node-ok"
    fi
    step '3/6 Memasang coturn dan kredensial lokal'
    if [[ ! -f $state/coturn-ok ]]; then
        export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l
        apt-get update -qq
        # Cegah paket baru membuka layanan bawaan pada port khusus Arena.
        systemctl mask --runtime coturn.service
        trap 'systemctl unmask --runtime coturn.service >/dev/null 2>&1 || true' EXIT
        apt-get install -y --no-remove --no-install-recommends coturn
        systemctl unmask --runtime coturn.service
        trap - EXIT
        systemctl disable coturn.service
        ensure_free 3478 rimba-turn
        touch "$state/coturn-ok"
    fi
    if [[ ! -e /etc/azurium/arena.env && ! -e /etc/azurium/turn.conf ]]; then
        bash "$root/server/setup-turn.sh" "$lan"
    fi
    [[ -s /etc/azurium/arena.env && -s /etc/azurium/turn.conf ]] || die 'Konfigurasi TURN belum lengkap.'
    step '4/6 Mengaktifkan proses Arena dan relai'
    for service in rimba.service rimba-turn.service; do
        install -m 0644 "$root/server/$service" "/etc/systemd/system/$service"
    done
    systemctl daemon-reload
    systemctl enable --now rimba-turn.service rimba.service
    check_ready "http://127.0.0.1:3079$endpoint" || die 'Arena belum siap pada port lokal 3079.'
    for _ in {1..10}; do
        if [[ -n $(ss -H -lun 'sport = :3478') && -n $(ss -H -ltn 'sport = :3478') ]]; then break; fi
        sleep 1
    done
    systemctl is-active --quiet rimba-turn.service && [[ -n $(ss -H -lun 'sport = :3478') && -n $(ss -H -ltn 'sport = :3478') ]] ||
        die 'Periksa rimba-turn.service. Port TCP dan UDP 3478 belum aktif.'
    step '5/6 Menyiapkan HTTPS khusus Arena'
    install -d -m 0755 "$web/.well-known/acme-challenge"
    if [[ ! -e $site ]]; then use_site http; fi
    printf 'arena-ok\n' > "$web/.well-known/acme-challenge/rimba-probe"
    sleep 1
    [[ $(curl -fsS --noproxy '*' --max-time 5 -H "Host: $domain" http://127.0.0.1/.well-known/acme-challenge/rimba-probe) == arena-ok ]] ||
        die 'Situs Arena belum terbaca di Nginx. Periksa konfigurasi sites-enabled.'
    unlink "$web/.well-known/acme-challenge/rimba-probe"
    certbot certonly --webroot -w "$web" --cert-name "$domain" -d "$domain" --keep-until-expiring \
        --deploy-hook '/usr/sbin/nginx -t && /usr/bin/systemctl reload nginx'
    use_site tls
    check_ready --resolve "$domain:443:127.0.0.1" "https://$domain$endpoint" || die 'Pemeriksaan HTTPS lokal belum lulus.'
    if ! systemctl list-timers --all --no-legend | grep -i 'certbot' >/dev/null; then
        cat >/etc/systemd/system/rimba-renew.service <<UNIT
[Unit]
Description=Perpanjangan sertifikat Arena Rimba
[Service]
Type=oneshot
ExecStart=$(command -v certbot) renew --cert-name $domain --quiet
UNIT
        cat >/etc/systemd/system/rimba-renew.timer <<'TIMER'
[Unit]
Description=Periksa masa berlaku sertifikat Arena Rimba
[Timer]
OnCalendar=*-*-* 04,16:00:00
RandomizedDelaySec=30m
Persistent=true
[Install]
WantedBy=timers.target
TIMER
        systemctl daemon-reload
        systemctl enable --now rimba-renew.timer
    fi
    step '6/6 Memeriksa akses suara'
    if command -v ufw >/dev/null && ufw status | grep -q '^Status: active'; then
        for protocol in tcp udp; do
            ufw allow in on eth0 proto "$protocol" to "$lan" port 3478 comment 'Arena Rimba TURN'
        done
        ufw allow in on eth0 proto udp to "$lan" port 49160:49259 comment 'Arena Rimba media'
    fi
    echo 'ARENA LOKAL OK. Pastikan firewall penyedia VPS mengizinkan 3478 TCP dan UDP serta 49160-49259 UDP.'
}
if [[ "$0" == "$BASH_SOURCE" ]]; then configure; fi
