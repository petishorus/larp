<p align="center">
  <img src="docs/banner.webp" alt="Nakaniwa — un jardin Linux dans Windows" width="100%">
</p>

<p align="center">
  <a href="https://github.com/petishorus/nakaniwa/releases/latest"><img alt="Dernière version" src="https://img.shields.io/github/v/release/petishorus/nakaniwa?label=version&labelColor=121D47&color=3E9190"></a>
  <a href="https://github.com/petishorus/nakaniwa/actions/workflows/checks.yml"><img alt="Contrôles automatiques" src="https://img.shields.io/github/actions/workflow/status/petishorus/nakaniwa/checks.yml?branch=main&label=contr%C3%B4les&labelColor=121D47"></a>
  <img alt="Windows 11" src="https://img.shields.io/badge/Windows-11-3479D0?labelColor=121D47">
  <img alt="Arch Linux" src="https://img.shields.io/badge/Arch%20Linux-121D47?logo=archlinux&logoColor=4CC6EE">
  <img alt="Hyprland 0.57" src="https://img.shields.io/badge/Hyprland-0.57-3479D0?logo=hyprland&logoColor=4CC6EE&labelColor=121D47">
  <a href="LICENSE"><img alt="Licence MIT" src="https://img.shields.io/badge/licence-MIT-9C7638?labelColor=121D47"></a>
</p>

<h3 align="center">Un bureau Linux complet dans une fenêtre de ton PC Windows,<br>et une IA pour lui donner le look que tu veux.</h3>

<p align="center">
  <sub>Un seul installeur · Windows et Linux côte à côte, sans dual boot ni machine virtuelle à configurer · gratuit et open source</sub>
</p>

<p align="center">
  <a href="#installer"><b>Installer</b></a> ·
  <a href="#pourquoi-nakaniwa-">Pourquoi Nakaniwa</a> ·
  <a href="#comment-ça-marche">Comment ça marche</a> ·
  <a href="#faire-un-rice">Faire un rice</a> ·
  <a href="#questions-fréquentes">FAQ</a> ·
  <a href="README.md">English</a>
</p>

<p align="center">
  <img src="docs/screenshots/fr/demo.webp" alt="Démo : Nakaniwa s'ouvre depuis Windows sur un bureau Linux, une idée est écrite dans Make a rice (une soirée d'automne cosy), puis le fond d'écran, les fenêtres, le terminal, la barre et le dock changent l'un après l'autre, et le bureau d'automne terminé est utilisé" width="100%">
</p>
<p align="center"><sub>La fenêtre Nakaniwa est un vrai enregistrement ; le bureau Windows autour est dessiné.<br>Le look d'automne a été préparé à l'avance, les attentes sont coupées et la frappe est accélérée.</sub></p>

## C'est quoi, Nakaniwa ?

Nakaniwa met **un deuxième bureau, sous Linux, dans une fenêtre de ton PC Windows**. Tu l'ouvres avec une
icône comme n'importe quelle appli, tu t'en sers à la souris, tu y navigues, écris et codes, et tu le
fermes quand tu as fini. Windows reste comme il est.

Sa particularité : **tout ce que tu vois peut changer**, la barre, les menus, les couleurs, les
fenêtres, les animations. Tu décris à une IA le look que tu veux, et le bureau change devant toi. Un
look comme ça s'appelle un **rice**. C'est un simple dossier : tu peux en garder plusieurs, revenir en
arrière, ou partager le tien.

## Pourquoi Nakaniwa ?

Un bureau Linux peut ressembler à tout ce qu'on imagine, mais en avoir un depuis Windows est
difficile : il faut installer un deuxième système ou une machine virtuelle, puis apprendre à écrire ses
fichiers de configuration. Nakaniwa fait les deux à ta place.

