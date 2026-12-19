# TODO du pipeline

Liste des tâches que les agents (Claude, Gemini) prennent en charge, et les règles pour le faire. Lire `ARCHITECTURE.md` avant de commencer une tâche.

## Fonctionnement

### Rôles

L'équipe complète (orchestrateur, implémenteur, QA, équilibrage, joueur noob, relecteur, esthétique, analyste), le modèle de chacun et le cycle d'une tâche sont décrits dans `CLAUDE.md`. Adam fait les demandes, tranche les tâches « décision requise », fait la revue finale et merge sur `main`.

### Statuts

`à faire` → `en cours` → `en revue` → `fait`

- `bloqué` : la tâche attend une autre tâche ou une information. Écrire pourquoi dans la tâche.
- `décision requise` : un choix de design appartient à Adam. Aucun agent ne commence ces tâches. Un agent peut seulement ajouter des options et leurs conséquences dans la section « Notes ».
- `idée` : pas encore assez définie pour être faite.

### Règles

1. Prendre la tâche `à faire` de priorité la plus haute (P1 avant P2) dont toutes les dépendances sont `fait`.
2. Avant de coder, passer la tâche à `en cours` et inscrire l'agent dans « Assignée à ».
3. Une tâche = une branche `tache/T-XXX-nom-court` = une pull request vers `main`. Jamais de commit direct sur `main`, jamais de merge par un agent.
4. Les tests passent avant d'ouvrir la PR : `godot --headless --path . --script res://tests/run_tests.gd -- --runs=120`. Copier le résumé (réussis, échoués, taux de victoire du bot) dans la description de la PR.
5. Si la tâche change l'architecture, mettre à jour `ARCHITECTURE.md` dans la même PR.
6. Ne rien faire hors du périmètre de la tâche. Un problème découvert en chemin devient une nouvelle tâche en bas de la liste, avec le statut `à faire` ou `idée`.
7. Si un critère d'acceptation est impossible ou ambigu, passer la tâche à `bloqué` et expliquer, plutôt que d'improviser.
8. Une fois la PR mergée par Adam, déplacer la tâche dans « Terminé » avec la date (format AAAA/MM/JJ) et le numéro de PR.

### Modèle de tâche

```
### T-XXX · Titre court
- Statut : à faire
- Priorité : P1 | P2 | P3
- Assignée à : -
- Dépend de : -
- Fichiers probables : ...

Contexte : pourquoi cette tâche existe.

À faire :
- ...

Critères d'acceptation :
- [ ] ...
- [ ] Les tests passent et le résumé est dans la PR.
```

## Tâches

### T-001 · Intégration continue des tests

- Statut : en cours
- Priorité : P1
- Assignée à : implementeur
- Dépend de : -
- Fichiers probables : `.github/workflows/tests.yml`

Contexte : le pipeline a besoin d'une vérification automatique et identique pour tous les agents. Sans ça, chaque agent lance les tests à sa façon (ou pas du tout).

À faire :
- Workflow GitHub Actions déclenché sur chaque push et chaque pull request.
- Télécharger Godot 4.6.2 standard pour Linux depuis les releases officielles de `godotengine/godot`, et vérifier sa somme de contrôle.
- Lancer d'abord `godot --headless --path . --import` : sur un clone neuf, le dossier `.godot/` n'existe pas, et les `class_name` ne sont pas encore enregistrés.
- Lancer les tests avec `--runs=30` pour que le workflow reste rapide.

Critères d'acceptation :
- [ ] Le workflow échoue si un test échoue (le script quitte avec le code 1) et réussit sinon.
- [ ] Le résumé des tests est visible dans le journal du workflow.
- [ ] Le workflow prend moins de 5 minutes.

### T-002 · Renommer le projet en Karaka

- Statut : à faire
- Priorité : P1
- Assignée à : -
- Dépend de : -
- Fichiers probables : `project.godot`, `README.md`, `ARCHITECTURE.md`, `scripts/ui/main.gd`

Contexte : le jeu s'appelle maintenant Karaka. Le projet s'appelle encore « Syntax POC ».

