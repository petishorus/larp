# Changelog

## 1.0.0 — 2026-11-22

Première version.

- **Base** : bureau XFCE dans WSL (Ubuntu 24.04), ouvert depuis Windows via xrdp (port 3390) dans une fenêtre, sans écran de connexion.
- **Installation en une commande** (`windows/install.ps1`) : WSL, Ubuntu, systemd, bureau, icône « WSL Desktop », connexion automatique ; échelle et taille de fenêtre détectées depuis Windows.
- **Lanceur** qui garde WSL allumé pendant la session et le relâche à la fermeture.
- **Système de rices** : commande `rice` (`list`, `apply`, `reset`, `new`), modèle commenté, fichiers gérés retirés proprement au changement de rice.
- **Rice d'exemple `hacker`** : Tokyonight Green/Black, barre façon Kali, dock Plank, halo néon, prompt façon Kali, fastfetch, fonds matrix en rotation.
- Correctifs intégrés : écran noir lié à WSLg (session forcée en X11), services GNOME inutiles neutralisés, raccourcis en `Alt` (utilisables en mode fenêtre).
