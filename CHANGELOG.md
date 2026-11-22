# Changelog

## 1.0.0 — 2026-11-22

Première version.

- **Base épurée façon macOS** : thème WhiteSur sombre, barre fine en haut, dock Plank centré avec zoom, boutons de fenêtre à gauche, arrondis et ombres (picom), fond d'écran dédié.
- **Socle** : bureau XFCE dans WSL (Ubuntu 24.04), ouvert depuis Windows via xrdp (port 3390) dans une fenêtre, sans écran de connexion.
- **Installation en une commande** (`windows/install.ps1`) : WSL, Ubuntu, systemd, bureau, icône « WSL Desktop », connexion automatique ; échelle et taille de fenêtre détectées depuis Windows.
- **Lanceur** qui garde WSL allumé pendant la session et le relâche à la fermeture.
- **Système de rices** : commande `rice` (`list`, `apply`, `reset`, `new`), modèle commenté, fichiers gérés retirés proprement au changement de rice.
- **Rice d'exemple `hacker`** : Tokyonight Green/Black, barre façon Kali, dock Plank, halo néon, prompt façon Kali, fastfetch, fonds matrix en rotation.
- **Relançable / mise à jour** : `install.ps1` détecte l'existant (distribution, installation précédente, rice actif, fenêtre, identifiants) et le conserve ; `update.ps1` fait `git pull` puis réinstalle ; `-Quick` pour tester une modif sans toucher aux paquets ; version installée tracée.
- Correctifs intégrés : écran noir lié à WSLg (session forcée en X11), services GNOME inutiles neutralisés, raccourcis en `Alt` (utilisables en mode fenêtre).
