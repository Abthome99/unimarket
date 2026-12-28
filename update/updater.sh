#!/usr/bin/env bash
# UniMarket updater - vérifie les releases GitHub des apps installées et
# met à jour automatiquement (ou propose la mise à jour en mode manuel).
set -euo pipefail
HOME_DIR="${UNIMARKET_HOME:-/data/unimarket}"
FORCE=0
case "${1:-}" in --force) FORCE=1 ;; esac

log_line() { echo "[$(date '+%F %T')] $*"; }

if [ ! -f "$HOME_DIR/config.conf" ]; then log_line "Pas de config, rien à faire."; exit 0; fi
grep -q '^AUTUPDATES=yes' "$HOME_DIR/config.conf" || grep -q '^AUTUPDATES=\(true\|1\)$' "$HOME_DIR/config.conf" || {
  [ "$FORCE" = 1 ] || { log_line "Mises à jour auto désactivées (Préférences pour activer)."; exit 0; }
}

for appdir in "$HOME_DIR/apps"/*; do
  [ -d "$appdir" ] || continue
  name=$(basename "$appdir")
  repo_file="$appdir/repo"
  [ -f "$repo_file" ] || continue
  repo=$(cat "$repo_file")
  installed_ver=$(cat "$HOME_DIR/state/$name.version" 2>/dev/null || echo "0.0.0")

  latest=$(curl -fsSL --max-time 30 "https://api.github.com/repos/$repo/releases/latest" \
    | grep '"tag_name"' | head -1 | cut -d'"' -f4 | tr -d 'v') || {
      log_line "$name : API GitHub injoignable, on repasse."; continue
  }

  if [ "$latest" = "$installed_ver" ]; then
    log_line "$name : à jour ($installed_ver)."
  else
    log_line "$name : mise à jour disponible ($installed_ver → $latest)."
    if [ "$FORCE" = 1 ] || grep -q '^AUTOMERGE=yes' "$HOME_DIR/config.conf"; then
      UNIMARKET_STATE="$HOME_DIR/state/$name.conf" bash "$appdir/install.sh" --update \
        && log_line "$name : mise à jour réussie." \
        || log_line "$name : ÉCHEC de la mise à jour (consultez /var/log/unimarket-updates.log)."
    fi
  fi
done
log_line "Terminé."