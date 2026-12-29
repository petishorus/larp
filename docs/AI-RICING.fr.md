# Faire un rice avec ton IA

Pas besoin de connaître Hyprland, Lua ou CSS pour faire un rice : une IA écrit les fichiers, Nakaniwa
montre chaque changement tout de suite, et tu dis ce qui te plaît. Cette page marche quelle que
soit ton IA : Claude Pro ou Max, un compte Claude gratuit, ChatGPT, Gemini, Le Chat, un agent dans
VS Code, un modèle local. In English: [AI-RICING.md](AI-RICING.md) (la version de référence). Le
format d'un rice : [RICES.md](RICES.md).

Dans un terminal de l'instance Nakaniwa, `rice ai <id>` affiche la version courte de cette page (en
anglais), avec l'état de ton installation (Claude Desktop connecté ? Claude Code installé ?).

- [Quelle voie pour toi ?](#quelle-voie-pour-toi-)
- [Avant de commencer (toutes les voies)](#avant-de-commencer-toutes-les-voies)
- [A. Claude Desktop](#a-claude-desktop)
- [B. Un agent IA dans un terminal ou un éditeur](#b-un-agent-ia-dans-un-terminal-ou-un-éditeur)
- [C. Une autre appli MCP, un modèle local](#c-une-autre-appli-mcp-un-modèle-local)
- [D. N'importe quel chat dans le navigateur](#d-nimporte-quel-chat-dans-le-navigateur)
- [Parler à l'IA](#parler-à-lia)
- [Quand ça se passe mal](#quand-ça-se-passe-mal)
- [Finir et partager](#finir-et-partager)

## Quelle voie pour toi ?

| Ce que tu as | Voie | Ce que l'IA peut faire |
|---|---|---|
| Claude Pro ou Max, Claude Desktop sur Windows | **A** (la meilleure) | lit, écrit et vérifie ton rice elle-même |
| Claude Pro ou Max, tu aimes le terminal | **B** avec Claude Code | pareil, plus les commandes que tu autorises |
| VS Code avec GitHub Copilot, Cursor, Codex… | **B** | pareil, dans ton éditeur |
| LM Studio, Jan ou une autre appli qui parle MCP, un modèle local | **C** | comme A, avec le modèle de ton choix |
| Un compte Claude gratuit | **A** si Claude Desktop affiche `nakaniwa`, sinon **D** avec claude.ai | comme avec Pro, dans la limite du quota gratuit |
| ChatGPT, Gemini, Le Chat, DeepSeek… dans le navigateur | **D** avec `rice chat` | écrit des fichiers que tu n'as qu'à copier : `rice chat` fait le reste |

**Compte Claude gratuit : essaie d'abord A.** Claude Desktop lance lui-même des outils locaux comme
`nakaniwa`, et les pages d'Anthropic les indiquent aussi pour le plan gratuit (pas encore essayé par
l'un de nous sur un compte gratuit : dis-nous). Alors rien n'est copié à la main, Claude regarde le
bureau lui-même, et tes propres images sont à une phrase. Si `nakaniwa` n'apparaît pas dans les
connecteurs de Claude Desktop, prends **D** avec claude.ai : même résultat, avec une copie par
réponse.

Toutes les voies font le même travail et suivent les mêmes règles ; seule la copie change.

## Avant de commencer (toutes les voies)

**Sans taper de commande :** dans Nakaniwa, clique sur **Make a rice** dans le dock à gauche (le bol de
riz avec un pinceau ; aussi dans la grille des applis et le menu Nakaniwa). L'appli liste tes rices avec
leurs aperçus, en français ou en anglais (le choix FR/EN en bas à gauche). **Nouveau rice** : un
nom, son point de départ (une copie de Jade & Tide est le plus simple), ton idée, **ce que tu
utilises** (Claude Desktop, claude.ai, ChatGPT, Gemini, Le Chat, un agent, un autre chat ; les
comptes gratuits marchent), puis **Créer et commencer**. Ensuite, la page du rice montre **une
seule étape suivante** dans un cadre doré :
- avec un chat dans le navigateur, la page du chat s'ouvre dans Windows et l'appli affiche elle-même
  le cadre **À TOI** (pas de terminal) : colle le premier message, copie chaque réponse entière,
  Nakaniwa écrit les fichiers. Des boutons font le reste : *Recopier le message*, *Capture pour l'IA*,
  *Appliquer à mon bureau*, *Annuler la dernière réponse*, *Quelque chose ne va pas*, *Nouvelle conversation*
  (quand un chat gratuit devient long), *J'ai fini* ;
- avec Claude Desktop : *Connecter* (une fois), le quitter et le rouvrir, une nouvelle conversation,
  Ctrl+V (le premier message est dans le presse-papiers), puis regarde ton bureau changer ;
- avec un agent : des boutons pour VS Code, un terminal ou le dossier, et sa première phrase dans le
  presse-papiers.

**Tes images et polices** sont sur la même page : *Choisir des fichiers…*, *Mes images récentes* (les
images les plus récentes de tes dossiers Images, Téléchargements et Bureau de Windows : clique,
Ajouter), *Coller une image copiée* (Ctrl+C sur un fichier dans l'Explorateur, ou *Copier l'image*
dans un navigateur), un lien, ou *Ouvrir ce dossier dans Windows*. Clique sur une image pour en faire
le **fond d'écran**, **le dire à l'IA** (un mot dans le presse-papiers), la retirer, ou dire **d'où
elle vient** (tu l'as faite, un site d'images libres, un jeu ou un film, tu ne sais plus) : ses
`[[credits]]` sont écrits pour toi. Une image copiée pendant un chat est proposée tout de suite
(*Ajouter au rice*).

Aussi : **Le mettre sur mon bureau**, **Aperçu en direct**, **Annuler le dernier changement de
l'IA**, des **versions** (une est gardée avant chaque séance avec l'IA ; restaure celle que tu
veux), **Le partager** (aperçu, vérification, export vers Documents), nom et description, dupliquer,
supprimer. **Revenir à Jade & Tide** est toujours à un clic. Les étapes ci-dessous font la même
chose à la main.

1. Ouvre Nakaniwa (l'icône Nakaniwa sur ton Bureau), puis un terminal dedans : **Super+Entrée**.
2. Crée ton rice (un identifiant : minuscules, chiffres et `-`) :

   ```bash
   rice new mon-rice --like base   # une copie du look de base, Jade & Tide : à changer pas à pas
   # ou : rice new mon-rice        # le modèle : waybar, un look bleu nuit, plus de choses à refaire
   rice apply mon-rice             # installe ce qu'il faut et l'affiche
   rice dev mon-rice               # laisse-le tourner : chaque fichier enregistré s'affiche aussitôt
   ```

3. Garde ce terminal ouvert pendant que tu travailles. Ouvre-en un second (Super+Entrée) pour les
   autres commandes.

Trois règles pour toutes les IA : elle travaille **uniquement dans le dossier de ton rice**, elle
lance `rice check` après chaque changement, et elle ne lance **jamais** `rice apply`, `rice dev`,
`rice shot` ni `rice reset` (ils agissent sur ton bureau en direct : c'est toi qui les lances).
`rice reset` ramène toujours Jade & Tide.

## A. Claude Desktop

Pour Claude Pro ou Max, et la première chose à essayer avec un compte Claude gratuit. Installe
Claude Desktop depuis <https://claude.ai/download>, connecte-toi et ouvre-le une fois.

1. Dans un terminal de Nakaniwa : `rice connect`. Ça ajoute les outils **nakaniwa** aux réglages de Claude
   Desktop (tes autres réglages sont gardés, une copie `.bak` est faite).
2. Quitte Claude Desktop **complètement** (clic droit sur son icône près de l'horloge › Quitter),
   puis rouvre-le.
3. Dans une nouvelle conversation, **+ › Connecteurs** : `nakaniwa` est listé et activé.
4. Dis : *« Use nakaniwa: make me a rice called mon-rice, sombre, avec des touches vert doux et une
   barre en bas. »* Claude lit le guide, modifie les fichiers, les vérifie, regarde le bureau (son
   outil `screenshot`, quand Nakaniwa est ouvert) et te demande ton avis. Tu peux lui parler en français.
5. Tes propres images : donne leur chemin Windows, *« prends C:\Users\moi\Images\ciel.jpg comme
   fond d'écran »* (Maj+clic droit sur le fichier › Copier en tant que chemin d'accès). Les grosses
   images sont réduites.

Sur un compte gratuit, le quota s'épuise plus vite : garde une conversation pour une partie du
rice (les couleurs, puis la barre…), et ouvre une nouvelle conversation pour la suivante avec
*« Use nakaniwa: go on with mon-rice, read its files first »* : le rice sert de mémoire, rien n'est
perdu.

`nakaniwa` absent ? Paramètres › Application de bureau › Extensions › Serveurs MCP locaux montre son
état et ses erreurs. Relance `rice connect` après avoir quitté Claude Desktop (il réécrit son
fichier pendant qu'il tourne). `rice ai` te dit si Claude Desktop est connecté à ce Nakaniwa.

## B. Un agent IA dans un terminal ou un éditeur

L'agent ouvre le dossier de ton rice, lit ses notes (`AGENTS.md`, `CLAUDE.md` pour Claude Code, et
`RECIPES.md` : les étapes exactes des demandes courantes) et lance `rice check` lui-même.

**Claude Code** (Claude Pro, Max ou Team ; pas le plan gratuit), dans Nakaniwa :

```bash
curl -fsSL https://claude.ai/install.sh | bash     # une fois (installeur officiel)
cd ~/.config/nakaniwa/rices/mon-rice && claude
```

**Claude Code sous Windows** (hors de Nakaniwa) : donne-lui une fois les outils de Nakaniwa, avec la ligne
qu'affiche `rice connect --print` (`claude mcp add --scope user nakaniwa -- wsl.exe …`), puis dans
n'importe quel dossier : *« Use the nakaniwa tools: make me a rice … »*. Ça marche comme la voie A.

**VS Code** (avec GitHub Copilot, Cline, Continue…) ou **Cursor** sous Windows : `rice edit
mon-rice` ouvre le dossier dans VS Code via WSL (installe l'extension *WSL* de VS Code quand il te
la propose). Autres agents (Codex, Gemini CLI, Antigravity…) : lance-les dans le dossier qu'affiche
`rice edit mon-rice`.

Quel que soit l'agent, commence par : *« Lis AGENTS.md et RECIPES.md, puis fais mon rice … »*.
Laisse-le lancer `rice check`, `rice info`, `rice log`, `hyprctl configerrors` ; refuse
`rice apply/dev/shot/reset`. Les offres gratuites de ces outils changent souvent et ont des
limites mensuelles : vérifie-les sur leurs propres pages.

## C. Une autre appli MCP, un modèle local

Les outils de Nakaniwa parlent MCP, la façon standard de donner des outils à une IA. Toute appli qui
lance des serveurs MCP locaux peut s'en servir : LM Studio, Jan, Cursor, Windsurf, Cline, VS Code…

1. Dans un terminal de Nakaniwa : `rice connect --print`. Ça affiche l'entrée à coller dans les
   réglages MCP de l'appli (`mcpServers` pour la plupart, `servers` pour VS Code), avec la bonne
   instance et le bon utilisateur.
2. Colle-la (en gardant les serveurs déjà présents), redémarre l'appli ou ses outils.
3. Dis : *« Use the nakaniwa tools: start with guide, then make me a rice called mon-rice, … »*.

**Modèles locaux** (Ollama, LM Studio) : les petits (7 à 14 milliards de paramètres) cassent
souvent les fichiers ou oublient les règles avec des outils. Prends le plus gros modèle que ton PC
fait bien tourner, un modèle bon en appel d'outils, et garde des étapes courtes. S'il peine, la
voie **D** avec un gros modèle gratuit en chat donne de meilleurs rices. Ollama ne parle pas MCP
lui-même : utilise-le via une appli qui le fait (LM Studio, Jan, Cline…), ou son chat avec la voie D.

## D. N'importe quel chat dans le navigateur

Marche avec tous les chats, gratuits ou payants : claude.ai, ChatGPT, Gemini, Le Chat, DeepSeek,
Copilot… Le chat ne peut pas toucher ton ordinateur, alors **`rice chat`** fait les allers-retours
pour toi. Dans un terminal de Nakaniwa :

```bash
rice chat mon-rice "soirée d'automne cosy, orange et brun, une fine barre en haut"
```

Ou, sans rien taper : **Make a rice** (le dock) › ton rice › *Tu utilises quoi ?* › *claude.ai*
› ton idée › **Commencer**. La page du chat s'ouvre dans Windows, et l'appli affiche le même cadre
À TOI et des boutons pour les touches ci-dessous (pas de terminal).

La fenêtre `rice chat` affiche toujours **une seule chose à faire**, dans un cadre **À TOI**. Elle
parle français quand Windows (sa langue ou ses formats) ou Nakaniwa est en français (`--fr` / `--en` pour choisir) ; l'IA reçoit
alors la consigne de te parler en français aussi. Toute la boucle :

1. `rice chat` copie le **premier message** (règles, guide court, ce qui est installé, les fichiers
   principaux de ton rice, ton idée) et lance `rice dev`. **Ouvre une nouvelle conversation, Ctrl+V,
   Entrée.** Le message est long : le chat en fait une pièce jointe, c'est normal.
2. Quand l'IA a fini d'écrire, **clique sur Copier sous sa réponse**. C'est tout : `rice chat` la
   voit, écrit les fichiers, les vérifie, et le changement est à l'écran. **Ne colle rien dans la
   fenêtre `rice chat`** : elle lit le presse-papiers toute seule (le texte tapé ou collé dedans est
   ignoré).
3. Ensuite son cadre À TOI dit la suite, l'une de ces deux choses :
   - **regarde Nakaniwa** et dis à l'IA, dans le chat, ce que tu vois ou ce que tu veux ensuite ;
   - **colle (Ctrl+V) et envoie** : ce que l'IA a demandé (des fichiers, la documentation
     complète, une capture de Nakaniwa) ou un **rapport** quand quelque chose s'est mal passé (erreur
     de vérification, changement impossible à appliquer, réponse coupée). C'est déjà dans le
     presse-papiers.
   Tu ne tapes jamais de commande entre deux réponses.
4. Touches dans la fenêtre de `rice chat`, **appuyées seules** (h les affiche) :

   | Touche | Ce qu'elle fait |
   |---|---|
   | **s** | une capture de Nakaniwa dans le presse-papiers, après 3 secondes (ouvre un menu pendant ce temps) : colle-la dans le chat |
   | **i** | ajoute au rice l'image que tu as copiée (`assets/wallpapers/`), te demande ici quoi en faire et qui l'a faite, et copie un mot pour le chat |
   | **n** | un message pour une **nouvelle** conversation, avec les fichiers actuels et la liste de ce qui a été fait (te demande la suite) : quand le chat ralentit, oublie les règles ou atteint sa limite |
   | **u** | annule la dernière réponse |
   | **r** | un rapport des erreurs et journaux actuels, à coller |
   | **a** | `rice apply` (quand l'IA a changé des paquets ou `apply.sh` ; `rice chat` te le dit) |
   | **f** | les fichiers actuels pour la même conversation (après des changements faits à la main) |
   | **o** | ouvre le dossier du rice dans l'Explorateur Windows |
   | **q** | quitter |

Pourquoi ça convient aux comptes gratuits :
- **Messages courts** : le premier fait environ 20 à 35 Ko (au lieu de 80 Ko avec tous les
  fichiers) ; l'IA demande les fichiers dont elle a besoin (`=== NEED: chemin ===`) et `rice chat`
  les copie.
- **Réponses courtes** : pour un changement dans un gros fichier, l'IA n'envoie que les lignes à
  changer (`=== EDIT: chemin ===` avec SEARCH / REPLACE), donc sa réponse n'est pas coupée par la
  limite du chat. Si elle l'est quand même, `rice chat` le voit, n'écrit rien de cassé et copie un
  rapport qui demande la suite.
- **Captures d'écran** en deux touches : s, puis Ctrl+V dans le chat. La plupart des chats gratuits
  lisent les images.
- **Tes propres images :** copie l'image (Ctrl+C sur le fichier dans l'Explorateur Windows, ou
  clic droit › *Copier l'image* dans un navigateur), appuie sur **i** dans `rice chat` et réponds à
  ses deux questions (quoi en faire, Entrée seule : fond d'écran et couleurs assorties ; qui l'a
  faite). L'image entre dans le rice (réduite si elle est trop grosse) et le mot pour le chat est
  copié : colle, envoie. Ou appuie sur **o** et dépose des images dans `assets/wallpapers`, puis
  **f**. Les images trouvées par l'IA sur le web arrivent toutes seules (`=== GET: … ===`). Chaque
  image demande une entrée `[[credits]]` (auteur, licence) : l'IA te la demande si tu ne sais pas.
- **Revenir plus tard :** `rice chat mon-rice` (sans idée) démarre la nouvelle conversation avec
  les fichiers actuels et une courte liste de ce qui a été fait. La touche **n** fait pareil en
  cours de route.
- `rice chat mon-rice "…" --full` envoie tout d'un coup : pour les chats à grande mémoire (Claude,
  Gemini) si tu préfères moins d'allers-retours.

Ce que l'IA peut faire dans un chat, comme avec les voies payantes : écrire et modifier n'importe
quel fichier, demander n'importe quel fichier, la documentation complète, les journaux et le
résultat de la vérification (`=== NEED: logs ===`), une capture d'écran, chercher des paquets
Arch (`=== NEED: pacman <mots> ===`), le sha256 d'un téléchargement, et télécharger elle-même des
images ou des polices (`=== GET: <lien https> -> assets/wallpapers/ ===`, vérifié comme
`rice get`). Ce qui reste à toi : une copie par réponse, un collage quand `rice chat` le dit.

**Avec claude.ai sur un compte gratuit** (Sonnet), le cas le plus courant :
- L'usage gratuit se compte sur ce que Claude lit : chaque message relit toute la conversation.
  Garde des conversations courtes : `rice chat` te dit quand appuyer sur **n** (environ toutes les
  12 réponses), et la nouvelle conversation repart des fichiers actuels et de ce qui a été fait.
  Quand le quota est épuisé, il revient après quelques heures : ton rice attend ; plus tard,
  `rice chat mon-rice` reprend là où tu t'es arrêté.
- Essaie aussi la voie **A** : avec Claude Desktop, plus rien à copier (voir plus haut).
- Claude peut mettre du code dans un **artefact** (un panneau à côté du chat) : les règles lui
  demandent de ne pas le faire. S'il le fait, `rice chat` te prévient ; dis-lui *« pas
  d'artefacts, mets les fichiers dans le message »*.
- Copie avec le bouton copier **sous** le message de Claude (il copie toute la réponse, code compris).
- Coller le premier message en fait une pièce jointe « texte collé » : c'est normal.
- Captures : appuie sur **s**, puis Ctrl+V dans le chat : Claude lit les images.

À la main, sans la surveillance du presse-papiers (autre terminal, un outil de presse-papiers
Windows qui gêne) : `rice ask mon-rice` copie le premier message (ou indique son fichier, à
joindre) ; après avoir copié chaque réponse, `rice take mon-rice` l'écrit ; `rice ask mon-rice
--file <chemin>` envoie un fichier demandé par l'IA ; `rice take mon-rice --undo` annule. Les chats
avec projets (Projets Claude, Projets ChatGPT, Gems de Gemini) peuvent garder le premier message
comme fichier du projet.

## Parler à l'IA

- **Décris une ambiance et des couleurs**, pas du code : *« soirée d'automne cosy, orange et brun,
  fenêtres arrondies, une fine barre en haut avec l'heure au milieu »*. Une image aide beaucoup :
  colle la capture d'un rice que tu aimes (sur r/unixporn…) et dis ce qu'il faut garder.
- **Un ou deux changements à la fois**, puis regarde. Les grosses réécritures cassent plus.
- **Dis ce que tu vois**, précisément : *« la barre est trop haute, l'horloge chevauche les icônes »*.
- Demande **une chose que la base ne fait pas** à la fois : une animation, un widget, un tableau de bord.
- Colle toute ligne qui commence par `x` dans `rice check` ou `rice take` (`rice chat` les copie pour toi) : l'IA la corrige.

## Quand ça se passe mal

| Ce que tu vois | Quoi faire |
|---|---|
| Du texte rouge en haut de l'écran | une erreur dans les réglages Hyprland : `hyprctl configerrors`, donne la sortie à l'IA |
| `rice take` / `rice chat` refuse un fichier (« damaged », « cut off », « SEARCH not found ») | colle le rapport qu'il a copié : l'IA renvoie ce fichier ou ce changement |
| La barre ou un widget ne s'affiche pas | `rice log`, puis les journaux de `~/.cache/nakaniwa/full/` : donne-les à l'IA |
| Perdu dans les changements | **u** dans `rice chat` (ou `rice take mon-rice --undo`), ou demande à l'agent d'annuler ; `rice reset` pour Jade & Tide |
| L'IA invente des paquets | `pacman -Si <nom>` : seuls les paquets Arch officiels marchent (pas l'AUR) |

## Finir et partager

1. Arrange le bureau comme il doit être montré, puis `rice shot mon-rice` (son aperçu).
2. `rice check mon-rice` doit afficher `[ok]`.
3. `rice export mon-rice <dossier>` le copie dans un dossier à lui (idéalement le clone d'un dépôt
   GitHub à toi) ; commit et push.
4. Tes amis l'installent avec `rice install <ton-nom-github>/<dépôt>`.

Chaque fichier que tu n'as pas fait toi-même demande une entrée `[[credits]]` : ne devine jamais
une licence.
