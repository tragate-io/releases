#!/bin/sh
# TraGate on a Linux server (Docker): the abroad side of a tunnel. The Iran side must be a MikroTik router.
#   install / upgrade:  curl -fsSL https://raw.githubusercontent.com/tragate-io/releases/main/tragate/install.sh | sh
#   other panel port:   curl -fsSL https://raw.githubusercontent.com/tragate-io/releases/main/tragate/install.sh | PORT=9443 sh
#   remove:             curl -fsSL https://raw.githubusercontent.com/tragate-io/releases/main/tragate/install.sh | sh -s uninstall          (keeps /etc/tragate)
#                       curl -fsSL https://raw.githubusercontent.com/tragate-io/releases/main/tragate/install.sh | sh -s uninstall purge    (also deletes /etc/tragate)
# Re-running it upgrades: the container is replaced, /etc/tragate (tunnels, panel password, secret path) is kept.
# The container has its own network (Docker bridge): the abroad side only dials out to the Iran router, so the only
# port it opens on this server is the panel's. Nothing else on the host is changed.
# Without the network: put tragate.tar next to this script and run it with TG_IMAGE=./tragate.tar
set -eu
BASE='https://raw.githubusercontent.com/tragate-io/releases/main/tragate'; DIR=/etc/tragate; NAME=tragate
say() { printf 'tragate: %s\n' "$*"; }
die() { printf 'tragate: %s\n' "$*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "run it as root (sudo sh)."
command -v docker >/dev/null 2>&1 || die "Docker is not installed. Install it first (https://docs.docker.com/engine/install/), then run this again."
docker info >/dev/null 2>&1 || die "Docker is installed but not running (systemctl start docker)."
[ "$(uname -m)" = x86_64 ] || die "only x86_64 servers are supported (this one is $(uname -m))."

if [ "${1:-}" = uninstall ]; then
  docker rm -f $NAME >/dev/null 2>&1 && say "container removed" || say "no container named $NAME"
  docker images --format '{{.Repository}}:{{.Tag}}' | grep '^tragate:' | xargs -r docker rmi >/dev/null 2>&1 || true
  if [ "${2:-}" = purge ]; then rm -rf "$DIR"; say "$DIR deleted"; else say "kept $DIR (tunnels, password); 'uninstall purge' deletes it"; fi
  exit 0; fi

# settings kept from the last run: panel port and password
mkdir -p "$DIR"; chmod 700 "$DIR"; ENVF=$DIR/install.env
OPORT=""; OPASS=""; [ -f "$ENVF" ] && { OPORT=$(sed -n 's/^PORT=//p' "$ENVF"); OPASS=$(sed -n 's/^PASS=//p' "$ENVF"); }
PORT=${PORT:-${OPORT:-8443}}
case "$PORT" in ''|*[!0-9]*) die "PORT must be a number.";; esac
PASS=${PANEL_PASS:-$OPASS}
[ -n "$PASS" ] || PASS=$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n' | cut -c1-16)
umask 077; printf 'PORT=%s\nPASS=%s\n' "$PORT" "$PASS" > "$ENVF"; umask 022
if [ "$PORT" != "$OPORT" ] && { ss -lntH 2>/dev/null || netstat -lnt 2>/dev/null; } | awk '{print $4}' | grep -qE "[:.]$PORT\$"; then
  docker ps --format '{{.Names}} {{.Ports}}' | grep -q "^$NAME .*:$PORT->" || die "port $PORT is in use on this server; pick another: PORT=9443 sh install.sh"; fi

# the image: the same tragate.tar the routers use (a classic docker archive)
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
if [ -n "${TG_IMAGE:-}" ]; then IMG=$TG_IMAGE; [ -f "$IMG" ] || die "no file $IMG"
else
  get() { if command -v curl >/dev/null 2>&1; then curl -fsSL "$1" -o "$2"; else wget -qO "$2" "$1"; fi; }
  say "downloading the image (about 90 MB) from $BASE"
  get "$BASE/tragate.tar" "$TMP/tragate.tar" || die "download failed: $BASE/tragate.tar"
  get "$BASE/tragate.tar.sha256" "$TMP/sum" || die "download failed: $BASE/tragate.tar.sha256"
  [ "$(sha256sum "$TMP/tragate.tar" | cut -d' ' -f1)" = "$(cut -d' ' -f1 "$TMP/sum")" ] || die "the image's sha256 does not match; try again."
  IMG=$TMP/tragate.tar; fi
TAG=$(docker load -i "$IMG" | sed -n 's/^Loaded image: //p' | tail -1)
[ -n "$TAG" ] || die "docker could not load the image."
say "image $TAG"

# TCP tuning like the router hub, inside the container's own network (the host keeps its settings):
# BBR when this kernel has it, big buffers. If Docker refuses any of them, it runs without.
modprobe tcp_bbr 2>/dev/null || true; BBR=""
grep -qw bbr /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null && BBR=net.ipv4.tcp_congestion_control=bbr

docker rm -f $NAME >/dev/null 2>&1 || true
# the license code of this server comes from its DMI uuid; the host's machine-id is the fallback
MID=""; [ -s /etc/machine-id ] && MID=/etc/machine-id
run() { docker run -d --name $NAME --restart unless-stopped --cap-add NET_ADMIN --device /dev/net/tun \
  -p "$PORT:8443" -v "$DIR:/etc/backpack" ${MID:+-v "$MID:/etc/host-machine-id:ro"} -e "PANEL_PASS=$PASS" --log-opt max-size=10m --log-opt max-file=3 "$@" "$TAG" >/dev/null; }
run ${BBR:+--sysctl "$BBR"} --sysctl "net.ipv4.tcp_rmem=4096 131072 67108864" --sysctl "net.ipv4.tcp_wmem=4096 131072 67108864" \
    --sysctl net.ipv4.tcp_slow_start_after_idle=0 --sysctl net.ipv4.tcp_mtu_probing=1 2>/dev/null \
  || { docker rm -f $NAME >/dev/null 2>&1; run; } || die "docker run failed; see: docker logs $NAME"
docker images --format '{{.Repository}}:{{.Tag}}' | grep '^tragate:' | grep -vx "$TAG" | xargs -r docker rmi >/dev/null 2>&1 || true

say "starting"
i=0; while [ ! -s "$DIR/web.path" ] && [ $i -lt 60 ]; do sleep 1; i=$((i+1)); done
docker ps --format '{{.Names}}' | grep -qx $NAME || die "the container stopped; see: docker logs $NAME"
TP=$(tr -cd 'a-zA-Z0-9' < "$DIR/web.path" 2>/dev/null || true)
IP=$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p' | head -1)
echo
say "TraGate runs on this server (abroad side)."
echo "  Panel:    https://${IP:-<server IP>}:$PORT/$TP   (self-signed certificate: accept it in the browser)"
echo "  User:     admin"
echo "  Password: $PASS   (kept in $DIR/install.env)"
echo "  In the panel: New tunnel -> Abroad, and paste the connection code from the Iran router's panel."
echo "  Open TCP port $PORT in this server's firewall if it has one. The tunnels need no open port here."
echo "  Menu in the container: docker exec -it $NAME tg      Logs: docker logs -f $NAME"
