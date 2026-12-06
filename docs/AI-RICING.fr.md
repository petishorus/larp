# Faire un rice avec ton IA

Pas besoin de connaître Hyprland, Lua ou CSS pour faire un rice : une IA écrit les fichiers, LARP
montre chaque changement tout de suite, et tu dis ce qui te plaît. Cette page marche quelle que
soit ton IA : Claude Pro ou Max, un compte Claude gratuit, ChatGPT, Gemini, Le Chat, un agent dans
VS Code, un modèle local. In English: [AI-RICING.md](AI-RICING.md) (la version de référence). Le
format d'un rice : [RICES-FULL.md](RICES-FULL.md).

Dans un terminal de l'instance LARP, `rice ai <id>` affiche la version courte de cette page (en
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
| Un compte Claude gratuit, ChatGPT, Gemini, Le Chat, DeepSeek… dans le navigateur | **D** avec `rice chat` | écrit des fichiers que tu n'as qu'à copier : `rice chat` fait le reste |

Compte Claude gratuit : essaie d'abord **A** (certains plans peuvent lancer des outils locaux dans
Claude Desktop, d'autres non). Si `larp` n'apparaît pas dans les connecteurs de Claude Desktop,
prends **D** avec claude.ai : même résultat, avec une copie par réponse.

Toutes les voies font le même travail et suivent les mêmes règles ; seule la copie change.

## Avant de commencer (toutes les voies)

1. Ouvre LARP (l'icône LARP sur ton Bureau), puis un terminal dedans : **Super+Entrée**.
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

Pour Claude Pro ou Max (et un compte gratuit si son plan autorise les outils locaux). Installe
Claude Desktop depuis <https://claude.ai/download> et ouvre-le une fois.

1. Dans un terminal de LARP : `rice connect`. Ça ajoute les outils **larp** aux réglages de Claude
   Desktop (tes autres réglages sont gardés, une copie `.bak` est faite).
2. Quitte Claude Desktop **complètement** (clic droit sur son icône près de l'horloge › Quitter),
   puis rouvre-le.
3. Dans une nouvelle conversation, **+ › Connecteurs** : `larp` est listé et activé.
4. Dis : *« Use larp: make me a rice called mon-rice, sombre, avec des touches vert doux et une
   barre en bas. »* Claude lit le guide, modifie les fichiers, les vérifie et te demande ce que tu
   vois. Tu peux lui parler en français.

`larp` absent ? Paramètres › Application de bureau › Extensions › Serveurs MCP locaux montre son
état et ses erreurs. Relance `rice connect` après avoir quitté Claude Desktop (il réécrit son
fichier pendant qu'il tourne). `rice ai` te dit si Claude Desktop est connecté à ce LARP.

## B. Un agent IA dans un terminal ou un éditeur

L'agent ouvre le dossier de ton rice, lit ses notes (`AGENTS.md`, `CLAUDE.md` pour Claude Code, et
`RECIPES.md` : les étapes exactes des demandes courantes) et lance `rice check` lui-même.

**Claude Code** (Claude Pro, Max ou Team ; pas le plan gratuit), dans LARP :

```bash
curl -fsSL https://claude.ai/install.sh | bash     # une fois (installeur officiel)
cd ~/.config/wsl-desktop/rices/mon-rice && claude
```

**Claude Code sous Windows** (hors de LARP) : donne-lui une fois les outils de LARP, avec la ligne
qu'affiche `rice connect --print` (`claude mcp add --scope user larp -- wsl.exe …`), puis dans
n'importe quel dossier : *« Use the larp tools: make me a rice … »*. Ça marche comme la voie A.

**VS Code** (avec GitHub Copilot, Cline, Continue…) ou **Cursor** sous Windows : `rice edit
mon-rice` ouvre le dossier dans VS Code via WSL (installe l'extension *WSL* de VS Code quand il te
la propose). Autres agents (Codex, Gemini CLI, Antigravity…) : lance-les dans le dossier qu'affiche
`rice edit mon-rice`.

Quel que soit l'agent, commence par : *« Lis AGENTS.md et RECIPES.md, puis fais mon rice … »*.
Laisse-le lancer `rice check`, `rice info`, `rice log`, `hyprctl configerrors` ; refuse
`rice apply/dev/shot/reset`. Les offres gratuites de ces outils changent souvent et ont des
limites mensuelles : vérifie-les sur leurs propres pages.

## C. Une autre appli MCP, un modèle local

Les outils de LARP parlent MCP, la façon standard de donner des outils à une IA. Toute appli qui
lance des serveurs MCP locaux peut s'en servir : LM Studio, Jan, Cursor, Windsurf, Cline, VS Code…

1. Dans un terminal de LARP : `rice connect --print`. Ça affiche l'entrée à coller dans les
   réglages MCP de l'appli (`mcpServers` pour la plupart, `servers` pour VS Code), avec la bonne
   instance et le bon utilisateur.
2. Colle-la (en gardant les serveurs déjà présents), redémarre l'appli ou ses outils.
3. Dis : *« Use the larp tools: start with guide, then make me a rice called mon-rice, … »*.

**Modèles locaux** (Ollama, LM Studio) : les petits (7 à 14 milliards de paramètres) cassent
souvent les fichiers ou oublient les règles avec des outils. Prends le plus gros modèle que ton PC
fait bien tourner, un modèle bon en appel d'outils, et garde des étapes courtes. S'il peine, la
voie **D** avec un gros modèle gratuit en chat donne de meilleurs rices. Ollama ne parle pas MCP
lui-même : utilise-le via une appli qui le fait (LM Studio, Jan, Cline…), ou son chat avec la voie D.

## D. N'importe quel chat dans le navigateur

Marche avec tous les chats, gratuits ou payants : claude.ai, ChatGPT, Gemini, Le Chat, DeepSeek,
Copilot… Le chat ne peut pas toucher ton ordinateur, alors **`rice chat`** fait les allers-retours
pour toi. Dans un terminal de LARP :

```bash
rice chat mon-rice "soirée d'automne cosy, orange et brun, une fine barre en haut"
```

1. Il met le **premier message** dans le presse-papiers (règles, guide court, ce qui est installé,
   les fichiers principaux de ton rice, ton idée) et lance `rice dev` s'il ne tourne pas. Ouvre une
   **nouvelle conversation**, Ctrl+V, envoie.
2. À chaque réponse de l'IA, **copie toute sa réponse** (le bouton copier sous le message). C'est
   tout : `rice chat` la voit, écrit les fichiers, les vérifie, et le changement est à l'écran.
3. Ensuite il remet tout seul dans le presse-papiers ce dont le chat a besoin, et te le dit :
   - les fichiers que l'IA a demandés (au début elle n'a que les principaux, pour garder des
     messages courts), ou la documentation complète ;
   - un **rapport** quand quelque chose s'est mal passé (erreur de vérification, changement
     impossible à appliquer, réponse coupée) ;
   - rien quand tout va bien : regarde LARP et dis au chat ce que tu vois.
   Colle (Ctrl+V) et envoie. Tu ne tapes jamais de commande entre deux réponses.
