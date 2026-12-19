# Karaka : règles communes à tous les agents

Ce fichier est lu automatiquement par Claude Code et par Antigravity CLI (Gemini). Il vaut pour tous les agents, quel que soit leur rôle.

## À lire avant toute action

1. `ARCHITECTURE.md` : comment le code est organisé et comment il fonctionne.
2. `TODO_PIPELINE.md` : les tâches, leurs statuts et les règles de travail.
3. Ton fichier de rôle : `.claude/agents/<rôle>.md` (agents Claude) ou `pipeline/gemini/<rôle>.md` (agents Gemini).

Le fonctionnement complet du pipeline (qui fait quoi, dans quel ordre) est dans `CLAUDE.md`.

## Le jeu en bref

Karaka est un roguelike deckbuilder au tour par tour, fait avec Godot 4.6.2 en GDScript. Chaque attaque est une phrase de jetons validée par une grammaire, puis exécutée. Une phrase invalide fait perdre le tour. Le jeu sera vendu en achat unique, d'abord sur Steam, puis sur mobile, et peut-être sur Switch.

## Règles du projet

1. **Aucune musique, aucun son mélodique.** Uniquement des effets sonores faits de bruit (clics, souffle, statique). Ne jamais proposer ni ajouter de musique, de jingle ou de note tonale, même comme suggestion d'amélioration.
2. **Direction artistique code / ordinateur.** Terminal, IDE, processus, mémoire. Pas de magie, de runes ni de fantasy.
3. **Textes du jeu en français.** Identifiants du code en anglais ; commentaires en français.
4. **`scripts/core/` ne dépend jamais de l'interface.**
5. **Tout le contenu et l'équilibrage passent par `scripts/data/content.gd`.**
6. **Pas de récursivité à gauche dans la grammaire.**
7. **Les tests passent avant toute PR :** `godot --headless --path . --script res://tests/run_tests.gd -- --runs=120`.
8. **Aucune dépendance ni ressource externe** sans accord d'Adam. Toute ressource ajoutée doit avoir une licence compatible avec une vente commerciale.
9. **Penser mobile :** toute interaction doit avoir un équivalent tactile.
10. **Pas de marques d'autrui** dans le jeu (noms, logos, interfaces reconnaissables d'autres produits).

## Git

- Jamais de commit ni de merge sur `main`. Une tâche = une branche `tache/T-XXX-nom-court` = une PR.
- Messages de commit en français, à l'impératif, préfixés par la tâche : `T-003 : découpe la fin du tour en étapes`.
- Ne jamais réécrire l'historique publié (`push --force`, `rebase` d'une branche partagée).

## Rester dans son rôle

Chaque agent fait uniquement ce que son rôle prévoit et ne modifie que les fichiers que son rôle autorise (tableau dans `CLAUDE.md`). Un problème trouvé hors de ton périmètre va dans ton rapport, pas dans le code.
