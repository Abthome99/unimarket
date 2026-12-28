#!/usr/bin/env bash
# Retire AdGuard Home proprement
set -euo pipefail
app=adguardhome
systemctl disable --now adguardhome 2>/dev/null || true
rm -f /etc/systemd/system/adguardhome.service
rm -rf "$(dirname "${BASH_SOURCE[0]}")/data" "$UNIMARKET_HOME/apps/$app"
systemctl daemon-reload || true
echo "AdGuard Home retiré."