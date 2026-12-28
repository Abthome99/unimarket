#!/usr/bin/env bash
# Retire NetBird proprement
set -euo pipefail
echo "Attention : cette opération retire le nœud du mesh."
printf 'Continuer ? [o/N] '
read -r rep
case "$rep" in o|O) ;; *) echo "Annulé."; exit 0 ;; esac
netbird down 2>/dev/null || true
systemctl disable --now netbird 2>/dev/null || true
rm -f /etc/systemd/system/netbird.service
rm -rf /usr/bin/netbird "$UNIMARKET_HOME/apps/netbird"
systemctl daemon-reload || true
echo "NetBird retiré."