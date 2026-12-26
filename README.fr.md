<p align="center">
  <img src="docs/banner.jpg" alt="LARP — Linux Aesthetic Rice Playground" width="100%">
</p>

<p align="center">
  <img alt="Windows 11" src="https://img.shields.io/badge/Windows-11-0078D4?logo=windows&logoColor=white">
  <img alt="WSL 3.0.5+" src="https://img.shields.io/badge/WSL-3.0.5%2B-4E9A06?logo=linux&logoColor=white">
  <img alt="Arch Linux" src="https://img.shields.io/badge/Arch%20Linux-pinned-1793D1?logo=archlinux&logoColor=white">
  <img alt="Hyprland 0.57" src="https://img.shields.io/badge/Hyprland-0.57-58E1FF?logo=wayland&logoColor=white">
  <img alt="Licence MIT" src="https://img.shields.io/badge/License-MIT-D7B46A">
</p>

<h3 align="center">Un vrai bureau Linux, à un clic de Windows, fait pour être <i>riced</i>.</h3>

<p align="center">
  Arch Linux et Hyprland, dessinés par ta carte graphique, dans une fenêtre Windows.<br>
  Prêt à l'emploi dès le premier lancement. Change tout son look en parlant à une IA.<br>
  <sub>Pas de dual boot · pas de machine virtuelle · tes autres distros WSL intactes</sub>
</p>

<p align="center">
  <a href="#installer"><b>Installer</b></a> ·
  <a href="#ce-que-tu-as">Ce que tu as</a> ·
  <a href="#faire-un-rice">Faire un rice</a> ·
  <a href="#pourquoi-larp-">Pourquoi LARP</a> ·
  <a href="#questions-fréquentes">FAQ</a> ·
  <a href="README.md">🇬🇧 English</a>
</p>

<p align="center">
  <img src="docs/screenshots/fr/desktop.jpg" alt="Le bureau LARP, look « Jade & Tide » : Ghostty avec la bannière LARP et un rice.toml dans l'Éditeur de texte" width="100%">
</p>

