# Compatibilité

| Gateway | Architecture | Statut |
| --- | --- | --- |
| UCG-XD | arm64 | À tester |
| UCG-Max | arm64 | À tester |
| UCG-Fiber | amd64 | À tester |

## Exigences

- UniFi Network doit tourner **sur la gateway elle-même** (pas de contrôleur distant).
- Accès root : console Debug ou SSH.
- Au moins 1 Go d'espace libre dans `/data`.
- Connexion Internet sortante (GitHub + pkgs.netbird.io).

## Test avant publication

1. Sauvegarder UniFi (Settings → Backup).
2. Installer via la ligne curl du README sur une gateway de test dédiée.
3. Vérifier : menu affiché, installation des 2 apps, reboot de la gateway (apps relancées), `unimarket` rechargeable.
