# Changelog UniMarket

## v0.1.7 — 2026-12-29

**Correctif : panneau AdGuard Home inaccessible après installation (pas d'accès web).**

- Cause n°1 : le service systemd référençait un fichier `config.yaml` que le script ne
  créait jamais → AdGuardHome tournait avec **ses ports par défaut** (souvent ~3000)
  au lieu du port demandé pendant l'installation (3210).
- Cause n°2 : conflit sur le port DNS 53 déjà occupé par le résolveur UniFi → signalé
  clairement mais AdGuard peut ne pas démarrer correctement.
- Corrections :
  - écriture d'une `AdGuardHome.yaml` initiale au schéma `bind_components`
    (port web choisi + DNS 53) — **uniquement si le fichier n'existe pas**,
    pour ne jamais écraser le compte admin choisi par l'utilisateur ;
  - flags systemd alignés sur jcastro/unifi-app-store (`--work-dir`, `--no-check-update`,
    `WorkingDirectory`, `UMask=0077`) ;
  - détection du port **réellement écouté** via `ss` après démarrage et affichage de
    l'URL exacte du panneau (au lieu d'une hypothèse) + message si le port diffère
    du port demandé ;
  - diagnostic en cas d'échec : instructions `journalctl`/`systemctl status` affichées.

## v0.1.6 — 2026-12-29

**Correctif : installation d'AdGuard Home impossible (`CONF_FILE: unbound variable`).**

- Symptôme constaté sur UCG-Max en sélectionnant l'app 1 du menu :
  `apps/adguardhome/install.sh: line 14: CONF_FILE: unbound variable`.
- Cause : incohérence de casse — la variable est définie `conf_file` (minuscules)
  mais référencée `$CONF_FILE` (majuscules) aux lignes 14/17/19. Avec `set -u`,
  toute variable non définie fait planter le script.
- Second bug du même genre corrigé : ligne 54 utilisait `$TAG` au lieu de `$tag`
  (plantage *après* un téléchargement réussi).
- Améliorations associées :
  - conflit port DNS 53 (déjà occupé par le résolveur UniFi) désormais signalé
    explicitement avec marche à suivre, au lieu d'un échec silencieux ;
  - vérification que `systemctl enable --now` réussit réellement (message clair +
    sortie non nulle en cas d'échec) ;
  - NetBird : `MGMT_URL` a désormais un défaut (`netbird.io`), robustesse si un
    ancien fichier de config sans cette variable existait.

## v0.1.5 — 2026-12-29

**Correctif : le menu se fermait immédiatement après « Choix : » (stdin consommé par le pipe).**

- Symptôme constaté sur UCG-Max : `curl … | bash` → menu affiché, puis retour direct au prompt
  bash ; taper `1` déclenchait `-bash: 1: command not found`.
- Cause : avec `curl | bash`, stdin du script est le tube curl. Une fois le script lu,
  `read -r choice` reçoit un EOF → la boucle se termine sans attendre de saisie.
- Fix double sécurité :
  1. `unimarket` bascule stdin sur `/dev/tty` s'il n'est pas un terminal interactif ;
  2. la commande d'installation documentée (README + install.sh) adopte la forme
     `( installer=$(curl …) && bash -c "$installer" )`, qui conserve le tty —
     même pattern que celui utilisé par jcastro/unifi-app-store.

## v0.1.4 — 2026-12-29

**Correctif : menu introuvable après installation (`lib/common.sh: No such file or directory`).**

- Cause : le script `unimarket` déduisait son chemin (`HERE`) depuis sa propre position.
  Installé dans `/usr/local/bin/`, il cherchait donc `lib/common.sh` à côté de lui
  (`/usr/local/bin/lib/...`) au lieu de `/data/unimarket/lib/...`.
- Fix : résolution prioritaire de l'emplacement canonique `/data/unimarket` (si présent),
  repli sur le dossier du script en mode développement depuis un checkout.

## v0.1.3 — 2026-12-29

Toutes modifications ou correctifs déclenchent une **nouvelle version** taguée,
publiée automatiquement sur GitHub Releases (workflow `.github/workflows/release.yml`),
avec la version courante épinglée dans `install.sh` (`VERSION=`).

## v0.1.3 — 2026-12-29

**Correctif : install échouait en 404 sur les gateway UniFi (testé sur UCG-Max).**

- Cause : l'URL `/releases/download/...` renvoie une **redirection HTTP 302** vers un objet
  Azure signé (`release-assets.githubusercontent.com`). Le curl embarqué dans UniFi OS ne la
  suit pas correctement → `curl: (22) ... 404`.
- Fix : `REPO_TARBALL` pointe désormais vers **codeload.github.com** (URL directe, 200,
  sans redirection), avec `--retry 3 --max-time 120` et un message d'erreur qui affiche
  l'URL exacte qui a échoué.
- Ajout de ce fichier CHANGELOG.md : chaque version documente son motif ici.

## v0.1.2 — 2026-12-29

**Correctifs CI/CD :**

- `release.yml` : l'archive de release était **vide (1 Ko)** car `tar unimarket/` cherchait un
  dossier qui n'existe pas dans le workspace du runner. Remplacé par `git archive` (fichiers
  versionnés uniquement, préfixe `unimarket/`).
- `checks.yml` : l'action `ludeeus/shellcheck-action@v6` n'existe pas → échec dès "Set up job".
  Remplacée par un install shellcheck via apt en `continue-on-error` (avertissements non bloquants).
- `install.sh` : détection du dossier source de l'archive rendue robuste (archive plate
  ou préfixée), vérification que `install.sh` est bien présent avant copie.

## v0.1.1 — 2026-12-29

- Tag réémis après suppression du tag v0.1.0 cassé (release vide + workflow checks en échec).

## v0.1.0 — 2026-12-28

**Première version.** Store bash/TUI pour passerelles UniFi UCG (UCG-XD / UCG-Max /
UCG-Fiber), apps de sécurité réseau :

- 🛡️ **AdGuard Home** — blocage pub/tracking/malware DNS (port 53, panneau web sur port libre).
- 🔗 **NetBird** — VPN mesh chiffré pour l'accès distant.
- Menu principal (`unimarket`), installation bootstrap via `curl | bash` dans la console Debug.
- Mises à jour automatiques quotidiennes (cron 4h17) via `update/updater.sh` + API GitHub
  Releases ; bascule on/off dans le menu → Préférences.
- Détection automatique architecture arm64/amd64 et de la passerelle (`lib/detect.sh`).
- Tout persiste dans `/data/unimarket/` (survit aux updates firmware) + services systemd.
- Contrat d'ajout d'app : dossier `apps/<nom>/` avec `label`, `repo`, `install.sh`, `uninstall.sh`.