> **En une phrase :** double-clique sur `LARP-Setup.exe`, attends une dizaine de minutes, et un
> bureau Linux fini s'ouvre depuis une icône **LARP** sur ton Bureau Windows. Un *rice*, c'est
> tout un look (barre, menus, couleurs, polices, terminal, fond d'écran, animations) dans un
> dossier ; LARP te permet d'en faire un avec n'importe quelle IA et de le partager en une commande.

## Ce que tu as

- 🖥️ **Un vrai bureau, sur ta carte graphique.** Arch Linux avec le compositeur Hyprland, rendu
  par ta carte graphique via WSL et affiché par `LARP.exe`. Redimensionne-le, passe en plein écran
  (F11), copie-colle avec Windows, entends son son. Sur un portable à deux GPU, le bureau reste sur
  le GPU intégré, et un clic droit sur une appli la lance sur le GPU dédié.
- ⚡ **Fluide comme en natif, et c'est mesuré.** Environ 33 ms entre la touche et l'écran dans le
  terminal, une fenêtre 3D à 117 images/s presque sans saccade
  ([mesures](docs/wsl-gpu/smoothness.md)). Hyprland ne tourne pas sur le GPU sous WSL tel quel :
  LARP a construit ce chemin ([décision 0014](docs/decisions/0014-hyprland-gpu-in-wsl.md)).
- 🌊 **Fini dès le premier lancement.** Le look de base **« Jade & Tide »** reprend l'ergonomie
  d'Ubuntu : un dock qui sert aussi de barre des tâches, Activités, une grille d'applis, des
  réglages rapides, une appli Paramètres, des barres de titre, les raccourcis d'Ubuntu, un
  terminal habillé (Ghostty), Firefox et des applis GTK et Qt au thème. Tu peux y travailler tous
  les jours, et le rice quand l'envie te prend. En français ou en anglais : un seul réglage
  (Paramètres › Région et langue), choisi pour toi par l'installeur.
- 🤖 **Le ricing pour tout le monde, avec n'importe quelle IA.** Pas besoin d'apprendre Hyprland,
  Lua ou CSS. Ouvre **Make a rice** depuis le dock, choisis ton IA (Claude, ChatGPT, Gemini,
  Le Chat, un agent, un modèle local ; offres gratuites comprises) et décris ton idée. L'appli te
  guide pas à pas, LARP vérifie chaque changement et l'affiche aussitôt.
- 🧘 **Une distro rolling, aussi calme qu'une LTS.** Chaque paquet est figé à un jour de l'Arch
  Linux Archive. Une mise à jour, c'est *sauvegarde, mise à jour, vérification*, et
  `larp restore` remet le dernier bon état. Rien ne bouge tant que LARP ne l'a pas testé
  ([maintenance](docs/MAINTENANCE.md)).
- 🛟 **Sans risque.** LARP vit dans des instances WSL qu'il crée et possède, et ne touche jamais
  à tes autres distros. `rice reset` ramène toujours le look de base.
- 🔓 **Ouvert, en texte.** Licence MIT, uniquement des scripts et des fichiers texte : un rice est
  un dossier qu'on lit, versionne, compare et partage.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/fr/activities.jpg" alt="Activités : les fenêtres ouvertes et les quatre bureaux"><br><sub><b>Activités</b> (Super) : tes fenêtres et tes bureaux, une recherche</sub></td>
    <td width="50%"><img src="docs/screenshots/fr/apps.jpg" alt="La grille d'applis"><br><sub><b>Applis</b> (Super+A) : les applis du quotidien, déjà au thème</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/fr/quick-settings.jpg" alt="Les réglages rapides"><br><sub><b>Réglages rapides</b> (Super+S) : son, ne pas déranger, capture, presse-papiers…</sub></td>
    <td width="50%"><img src="docs/screenshots/fr/larp-menu.jpg" alt="Le menu LARP"><br><sub><b>Le menu LARP</b> (Super+Échap) : tout au même endroit, <i>Make a rice</i> compris</sub></td>
  </tr>
</table>

## Installer

**Il te faut :** Windows 11 64 bits (Windows 10 21H2 et plus est accepté, mais bien moins
testé), avec la virtualisation activée (elle l'est sur la plupart des PC ; WSL te prévient sinon) ·
**WSL 3.0.5** ou plus récent (l'installeur propose de l'installer ou de le mettre à jour) · une carte graphique
avec un pilote Windows récent · environ **10 minutes** et **16 Go** libres (LARP prend environ
10 Go, chaque sauvegarde environ 3 Go), sur le disque de Windows ou un autre : l'installeur
demande lequel quand tu en as plusieurs.

1. **Télécharge [`LARP-Setup.exe`](https://github.com/petishorus/larp/releases/latest/download/LARP-Setup.exe)**
   (un seul fichier, LARP est dedans ; toutes les versions sont sur la
   [page des versions](https://github.com/petishorus/larp/releases)).
2. **Double-clique sur `LARP-Setup.exe`.** Windows affiche « Windows a protégé votre ordinateur »
   la première fois (l'installeur n'est pas encore signé ; GitHub le construit à partir de ce
   dépôt, avec [release.yml](.github/workflows/release.yml)) : **Informations complémentaires ›
   Exécuter quand même**. La fenêtre de l'installeur (en français ou en anglais : **EN / FR** en
   haut à droite) vérifie ton PC, te laisse choisir le disque et ton nom Linux, puis montre chaque
   étape avec son temps et le journal ; elle dit simplement quoi faire s'il manque quelque chose
   (un redémarrage, la virtualisation, WSL).
   (Depuis un clone ou le **Source code (zip)** : double-clique sur **`Install LARP.cmd`** en haut
   du dossier, il ouvre la même fenêtre. Prends la 2.0 ou plus : les 1.x sont l'ancien LARP Lite.)
3. **Ouvre LARP** depuis la nouvelle icône **LARP** sur ton Bureau ou dans le menu Démarrer.
   Quelques secondes, et tu es sur le bureau. **Ctrl+Alt+Tab** te ramène à Windows.

<details>
<summary><b>Ce que fait l'installeur</b>, et ses options</summary>

1. vérifie Windows et WSL (et propose d'installer ou de mettre à jour WSL ; Windows peut demander
   un redémarrage, relance alors l'installeur) ;
2. copie LARP dans `%LOCALAPPDATA%\LARP\app` : tu peux supprimer ensuite le dossier de départ ;
3. crée l'instance WSL **`LARP-Arch`** : Arch Linux figée à un jour, Hyprland, le bureau
   « Jade & Tide » et l'extension Ricing ;
4. met un raccourci **LARP** avec son logo sur le Bureau et dans le menu Démarrer ;
5. ajoute la commande `larp`, et LARP aux applications installées de Windows.

Tu peux le relancer sans crainte : un LARP existant est sauvegardé (environ 3 Go, *Sauvegarde
avant la mise à jour* dans les Options, cochée par défaut), mis à jour, puis vérifié.

Tout est noté dans `%LOCALAPPDATA%\LARP\install.log` ; **Créer un rapport** dans la fenêtre (ou
`larp report`) met `LARP-report.txt` sur ton Bureau, à envoyer à qui t'aide.

Sans la fenêtre, depuis PowerShell dans un clone : `powershell -ExecutionPolicy Bypass -File
box\windows\install.ps1 [options]` (ou `Install LARP.cmd` avec des options)

| Option | Ce qu'elle fait |
|---|---|
| `-Distro <nom>` | un autre nom pour l'instance (par défaut `LARP-Arch`) |
| `-User <nom>` | l'utilisateur Linux (par défaut : ton nom Windows) |
| `-Extensions ""` | la Box seule, sans Ricing (nouvelle instance seulement) |
| `-ArchiveDate AAAA/MM/JJ` | un autre jour de l'Arch Linux Archive |
| `-Location D:\LARP` | où vont la nouvelle instance et ses sauvegardes (par défaut : demandé si tu as plusieurs disques) |
| `-Language fr` ou `en` | la langue de LARP (par défaut : celle de l'installeur, qui suit Windows) |
| `-NoBackup` | une mise à jour sans la sauvegarde avant |
| `-Yes` | aucune question |
| `-Dev` | tout lancer depuis ce dossier (pour développer LARP) |

</details>

**Mettre à jour :** télécharge le nouveau `LARP-Setup.exe` (ou `git pull` et `Install LARP.cmd`)
et lance-le : il voit ton LARP et le met à jour, avec une sauvegarde avant.
**Désinstaller :** `larp uninstall`, ou *Applications installées* de Windows. Tes sauvegardes
sont gardées.

## Premiers pas

Tout se fait à la souris : le **dock** à gauche (tes applis et fenêtres ouvertes, la grille
d'applis en bas), le **bouton LARP** en haut à gauche, l'horloge avec tes notifications au milieu,
les **réglages rapides** en haut à droite. Clique d'abord dans la fenêtre LARP, pour que les
touches aillent à LARP et pas à Windows :

| Touches | Ce que ça fait |
|---|---|
| **Super** | Activités : fenêtres, bureaux, recherche |
| **Super+A** · **Super+S** · **Super+Échap** | toutes les applis · réglages rapides · le menu LARP |
| **Super+Entrée** ou **Ctrl+Alt+T** | un terminal |
| **Super+E** | fichiers |
| **Super+R** ou **Alt+F2** | le lanceur |
| **Super+Q** ou **Alt+F4** | fermer la fenêtre |
| **Super+←/→/↑/↓** | moitié gauche / droite, maximiser, restaurer |
| **Super+T** | fenêtres libres ou en mosaïque |
| **Alt+Tab** | changer de fenêtre |
| **Super+1…4**, **Super+Page préc./suiv.** | changer de bureau (avec **Maj** : emmener la fenêtre) |
| **Super+D** · **Super+C** · **Super+M** | afficher le bureau · historique du presse-papiers · notifications et calendrier |
| **Impr. écran** | capture d'une zone (**Maj** : l'écran, **Alt** : la fenêtre) |
| **F11** · **Ctrl+Alt+Tab** | LARP en plein écran · retour à Windows |

La liste complète : menu LARP › **Raccourcis**. LARP tape avec la
disposition de clavier de Windows (AZERTY, QWERTY, QWERTZ…) ; Paramètres › Clavier peut en fixer une
autre.

## Faire un rice

<p align="center">
  <img src="docs/screenshots/fr/make-a-rice.jpg" alt="L'appli Make a rice : un rice nommé Autumn evening, son fond d'écran, et l'étape suivante avec une IA" width="80%">
</p>

**Sans commande :** clique sur **Make a rice** dans le dock (le bol de riz avec un pinceau ; aussi
dans la grille d'applis et le menu LARP). Crée un rice en quatre étapes (un nom, d'où il part : une
copie de « Jade & Tide », le modèle ou un de tes rices, ton idée, ton IA), puis suis la carte
**étape suivante** sur sa page : *Tu utilises quoi ?*, puis les étapes de cette IA, avec des
boutons au lieu de commandes. Tu dis ce que tu vois, l'IA change les fichiers, et LARP montre
chaque changement aussitôt. L'appli garde aussi un aperçu en direct, annule le dernier changement
de l'IA, garde des versions où revenir, prend tes images et polices (depuis tes Images Windows,
une image copiée ou un lien, créditées en deux clics) et exporte le rice pour le partager. Toutes
les IA marchent ; seule la quantité de copier-coller change :

| Ce que tu as | Comment | Ce que tu fais à la main |
|---|---|---|
| **Claude Desktop** | *Connecter* dans l'appli (ou `rice connect`) une fois, puis parle à Claude | rien : Claude lit, écrit et vérifie ton rice, regarde le bureau lui-même, et chaque changement s'affiche en direct |
| **Un agent** : Claude Code, Copilot dans VS Code, Cursor, Codex… | `rice edit mon-rice`, puis demande à l'agent | rien |
| **Une appli MCP** : LM Studio, Jan… (modèle local) | `rice connect --print`, colle l'entrée dans l'appli | rien |
| **N'importe quel chat dans le navigateur** : claude.ai, ChatGPT, Gemini, Le Chat, DeepSeek… (gratuits aussi) | *Commencer* dans l'appli (ou `rice chat mon-rice "ton idée"` dans un terminal) | copier chaque réponse : LARP écrit les fichiers, les vérifie et met dans le presse-papiers ce dont le chat a besoin ensuite ; la case **À TOI** de l'appli dit quoi faire |

Le guide complet, avec les astuces pour les comptes gratuits :
**[docs/AI-RICING.fr.md](docs/AI-RICING.fr.md)**.

**À la main**, dans un terminal de LARP (Super+Entrée) :

```bash
rice new mon-rice --like base   # ton rice, à partir de « Jade & Tide »
rice dev mon-rice               # l'applique et reste ouvert : chaque fichier enregistré s'affiche aussitôt
rice check mon-rice             # vérifie-le avant de le partager
rice export mon-rice ~/mon-rice # un dossier à part, prêt à pousser sur GitHub
rice install ami/son-rice       # installe un rice partagé sur GitHub
rice reset                      # retour à « Jade & Tide », quoi qu'il arrive
```

`rice` tout seul liste toutes les commandes (`list`, `apply`, `info`, `shot`, `ai`…). Le format
des rices : [docs/RICES.md](docs/RICES.md) et le modèle [rices/_template-full/](rices/_template-full/).
Tous les outils pour rice, installés ou à une ligne : [docs/TOOLS.md](docs/TOOLS.md) (en anglais).
Partage des rices que tu as faits toi-même, et crédite chaque image ou police que tu n'as pas
faite (`[[credits]]`, sans jamais deviner une licence).

## Gérer LARP

`larp` est la commande Windows qui s'occupe de LARP (ouvre un nouveau terminal après l'installation) :

```powershell
larp list            # les instances WSL de LARP et leurs sauvegardes
larp check           # LARP va bien ?
larp backup          # une sauvegarde à la main (un .tar.gz d'environ 3 Go et sa somme de contrôle)
larp update          # sauvegarde, applique le LARP installé, vérifie que le bureau démarre (-NoBackup : sans sauvegarde)
larp restore         # remet la dernière bonne sauvegarde si quelque chose a cassé
larp move -To D:\LARP # déplace LARP et ses sauvegardes sur un autre disque (ferme d'abord la fenêtre LARP)
larp report          # LARP-report.txt sur ton Bureau, à envoyer à qui t'aide
larp ext list        # les extensions ; larp ext install|remove ricing
larp uninstall       # retire LARP de Windows (les sauvegardes restent)
```

LARP ne travaille que dans les instances qu'il a créées (`larp list` les montre), sauvegarde
avant chaque mise à jour et garde la dernière bonne sauvegarde pour revenir en arrière.

## Pourquoi LARP ?

Les plus beaux bureaux, et les plus efficaces, se font sous Linux, et il s'en partage des
milliers. Sur un PC Windows, en avoir un voulait toujours dire un compromis : redémarrer sur un
autre système, entretenir une machine virtuelle, ou rester dans un terminal WSL nu. **LARP
supprime le compromis.**

| Sur un PC Windows | Dual boot | Machine virtuelle | WSL seul | Conteneurs | **LARP** |
|---|:-:|:-:|:-:|:-:|:-:|
| Linux et Windows en même temps | ✗ redémarrer | ✓ | ✓ | ✓ | ✓ |
| Un bureau Linux complet | ✓ | ✓ | ✗ des applis seules | ✗ faits pour des services | ✓ |
| Mise en place | disque et chargeur de démarrage | un OS à installer | puis tout à la main | affichage et GPU à brancher | **un double-clic** |
| Dessiné par ta carte graphique | ✓ | GPU virtuel | ✓ | NVIDIA (CUDA) seulement | ✓ |
| Un look prêt, refait avec n'importe quelle IA | ✗ | ✗ | ✗ | ✗ | ✓ |
| Un retour en arrière après une mise à jour ratée | à la main | instantanés | à la main | reconstruire l'image | ✓ sauvegarde automatique |
| Un mur entre Linux et Windows | ✓ | ✓ | ✗ | en partie | ✗ comme WSL ([limites](#limites-connues)) |

Pourquoi WSL plutôt que des conteneurs, Hyprland plutôt que GNOME, Arch avant Ubuntu :
[docs/WHY.md](docs/WHY.md) (en anglais). À qui s'adresse LARP et comment il se compare aux autres outils :
[docs/VISION.md](docs/VISION.md).

## Questions fréquentes

<details>
<summary><b>Est-ce que ça peut casser Windows ou mes autres distros WSL ?</b></summary>

LARP ne travaille que dans les instances WSL qu'il a créées et qu'il note dans
`%LOCALAPPDATA%\LARP\box.json` ; tes distros à toi (comme `Ubuntu`) ne sont jamais touchées.
Windows lui-même ne change pas, à part WSL, le raccourci LARP, la commande `larp` et une entrée
dans *Applications installées*.
</details>

<details>
<summary><b>Faut-il connaître Linux ?</b></summary>

Non. Le bureau s'utilise à la souris comme n'importe quel autre, et un rice se fait en le
décrivant à une IA. Savoir se servir d'un terminal aide pour les commandes `rice` et `larp`,
listées plus haut.
</details>

<details>
<summary><b>LARP parle-t-il français ?</b></summary>

Oui. LARP Setup a des boutons **EN / FR** en haut à droite : un nouveau LARP prend cette langue, et
une mise à jour peut la changer (*LARP en français* dans les Options). Dans LARP, Paramètres ›
Région et langue change la langue du bureau (Paramètres, réglages rapides, menus du dock,
recherche, Activités, menu LARP, notifications) et *Make a rice* la suit.
</details>

<details>
<summary><b>Ça marche avec un compte IA gratuit ?</b></summary>

Oui dans un chat du navigateur (claude.ai, ChatGPT, Gemini, Le Chat…), depuis *Make a rice* ou
avec `rice chat` : tu copies les réponses, LARP fait le reste. Claude Desktop en offre gratuite
devrait marcher aussi, mais personne ne l'a encore essayé. Le détail : [docs/AI-RICING.fr.md](docs/AI-RICING.fr.md).
</details>

<details>
<summary><b>Une mise à jour ou un rice a mal tourné. Comment revenir ?</b></summary>

`rice reset` ramène le look de base. `larp restore` remet la dernière bonne sauvegarde de toute
l'instance (il demande d'abord, et sauvegarde l'état actuel avant).
</details>

<details>
<summary><b>LARP peut-il aller sur un autre disque ?</b></summary>

Oui. Avec plusieurs disques, l'installeur demande lequel utiliser (ou passe `-Location D:\LARP`).
L'instance, ses sauvegardes et le fichier d'échange de WSL y vont alors : environ 1 Go libre sur C:
suffit.
Un LARP déjà installé se déplace sans réinstaller : ferme la fenêtre LARP, puis dans un terminal
`larp move -To D:\LARP` (l'instance va dans `D:\LARP\LARP-Arch`, ses sauvegardes dans
`D:\LARP\backups`). Le disque doit être un disque NTFS local qui reste branché.
</details>

<details>
<summary><b>LARP ne démarre pas, ou quelque chose cloche. Qu'est-ce que j'envoie ?</b></summary>

Dans un terminal : `larp check` dit ce qui ne va pas en clair, et `larp report` écrit
`LARP-report.txt` sur ton Bureau (Windows, GPU, WSL, journaux de LARP ; il ne fait que lire).
Il contient ton nom d'utilisateur Windows, le nom du PC et des chemins de dossiers : relis-le avant de le joindre à une
*issue* publique. Si l'installeur a échoué, sa fenêtre a *Créer un rapport* et
*Copier le journal*.
</details>

<details>
<summary><b>Où sont mes fichiers Windows ?</b></summary>

Dans `/mnt/c` dans LARP, comme dans toute distro WSL. Les fichiers de LARP sont dans
`\\wsl$\LARP-Arch` depuis l'Explorateur de fichiers de Windows.
</details>

## Limites connues

LARP est jeune. Ce qu'on sait, sans détour :

- **Testé sur quelques PC pour l'instant :** celui du propriétaire (AMD Radeon 890M + NVIDIA
  RTX 5060, Windows 11) et ceux de quelques testeurs, dont un sous Windows 10 et un avec
  une APU AMD plus ancienne. Les GPU   Intel devraient marcher tant que WSL les gère, mais ne sont pas essayés : dis-nous comment ça
  se passe.
- **Ce n'est pas une frontière de sécurité.** Toutes les instances WSL partagent un même noyau
  Linux et peuvent lire tes fichiers Windows avec tes droits ; l'utilisateur Linux a `sudo` sans
  mot de passe. Ne lance pas dans LARP du code dont tu n'es pas sûr
  ([VISION.md §5](docs/VISION.md#5-what-larp-is-not)).
- **Quelques morceaux du bureau sont plus lents sous WSL :** les vignettes des fenêtres dans
  Activités mettent 1 à 3 s à apparaître ; l'éclairage nocturne n'a pas d'effet visible.
- **Clavier :** pour changer de disposition, passe par la barre des tâches de Windows ou par
  Paramètres › Clavier de LARP : dans la fenêtre LARP, Win+Espace et Alt+Maj vont à Linux.
  Une touche que Windows attrape d'abord (Super seule, certaines combinaisons avec Alt) peut ne
  pas arriver à LARP ; le test complet à la main (gestes du pavé tactile,
  veille et reprise) est encore en cours.
- **Seulement Arch pour l'instant.** Ubuntu et Debian comme autres distros de la Box sont mis de
  côté.

Un bug, une idée, un rice dont tu es fier ? [Ouvre une *issue*](https://github.com/petishorus/larp/issues/new/choose).
Un problème de sécurité : [SECURITY.md](SECURITY.md).

## Comment c'est construit

- **La Box** est le socle stable sur WSL : les instances Linux qu'elle crée et possède (Arch
  aujourd'hui), la fenêtre `LARP.exe`, le chemin GPU, le bureau de base « Jade & Tide », les
  sauvegardes et le retour en arrière ([décision 0017](docs/decisions/0017-box-and-extensions.md)).
- **Les extensions** s'ajoutent à une instance et se retirent proprement. **Ricing** est la
  première, installée par défaut : la commande `rice`, le format des rices, le serveur MCP pour
  les assistants IA et *Make a rice*. Sans elle, LARP est le même bureau, sans rien à rice.

Pour aller plus loin (en anglais) : où en est le projet et la suite dans [ROADMAP.md](ROADMAP.md)
et [CHANGELOG.md](CHANGELOG.md) · pourquoi il est construit ainsi dans
[docs/decisions/](docs/decisions/README.md) et [docs/HISTORY.md](docs/HISTORY.md) · développer et
tester avec [docs/DEVELOPING.md](docs/DEVELOPING.md) et [CONTRIBUTING.md](CONTRIBUTING.md) ·
LARP Lite (XFCE dans WSL) et l'ancienne version VMware sont gardés pour mémoire dans
[legacy/](legacy/).

## Licence

MIT, voir [LICENSE](LICENSE). Les images de LARP (logo, fonds d'écran, bannière) sont originales,
dessinées par les scripts de [tools/](tools/), sous la même licence. Arch Linux, Hyprland, Ghostty,
Firefox et les autres programmes, icônes et polices ne sont pas dans ce dépôt : ils sont téléchargés
depuis leurs propres projets à l'installation et gardent leur licence. Ce qu'un look utilise est listé
dans les crédits de son `rice.toml`.

LARP est un projet indépendant, sans lien avec Microsoft, Arch Linux, Hyprland ou les services d'IA
cités ici.