À faire :
- `config/name="Karaka"` et une description à jour dans `project.godot`.
- Titre du README, titre de la fenêtre et écran de départ (menu) dans `main.gd`.
- Retirer la mention « Syntax POC » de `ARCHITECTURE.md`.

Critères d'acceptation :
- [ ] Plus aucune occurrence de l'ancien nom dans le dépôt : `git grep -i -E "syntax[ _]poc"` ne retourne rien (`main.gd` affiche aujourd'hui `SYNTAX_POC v0.3` dans le journal et le menu). Le message d'erreur `SYNTAX ERROR` reste tel quel.
- [ ] Le jeu se lance et affiche « Karaka » dans la barre de titre et le menu.
- [ ] Les tests passent.

### T-003 · Tour en deux phases visibles (bug du bouclier)

- Statut : à faire
- Priorité : P1
- Assignée à : -
- Dépend de : -
- Fichiers probables : `scripts/core/combat.gd`, `scripts/ui/main.gd`, `tests/run_tests.gd`

Contexte : le bouclier du joueur affiche toujours 0 dans l'en-tête. `Combat.execute()` enchaîne dans le même appel la phrase du joueur, la brûlure, le tour des ennemis et `_start_player_turn()`, qui remet le bouclier à 0. L'interface ne se rafraîchit qu'après. Le bouclier fonctionne (le journal affiche « bouclier absorbe X »), mais il est invisible. Plus largement, tout le tour ennemi arrive d'un seul coup et il faut lire le journal pour comprendre ce qui s'est passé.

À faire :
- Découper la fin du tour en étapes que l'interface peut jouer une à une : résultat de la phrase du joueur, brûlure, chaque ennemi séparément, début du tour suivant.
- Dans l'interface : après la phrase, rafraîchir l'en-tête (bouclier, registres), attendre environ 0,8 s, puis faire jouer les ennemis un par un avec une courte pause entre chacun.
- Garder un chemin synchrone (par exemple `Combat.finish_turn()`) pour les tests et le bot, qui doivent continuer à jouer sans attendre.
- Bloquer les entrées du joueur pendant la résolution.

Critères d'acceptation :
- [ ] Après une phrase qui donne du bouclier, l'en-tête affiche la bonne valeur, puis la voit baisser à chaque attaque absorbée.
- [ ] Les ennemis agissent un par un, avec un retour visuel sur celui qui agit.
- [ ] Les entrées sont ignorées pendant la résolution du tour.
- [ ] La logique n'a pas changé : avec la même graine (seed), le bot obtient exactement les mêmes résultats qu'avant la tâche.
- [ ] Un test vérifie que le bouclier du joueur est encore présent au moment où les ennemis attaquent.

### T-004 · Complexité gratuite avec `->A` et `;`

- Statut : décision requise
- Priorité : P2
- Assignée à : -
- Dépend de : -
- Fichiers probables : `scripts/core/interpreter.gd`, `scripts/data/content.gd`, `tests/run_tests.gd`

Contexte : la complexité compte toutes les règles utilisées. `rule_store` (`->A`) et `rule_seq` (`;`) n'utilisent que des mots-clés illimités, donc elles augmentent le multiplicateur sans coûter aucune carte. Ajouter `->A` à n'importe quelle phrase est un bonus gratuit.

Notes (options pour Adam) :
- Option A : seules les règles qui consomment au moins une carte comptent dans la complexité.
- Option B : `store` et `seq` ne comptent pas, toutes les autres oui (règle explicite dans `content.gd`, par exemple un champ `counts_for_complexity`).
- Dans les deux cas, relancer le bot et comparer le taux de victoire (environ 69 % actuellement).

Critères d'acceptation (une fois l'option choisie) :
- [ ] `frapper() ennemi ->A` a la même complexité que `frapper() ennemi`.
- [ ] Tests ajoutés pour l'option choisie.
- [ ] Résultats du bot avant et après dans la PR.

### T-005 · Fonctions combinées aux boucles trop fortes