4. Touches dans la fenêtre de `rice chat` :

   | Touche | Ce qu'elle fait |
   |---|---|
   | **s** | une capture de LARP dans le presse-papiers, après 3 secondes (ouvre un menu pendant ce temps) : colle-la dans le chat |
   | **r** | un rapport des erreurs et journaux actuels, à coller |
   | **u** | annule la dernière réponse |
   | **a** | `rice apply` (quand l'IA a changé des paquets ou `apply.sh` ; `rice chat` te le dit) |
   | **f** | les fichiers actuels pour la même conversation (après des changements faits à la main) |
   | **n** | un message pour une **nouvelle** conversation, avec les fichiers actuels : quand le chat ralentit, oublie les règles ou atteint sa limite |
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
- **Tes propres images :** `rice get mon-rice 'C:\Users\toi\Images\ciel.jpg' assets/wallpapers/`
  (garde les guillemets) ;
  images trouvées par l'IA sur le web : `rice get mon-rice <lien https> assets/wallpapers/`. Chacune
  demande une entrée `[[credits]]` (auteur, licence).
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
  12 réponses), et la nouvelle conversation repart des fichiers actuels. Quand le quota est épuisé,
  il revient après quelques heures : ton rice et `rice chat` attendent (ou appuie sur **n** plus
  tard et continue).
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
| La barre ou un widget ne s'affiche pas | `rice log`, puis les journaux de `~/.cache/wsl-desktop/full/` : donne-les à l'IA |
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
