# WSL Cyber Desktop

Un bureau Linux **XFCE au look hacker / cyber**, qui tourne dans **WSL (Ubuntu 24.04)** et s'ouvre depuis Windows en un clic, dans une fenêtre, sans écran de connexion.

- Windows reste le système principal ; Linux est disponible à la demande.
- Bureau classique et simple (fenêtres à la souris, barre, dock, menu), mais entièrement personnalisé.
- Installation reproductible : **une seule commande** depuis Windows.

## Aperçu

| Élément | Détail |
|---|---|
| Bureau | XFCE 4.18, échelle 200 % (écrans haute résolution) |
| Thème | Tokyonight *Green / Black*, icônes Papirus (dossiers verts), police JetBrainsMono Nerd Font |
| Barre du haut | Menu « root », espaces de travail *recon / exploit / dev / misc*, horloge, CPU · RAM · IP |
| Dock | Plank (terminal, fichiers, éditeur, images, gestionnaire des tâches, paramètres) |
| Effets | picom : coins arrondis, halo vert néon sur la fenêtre active, fondus |
| Terminal | Vert néon semi-transparent, prompt façon Kali (starship), fastfetch à l'ouverture |
| Fonds d'écran | 3 fonds générés (matrix, grille néon, « ACCESS GRANTED »), rotation toutes les 20 min |
| Accès | Icône **Cyber Desktop** (Bureau + menu Démarrer), connexion automatique |

## Prérequis