- Statut : décision requise
- Priorité : P2
- Assignée à : -
- Dépend de : T-004
- Fichiers probables : `scripts/core/interpreter.gd`, `scripts/core/run_state.gd`, `scripts/data/content.gd`

Contexte : une fonction peut contenir une boucle, et sa complexité s'ajoute à celle de la phrase qui l'appelle. Avec une boucle autour d'un appel (ou dans le corps), les multiplicateurs s'empilent et les dégâts explosent (220 au plus gros coup observé par le bot). Adam veut que `def` et les variables soient le cœur du jeu, avec un bon équilibrage : un joueur malin doit pouvoir faire de gros combos, mais pas casser le jeu.

Notes (options pour Adam) :
- Interdire les boucles dans le corps des fonctions.
- Compter la complexité du corps une seule fois, même si la fonction est appelée dans une boucle.
- Plafonner le multiplicateur de complexité (par exemple x3).
- Faire coûter de plus en plus cher les appels répétés dans le même tour.

Critères d'acceptation (une fois l'option choisie) :
- [ ] Le plus gros coup observé par le bot est raisonnable par rapport aux PV du boss (`memory_leak`, 220 PV).
- [ ] Le bot complet garde un taux de victoire entre 60 % et 75 %.

### T-006 · Commandes compatibles avec le tactile

- Statut : à faire
- Priorité : P3
- Assignée à : -
- Dépend de : T-003
- Fichiers probables : `scripts/ui/main.gd`

Contexte : une sortie mobile est prévue. Aujourd'hui, défausser demande un clic droit ou `Maj` + chiffre, ce qui n'existe pas sur un écran tactile.

À faire :
- Ajouter une manière tactile de défausser (mode « défausser » activé par un bouton, ou appui long sur une carte).
- Vérifier que toutes les actions sont faisables avec un seul doigt, sans survol.
- Garder les raccourcis clavier existants.

Critères d'acceptation :
- [ ] Un combat complet peut se jouer à la souris, avec uniquement le clic gauche.
- [ ] Les zones cliquables font au moins 44 px de haut à la résolution de base.

### T-007 · Thème extrait dans une ressource

- Statut : à faire
- Priorité : P3
- Assignée à : -
- Dépend de : T-003
- Fichiers probables : `scripts/ui/main.gd`, nouveau `scripts/ui/skin.gd`

Contexte : préparation des skins d'IDE (T-008). Les couleurs sont aujourd'hui des constantes en tête de `main.gd`.

À faire :
- Une Resource `Skin` qui regroupe toutes les couleurs, la police et les réglages du shader CRT.
- `main.gd` lit le skin actif au lieu de ses constantes.
- Le skin par défaut reproduit exactement l'apparence actuelle.

Critères d'acceptation :
- [ ] Aucun changement visible avec le skin par défaut (captures avant et après avec `scripts/debug/capture.gd`, jointes à la PR).
- [ ] Plus aucune couleur codée en dur dans `main.gd`.

### T-008 · Skins d'IDE

- Statut : idée
- Priorité : P3
- Assignée à : -
- Dépend de : T-007

Contexte : des skins qui rappellent des environnements de développement connus (thème sombre bleuté, thème clair, etc.). Comme le jeu sera vendu, s'inspirer des ambiances sans reprendre de logos, de noms de produits ni d'éléments d'interface identifiables. Les noms des skins seront choisis par Adam. À préciser avant de commencer : liste des skins, déblocage (dès le départ ou par progression), écran de sélection.

### T-009 · Conditions choisies par le joueur

- Statut : idée
- Priorité : P3
- Assignée à : -
- Dépend de : T-005

Contexte : aujourd'hui, les conditions sont des cartes fixes (`pv<50%`, `cible.brule`, etc.). Piste à explorer plus tard : laisser le joueur composer ses propres conditions (comparaisons, registres, seuils). Demande une décision de design d'Adam avant toute implémentation.

### T-010 · Nouvelle version web pour les testeurs

- Statut : à faire
- Priorité : P3
- Assignée à : -
- Dépend de : T-002, T-003

Contexte : les testeurs jouent la version web sur itch.io, qui date de la v0.1.

