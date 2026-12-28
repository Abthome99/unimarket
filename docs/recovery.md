# Récupération après un souci

## Les apps tournent encore mais le menu ne se relance plus
```sh
/usr/local/bin/unimarket
```

## Le store a disparu après une mise à jour firmware
L'installateur n'est pas destructif : relance simplement la ligne d'installation du README. `state/` et `config.conf` conservent tes réglages.

## Une app ne démarre plus au boot
```sh
systemctl status adguardhome      # ou netbird
journalctl -u adguardhome -n 50 --no-pager
```
Puis relance : `systemctl restart <app>`.

## Tout remettre à zéro (sur ta gateway uniquement)
```sh
systemctl disable --now adguardhome netbird 2>/dev/null
rm -rf /data/unimarket /etc/cron.d/unimarket-updates /usr/local/bin/unimarket
```
⚠️ Cela ne touche pas aux données UniFi. Vérifie quand même ton backup avant.