- Windows 11 (ou Windows 10 22H2) à jour, virtualisation activée dans le BIOS.
- Droits administrateur (uniquement si WSL n'est pas encore installé).
- Connexion Internet. Compter ~2 Go d'espace disque.

## Installation

1. Télécharger le projet :
   - **ZIP** : bouton vert **Code › Download ZIP** sur GitHub, puis extraire ;
   - ou **git** : `git clone https://github.com/petishorus/wsl-desktop-larp.git`
2. Ouvrir **PowerShell** dans ce dossier, puis lancer :

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\windows\install.ps1
   ```

3. Suivre les instructions :
   - si WSL n'était pas installé : **redémarrer Windows**, puis relancer la même commande ;
   - à l'installation d'Ubuntu : choisir un **nom d'utilisateur et un mot de passe Linux**, puis taper `exit` ;
   - pendant la configuration (10 à 20 min) : le mot de passe Linux est demandé pour `sudo` ;
   - à la fin : saisir à nouveau le mot de passe Linux (stocké dans le Gestionnaire d'identification Windows pour la connexion automatique).
4. Ouvrir **Cyber Desktop** depuis le Bureau ou le menu Démarrer.
   À la 1re ouverture, si Windows signale un certificat inconnu : cocher **« Ne plus me demander »** puis **Oui**.

### Options

```powershell
# Utiliser une distribution existante (ex. "Ubuntu" en 24.04) et une autre taille de fenêtre
powershell -ExecutionPolicy Bypass -File .\windows\install.ps1 -Distro Ubuntu -Width 1920 -Height 1080
```

La taille de fenêtre se change aussi après coup dans `%LOCALAPPDATA%\CyberDesktop\config.json`.

## Utilisation

| Raccourci | Action |
|---|---|
| `Alt` + `Espace` | Menu des applications (ou clic sur **root**) |
| `Alt` + `Entrée` | Terminal |
| `Alt` + `E` | Fichiers |
| `Alt` + `M` | Pluie matrix plein écran (`q` pour quitter) |
| `Ctrl` + `M` (dans Fichiers) | Afficher / masquer la barre de menus |

Commandes du terminal : `hack` (cmatrix), `hollywood` (écran de hacker de film), `fastfetch`, `btop`.

> Les raccourcis utilisent `Alt` et non la touche Windows : en mode fenêtre, Windows garde la touche ⊞ pour lui.

Fermer la fenêtre du bureau suffit : la session Linux s'arrête proprement côté Windows (WSL est relâché).

## Structure du projet

```
wsl-cyber-desktop/
├── README.md
├── CHANGELOG.md
├── assets/
│   └── cyber-desktop.ico      icône du lanceur
├── windows/
│   ├── install.ps1            installation complète côté Windows (point d'entrée)
│   └── launch.ps1             lanceur : démarre WSL, attend xrdp, ouvre le bureau
└── linux/
    ├── setup.sh               installation et configuration complètes côté Ubuntu
    ├── firstrun.sh            réglages appliqués à la 1re session (fond, dock, raccourcis)
    ├── wallpapers.py          générateur des fonds d'écran
    ├── gtk.css                style des menus, du menu Whisker et de la barre
    ├── picom.conf             effets (arrondis, halo, fondus)
    ├── starship.toml          prompt façon Kali
    └── fastfetch.jsonc        infos système à l'ouverture du terminal
```

## Comment ça marche

```
Icône Cyber Desktop ─► launch.ps1 ─► démarre Ubuntu (WSL) + le garde allumé
                                   └► mstsc localhost:3390 ─► xrdp (connexion auto)
                                                                └► ~/.xsession ─► XFCE (X11)
```

- **xrdp** écoute sur le port **3390** (le 3389 reste au Bureau à distance de Windows).
- `~/.xsession` force XFCE en **X11** et neutralise l'affichage Wayland de WSLg (sinon écran noir).
- Les applis Linux lancées hors bureau (via WSLg) héritent du même thème.

## Personnaliser

| Quoi | Où |
|---|---|
| Fonds d'écran | ajouter / remplacer des images dans `~/.config/wallpapers/hacker/` |
| Couleurs des menus | `~/.config/gtk-3.0/gtk.css` (source : `linux/gtk.css`) |
| Effets | `~/.config/picom/picom.conf` |
| Prompt | `~/.config/starship.toml` |
| Barre, thème, dock… | à la souris dans le bureau (clic droit sur la barre / `Ctrl` + clic droit sur le dock) |

Pour rendre une personnalisation **reproductible**, la reporter dans les fichiers de `linux/` puis relancer `install.ps1` (ou `bash linux/setup.sh` depuis Ubuntu).

## Dépannage

| Symptôme | Cause / solution |
|---|---|
| « Impossible de se connecter » | WSL n'a pas démarré à temps : relancer l'icône. Sinon, dans Ubuntu : `sudo systemctl restart xrdp`. |
| Écran noir ou fenêtre qui se ferme aussitôt | Session cassée : `cat ~/.xsession` (3 lignes, la 1re commence par `unset`) et `tail -40 ~/.xsession-errors`. Relancer `bash linux/setup.sh` répare. |
| Écran de connexion xrdp au lieu du bureau | Identifiants absents : `cmdkey /generic:TERMSRV/localhost /user:<utilisateur_linux> /pass` dans PowerShell. |
| Tout est minuscule ou énorme | Conçu pour un écran à 200 % : changer `WindowScalingFactor` (1 ou 2) dans Paramètres › Apparence › Paramètres. |
| Icônes manquantes (carrés) dans Windows Terminal | Installer une Nerd Font côté Windows et la choisir dans Windows Terminal. |

## Désinstaller

```powershell
Remove-Item "$([Environment]::GetFolderPath('Desktop'))\Cyber Desktop.lnk", "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Cyber Desktop.lnk" -ErrorAction SilentlyContinue
Remove-Item "$env:LOCALAPPDATA\CyberDesktop" -Recurse -Force
cmdkey /delete:TERMSRV/localhost
[Environment]::SetEnvironmentVariable("ADW_DEBUG_COLOR_SCHEME", $null, "User")
```

Pour supprimer aussi Ubuntu et **toutes ses données** (irréversible) : `wsl --unregister Ubuntu-24.04`.

## Crédits

XFCE, xrdp, Plank, picom, [Tokyonight GTK Theme](https://github.com/Fausto-Korpsvart/Tokyonight-GTK-Theme), [Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme), [Nerd Fonts](https://www.nerdfonts.com/), [starship](https://starship.rs/), [fastfetch](https://github.com/fastfetch-cli/fastfetch).
