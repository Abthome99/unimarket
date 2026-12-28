#!/usr/bin/env bash
# UniMarket - Fonctions communes (logs, configuration, état des apps)
# shellcheck disable=SC2034  # variables héritées du menu

UNIMARKET_HOME="${UNIMARKET_HOME:-/data/unimarket}"
STATE_DIR="$UNIMARKET_HOME/state"
CONFIG_FILE="$UNIMARKET_HOME/config.conf"
LOG_TAG="unimarket"

# --- Log : log <niveau> <message>
log() {
  local level="$1"; shift
  printf '\e[1;36m[%s] [%-9s]\e[0m %s\n' "$(date '+%F %T')" "$level" "$*"
}
info() { log "INFO"     "$*"; }
ok()    { log "OK"       "$*"; }
warn()  { log "AVERT"    "$*"; }
fail()  { log "ERREUR"   "$*" >&2; }

# --- Config globale (clé=valeur), créée au premier lancement
touch "$CONFIG_FILE"

get_config() {
  local key="$1" def="${2:-}"
  grep -E "^${key}=" "$CONFIG_FILE" 2>/dev/null | tail -1 | cut -d= -f2- || echo "$def"
}

set_config() {
  local key="$1" val="$2"
  if grep -qE "^${key}=" "$CONFIG_FILE"; then
    sed -i "s|^${key}=.*|${key}=${val}|" "$CONFIG_FILE"
  else
    echo "${key}=${val}" >> "$CONFIG_FILE"
  fi
}

# --- État d'une app -----------------------------------------------------
is_installed() {
  local app="$1"
  [ -d "$UNIMARKET_HOME/apps/$app" ] && systemctl is-active --quiet "$app" 2>/dev/null
}

installed_version() {
  cat "$UNIMARKET_HOME/state/$1.version" 2>/dev/null || echo "inconnue"
}

# Enregistrer une version installée
mark_installed() {
  mkdir -p "$UNIMARKET_HOME/state"
  echo "$1" > "$UNIMARKET_HOME/state/$2.version"
}

# --- Catalogue des apps disponibles --------------------------------------
# Chaque app = un dossier dans apps/ contenant : install.sh, uninstall.sh,
# et éventuellement configure.sh. Ajout d'une nouvelle app = nouveau dossier.
catalog_available() {
  local d name
  for d in "$UNIMARKET_HOME/apps"/*; do
    [ -d "$d" ] || continue
    name=$(basename "$d")
    # App masquée si marquée obsolète/interdite
    [ -f "${d}/disabled" ] && continue
    echo "$name"
  done
}

app_label() {
  local app="$1"
  if [ -f "$UNIMARKET_HOME/apps/$app/label" ]; then
    cat "$UNIMARKET_HOME/apps/$app/label"
  else
    echo "$app"
  fi
}

app_status() {
  local app="$1"
  if is_installed "$app"; then
    echo "$(installed_version "$app") en cours"
  else
    echo "disponible"
  fi
}

catalog_installed() { catalog_available; }

# --- Cycle de vie d'une app (install / uninstall / update) --------------
# Chaque app est un dossier apps/<nom>/ contenant :
#   label        — nom lisible dans le menu
#   repo         — GitHub owner/repo pour détecter les mises à jour
#   install.sh   — reçoit UNIMARKET_STATE et installe/créé le service systemd
#   uninstall.sh — retire l'app proprement
install_app() {
  local app="$1" script="$UNIMARKET_HOME/apps/$1/install.sh"
  if [ ! -f "$script" ]; then fail "install.sh absent pour $app."; return 1; fi
  mkdir -p "$STATE_DIR"
  UNIMARKET_STATE="$STATE_DIR/$app.conf" bash "$script" || { fail "Échec d'installation de $app."; return 1; }
  mark_installed "$(installed_version_hint "$app")" "$app"
  ok "$app installé. Pour gérer : retour menu → $app."
}

uninstall_app() {
  local app="$1" script="$UNIMARKET_HOME/apps/$1/uninstall.sh"
  printf 'Retirer %s ? Toutes ses données seront supprimées. [o/N] ' "$app"
  read -r rep
  case "$rep" in o|O) ;; *) info "Annulé."; return 0 ;; esac
  if [ -f "$script" ]; then bash "$script" || fail "Échec du retrait de $app. (consultez les logs)"; fi
  systemctl disable --now "$app" 2>/dev/null || true
  rm -rf "$UNIMARKET_HOME/apps/$app/data" "$STATE_DIR/$app.version" "$STATE_DIR/$app.conf"
  ok "$app retiré."
}

update_app() {
  local app="$1"
  info "Mise à jour de $app : relance du script d'installation..."
  UNIMARKET_STATE="$STATE_DIR/$app.conf" bash "$UNIMARKET_HOME/apps/$app/install.sh" --update \
    && ok "$app mis à jour." || fail "Échec de mise à jour de $app."
}

# Version lue depuis la release GitHub (updater) ou le binaire local
installed_version_hint() {
  local app="$1"
  if [ -f "$STATE_DIR/$app.version" ]; then cat "$STATE_DIR/$app.version"; else echo "0.0.0-local"; fi
}

# --- Mises à jour automatiques ------------------------------------------
set_autoupdate() {
  local on="$1"
  if [ "$on" = true ]; then set_config AUTUPDATES yes; else set_config AUTUPDATES no; fi
}

autoupdates_enabled() {
  [ "$(get_config AUTUPDATES yes)" = yes ]
}
