#!/usr/bin/env bash
# NetBird - installeur UniMarket (VPN mesh)
set -euo pipefail
: "${UNIMARKET_STATE:?}"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/common.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/detect.sh"

app=netbird
repo="netbird-io/netbird"
bin_dir="$UNIMARKET_HOME/apps/$app/bin"
conf_file="$UNIMARKET_STATE"

# NetBird ne fournit pas de binaire linux arm64 officiel simple sur toutes
# les releases : on installe via le script officiel s'il existe, sinon pause.
detect_gateway

if [ ! -f "$conf_file" ]; then
  printf 'Management URL (setup key gérée par la console) [défaut : netbird.io] : '
  read -r mgmt
  echo "MGMT_URL=${mgmt:-netbird.io}" > "$conf_file"
fi
# shellcheck disable=SC1091
source "$conf_file"

# Défensive : si un ancien fichier de conf sans MGMT_URL existe, on ne plante pas
MGMT_URL="${MGMT_URL:-netbird.io}"
setup_key="${SETUP_KEY:-}"
if [ ! -f "$bin_dir/netbird" ]; then
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  info "Téléchargement du client NetBird..."
  # Le script officiel supporte aarch64/amd64
  curl -fsSL --max-time 120 https://pkgs.netbird.io/install.sh | bash
  if ! command -v netbird >/dev/null; then
    fail "Install NetBird impossible sur cette architecture."
    exit 1
  fi
fi

version=$(netbird version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
mark_installed "${version:-inconnue}" netbird

# Connexion au mesh (setup key demandée une seule fois, puis stockage local)
if ! netbird status >/dev/null 2>&1; then
  printf 'Setup key NetBird (console → Peers) : '
  read -rs setup_key; echo
  netbird up --management-url "https://$MGMT_URL" --setup-key "$setup_key" &
  info "Connexion au mesh démarrée en arrière-plan."
fi

# Service systemd persistant
cat > /etc/systemd/system/netbird.service <<'EOF'
[Unit]
Description=NetBird (UniMarket)
After=network-online.target
Wants=network-online.target
[Service]
ExecStart=/usr/bin/netbird up --config /root/.netbird/config.json
Restart=on-failure
RestartSec=5s
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload && systemctl enable netbird

ok "NetBird installé ($version)."
info "Retrouvez cet appareil dans votre console NetBird."
