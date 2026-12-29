# UniMarket 🛒🔐

Installe et gère des applications de sécurité réseau sur ta passerelle **UniFi Cloud Gateway (UCG)** — une app à la fois, via un simple menu.

Apps disponibles :

| App | Rôle |
| --- | --- |
| 🛡️ AdGuard Home | Blocage pub/tracking/malware DNS au niveau réseau |
| 🔗 NetBird | VPN mesh chiffré pour l'accès distant |

## Installation rapide

Ouvre **UniFi Network → Devices → ta gateway → Settings → Debug**, puis :

```sh
( installer=$(curl -fsSL https://raw.githubusercontent.com/Abthome99/unimarket/main/install.sh) && bash -c "$installer" )
```

> 💡 Cette forme (capture du script puis `bash -c`) garantit que le menu garde l'accès
> au clavier. Le simple `curl | bash` ferme le menu immédiatement car stdin est un tube.

> ⚠️ Sauvegarde UniFi avant toute installation : l'installateur tourne en root et peut affecter la garantie.

## Recharger le menu

```sh
unimarket
```

(Raccourci installé dans `/usr/local/bin/unimarket`)

## Fonctionnalités

- 📦 **Catalogue extensible** : ajoute une app en créant un dossier dans `apps/` (voir ci-dessous)
- 🔄 **Mises à jour automatiques quotidiennes** (4h17, via cron) — activables/désactivables dans le menu → Préférences
- 🔧 **Maintenance manuelle** : recherche et installation des mises à jour depuis le menu
- 🏗️ **Architecture détectée automatiquement** : arm64 (UCG-XD/Max) ou amd64 (UCG-Fiber)
- ♻️ **Survie aux updates firmware** : tout vit dans `/data/unimarket/` + services systemd ré-enregistrés

## Ajouter une nouvelle app

Crée `apps/<nom>/` avec 4 fichiers :

| Fichier | Contenu |
| --- | --- |
| `label` | Nom lisible dans le menu (ex. `🛡️ AdGuard Home`) |
| `repo` | Dépôt GitHub pour détecter les mises à jour (ex. `AdguardTeam/AdGuardHome`) |
| `install.sh` | Installe l'app, crée le service systemd `<nom>`, enregistre la version via `mark_installed <version>` |
| `uninstall.sh` | Retire l'app et son service proprement |

L'app reçoit la variable d'environnement `UNIMARKET_STATE` (chemin de sa config persistante) et peut sourcer `lib/common.sh` pour les fonctions de log (`info`, `ok`, `warn`, `fail`) et `lib/detect.sh` pour `detect_gateway`.

## Structure du projet

```
unimarket/
├── install.sh          # Bootstrap : vérifications + installation + cron
├── unimarket           # Menu principal (TUI)
├── lib/
│   ├── common.sh       # Logs, config, cycle de vie des apps
│   └── detect.sh       # Détection passerelle/architecture
├── apps/               # Une app = un dossier install.sh/uninstall.sh/label/repo
│   ├── adguardhome/
│   └── netbird/
├── update/updater.sh   # Check releases GitHub + maj auto (cron quotidien)
└── docs/
    ├── COMPATIBILITY.md
    └── recovery.md
```

## Notes techniques

- **AdGuard Home** écoute sur le port 53 (DNS) — pense à pointer UniFi → Réseaux → DHCP vers la gateway après installation. Le panneau web tourne sur un port libre proposé à l'installation (défaut 3210).
- **NetBird** nécessite une Setup Key depuis ta console NetBird ; le client est installé via le script officiel `pkgs.netbird.io/install.sh`.
- Logs des mises à jour : `/var/log/unimarket-updates.log`.
