#!/usr/bin/env bash
# UniMarket - Installeur bootstrap pour passerelles UniFi (UCG)
# Usage : coller dans la console Debug de la gateway (forme qui préserve stdin/tty) :
#   ( installer=$(curl -fsSL https://raw.githubusercontent.com/Abthome99/unimarket/main/install.sh) && bash -c "$installer" )
set -euo pipefail

INSTALL_DIR="/data/unimarket"
BIN_LINK="/usr/local/bin/unimarket"
# Archive de la release courante (générée automatiquement par .github/workflows/release.yml)
VERSION="0.1.7"
# codeload = URL directe GitHub SANS redirection (compatible avec le curl
# intégré à UniFi OS ; l'URL /releases/download/ renvoie un 302 vers un objet
# signé que certains clients vieillis ne suivent pas → 404).
# URL de repli si codeload échoue (DNS, proxy, release absente)
REPO_FALLBACKS=(
  "https://github.com/Abthome99/unimarket/releases/download/v${VERSION}/unimarket-${VERSION}.tar.gz"
)

# Télécharge la première URL qui répond ; affiche celle qui a échoué
download_src() {
  local dest="$1" url
  for url in "https://codeload.github.com/Abthome99/unimarket/tar.gz/refs/tags/v${VERSION}" "${REPO_FALLBACKS[@]}"; do
    if curl -fsSL --retry 3 --max-time 120 "$url" -o "$dest"; then
      log "Source récupérée depuis : $url"
      return 0
    fi
    warn "Échec avec : $url"
  done
  return 1
}

log()  { printf '\e[1;32m[UniMarket]\e[0m %s\n' "$*"; }
warn() { printf '\e[1;33m[UniMarket][ATTENTION]\e[0m %s\n' "$*" >&2; }
err()  { printf '\e[1;31m[UniMarket][ERREUR]\e[0m %s\n' "$*" >&2; exit 1; }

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

if ! download_src "$TMP/src.tar.gz"; then
  err "Téléchargement impossible de la source v${VERSION}."
  err "Vérifiez la connectivité Internet de la gateway, le proxy éventuel,"
  err "et que le tag v${VERSION} existe bien sur GitHub."
  exit 1
fi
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
