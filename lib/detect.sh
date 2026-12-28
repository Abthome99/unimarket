#!/usr/bin/env bash
# UniMarket - Détection de la passerelle (modèle, architecture, versions)
set -euo pipefail

detect_gateway() {
  local arch model os_ver
  arch=$(uname -m)
  MODEL="$(unifi_version 2>/dev/null | awk 'NR==1{print $NF}' || echo "inconnu")"
  OS_VER=$(cat /etc/os-release 2>/dev/null | grep -E '^VERSION=' | cut -d= -f2 | tr -d '"' || echo "?")

  # UCG attendus : arm64 (XD/Max) ou amd64 (Fiber)
  case "$arch" in
    aarch64|arm64) GATEWAY_ARCH="arm64" ;;
    x86_64)        GATEWAY_ARCH="amd64" ;;
    *) fail "Architecture non supportée : $arch" ; exit 1 ;;
  esac

  info "Passerelle détectée : modèle=$MODEL arch=$GATEWAY_ARCH os=$OS_VER"
}

# Meilleure lecture possible de la version UniFi OS (selon disponibilité)
unifi_version() {
  if command -v ubiosconfig >/dev/null 2>&1; then
    ubiosconfig cluster get "unifi_os.version" 2>/dev/null && return 0
  fi
  cat /var/lib/unifi/version 2>/dev/null || true
}