| Sur un PC Windows | Dual boot | Machine virtuelle | WSL seul | **Nakaniwa** |
|---|:-:|:-:|:-:|:-:|
| Linux et Windows en même temps | ✗ redémarrer | ✓ | ✓ | ✓ |
| Un bureau Linux complet | ✓ | ✓ | ✗ des applis seules | ✓ |
| Mise en place | disque et chargeur de démarrage | un OS à installer | une commande, puis tout à la main | **un double-clic** |
| Dessiné par ta carte graphique | ✓ | GPU virtuel | ✓ | ✓ |
| Un look fini, refait avec n'importe quelle IA | ✗ | ✗ | ✗ | ✓ |
| Un retour en arrière après une mise à jour ratée | à la main | instantanés | à la main | ✓ sauvegarde automatique |
| Un mur entre Linux et Windows | ✓ | ✓ | ✗ | ✗ comme WSL ([limites](#limites-connues)) |

C'est pour toi si tu es curieux de Linux, si tu codes sous Windows, ou si tu aimes simplement les beaux
bureaux. Pour aller plus loin (en anglais) : [à qui ça s'adresse](docs/VISION.md) et
[les choix derrière](docs/WHY.md).

## Comment ça marche

```mermaid
flowchart TB
  you(["Toi"]) -- "décris un look" --> ai["Ton IA : Claude, ChatGPT, Gemini…"]
  ai -- "écrit le rice" --> pc
  subgraph pc["Ton PC Windows"]
    direction LR
    rice[("Rice<br>fichiers texte")] -- "donne son look au" --> desk["Bureau Linux<br>dans WSL"]
    desk -- "affiché dans" --> win["Fenêtre Nakaniwa"]
  end
```

1. **Windows fait tourner Linux.** C'est le rôle de WSL, fait par Microsoft ; Nakaniwa y installe son propre
   Linux et ne touche pas aux autres.
2. **Nakaniwa ajoute le bureau** et l'affiche dans une fenêtre, dessiné par ta carte graphique, avec le son
   et le copier-coller partagés avec Windows.
3. **Un rice donne son look au bureau.** L'IA écrit ses fichiers, Nakaniwa les vérifie et montre chaque
   changement aussitôt.
4. **Tu peux toujours revenir en arrière.** `rice reset` ramène le premier look, et chaque mise à jour
   commence par une sauvegarde.

| Mot | Ce qu'il veut dire ici |
|---|---|
| **WSL** | la partie de Windows qui fait tourner Linux |
| **Arch Linux** | le système Linux que Nakaniwa installe, dans des versions que Nakaniwa a testées ensemble |
| **Hyprland** | le programme qui dessine le bureau : fenêtres, effets, animations |
| **Rice** | un look complet pour le bureau, dans un dossier. « Ricer », c'est en faire un |

Nakaniwa lui-même a deux parties : **la Box** (le Linux qu'il installe, sa fenêtre, le bureau, les
sauvegardes) et des **extensions** qu'on ajoute ou retire. Le ricing est la première
([décision 0017](docs/decisions/0017-box-and-extensions.md)).

## Ce que tu as

<p align="center">
  <img src="docs/screenshots/fr/looks.webp" alt="Le même bureau Nakaniwa avec quatre looks : Jade &amp; Tide, une mer au clair de lune entre des pics de jade ; Porcelain, blanc à l'encre de cobalt et aux joints d'or ; Basalt, pierre noire et ligne de braise ; Vesper, des dunes au crépuscule" width="100%">
</p>
<p align="center"><sub>Un bureau, quatre looks fournis avec Nakaniwa : <b>Jade &amp; Tide</b> (celui d'origine), <b>Porcelain</b>, <b>Basalt</b> et <b>Vesper</b>.</sub></p>

- **Un bureau prêt à l'emploi :** dock, applis, réglages rapides, Firefox, fichiers, terminal, et
  quatre looks finis, à un clic l'un de l'autre. En français ou en anglais.
- **Make a rice**, une appli qui te guide avec l'IA que tu as déjà, offres gratuites comprises.
- **Une fenêtre fluide :** environ 33 ms entre la touche et l'écran dans le terminal
  ([mesures](docs/wsl-gpu/smoothness.md)).
- **Des mises à jour prudentes :** d'abord une sauvegarde, puis des versions que Nakaniwa a testées
  ([maintenance](docs/MAINTENANCE.md)).
- **Open source (MIT)**, en texte que tu peux lire et modifier.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/fr/activities.webp" alt="Activités : les fenêtres ouvertes et les quatre bureaux"><br><sub><b>Activités</b> (Super) : tes fenêtres et tes bureaux, une recherche</sub></td>
    <td width="50%"><img src="docs/screenshots/fr/apps.webp" alt="La grille d'applis"><br><sub><b>Applis</b> (Super+A) : les applis du quotidien, déjà au thème</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/fr/quick-settings.webp" alt="Les réglages rapides"><br><sub><b>Réglages rapides</b> (Super+S) : son, ne pas déranger, capture, presse-papiers…</sub></td>
    <td width="50%"><img src="docs/screenshots/fr/naka-menu.webp" alt="Le menu Nakaniwa"><br><sub><b>Le menu Nakaniwa</b> (Super+Échap) : tout au même endroit, <i>Make a rice</i> compris</sub></td>
  </tr>
</table>

## Installer

**Il te faut** Windows 11 (64 bits), une carte graphique avec un pilote récent, **16 Go** libres et
environ **10 minutes**.

1. **Télécharge [`Nakaniwa-Setup.exe`](https://github.com/petishorus/nakaniwa/releases/latest/download/Nakaniwa-Setup.exe).**
2. **Double-clique dessus** et suis la fenêtre. L'installeur n'est pas encore signé, donc Windows
   affiche « Windows a protégé votre ordinateur » : **Informations complémentaires › Exécuter quand
   même**.
3. **Ouvre Nakaniwa** depuis sa nouvelle icône sur ton Bureau. **Ctrl+Alt+Tab** te ramène à Windows.

Pour **mettre à jour**, lance le nouveau `Nakaniwa-Setup.exe` : il fait d'abord une sauvegarde. Pour
**désinstaller**, passe par *Applications installées* de Windows ; tes sauvegardes sont gardées.

Nakaniwa est jeune et testé sur quelques PC pour l'instant : vois les [limites connues](#limites-connues).

<details>
<summary><b>Ce qu'il faut, en détail</b></summary>

- Windows 10 21H2 et plus est accepté, mais bien moins testé.
- WSL 3.0.5 ou plus récent : l'installeur propose de l'installer ou de le mettre à jour.
- La virtualisation activée : elle l'est sur la plupart des PC, et l'installeur te prévient sinon.
- Nakaniwa prend environ 10 Go et chaque sauvegarde environ 3 Go, sur le disque de Windows ou un autre :
  l'installeur demande lequel quand tu en as plusieurs.
- GitHub construit l'installeur à partir de ce dépôt, avec
  [release.yml](.github/workflows/release.yml). Toutes les versions : [releases](https://github.com/petishorus/nakaniwa/releases)
  (prends la 2.0 ou plus : les 1.x sont l'ancien LARP Lite).
</details>

<details>
<summary><b>Ce que fait l'installeur</b>, et ses options</summary>

1. vérifie Windows et WSL (et propose d'installer ou de mettre à jour WSL ; Windows peut demander
   un redémarrage, relance alors l'installeur) ;
2. copie Nakaniwa dans `%LOCALAPPDATA%\Nakaniwa\app` : tu peux supprimer ensuite le dossier de départ ;
3. crée l'instance WSL **`Nakaniwa-Arch`** : Arch Linux figée à un jour, Hyprland, le bureau
   « Jade & Tide » et l'extension Ricing ;
4. met un raccourci **Nakaniwa** avec son logo sur le Bureau et dans le menu Démarrer ;
5. ajoute la commande `naka`, et Nakaniwa aux applications installées de Windows.

Tu peux le relancer sans crainte : un Nakaniwa existant est sauvegardé (environ 3 Go, *Sauvegarde
avant la mise à jour* dans les Options, cochée par défaut), mis à jour, puis vérifié.

Tout est noté dans `%LOCALAPPDATA%\Nakaniwa\install.log` ; **Créer un rapport** dans la fenêtre (ou
`naka report`) met `Nakaniwa-report.txt` sur ton Bureau, à envoyer à qui t'aide.

**Depuis un clone** ou le **Source code (zip)** : double-clique sur **`Install Nakaniwa.cmd`**, il ouvre
la même fenêtre. Sans la fenêtre, depuis PowerShell : `powershell -ExecutionPolicy Bypass -File
box\windows\install.ps1 [options]` (ou `Install Nakaniwa.cmd` avec des options)

| Option | Ce qu'elle fait |
|---|---|
| `-Distro <nom>` | un autre nom pour l'instance (par défaut `Nakaniwa-Arch`) |
| `-User <nom>` | l'utilisateur Linux (par défaut : ton nom Windows) |
| `-Extensions ""` | la Box seule, sans Ricing (nouvelle instance seulement) |
| `-ArchiveDate AAAA/MM/JJ` | un autre jour de l'Arch Linux Archive |
| `-Location D:\Nakaniwa` | où vont la nouvelle instance et ses sauvegardes (par défaut : demandé si tu as plusieurs disques) |
| `-Language fr` ou `en` | la langue de Nakaniwa (par défaut : celle de l'installeur, qui suit Windows) |
| `-NoBackup` | une mise à jour sans la sauvegarde avant |
| `-Yes` | aucune question |
| `-Dev` | tout lancer depuis ce dossier (pour développer Nakaniwa) |

</details>

## Premiers pas

Tout se fait à la souris : le **dock** à gauche (tes applis et fenêtres ouvertes, la grille
d'applis en bas), le **bouton Nakaniwa** en haut à gauche, l'horloge avec tes notifications au milieu,
les **réglages rapides** en haut à droite. Clique d'abord dans la fenêtre Nakaniwa, pour que les
touches aillent à Nakaniwa et pas à Windows :

| Touches | Ce que ça fait |
|---|---|
| **Super** | Activités : fenêtres, bureaux, recherche |
| **Super+A** · **Super+S** · **Super+Échap** | toutes les applis · réglages rapides · le menu Nakaniwa |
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
| **F11** · **Ctrl+Alt+Tab** | Nakaniwa en plein écran · retour à Windows |

La liste complète : menu Nakaniwa › **Raccourcis**. Nakaniwa tape avec la
disposition de clavier de Windows (AZERTY, QWERTY, QWERTZ…) ; Paramètres › Clavier peut en fixer une
autre.

## Faire un rice

<p align="center">
  <img src="docs/screenshots/fr/make-a-rice.webp" alt="L'appli Make a rice sur le bureau Vesper : la liste des rices, l'image de Vesper, et le bouton En faire le mien" width="80%">
</p>

1. **Ouvre Make a rice** dans le dock (le bol de riz avec un pinceau).
2. **Crée un rice :** un nom, d'où il part, ton idée, ton IA.
3. **Suis la carte *étape suivante*.** Tu dis ce que tu veux, l'IA change les fichiers, Nakaniwa les
   vérifie et montre chaque changement aussitôt.

Tu peux annuler le dernier changement de l'IA, garder des versions où revenir, ajouter tes images et
tes polices, et exporter le rice pour le partager.

Toutes les IA marchent ; seule la quantité de copier-coller change :

| Ce que tu as | Ce que tu fais à la main |
|---|---|
| **Claude Desktop** | rien : *Connecter* une fois, puis parle à Claude |
| **Un agent** : Claude Code, Copilot dans VS Code, Cursor, Codex… | rien : `rice edit mon-rice`, puis demande à l'agent |
| **Une appli MCP** : LM Studio, Jan… (un modèle local) | rien : `rice connect --print` une fois, colle l'entrée dans l'appli |
| **N'importe quel chat dans le navigateur** : claude.ai, ChatGPT, Gemini, Le Chat, DeepSeek… (gratuits aussi) | copier chaque réponse : Nakaniwa fait le reste |

Le guide complet, avec les astuces pour les comptes gratuits :
**[docs/AI-RICING.fr.md](docs/AI-RICING.fr.md)**.

<details>
<summary><b>À la main</b>, dans un terminal de Nakaniwa</summary>

```bash
rice new mon-rice --like base   # ton rice, à partir de « Jade & Tide »
rice dev mon-rice               # l'applique et reste ouvert : chaque fichier enregistré s'affiche aussitôt
rice check mon-rice             # vérifie-le avant de le partager
rice export mon-rice ~/mon-rice # un dossier à part, prêt à pousser sur GitHub
rice install ami/son-rice       # installe un rice partagé sur GitHub
rice reset                      # retour à « Jade & Tide », quoi qu'il arrive
```

`rice` tout seul liste toutes les commandes. Le format : [docs/RICES.md](docs/RICES.md) et le modèle
[rices/_template-full/](rices/_template-full/). Les outils pour rice :
[docs/TOOLS.md](docs/TOOLS.md) (en anglais).
</details>

Partage des rices que tu as faits toi-même, et crédite chaque image ou police que tu n'as pas faite
(`[[credits]]`, sans jamais deviner une licence).

**Rices officiels :**

| Aperçu | Rice |
|---|---|
| <img src="rices/basalt/preview.jpg" width="360" alt="Basalt"> | **Basalt**<br>Pierre noire, angles droits, une seule braise : une barre des tâches unique, à chasse fixe et rapide, sans flou<br><sub>par Nakaniwa · MIT</sub><br><code>rice apply basalt</code> |
| <img src="rices/porcelain/preview.jpg" width="360" alt="Porcelain"> | **Porcelain**<br>Un bureau clair : émail blanc, encre cobalt et une veine d'or, des îlots flottants et un dock<br><sub>par Nakaniwa · MIT</sub><br><code>rice apply porcelain</code> |
| <img src="rices/vesper/preview.jpg" width="360" alt="Vesper"> | **Vesper**<br>Des dunes au crépuscule : verre prune, lumière ambre et rose, une barre latérale flottante et l'heure dans le ciel<br><sub>par Nakaniwa · MIT</sub><br><code>rice apply vesper</code> |

## Gérer Nakaniwa

`naka` est la commande Windows qui s'occupe de Nakaniwa (ouvre un nouveau terminal après l'installation) :

```powershell
naka list                  # les instances WSL de Nakaniwa et leurs sauvegardes
naka check                 # Nakaniwa va bien ?
naka backup                # une sauvegarde à la main (un .tar.gz d'environ 3 Go et sa somme de contrôle)
naka update                # sauvegarde, applique le Nakaniwa installé, vérifie que le bureau démarre (-NoBackup : sans sauvegarde)
naka restore               # remet la dernière bonne sauvegarde si quelque chose a cassé
naka move -To D:\Nakaniwa  # déplace Nakaniwa et ses sauvegardes sur un autre disque (ferme d'abord la fenêtre Nakaniwa)
naka report                # Nakaniwa-report.txt sur ton Bureau, à envoyer à qui t'aide
naka ext list              # les extensions ; naka ext install|remove ricing
naka uninstall             # retire Nakaniwa de Windows (les sauvegardes restent)
```

Nakaniwa ne travaille que dans les instances qu'il a créées (`naka list` les montre), sauvegarde
avant chaque mise à jour et garde la dernière bonne sauvegarde pour revenir en arrière.

## Questions fréquentes

<details>
<summary><b>Est-ce que ça peut casser Windows ou mes autres distros WSL ?</b></summary>

Nakaniwa ne travaille que dans les instances WSL qu'il a créées et qu'il note dans
`%LOCALAPPDATA%\Nakaniwa\box.json` ; tes distros à toi (comme `Ubuntu`) ne sont jamais touchées.
Windows lui-même ne change pas, à part WSL, le raccourci Nakaniwa, la commande `naka` et une entrée
dans *Applications installées*.
</details>

<details>
<summary><b>Faut-il connaître Linux ?</b></summary>

Non. Le bureau s'utilise à la souris comme n'importe quel autre, et un rice se fait en le
décrivant à une IA. Savoir se servir d'un terminal aide pour les commandes `rice` et `naka`,
listées plus haut.
</details>

<details>
<summary><b>J'avais LARP. C'est le même projet ?</b></summary>

Oui : LARP s'appelle Nakaniwa (中庭, le jardin à l'intérieur d'une maison japonaise) depuis la 3.0.0. Lance
`Nakaniwa-Setup.exe` : il fait une sauvegarde, puis transforme ton LARP en Nakaniwa avec tes fichiers, tes
réglages et tes rices. La commande `larp` marche encore, et les rices faits pour LARP s'appliquent toujours.
Ton instance WSL garde son nom (`LARP-Arch`), car WSL ne sait pas en renommer une.

</details>

<details>
<summary><b>Nakaniwa parle-t-il français ?</b></summary>

Oui. Nakaniwa Setup a des boutons **EN / FR** en haut à droite : un nouveau Nakaniwa prend cette langue, et
une mise à jour peut la changer (*Nakaniwa en français* dans les Options). Dans Nakaniwa, Paramètres ›
Région et langue change la langue du bureau (Paramètres, réglages rapides, menus du dock,
recherche, Activités, menu Nakaniwa, notifications) et *Make a rice* la suit.
</details>

<details>
<summary><b>Ça marche avec un compte IA gratuit ?</b></summary>

Oui dans un chat du navigateur (claude.ai, ChatGPT, Gemini, Le Chat…), depuis *Make a rice* ou
avec `rice chat` : tu copies les réponses, Nakaniwa fait le reste. Claude Desktop en offre gratuite
devrait marcher aussi, mais personne ne l'a encore essayé. Le détail : [docs/AI-RICING.fr.md](docs/AI-RICING.fr.md).
</details>

<details>
<summary><b>Une mise à jour ou un rice a mal tourné. Comment revenir ?</b></summary>

`rice reset` ramène le look de base. `naka restore` remet la dernière bonne sauvegarde de toute
l'instance (il demande d'abord, et sauvegarde l'état actuel avant).
</details>

<details>
<summary><b>Nakaniwa peut-il aller sur un autre disque ?</b></summary>

Oui. Avec plusieurs disques, l'installeur demande lequel utiliser (ou passe `-Location D:\Nakaniwa`).
L'instance, ses sauvegardes et le fichier d'échange de WSL y vont alors : environ 1 Go libre sur C:
suffit.
Un Nakaniwa déjà installé se déplace sans réinstaller : ferme la fenêtre Nakaniwa, puis dans un terminal
`naka move -To D:\Nakaniwa` (l'instance va dans `D:\Nakaniwa\Nakaniwa-Arch`, ses sauvegardes dans
`D:\Nakaniwa\backups`). Le disque doit être un disque NTFS local qui reste branché.
</details>

<details>
<summary><b>Nakaniwa ne démarre pas, ou quelque chose cloche. Qu'est-ce que j'envoie ?</b></summary>

Dans un terminal : `naka check` dit ce qui ne va pas en clair, et `naka report` écrit
`Nakaniwa-report.txt` sur ton Bureau (Windows, GPU, WSL, journaux de Nakaniwa ; il ne fait que lire).
Il contient ton nom d'utilisateur Windows, le nom du PC et des chemins de dossiers : relis-le avant de le joindre à une
*issue* publique. Si l'installeur a échoué, sa fenêtre a *Créer un rapport* et
*Copier le journal*.
</details>

<details>
<summary><b>Où sont mes fichiers Windows ?</b></summary>

Dans `/mnt/c` dans Nakaniwa, comme dans toute distro WSL. Les fichiers de Nakaniwa sont dans
`\\wsl$\Nakaniwa-Arch` depuis l'Explorateur de fichiers de Windows.
</details>

## Limites connues

Nakaniwa est jeune. Ce qu'on sait, sans détour :

- **Testé sur quelques PC pour l'instant :** celui du propriétaire (AMD Radeon 890M + NVIDIA
  RTX 5060, Windows 11) et ceux de quelques testeurs, dont un sous Windows 10 et un avec
  une APU AMD plus ancienne. Les GPU Intel devraient marcher tant que WSL les gère, mais ne sont pas essayés : dis-nous comment ça
  se passe.
- **Ce n'est pas une frontière de sécurité.** Toutes les instances WSL partagent un même noyau
  Linux et peuvent lire tes fichiers Windows avec tes droits ; l'utilisateur Linux a `sudo` sans
  mot de passe. Ne lance pas dans Nakaniwa du code dont tu n'es pas sûr
  ([VISION.md §5](docs/VISION.md#5-what-nakaniwa-is-not)).
- **Quelques morceaux du bureau sont plus lents sous WSL :** les vignettes des fenêtres dans
  Activités mettent 1 à 3 s à apparaître.
- **Clavier :** pour changer de disposition, passe par la barre des tâches de Windows ou par
  Paramètres › Clavier de Nakaniwa : dans la fenêtre Nakaniwa, Win+Espace et Alt+Maj vont à Linux.
  Une touche que Windows attrape d'abord (Super seule, certaines combinaisons avec Alt) peut ne
  pas arriver à Nakaniwa ; le test complet à la main (gestes du pavé tactile,
  veille et reprise) est encore en cours.
- **Seulement Arch pour l'instant.** Ubuntu et Debian comme autres distros de la Box sont mis de
  côté.

Un bug, une idée, un rice dont tu es fier ? [Ouvre une *issue*](https://github.com/petishorus/nakaniwa/issues/new/choose).
Un problème de sécurité : [SECURITY.md](SECURITY.md).

## Pour aller plus loin

La plupart de ces pages sont en anglais.

| | |
|---|---|
| [ROADMAP.md](ROADMAP.md) · [CHANGELOG.md](CHANGELOG.md) | où en est Nakaniwa, la suite, ce que chaque version a changé |
| [docs/AI-RICING.fr.md](docs/AI-RICING.fr.md) (en français) · [docs/RICES.md](docs/RICES.md) | faire un rice avec une IA, et le format d'un rice |
| [docs/VISION.md](docs/VISION.md) · [docs/WHY.md](docs/WHY.md) | à qui Nakaniwa s'adresse, et pourquoi il est construit ainsi |
| [docs/decisions/](docs/decisions/README.md) · [docs/HISTORY.md](docs/HISTORY.md) | chaque choix de conception, avec ses raisons |
| [CONTRIBUTING.md](CONTRIBUTING.md) · [docs/DEVELOPING.md](docs/DEVELOPING.md) | partager un rice, signaler un problème, modifier et tester Nakaniwa |
| [legacy/](legacy/) | LARP Lite et l'ancienne version VMware, gardés pour mémoire |

## Licence

MIT, voir [LICENSE](LICENSE). Les images de Nakaniwa (logo, fonds d'écran, bannière) sont originales,
dessinées par les scripts de [tools/](tools/), sous la même licence ; le tracé de 庭 dans le logo vient
de la police libre Zen Kaku Gothic New (SIL Open Font License 1.1). Arch Linux, Hyprland, Ghostty,
Firefox et les autres programmes, icônes et polices ne sont pas dans ce dépôt : ils sont téléchargés
depuis leurs propres projets à l'installation et gardent leur licence. Ce qu'un look utilise est listé
dans les crédits de son `rice.toml`.

Nakaniwa est un projet indépendant, sans lien avec Microsoft, Arch Linux, Hyprland ou les services d'IA
cités ici.
