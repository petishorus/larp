# WSL Desktop

**Un vrai bureau Linux dans Windows, en un clic — puis rice-le comme tu veux.**

WSL Desktop installe un bureau **XFCE** dans **WSL (Ubuntu 24.04)** et l'ouvre depuis Windows dans une simple fenêtre : pas de double boot, pas de machine virtuelle, pas d'écran de connexion. Windows reste ton système principal ; Linux est là quand tu en as besoin.

Ensuite, l'apparence se change avec des **rices** : des thèmes complets (couleurs, barre, dock, terminal, fonds d'écran…) qu'on applique, retire et partage en une commande.

```
rice list            # voir les rices
rice apply hacker    # en appliquer un
rice reset           # revenir à la base
rice new mon-rice    # créer le sien
```

## Ce que ça donne

| | |
|---|---|
| **Base** | Bureau épuré façon macOS : barre fine en haut (menu d'applications, horloge), dock centré en bas avec effet de zoom, boutons de fenêtre à gauche, coins arrondis et ombres douces, thème WhiteSur sombre, icônes Papirus, police Inter, fond d'écran WSL Desktop. |
| **Rice `hacker`** (exemple) | Noir + vert néon, barre façon Kali (`root`, espaces *recon / exploit / dev / misc*, CPU · RAM · IP), dock, halo néon, prompt façon Kali, fastfetch, fonds matrix en rotation, `cmatrix` / `hollywood`. |

## Installation

**Prérequis :** Windows 11 (ou 10 22H2) à jour, virtualisation activée (c'est le cas sur la plupart des PC), ~2 Go libres.

1. Télécharger le projet : bouton vert **Code › Download ZIP**, puis extraire (ou `git clone https://github.com/petishorus/wsl-desktop-larp.git`).
2. Dans le dossier extrait, ouvrir **PowerShell** (clic droit › *Ouvrir dans le Terminal*) et lancer :

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\windows\install.ps1
   ```

3. Suivre les messages :
   - **WSL absent ?** Il est installé (accepter la demande d'administrateur), puis **redémarrer** et relancer la même commande.
   - **Création d'Ubuntu :** choisir un nom d'utilisateur et un mot de passe Linux.
   - **Installation (10-20 min) :** le mot de passe Linux est demandé (`sudo`), puis une dernière fois à la fin pour la connexion automatique.
4. Ouvrir **WSL Desktop** depuis le Bureau ou le menu Démarrer.
   À la 1re ouverture, si Windows parle d'un certificat inconnu : cocher **« Ne plus me demander »** puis **Oui**.

Le script **détecte ce qui existe déjà** : WSL, une Ubuntu 24.04 présente (`Ubuntu-24.04` ou `Ubuntu`), une installation précédente. Il la réutilise au lieu de tout refaire.

**Installer directement avec un rice :** `... install.ps1 -Rice hacker`
**Choisir la distribution :** `... install.ps1 -Distro <nom>` (Ubuntu 24.04)

La mise à l'échelle (100 %, 150 %, 200 %…) et la taille de la fenêtre sont détectées automatiquement depuis Windows. Pour forcer une taille : `-Width 1920 -Height 1080`, ou modifier `%LOCALAPPDATA%\WSLDesktop\config.json`.

## Mettre à jour

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\update.ps1
```

Récupère la dernière version du dépôt (`git pull`) puis relance l'installation. **Rien n'est perdu** : distribution, rice actif, taille de fenêtre et identifiants sont conservés ; seuls les fichiers du projet et les réglages sont réappliqués. Relancer `install.ps1` a le même effet, sans le `git pull`.

Si le projet a été téléchargé en ZIP (pas de git) : télécharger le nouveau ZIP et lancer `install.ps1` depuis celui-ci.

## Utilisation

| Raccourci | Action |
|---|---|
| `Alt` + `Espace` | Menu des applications |
| `Alt` + `Entrée` | Terminal |
| `Alt` + `E` | Fichiers |

> En mode fenêtre, Windows garde la touche ⊞ pour lui : les raccourcis du bureau utilisent donc `Alt`.

Fermer la fenêtre suffit : WSL est relâché automatiquement. Ta session Linux est la même que dans le terminal WSL et VS Code (mêmes fichiers, mêmes outils). Les fichiers Windows sont dans `/mnt/c`.

## Les rices

Dans un terminal Linux (celui du bureau, ou Ubuntu dans Windows Terminal) :

| Commande | Effet |
|---|---|
| `rice list` | liste les rices (`*` = actif) |
| `rice apply <nom>` | applique un rice |
| `rice reset` | revient à la base |
| `rice new <nom>` | crée ton rice à partir du modèle, dans `~/.config/wsl-desktop/rices/<nom>` |

Le bureau se ferme pendant l'application : rouvre-le avec l'icône. Appliquer un rice repart toujours de la base, donc on peut passer de l'un à l'autre sans accumuler de réglages.

### Créer son rice

1. `rice new mon-rice`
2. Éditer `~/.config/wsl-desktop/rices/mon-rice/apply.sh` : le modèle est commenté pas à pas (thème, icônes, polices, fond d'écran, effets, dock, CSS, prompt). Ajouter ses fichiers (images, CSS…) dans le même dossier.
3. `rice apply mon-rice`, ajuster, recommencer.

Les briques disponibles (`write_xsettings`, `write_xfwm`, `autostart`, `on_first_session`, `shell_rc`, `managed`…) sont décrites en tête du modèle et dans `linux/lib.sh`. Le rice `hacker` est un exemple complet.

### Partager son rice

Copier son dossier dans `rices/<nom>/` du dépôt et proposer une *pull request*. Un bon rice :
- démarre par `rice_begin <nom>` et finit par `rice_end` ;
- déclare avec `managed` tout fichier créé hors des réglages XFCE (pour que `rice reset` le retire) ;
- indique une ligne `# description:` (affichée dans `rice list`) ;
- n'utilise que des sources fiables (dépôts Ubuntu, GitHub officiel des projets).

## Développer et tester

Le dépôt est fait pour être modifié et testé directement sur son PC.

1. **Cloner** le dépôt dans un dossier Windows (avec [Git pour Windows](https://git-scm.com/download/win) ou `winget install Git.Git`) :
   ```powershell
   git clone https://github.com/petishorus/wsl-desktop-larp.git C:\Users\<toi>\Projets\wsl-desktop-larp
   ```
2. **Modifier** les fichiers (VS Code : `code C:\Users\<toi>\Projets\wsl-desktop-larp`).
3. **Tester** la modification :

   | Modif | Commande de test |
   |---|---|
   | Un rice (`rices/…`) ou `linux/lib.sh` | `install.ps1 -Quick` (≈ 1 min, sans toucher aux paquets) |
   | Les paquets / `linux/install.sh` | `install.ps1` (complet) |
   | Le lanceur / `windows/…` | `install.ps1 -Quick` |

   Puis rouvrir **WSL Desktop**. Depuis Ubuntu, l'équivalent est `bash linux/install.sh --quick` (dans le dossier du dépôt, via `/mnt/c/...`).
4. **Enregistrer** : `git add -A`, `git commit -m "…"`, `git push`. Les autres récupèrent la modif avec `update.ps1`.

`install.ps1` recopie le dépôt dans Ubuntu (`~/.local/share/wsl-desktop`) à chaque lancement : c'est toujours la version de ton dossier qui est testée. La version installée est visible avec `cat ~/.config/wsl-desktop/installed`.

## Structure

```
wsl-desktop-larp/
├── windows/
│   ├── install.ps1      installation complète (point d'entrée)
│   ├── update.ps1       git pull + réinstallation (conserve l'existant)
│   ├── launch.ps1       lanceur de l'icône : démarre WSL, ouvre le bureau
│   └── uninstall.ps1    retire l'intégration Windows
├── linux/
│   ├── install.sh       base : XFCE, xrdp, session, commande rice
│   ├── lib.sh           fonctions communes + apparence de base
│   ├── base/            fichiers de la base (effets, menus, 1re session)
│   └── rice             la commande « rice »
├── rices/
│   ├── _template/       modèle commenté pour créer un rice
│   └── hacker/          rice d'exemple
├── assets/            icône + fond d'écran de la base
└── VERSION
```

## Comment ça marche

```
Icône WSL Desktop ─► launch.ps1 ─► démarre Ubuntu (WSL) et le garde allumé
                                 └► Bureau à distance (mstsc) ─► localhost:3390
                                                                └► xrdp (connexion auto) ─► XFCE (X11)
```

- **xrdp** écoute sur le port **3390** (le 3389 reste à Windows).
- `~/.xsession` force XFCE en **X11** : sans ça, XFCE tente l'affichage Wayland de WSLg et l'écran reste noir.
- Le mot de passe Linux est gardé dans le **Gestionnaire d'identification Windows** (connexion sans écran de login).

## Dépannage

| Symptôme | Solution |
|---|---|
| « Impossible de se connecter » | Relancer l'icône (WSL démarrait). Sinon, dans Ubuntu : `sudo systemctl restart xrdp`. |
| Écran noir / fenêtre qui se ferme aussitôt | `cat ~/.xsession` (3 lignes, la 1re commence par `unset`) et `tail -40 ~/.xsession-errors`. Relancer `install.ps1` répare. |
| Écran de connexion xrdp au lieu du bureau | Identifiants absents : `cmdkey /generic:TERMSRV/localhost /user:<utilisateur_linux> /pass` dans PowerShell. |
| Tout est trop petit / trop gros | Relancer `install.ps1` après avoir changé l'échelle Windows, ou éditer `~/.config/wsl-desktop/display.conf` (`SCALE=1` ou `2`) puis `rice apply <rice actif>`. |
| Un rice s'est mal appliqué | `rice reset`, puis réessayer. |

## Désinstaller

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\uninstall.ps1
```

Retire l'icône, le lanceur et les identifiants. Ubuntu n'est pas touché ; pour le supprimer avec **toutes ses données** (irréversible) : `wsl --unregister Ubuntu-24.04`.

## Licence

MIT. Projets utilisés : XFCE, xrdp, Plank, picom, [WhiteSur GTK Theme](https://github.com/vinceliuice/WhiteSur-gtk-theme), Papirus, [Tokyonight GTK Theme](https://github.com/Fausto-Korpsvart/Tokyonight-GTK-Theme), [Nerd Fonts](https://www.nerdfonts.com/), [starship](https://starship.rs/), [fastfetch](https://github.com/fastfetch-cli/fastfetch).
