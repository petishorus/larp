<p align="center">
  <img src="docs/banner.jpg" alt="LARP — Linux Aesthetic Rice Playground" width="100%">
</p>

<p align="center">
  <b>Un vrai bureau Linux, à un clic de Windows, fait pour être <i>riced</i>.</b><br>
  Arch Linux et Hyprland sur ta carte graphique, dans une fenêtre Windows. Change tout le look avec n'importe quelle IA.<br>
  <sub>Pas de dual boot · pas de machine virtuelle · tes autres distros WSL intactes</sub>
</p>

<p align="center">
  <a href="README.md">🇬🇧 English (full version)</a>
</p>

Cette page reprend l'essentiel pour **installer LARP, s'en servir, faire un rice et le gérer**.
Tout le reste (ce qu'est LARP, comment il est construit, limites connues, projet) est dans le
[README en anglais](README.md).

<p align="center">
  <img src="docs/screenshots/desktop.jpg" alt="Le bureau LARP, look « Jade & Tide »" width="100%">
</p>

## Pourquoi LARP ?

Les plus beaux bureaux, et les plus efficaces, se font sous Linux : on les appelle des *rices*, et
il s'en partage des milliers. Mais sur un PC Windows, en avoir un voulait toujours dire un
compromis : redémarrer sur un autre système, entretenir une machine virtuelle, ou rester dans un
terminal WSL nu. **LARP supprime le compromis.** Linux est à côté de Windows, dans une fenêtre,
fini comme un vrai bureau, et on change son look en discutant avec une IA.

| Sur un PC Windows | Dual boot | Machine virtuelle | WSL seul | Conteneurs | **LARP** |
|---|:-:|:-:|:-:|:-:|:-:|
| Linux et Windows en même temps | ✗ redémarrer | ✓ | ✓ | ✓ | ✓ |
| Un bureau Linux complet | ✓ | ✓ | ✗ des applis seules | ✗ faits pour des services | ✓ |
| Mise en place | disque et chargeur de démarrage | un OS à installer | puis tout à la main | affichage et GPU à brancher | **un double-clic** |
| Dessiné par ta carte graphique | ✓ | GPU virtuel | ✓ | NVIDIA (CUDA) seulement | ✓ AMD, NVIDIA, Intel |
| Un look prêt, refait avec n'importe quelle IA | ✗ | ✗ | ✗ | ✗ | ✓ |
| Un retour en arrière après une mise à jour ratée | à la main | instantanés | à la main | reconstruire l'image | ✓ sauvegarde automatique |
| Un mur entre Linux et Windows | ✓ | ✓ | ✗ | en partie | ✗ (voir [À savoir](#à-savoir)) |

- ⚡ **Fluide, et c'est mesuré :** environ 33 ms entre la touche et l'écran dans le terminal,
  une fenêtre 3D à 117 images/s presque sans saccade.
- 🧘 **Une Arch aussi calme qu'une LTS :** paquets figés à une date, sauvegarde avant chaque mise
  à jour, `larp restore` pour revenir.
- 🎁 **Utile dès la première minute :** dock, Activités, raccourcis d'Ubuntu, applis habillées,
  presse-papiers et son partagés avec Windows.
- 🤖 **Le ricing pour tout le monde :** pas besoin d'apprendre Hyprland, Lua ou CSS. Tu décris le
  look à Claude, ChatGPT, Gemini ou un modèle local, même gratuit ; `rice reset` ramène toujours
  le look de base.
- 🔓 **Ouvert, en texte :** licence MIT, un rice est un dossier qu'on lit, versionne et partage.

Pourquoi WSL plutôt que des conteneurs, Hyprland plutôt que GNOME, Arch avant Ubuntu :
[docs/WHY.md](docs/WHY.md) (en anglais).

## Installer

### Ce qu'il faut

- **Windows 11** 64 bits (Windows 10 21H2 et plus peut marcher, mais n'est pas testé), avec la
  virtualisation activée (elle l'est sur la plupart des PC ; WSL te prévient sinon).
- **WSL 2.4 ou plus récent.** Pas de WSL ? L'installeur propose de l'installer ou de le mettre à jour.
- Une **carte graphique avec un pilote Windows récent** (AMD, NVIDIA ou Intel).
- Environ **10 minutes** et **quelques Go** (disque et téléchargement) la première fois.

### Installation

> **Le dépôt est privé pour l'instant.** Il te faut une invitation : accepte-la depuis l'e-mail
> de GitHub, ou sur <https://github.com/petishorus/larp/invitations>.

1. **Récupère le dossier LARP**, au choix :
   - **ZIP (le plus simple) :** connecté à GitHub, ouvre la
     [dernière version](https://github.com/petishorus/larp/releases/latest) et télécharge
     **Source code (zip)** (ou, pour l'état le plus récent, **Code › Download ZIP** sur la page du
     dépôt), puis clic droit sur le ZIP › **Extraire tout…**
   - **Git :** `git clone https://github.com/petishorus/larp.git` (Git pour Windows te demande de te
     connecter à GitHub la première fois ; GitHub Desktop marche aussi).

   Prends LARP 2.0 ou plus récent : les versions 1.x sont l'ancien LARP Lite.
2. **Double-clique sur `Install LARP.cmd`** en haut du dossier. Si SmartScreen te prévient,
   **Informations complémentaires › Exécuter quand même**. L'installeur :
   1. vérifie Windows et WSL (et propose d'installer ou de mettre à jour WSL ; Windows peut
      demander un redémarrage, relance alors l'installeur) ;
   2. copie LARP dans `%LOCALAPPDATA%\LARP\app` : tu peux supprimer ensuite le dossier de départ ;
   3. crée l'instance WSL **`LARP-Arch`** : Arch Linux, paquets figés à une date, Hyprland, le
      bureau « Jade & Tide » et l'extension Ricing ;
   4. met un raccourci **LARP** avec son logo sur le Bureau et dans le menu Démarrer ;
   5. ajoute la commande `larp`, et LARP aux applications installées de Windows.
3. **Ouvre LARP** depuis son icône sur le Bureau. Quelques secondes, et tu es sur le bureau.

**Mettre à jour :** récupère le nouveau dossier (ZIP à nouveau, ou `git pull`) puis relance
`Install LARP.cmd`. LARP est sauvegardé d'abord, mis à jour, puis vérifié.
**Désinstaller :** `larp uninstall` dans un terminal, ou *Applications installées* de Windows.
Tes sauvegardes sont gardées.

## Premiers pas

Tout se fait à la souris : le **dock** à gauche (tes applis et fenêtres ouvertes, la grille
d'applis en bas), le **bouton LARP** en haut à gauche, les **réglages rapides** en haut à droite.
Au clavier (clique d'abord dans la fenêtre LARP, pour que les touches aillent à LARP et pas à
Windows) :

| Touches | Ce que ça fait |
|---|---|
| **Super** | Activités : fenêtres, bureaux, recherche |
| **Super+A** | toutes les applis |
| **Super+S** | réglages rapides |
| **Super+Échap** | le menu LARP |
| **Super+Entrée** ou **Ctrl+Alt+T** | un terminal |
| **Super+E** | fichiers |
| **Super+Q** ou **Alt+F4** | fermer la fenêtre |
| **Super+←/→/↑/↓** | moitié gauche / droite, maximiser, restaurer |
| **Super+T** | fenêtres libres ou en mosaïque |
| **Alt+Tab** | changer de fenêtre |
| **Super+1…4** | changer de bureau (avec **Maj** : emmener la fenêtre) |
| **Impr. écran** | capture d'une zone (**Maj** : l'écran, **Alt** : la fenêtre) |
| **F11** | LARP en plein écran |

La liste complète : menu LARP › **Shortcuts**.

## Faire un rice

<p align="center">
  <img src="docs/screenshots/make-a-rice.jpg" alt="La fenêtre « Make a rice »" width="80%">
</p>

**Sans commande :** menu LARP (Super+Échap) › **Make a rice** (aussi dans la grille d'applis et
dans *Change the look*). Choisis un de tes rices ou pars de « Jade & Tide », choisis ton IA, donne
ton idée. LARP ouvre la page du chat, une fenêtre `rice chat`, ou met la première phrase pour
Claude Desktop dans le presse-papiers. Ensuite tu dis ce que tu vois, l'IA change les fichiers,
LARP montre chaque changement aussitôt.

| Ce que tu as | Comment | Ce que tu fais à la main |
|---|---|---|
| **Claude Desktop** (Pro, Max ; un compte gratuit peut marcher) | `rice connect` une fois, puis parle à Claude | rien : Claude lit, écrit et vérifie ton rice, et regarde le bureau lui-même |
| **Un agent** : Claude Code, Copilot dans VS Code, Cursor, Codex… | `rice edit mon-rice`, puis demande à l'agent | rien |
| **Une appli MCP** : LM Studio, Jan… (modèle local) | `rice connect --print`, colle l'entrée dans l'appli | rien |
| **N'importe quel chat dans le navigateur** : claude.ai (gratuit), ChatGPT, Gemini, Le Chat… | `rice chat mon-rice "ton idée"` | copier chaque réponse : `rice chat` écrit les fichiers, les vérifie et met dans le presse-papiers ce dont le chat a besoin ensuite |

Le guide complet, avec les astuces pour les comptes gratuits :
**[docs/AI-RICING.fr.md](docs/AI-RICING.fr.md)**.

**À la main**, dans un terminal de LARP (Super+Entrée) :

```bash
rice new mon-rice --like base   # ton rice, à partir de « Jade & Tide »
rice apply mon-rice             # installe ce qu'il faut et l'affiche
rice dev mon-rice               # laisse tourner : chaque fichier enregistré s'affiche aussitôt
rice check mon-rice             # vérifie-le avant de le partager
rice reset                      # retour à « Jade & Tide », quoi qu'il arrive
```

Partager : `rice export mon-rice <dossier>` (un dépôt GitHub à toi), et tes amis font
`rice install <ton-nom-github>/<dépôt>`. Crédite chaque image ou police que tu n'as pas faite
(`[[credits]]`), sans jamais deviner une licence.

## Gérer LARP

`larp` est la commande Windows qui s'occupe de LARP (ouvre un nouveau terminal après l'installation) :

```powershell
larp list            # les instances WSL de LARP et leurs sauvegardes
larp check           # LARP va bien ?
larp backup          # une sauvegarde à la main
larp update          # sauvegarde, applique le LARP installé, vérifie que le bureau démarre
larp restore         # remet la dernière bonne sauvegarde si quelque chose a cassé
larp ext list        # les extensions ; larp ext install|remove ricing
larp uninstall       # retire LARP de Windows (les sauvegardes restent)
```

LARP ne touche qu'aux instances qu'il a créées (tes distros à toi, comme `Ubuntu`, jamais), il
sauvegarde avant chaque mise à jour, et ses paquets sont figés à une date de l'Arch Linux Archive.

## À savoir

LARP est jeune : testé sur un seul PC pour l'instant (Radeon 890M + RTX 5060). Ce n'est pas une
frontière de sécurité (n'y lance pas de code douteux). Quelques morceaux sont plus lents sous WSL
(les vignettes d'Activités, 1 à 3 s). Le détail : [Known limits](README.md#known-limits).
Un bug, un rice dont tu es fier ? Ouvre une *issue*.

Licence MIT — voir [LICENSE](LICENSE).
