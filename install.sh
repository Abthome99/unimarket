#!/usr/bin/env bash
# UniMarket - Installeur bootstrap pour passerelles UniFi (UCG)
# Usage : coller dans la console Debug de la gateway :
#   curl -fsSL https://raw.githubusercontent.com/<to/>/main/install.sh | bash
set -euo pipefail

INSTALL_DIR="/data/unimarket"
BIN_LINK="/usr/local/bin/unimarket"
# Archive de la release courante (générée automatiquement par .github/workflows/release.yml)
VERSION="0.1.1"
REPO_TARBALL="https://github.com/Abthome99/unimarket/releases/download/v${VERSION}/unimarket-${VERSION}.tar.gz"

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
# L'archive peut avoir un dossier préfixé (unimarket-X.Y.Z) ou être plate : on gère les deux cas
SRC_DIR=$(find "$TMP" -mindepth 1 -maxdepth 2 -type d -name 'unimarket*' | head -1)
if [ -z "$SRC_DIR" ]; then
  # Pas de dossier unimarket* : l'archive est plate, on utilise la racine directement
  SRC_DIR="$TMP"
fi
[ -f "$SRC_DIR/install.sh" ] || err "install.sh introuvable dans l'archive."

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
