#!/usr/bin/env bash
# Jalankan sekali oleh administrator setelah memilih IP antarmuka VPS.
set -euo pipefail
umask 077
if [[ $EUID != 0 || $# != 1 ]]; then
  echo 'Gunakan sudo bash setup-turn.sh IP_LOKAL_VPS'
  exit 2
fi
local_ip=$1
if ! ip -4 -o address show scope global | awk '{print $4}' | cut -d/ -f1 | grep -Fxq -- "$local_ip"; then
  echo 'Alamat tidak terpasang di antarmuka VPS.'
  exit 2
fi
getent passwd turnserver >/dev/null
install -d -o root -g turnserver -m 0750 /etc/azurium
if [[ -e /etc/azurium/arena.env || -e /etc/azurium/turn.conf ]]; then
  echo 'Konfigurasi sudah ada. Kunci yang aktif dipertahankan.'
  exit 1
fi
secret=$(openssl rand -hex 32)
external=129.226.88.24
if [[ "$local_ip" != "$external" ]]; then external="$external/$local_ip"; fi
printf 'TURN_SECRET=%s\nTURN_HOST=129.226.88.24\n' "$secret" > /etc/azurium/arena.env
cat > /etc/azurium/turn.conf <<EOF
listening-ip=$local_ip
relay-ip=$local_ip
external-ip=$external
listening-port=3478
min-port=49160
max-port=49259
fingerprint
use-auth-secret
static-auth-secret=$secret
realm=rimba.129-226-88-24.sslip.io
total-quota=100
user-quota=6
no-tls
no-dtls
no-cli
no-multicast-peers
denied-peer-ip=0.0.0.0-0.255.255.255
denied-peer-ip=10.0.0.0-10.255.255.255
denied-peer-ip=100.64.0.0-100.127.255.255
denied-peer-ip=127.0.0.0-127.255.255.255
denied-peer-ip=169.254.0.0-169.254.255.255
denied-peer-ip=172.16.0.0-172.31.255.255
denied-peer-ip=192.168.0.0-192.168.255.255
denied-peer-ip=129.226.88.24
denied-peer-ip=::1
denied-peer-ip=fc00::-fdff:ffff:ffff:ffff:ffff:ffff:ffff:ffff
denied-peer-ip=fe80::-febf:ffff:ffff:ffff:ffff:ffff:ffff:ffff
log-file=stdout
pidfile=/run/rimba-turn/server.pid
userdb=/var/lib/rimba-turn/turndb
EOF
chown root:turnserver /etc/azurium/turn.conf
chmod 0640 /etc/azurium/turn.conf