À faire :
- Exporter avec le préréglage « Web » (Godot 4.6.2 standard, `--export-release "Web"`).
- Zipper le dossier d'export pour qu'Adam le téléverse sur itch.io (le téléversement reste fait par Adam).

Critères d'acceptation :
- [ ] L'export démarre dans Chrome et Firefox sans erreur dans la console.
- [ ] La police et les sons fonctionnent dans le navigateur.

### T-011 · Harnais de jeu en ligne de commande (pour le joueur noob)

- Statut : à faire
- Priorité : P1
- Assignée à : -
- Dépend de : -
- Fichiers probables : nouveau `tests/play_cli.gd`, `README.md`

Contexte : l'agent `joueur-noob` doit pouvoir jouer une vraie partie sans interface graphique et sans lire le code. Un agent lance des commandes l'une après l'autre : il ne peut pas garder un programme ouvert et lui écrire au fur et à mesure. Le harnais rejoue donc toute la partie à chaque appel.

À faire :
- `godot --headless --path . --script res://tests/play_cli.gd -- --seed=42 --moves=partie.txt` :
  - lance une run avec la graine donnée;
  - rejoue dans l'ordre les coups de `partie.txt` (un coup par ligne);
  - affiche l'état actuel en texte, puis quitte.
- Coups possibles, en mots lisibles par un joueur :
  - une phrase de jetons, par exemple `frapper() ennemi ->A`, prise dans la main et les mots-clés, puis exécutée;
  - `cible 2` (choisir l'ennemi), `defausse 3` (défausser la 3e carte de la main), `passe` (ligne vide);
  - `recompense <déblocage> <relique>`, et pour l'écran IDE : `fonction <jetons>` puis `ide fin`.
- L'état affiché contient tout ce qu'un joueur voit à l'écran : PV, bouclier, registres, tour, défausses, ennemis (PV, bouclier, brûlure, intention, contrainte), main, mots-clés disponibles, grammaire active, reliques, journal du dernier tour, et l'aperçu `intellisense` si la relique est active.
- Un coup invalide (jeton absent de la main, phrase refusée) est traité comme dans le jeu, avec le même message d'erreur.
- Écran de récompense et écran IDE : afficher les choix possibles.

Critères d'acceptation :
- [ ] Rejouer le même fichier avec la même graine donne exactement la même sortie.
- [ ] Une partie complète (tutoriel exclu) peut être jouée de bout en bout avec ce harnais.
- [ ] Le harnais n'utilise que l'API publique de `Combat`, `RunState` et `GameState` : aucune règle du jeu dupliquée.
- [ ] Le README explique en quelques lignes comment l'utiliser, sans parler du code.

### T-013 · Faire échouer `run_tests.gd` sur erreur d'exécution dans une sous-fonction

- Statut : à faire
- Priorité : P3
- Assignée à : -
- Dépend de : -
- Fichiers probables : `tests/run_tests.gd`, `ARCHITECTURE.md`

Contexte : une erreur d'exécution dans une fonction de test appelée par `_init()` (par exemple `_test_parser()`) interrompt seulement cette fonction et rend la main à `_init()`. Le garde-fou `_process` ne se déclenche donc pas et `tests/run_tests.gd` peut quitter avec le code `0` en local (prouvé par QA sur T-001 : 39 réussis, `SCRIPT ERROR`, code `0`). En CI, le problème est déjà rattrapé par la recherche de `SCRIPT ERROR`, mais un agent en local qui ne lit que le code de sortie risque de manquer l'échec.

À faire :
- Garantir que `tests/run_tests.gd` quitte avec le code `1` si une suite de tests (`_test_parser`, `_test_execution`, `_test_v02`, `_test_v03`, ou `Bot.simulate` quand `--runs > 0`) est interrompue avant sa fin normale (par exemple via des drapeaux de complétion ou un compteur de suites terminées, sans fragiliser l'ajout de nouveaux `check()`).
- Mettre à jour `ARCHITECTURE.md` si la description du garde-fou change.

Critères d'acceptation :
- [ ] Injecter temporairement une erreur d'exécution dans `_test_parser()` fait quitter `run_tests.gd` avec le code `1`.
- [ ] Injecter temporairement une erreur d'exécution dans `_init()` continue de faire quitter avec le code `1`.
- [ ] Les tests normaux (`--runs=120`) réussissent avec le code `0`.

### T-014 · Détecter les erreurs `push_error()` (`ERROR:`) dans la CI

- Statut : à faire
- Priorité : P3
- Assignée à : -
- Dépend de : T-001
- Fichiers probables : `.github/workflows/tests.yml`

Contexte : le workflow actuel vérifie seulement `SCRIPT ERROR` dans `tests.log`. Or `push_error()` (utilisé par exemple dans `scripts/core/interpreter.gd:96` et `scripts/data/content.gd:261`) écrit des lignes `ERROR:` dans Godot 4 sans forcément déclencher un `FAIL` ni un code de sortie `1`. Il faut d'abord observer un premier run réel sur GitHub Actions pour s'assurer que Godot headless sous Linux n'émet aucun `ERROR:` bénin.

À faire :
- Vérifier le journal d'un premier run GitHub Actions réussi de T-001.
- Si aucun `ERROR:` bénin n'apparaît, remplacer `grep -q "SCRIPT ERROR" tests.log` par `grep -qE "^(SCRIPT |USER )?ERROR:" tests.log` (ancré en début de ligne pour éviter les faux positifs sur `SYNTAX ERROR` et `LINT ERROR` émis pendant le jeu), et aligner l'étape « Résumé ».

Critères d'acceptation :
- [ ] Une exécution normale de la CI réussit sans faux positif sur `SYNTAX ERROR` ou `LINT ERROR`.
- [ ] Un appel à `push_error()` pendant les tests fait échouer la CI et apparaît dans `$GITHUB_STEP_SUMMARY`.

## Terminé

### T-012 · Installation du pipeline sur le poste d'Adam

- Statut : fait (2026/12/19, sans PR : installation locale)
- Priorité : P1
- Assignée à : Adam
- Dépend de : -

Contexte : le pipeline suppose plusieurs outils installés et connectés sur la machine où il tourne.

À faire :
- Lancer `powershell -ExecutionPolicy Bypass -File outils\installer-pipeline.ps1` depuis la racine du dépôt. Le script installe Claude Code, Antigravity CLI, GitHub CLI et Godot 4.6.2, et crée la commande `godot` (pour PowerShell et pour Git Bash). Il peut être relancé sans risque.
- Claude Code installé et connecté, lancé à la racine du dépôt.
- Antigravity CLI (`agy`) installé et connecté (compte Google, ou clé API Gemini). Vérifier qu'un appel non interactif fonctionne sous Windows : `agy -p "Dis bonjour"`. Si l'appel reste bloqué, essayer depuis WSL ou Git Bash. Sinon, l'orchestrateur remplace les rôles Gemini par un sous-agent Claude Sonnet (voir `CLAUDE.md`).
- Régler `agy` sur Gemini Helium avec le niveau de réflexion élevé (menu `/model`, ou le champ `model` de `~/.gemini/antigravity-cli/settings.json`). Dans ses permissions, autoriser l'écriture seulement dans `rapports/` (et `TODO_PIPELINE.md` pour l'analyste).
- Vérifier que Helium lit les images dans `agy` : prendre une capture avec `capture.gd`, puis `agy -p "Décris cette capture d'écran : @<chemin du PNG>"`. Si ça ne marche pas, l'agent esthétique passe sur un sous-agent Claude Sonnet (mettre `CLAUDE.md` à jour).
- Godot 4.6.2 accessible par la commande `godot` dans le terminal (ou adapter les commandes de `AGENTS.md`).
- `gh` (GitHub CLI) installé et connecté, pour que l'orchestrateur puisse ouvrir les PR.

Critères d'acceptation :
- [ ] `claude`, `agy -p`, `godot --version` et `gh auth status` fonctionnent dans le même terminal.
- [ ] `agy` utilise Gemini Helium en réflexion élevée, et lit les images.
