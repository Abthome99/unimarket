#!/usr/bin/env bash
# AdGuard Home - installeur UniMarket
set -euo pipefail
: "${UNIMARKET_STATE:?}"  # fourni par lib/common.sh (state/adguardhome.conf)
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/common.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/detect.sh"

app=adguardhome
repo="AdguardTeam/AdGuardHome"
bin_dir="$UNIMARKET_HOME/apps/$app/bin"
conf_file="$UNIMARKET_STATE"

# Port web : choisir un port libre (évite 80/443 pris par UniFi UI)
if [ ! -f "$conf_file" ]; then
  printf 'Port pour le panneau AdGuard Home (défaut 3210) : '
  read -r WEB_PORT
  echo "WEB_PORT=${WEB_PORT:-3210}" > "$conf_file"
fi
# shellcheck disable=SC1090,SC1091
source "$conf_file"

detect_gateway
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

# Dernière release compatible avec notre architecture
api_json=$(curl -fsSL --max-time 30 "https://api.github.com/repos/$repo/releases/latest")
tag=$(echo "$api_json" | grep '"tag_name"' | head -1 | cut -d'"' -f4)
url=$(echo "$api_json" | grep browser_download_url | grep -Ei "linux[-_]$GATEWAY_ARCH.*\.tar\.gz" | head -1 | cut -d'"' -f4)
[ -n "$url" ] || { fail "Aucun binaire $GATEWAY_ARCH pour $repo."; exit 1; }

info "Téléchargement de AdGuard Home ($tag, $GATEWAY_ARCH)..."
curl -fsSL --max-time 600 "$url" | tar xz -C "$TMP"
mkdir -p "$bin_dir/data"
# Les archives AdGuard sont imbriquées : on remonte au fichier binaire
bin_path=$(find "$TMP" -name 'AdGuardHome' -type f -perm -u+x | head -1)
[ -n "$bin_path" ] || { fail "Binaire introuvable dans l'archive."; exit 1; }
cp "$bin_path" "$bin_dir/AdGuardHome" && chmod +x "$bin_dir/AdGuardHome"
mark_installed "$tag" adguardhome

# Service systemd persistant (redémarré après reboot/update firmware)
cat > /etc/systemd/system/adguardhome.service <<EOF
[Unit]
Description=AdGuard Home (UniMarket)
After=network-online.target
Wants=network-online.target
[Service]
# root est nécessaire pour lier le port DNS 53
ExecStart=$bin_dir/AdGuardHome --config $bin_dir/data/config.yaml --workdir $bin_dir/data
Restart=on-failure
[Install]
WantedBy=multi-user.target
EOF
# Conflit known du port 53 : le résolveur de la gateway UniFi l'occupe déjà.
# On préviens explicitement au lieu d'échouer silencieusement au démarrage.
if command -v ss >/dev/null 2>&1 && ss -lntu 2>/dev/null | grep -q ':53 '; then
  warn "Le port DNS 53 est déjà utilisé (résolveur UniFi)."
  warn "AdGuard démarrera sur le port 53 par défaut ; pour l'utiliser comme DNS :"
  warn "  1. Désactivez le DNS de la gateway dans UniFi, OU"
  warn "  2. configurez AdGuardHome --dns-port <port> et pointez UniFi dessus."
fi

if ! systemctl enable --now adguardhome; then
  fail "Le service adguardhome n'a pas démarré (conflit de port probable ?)."
  exit 1
fi

ok "AdGuard Home installé ($tag). Panneau : http://IP_DE_LA_GATEWAY:${WEB_PORT:-3210}"
info "Ensuite, dans UniFi → Réseaux → DHCP/DNS : pointer le DNS vers cette gateway."
