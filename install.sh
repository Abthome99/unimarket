#!/usr/bin/env bash
# UniMarket - Installeur bootstrap pour passerelles UniFi (UCG)
# Usage : coller dans la console Debug de la gateway :
#   curl -fsSL https://raw.githubusercontent.com/<to/>/main/install.sh | bash
set -euo pipefail

INSTALL_DIR="/data/unimarket"
BIN_LINK="/usr/local/bin/unimarket"
# Archive de la release courante (générée automatiquement par .github/workflows/release.yml)
VERSION="0.1.0"
REPO_TARBALL="https://codeload.github.com/Abthome99/unimarket/tar.gz/refs/tags/v${VERSION}"

log() { printf '\e[1;32m[UniMarket]\e[0m %s\n' "$*"; }
err() { printf '\e[1;31m[UniMarket][ERREUR]\e[0m %s\n' "$*" >&2; exit 1; }

# --- Vérifications préalables ---
[ "$(id -u)" -eq 0 ] || err "Installeur à lancer en root (via SSH ou console Debug)."

ARCH=$(uname -m)
case "$ARCH" in
  aarch64|arm64) ARCH_TAG="arm64" ;;
  x86_64|amd64)  ARCH_TAG="amd64" ;;
  *) err "Architecture non supportée : $ARCH (UCG attendus : arm64 ou amd64)." ;;
esac

if [ ! -d /data ]; then
  err "/data absent : ceci n'est pas une gateway UniFi OS standard."
fi

log "Installation de UniMarket dans $INSTALL_DIR ..."
mkdir -p "$INSTALL_DIR"

# --- Récupération du code ---
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

curl -fsSL "$REPO_TARBALL" -o "$TMP/src.tar.gz" || err "Téléchargement impossible (vérifiez REPO_TARBALL)."
tar xzf "$TMP/src.tar.gz" -C "$TMP"
SRC_DIR=$(find "$TMP" -maxdepth 1 -type d -name 'unimarket-*' | head -1)
[ -n "$SRC_DIR" ] || err "Arborescence du dépôt introuvable dans l'archive."

# Conserver les apps déjà installées (/data/unimarket/apps ne sera pas écrasé)
mv "$INSTALL_DIR/old" "$TMP/keep-apps" 2>/dev/null || true
[ -d "$SRC_DIR" ] && cp -a "$SRC_DIR"/. "$INSTALL_DIR/"

cp -a "$INSTALL_DIR/unimarket" "$BIN_LINK" && chmod +x "$BIN_LINK"
chmod +x "$INSTALL_DIR/lib/"*.sh 2>/dev/null || true
chmod +x "$INSTALL_DIR/update/updater.sh" 2>/dev/null || true

# --- Planificateur de mises à jour automatiques (cron quotidien) ---
CRON_FILE="/etc/cron.d/unimarket-updates"
cat > "$CRON_FILE" <<EOF
17 4 * * * root $INSTALL_DIR/update/updater.sh >> /var/log/unimarket-updates.log 2>&1
EOF
chmod 644 "$CRON_FILE"

log "UniMarket installé. Lancement du menu..."
exec "$BIN_LINK"
