---
name: guide
description: Show the owner (in French) how to work efficiently on Nakaniwa with Claude Code and the Nakaniwa Project of Claude Desktop - the routine, the commands, the best practices. Use when the owner asks how to work, what to do next with the tools, or types /guide.
---

# Guide de travail Nakaniwa (à afficher tel quel, en français)

Affiche ce guide au propriétaire, puis demande-lui ce qu'il veut faire.

**Qui fait quoi**
- **Projet Nakaniwa (Claude Desktop, chat)** : réfléchir, comparer, décider, relire. Une discussion par sujet. Chaque décision se termine par un résumé à coller ici.
- **Claude Code (onglet `</>` de Claude Desktop, environnement « Cet ordinateur », dossier `naka`)** : coder, tester dans Nakaniwa, corriger, faire les commits. Une session par tâche.
- Ne pas faire modifier les fichiers par les deux en même temps.

**La séance type**
1. Ouvrir Nakaniwa (l'icône Nakaniwa du Bureau).
2. Nouvelle session Code : « Lis docs/STATE.md et fais <la tâche> ».
3. Tâche un peu grosse : **Shift+Tab → mode plan**, relire le plan, valider.
4. Répondre quand je demande un geste à la souris ou un avis sur le rendu.
5. Fin de tâche : **`/session-end`** (carnet de bord + commit), puis **nouvelle session** (ou `/clear`).
6. Publier sur GitHub : **`/publish`**.

**Commandes utiles**
- `/session-end` : clore proprement une tâche.
- `/publish` : envoyer `next` sur `main`.
- `/guide` : ce guide.
- `/compact` : résumer une session devenue longue. `/clear` : repartir de zéro.
- `/model` : un modèle plus léger pour les petites tâches (économise le forfait).
- **Échap** : m'arrêter. **Échap Échap** : revenir à un message précédent.

**Bonnes pratiques**
- Être précis : quel fichier, quel résultat attendu, comment vérifier.
- Me laisser vérifier moi-même (captures, journaux, `check.sh`) plutôt que de recopier des résultats.
- Une session courte coûte peu ; un long historique coûte à chaque message.
- Ne pas coller de gros journaux : me dire où ils sont.
- Avant une manip risquée : **`naka backup`** (`naka update` sauvegarde de lui-même ; `naka restore` pour revenir).
