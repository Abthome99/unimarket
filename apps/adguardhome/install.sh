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

# --- Configuration AdGuard Home ---
# BUG v0.1.6 : le script référençait un config.yaml qu'il ne créait jamais →
# AdGuard tournait avec ses ports par défaut (~3000) au lieu du port choisi.
data_dir="$bin_dir/data"
config_file="$data_dir/AdGuardHome.yaml"
mkdir -p "$data_dir"

if [ ! -f "$config_file" ]; then
  # Schéma 'bind_components' (AdGuard Home >= v0.108) : port web choisi + DNS 53.
  cat > "$config_file" <<YAML
bind_components:
  dns:
    bind_hosts:
      - 0.0.0.0
    port: 53
  http:
    address: 0.0.0.0:${WEB_PORT:-3210}
YAML
else
  # Ne jamais écraser : ce fichier peut contenir le compte admin choisi par l'utilisateur.
  info "Configuration existante conservée (compte admin préservé)."
fi

# Service systemd persistant (redémarré après reboot/update firmware)
# Flags alignés sur jcastro/unifi-app-store : --work-dir + --no-check-update
cat > /etc/systemd/system/adguardhome.service <<EOF
[Unit]
Description=AdGuard Home (UniMarket)
After=network-online.target
Wants=network-online.target
[Service]
# root est nécessaire pour lier le port DNS 53
WorkingDirectory=$data_dir
ExecStart=$bin_dir/AdGuardHome --config $config_file --work-dir $data_dir --no-check-update
Restart=on-failure
RestartSec=10s
UMask=0077
[Install]
WantedBy=multi-user.target
EOF
# Conflit known du port 53 : le résolveur de la gateway UniFi l'occupe déjà.
# On préviens explicitement au lieu d'échouer silencieusement au démarrage.
dns_conflict=0
if command -v ss >/dev/null 2>&1 && ss -lntu 2>/dev/null | grep -q ':53 '; then
  dns_conflict=1
  warn "Le port DNS 53 est déjà utilisé (résolveur UniFi)."
fi

systemctl daemon-reload
if ! systemctl enable --now adguardhome; then
  fail "Le service adguardhome n'a pas démarré. Diagnostic : journalctl -u adguardhome -n 40"
  exit 1
fi

# --- Détection du port RÉELLEMENT écouté (pas d'hypothèse) ---
sleep 3
actual_port=$(ss -lntp 2>/dev/null | grep -i 'adguard' | head -1 | awk '{n=$4; sub(/.*:/,"",n); print n}')
if [ -n "$actual_port" ]; then
  ok "AdGuard Home installé ($tag)."
  ok "Panneau : http://IP_DE_LA_GATEWAY:${actual_port}"
  if [ "$actual_port" != "${WEB_PORT:-3210}" ]; then
    warn "Port réel (${actual_port}) ≠ port demandé (${WEB_PORT:-3210}) : la config a peut-être été écrasée par le wizard."
    warn "Pour corriger : éditez '$config_file' (section http.address) puis systemctl restart adguardhome."
  fi
else
  warn "Aucun port TCP AdGuard détecté après 3s. Vérifiez :"
  warn "  systemctl status adguardhome --no-pager | head -15"
  warn "  journalctl -u adguardhome -n 40 --no-pager"
fi
if [ "$dns_conflict" = 1 ]; then
  warn "Conflit DNS port 53 détecté : AdGuard ne répondra pas sur le DNS tant que UniFi l'occupe."
  warn "Solutions : désactiver le DNS de la gateway dans UniFi, OU mettre AdGuard en amont du DHCP."
fi
info "Ensuite, dans UniFi → Réseaux → DHCP/DNS : pointer le DNS vers cette gateway."
