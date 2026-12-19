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

Ordre de passage (décidé par Adam le 2026/12/19, `demandes/20261219-retours-playtest.md`), prioritaire sur la règle 1 tant qu'il est à jour : T-001 (en revue), T-003 (en revue), T-015, T-022, T-016, T-017, T-011, T-018, T-020, T-002, puis le reste par priorité.

### T-001 · Intégration continue des tests

- Statut : en revue (PR #2)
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

- Statut : en revue (PR #3)
- Priorité : P1
- Assignée à : implementeur
- Dépend de : -
- Fichiers probables : `scripts/core/combat.gd`, `scripts/ui/main.gd`, `tests/run_tests.gd`
- Demande : `demandes/20261219-retours-playtest.md` (point 1). Adam l'a mise en tête des priorités, à faire avec T-015 (dégâts trop rapides). Décision d'Adam : le bouclier du joueur se remet à 0 au début de son tour, comme maintenant.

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

### T-015 · Dégâts et PV qui descendent lentement

- Statut : à faire
- Priorité : P1
- Assignée à : -
- Dépend de : T-003
- Fichiers probables : `scripts/ui/main.gd`
- Demande : `demandes/20261219-retours-playtest.md` (point 6)

Contexte : quand le joueur inflige ou subit des dégâts, l'animation est trop rapide : on n'a pas le temps de voir les PV du joueur ou de l'ennemi descendre. Cette tâche touche l'affichage du tour, comme T-003 : elle se fait juste après, sur la même base.

À faire :
- Faire descendre les PV affichés (barre et nombre) progressivement jusqu'à la nouvelle valeur, au lieu de sauter directement. Viser une durée d'environ 0,4 à 0,6 s par coup ; la valeur exacte est un réglage regroupé en un seul endroit.
- Laisser le nombre de dégâts flottant visible assez longtemps pour être lu.
- Pendant la résolution du tour (T-003), attendre la fin de l'animation d'un coup avant de jouer le suivant.
- Montrer aussi l'absorption par le bouclier (bouclier qui baisse avant les PV).
- Aucun changement de logique : seul l'affichage est concerné.

Critères d'acceptation :
- [ ] Sur une capture vidéo ou une suite de captures, la barre de PV passe par des valeurs intermédiaires après un coup.
- [ ] Les coups d'un même tour ne se chevauchent pas : chaque baisse de PV est visible séparément.
- [ ] Avec la même graine, le bot obtient exactement les mêmes résultats qu'avant la tâche.
- [ ] Les tests passent et le résumé est dans la PR.

Notes (synthèse T-003) : `_refresh_enemies()` détruit et recrée les panneaux ennemis à chaque `changed`, ce qui coupe les tweens : à revoir pour animer. `_clear_overlay()` vide `fx_layer` à l'ouverture de tout écran superposé, y compris l'IDE en plein combat. Les étapes de résolution sont dans `Combat` (`play_line`, `next_step`, `finish_turn`) et la boucle d'affichage dans `main._on_execute()`.

### T-016 · Ne jamais proposer de récompense inutilisable

- Statut : à faire
- Priorité : P1
- Assignée à : -
- Dépend de : -
- Fichiers probables : `scripts/core/run_state.gd`, `scripts/core/game_state.gd` (ou l'endroit qui tire les récompenses), `scripts/data/content.gd`, `tests/run_tests.gd`
- Demande : `demandes/20261219-retours-playtest.md` (point 2)

Contexte : l'écran de récompense peut proposer un déblocage ou une relique dont le joueur ne peut pas se servir. Règle d'Adam : une récompense n'est jamais proposée si rien dans la run ne permet de s'en servir, et une carte n'est jamais ajoutée au deck si elle n'est pas jouable. Exemples connus :
- le déblocage `vars` ajoute la carte condition `c_reg_a` (`A>0`), injouable sans règle qui accepte une `COND` ;
- la relique `cache_l1` n'a aucun effet sans `vars` ;
- la relique `pile_appels` n'a aucun effet sans `def`.

Décision d'Adam (2026/12/19) pour `vars` : le déblocage « Variables » n'est proposé que si le joueur peut déjà jouer une condition, c'est-à-dire s'il a une règle qui accepte une `COND` (aujourd'hui : déblocage `cond`, reliques `boucle_while` ou `boucle_do_while`).

À faire :
- Passer en revue **toutes** les récompenses (déblocages de `Content.features()` et reliques de `Content.relics()`), pas seulement les exemples, et écrire dans la PR la liste de chacune avec sa condition de disponibilité (ou « toujours utile »).
- Exprimer ces conditions comme des données dans `content.gd` (par exemple un champ `requires`), et filtrer le tirage avec. Pas de cas particuliers codés en dur ailleurs.
- Une carte n'est jouable que si une règle active accepte sa catégorie. Le test doit le vérifier de façon générale, pas carte par carte.
- S'il reste moins de récompenses utilisables que d'emplacements, en proposer moins plutôt qu'une récompense inutile.
- Mesurer le taux de victoire du bot avant et après, et le mettre dans la PR.

Critères d'acceptation :
- [ ] `vars` n'est jamais proposé tant que le joueur n'a ni `cond`, ni `boucle_while`, ni `boucle_do_while`.
- [ ] `cache_l1` n'est jamais proposée sans `vars`, et `pile_appels` jamais sans `def`.
- [ ] Un test parcourt de nombreuses runs (par exemple les parties du bot) et vérifie à chaque écran de récompense que chaque choix proposé est utilisable, et qu'après chaque choix toutes les cartes du deck sont jouables.
- [ ] La liste complète des récompenses et de leurs conditions est dans la PR.
- [ ] Taux de victoire du bot avant et après dans la PR.
- [ ] Les tests passent et le résumé est dans la PR.

### T-017 · Plein écran en option

- Statut : à faire
- Priorité : P2
- Assignée à : -
- Dépend de : -
- Fichiers probables : `scripts/ui/main.gd`, `project.godot`
- Demande : `demandes/20261219-retours-playtest.md` (point 5)

Contexte : Adam veut pouvoir jouer en plein écran. Décision d'Adam : c'est une option, le jeu démarre toujours en fenêtre.

À faire :
- Basculer entre fenêtre et plein écran avec `F11`, et avec un bouton visible dans le menu (le bouton sert aussi à la souris, et plus tard en tactile).
- Le jeu démarre en fenêtre à chaque lancement : le choix n'est pas mémorisé entre deux sessions (si Adam veut le mémoriser plus tard, ce sera une autre tâche).
- L'interface reste lisible et bien placée en plein écran, quelle que soit la résolution de l'écran (vérifier le mode d'étirement du projet).
- Version web : le bouton doit fonctionner dans le navigateur (le passage en plein écran y demande un clic de l'utilisateur).

Critères d'acceptation :
- [ ] Le jeu démarre en fenêtre.
- [ ] `F11` et le bouton du menu passent en plein écran et en reviennent.
- [ ] Captures en fenêtre et en plein écran jointes à la PR (`capture.gd` complété si besoin), sans élément coupé ni déformé.
- [ ] Les tests passent et le résumé est dans la PR.

### T-018 · Options chiffrées pour un début plus accessible

- Statut : à faire
- Priorité : P2
- Assignée à : orchestrateur (avec `equilibrage` et `joueur-noob`)
- Dépend de : T-011
- Fichiers probables : `rapports/` seulement
- Demande : `demandes/20261219-retours-playtest.md` (point 3)

Contexte : les premiers combats sont trop durs pour un joueur moyen. Objectif d'Adam : un joueur moyen passe les deux premiers combats sans jouer parfaitement, le jeu peut devenir plus exigeant ensuite, et la profondeur et les gros combos restent possibles. Adam autorise l'ajustement des chiffres, pas le changement de mécanique sans son accord. Il veut choisir entre 2 ou 3 options mesurées avant tout changement. Cette tâche prépare ces options ; elle ne change pas le jeu.

À faire :
- Mesurer l'état actuel : taux de passage du 1er et du 2e combat pour le bot complet et pour un jeu moins optimal (bot simplifié ou stratégie dégradée, décrite dans le rapport), plus quelques parties du joueur noob avec le harnais de T-011.
- Préparer 2 ou 3 options qui ne changent que des chiffres de `content.gd` (par exemple : ennemis des deux premiers combats plus faibles, plus de PV au départ, un meilleur deck de départ, une récompense plus forte après le 1er combat). Les essais se font dans une copie temporaire ou une branche jetable, jamais sur `main` ni sur une branche de tâche.
- Pour chaque option : taux de passage des combats 1 et 2 (bot complet et jeu moins optimal), taux de victoire global du bot complet, plus gros coup, et ressenti du joueur noob.
- Écrire `rapports/<AAAAMMJJ>-T-018-equilibrage.md` (mesures) et `rapports/<AAAAMMJJ>-T-018-noob.md`, puis une synthèse de l'analyste avec les options pour Adam.

Critères d'acceptation :
- [ ] 2 ou 3 options, chacune décrite par les chiffres exacts à changer.
- [ ] Pour chaque option et pour l'état actuel : les mesures listées ci-dessus.
- [ ] Le jeu n'est pas modifié par cette tâche.
- [ ] T-019 reçoit les options dans ses notes.

### T-019 · Rendre le début plus accessible (option choisie)

- Statut : décision requise
- Priorité : P2
- Assignée à : -
- Dépend de : T-018
- Fichiers probables : `scripts/data/content.gd`

Contexte : application de l'option choisie par Adam parmi celles de T-018. Seuls des chiffres changent, sauf accord explicite d'Adam.

Notes (options pour Adam) : à remplir par T-018.

Critères d'acceptation (une fois l'option choisie) :
- [ ] Les mesures du rapport T-018 pour l'option choisie sont retrouvées (à quelques points près).
- [ ] Le bot complet garde un taux de victoire dans la fourchette fixée par Adam.
- [ ] Les tests passent et le résumé est dans la PR.

### T-020 · Maquettes d'une interface à onglets

- Statut : à faire
- Priorité : P3
- Assignée à : orchestrateur (avec l'agent esthétique)
- Dépend de : -
- Fichiers probables : `rapports/` seulement (maquettes dans `rapports/maquettes/T-020/`)
- Demande : `demandes/20261219-retours-playtest.md` (point 4)

Contexte : l'écran de combat est surchargé. Adam veut explorer une organisation en onglets, comme les onglets de fichiers ou de classes d'un IDE (par exemple : combat, grammaire, deck, reliques), en s'inspirant des jeux du même genre. Pas de refonte avant qu'Adam ait vu et choisi une option. Cette tâche prépare les options ; elle ne change pas le jeu.

À faire :
- Captures de l'écran actuel (`capture.gd`, graine 42), et analyse par l'agent esthétique : qu'est-ce qui est affiché, qu'est-ce qui sert à chaque instant du tour, qu'est-ce qui pourrait être rangé.
- Relever comment des jeux du même genre (deckbuilders, jeux de programmation) organisent leur écran : uniquement comme inspiration, sans reprendre d'élément identifiable.
- Proposer 2 ou 3 maquettes (schémas annotés, en image), chacune avec : ce qui est toujours visible, ce qui va dans des onglets, comment on passe d'un onglet à l'autre, les jeux dont elle s'inspire, et sa version mobile (écran vertical, zones de 44 px minimum, voir T-006).
- Synthèse de l'analyste pour Adam.

Critères d'acceptation :
- [ ] 2 ou 3 maquettes, chacune avec sa version mobile.
- [ ] Chaque maquette dit ce qui reste visible en permanence pendant un combat.
- [ ] Le jeu n'est pas modifié par cette tâche.
- [ ] T-021 reçoit les options dans ses notes.

### T-021 · Interface à onglets (maquette choisie)

- Statut : décision requise
- Priorité : P3
- Assignée à : -
- Dépend de : T-020, T-003, T-007
- Fichiers probables : `scripts/ui/main.gd`, `scripts/debug/capture.gd`

Contexte : mise en œuvre de la maquette choisie par Adam parmi celles de T-020. Probablement à découper en plusieurs tâches une fois la maquette choisie.

Notes (options pour Adam) : à remplir par T-020.

### T-022 · Identifier les ennemis homonymes (PID / indice)

- Statut : à faire
- Priorité : P2
- Décision d'Adam (2026/12/19) : tâche séparée, à faire juste après T-015.
- Assignée à : -
- Dépend de : T-003
- Fichiers probables : `scripts/core/enemy.gd`, `scripts/core/combat.gd`, `scripts/ui/main.gd`

Contexte : quand deux ennemis du même type sont présents (ex. deux `process_zombie.exe` dès le combat 1/5), les cadres, la ligne d'état et le journal affichent exactement le même nom. Sans repère textuel, on ne peut pas savoir quel processus agit ni lequel a frappé sans suivre la bordure à l'écran (problème soulevé par esthétique et noob sur T-003).

À faire :
- Attribuer un libellé court unique par ennemi dans un combat lorsqu'il y a plusieurs exemplaires (ou systématiquement), ex. `process_zombie.exe [1]` / `process_zombie.exe [2]` (ou `#01` / `#02`).
- Utiliser exactement ce même libellé dans les panneaux ennemis, la ligne d'état du tour ennemi et le journal (attaques, brûlure, fin de processus).
- Vérifier qu'aucune logique de ciblage ou de RNG ne change.

Critères d'acceptation :
- [ ] Deux ennemis du même type ont des noms distincts dans les cadres, la ligne d'état et le journal.
- [ ] L'accessibilité hors couleur est respectée : on identifie le processus actif par le texte seul.
- [ ] Les tests passent et le résumé est dans la PR (statistiques du bot inchangées).

### T-023 · Expliquer le vocabulaire technique et les abréviations de l'interface

- Statut : à faire
- Priorité : P2
- Assignée à : -
- Dépend de : -
- Fichiers probables : `scripts/ui/main.gd`, `scripts/data/content.gd`, `scripts/core/enemy.gd`

Contexte : sur les captures de T-003, le joueur noob ne comprend pas plusieurs abréviations et libellés techniques : `gc 3`, `A=0 B=0`, `try_catch` (sans rappel de son effet), `->A`, `$A $B`, `position 1` dans l'erreur syntaxique, et l'intention `attaque 4 +` de `firewall.exe` qui se termine par un `+` sans préciser le bouclier.

À faire :
- Clarifier ou accompagner d'une courte aide/infobulle (compatible tactile, sans survol obligatoire — règle 9) les compteurs et abréviations (`gc`, `A=0 B=0`, `try_catch`, `->A`, `$A`, `$B`, `complexité`).
- Compléter le texte d'intention `attack_defend` pour ne plus afficher un `+` coupé (`attaque 4 +`).
- Rendre le message d'erreur `position N` plus parlant pour un débutant (en restant dans la direction artistique terminal/code).

Critères d'acceptation :
- [ ] Aucune abréviation de l'en-tête (`gc`, `A=0 B=0`, `try_catch`) n'est laissée sans explication accessible au clic/tactile (ou libellé plus clair).
- [ ] L'intention `attack_defend` affiche l'action complète (attaque et bouclier).
- [ ] Les textes restent en français et dans le thème terminal/code.
- [ ] Les tests passent et le résumé est dans la PR.

### T-024 · Clarifier les écrans de récompense et l'IDE (`def f1()`)

- Statut : à faire
- Priorité : P2
- Assignée à : -
- Dépend de : -
- Fichiers probables : `scripts/ui/main.gd`, `scripts/data/content.gd`

Contexte : selon les captures T-003 analysées par le joueur noob, la modale `MISE À JOUR DU LANGAGE` présente des règles brutes (`prog := stmt ; prog`, `instr := si COND instr`) sans exemple concret de phrase jouable, la relique `dangling_pointer` ne précise pas clairement le risque, et la modale `IDE : def f1()` est très dense (`jetons`, `s'épuise`, `complexité de l'appel`, `@puissant x0`, `passer` peu expliqués).

À faire :
- Ajouter un exemple court de phrase jouable pour chaque déblocage dans `content.gd` et l'afficher dans `MISE À JOUR DU LANGAGE`.
- Expliciter le risque/compromis des reliques comme `dangling_pointer` dans leur description.
- Alléger et clarifier les libellés de l'écran `IDE : def f1()` (rôle du bouton `passer`, ce que signifie `x0`, ce que veut dire « s'épuise jusqu'au combat suivant », définition rapide de « jeton »).

Critères d'acceptation :
- [ ] Chaque déblocage dans l'écran de récompense montre au moins un exemple concret de phrase.
- [ ] L'écran `IDE : def f1()` explique clairement les cartes à `x0`, l'épuisement et le bouton `passer`.
- [ ] Les tests passent et le résumé est dans la PR.

### T-025 · Relever le contraste de la couleur `DIM`

- Statut : à faire
- Priorité : P3
- Assignée à : -
- Dépend de : T-007
- Fichiers probables : `scripts/ui/skin.gd` (ou `scripts/ui/main.gd` si faite avant T-007)

Contexte : l'agent esthétique (T-003) a mesuré que `DIM` (`#4f7a5e`) tombe sous le seuil WCAG AA (4,5:1) sur plusieurs fonds : 3,54:1 sur l'ennemi actif (`#241808`), 3,87:1 sur `PANEL` (`#0a120d`) et 4,05:1 sur `BG` (`#070a08`).

À faire :
- Éclaircir `DIM` (proposition : `#689677`, qui donne 5,14:1 à 5,89:1) en vérifiant qu'elle reste nettement distincte de `FG` (`#b8ffcb`).
- Vérifier les captures avant/après.

Critères d'acceptation :
- [ ] Le contraste de `DIM` atteint au moins 4,5:1 sur `BG`, `PANEL` et le fond d'ennemi actif.
- [ ] Captures avant/après jointes à la PR.

### T-026 · Séparer ou vider le journal au changement de combat

- Statut : à faire
- Priorité : P3
- Assignée à : -
- Dépend de : -
- Fichiers probables : `scripts/ui/main.gd`

Contexte : visible sur les captures `04a`–`04d` et `06_phrase_complexe.png`, le journal conserve l'historique du tutoriel et des combats précédents sous `=== combat 1/5 ===`, ce qui alourdit la lecture lors d'un nouveau combat.

À faire :
- Vider le journal à chaque nouveau combat (ou séparer visuellement / conserver un historique repliable, en accord avec T-020 si la maquette change la place du journal).

Critères d'acceptation :
- [ ] Au démarrage d'un nouveau combat, les messages du combat précédent ne polluent plus la vue par défaut.
- [ ] Les tests passent et le résumé est dans la PR.

### T-027 · Tests automatisés de l'interface (verrouillage et transitions de combat)

- Statut : idée
- Priorité : P3
- Assignée à : -
- Dépend de : T-003
- Fichiers probables : `tests/`

Contexte : `run_tests.gd` ne couvre que `scripts/core/` (headless sans scène). Comme l'a montré le bug bloquant de `_resolving_ui` trouvé par relecture sur T-003, aucune vérification automatique ne couvre `_input_locked()`, le double appui sur `EXÉCUTER`, ni les transitions de combat pendant un `await` dans `main.gd`.

À préciser avant de commencer : approche légère compatible CI headless (instanciation de `scenes/main.tscn` dans un script dédié ou vérification unitaire après extraction de la logique d'état de résolution).

Notes (synthèse T-003) : reprendre le scénario du QA (tutoriel terminé par la brûlure, puis `_input_locked() == false` et boutons actifs au combat 1/5, y compris après une défaite suivie d'une nouvelle run), et ajouter une garde `is_inside_tree()` après les `await _pause()` de `_on_execute()`.

### T-028 · Identifiants de données en français (jetons, reliques, catégories)

- Statut : décision requise
- Priorité : P3
- Assignée à : -
- Dépend de : T-003
- Fichiers probables : `scripts/data/content.gd`, `scripts/ui/main.gd`, `tests/`, `scripts/debug/capture.gd`

Contexte : décision d'Adam du 2026/12/19 (synthèse T-003) : identifiants du code en anglais, commentaires et textes du jeu en français. L'implémenteur de T-003 a vérifié sur `main` : aucune fonction, variable ou constante n'est en français. Il ne reste que des identifiants de **données** :
- identifiants de jetons (`&"frapper"`, `&"bruler"`, `&"proteger"`, `&"reparer"`, `&"ennemis"`, `&"puissant"`, `&"surcharge"`, `&"c_pv_bas"`, `&"c_brule"`, `&"c_bouclier"`, `&"pour2"`, `&"pour3"`, `&"ennemi"`, `&"moi"`, `&"tant_que"`, `&"si"`, `&"faire"`, `&"pv"`), utilisés aussi dans les tests, le bot, `capture.gd` et `TUTORIAL_DECK` ;
- identifiants de reliques (`boucle_for`, `boucle_while`, `boucle_do_while`, `pile_appels`, `optimiseur`) ;
- catégories de grammaire (`CIBLE`, `SI`, `TANTQUE`, `FAIRE`, `BOUCLE`), utilisées aussi dans `CAT_COLORS`.

Notes (options pour Adam) :
- Option A : on les laisse en français. Ce sont des données proches des textes affichés (souvent égales au libellé), pas des noms de code. Aucun travail.
- Option B : on les renomme en anglais (`strike`, `burn`…), les libellés affichés restent en français. Gros renommage de chaînes dans tout le dépôt, et futurs fichiers de sauvegarde à migrer si des sauvegardes existent d'ici là.
- Option C : seules les catégories de grammaire passent en anglais (`TARGET`, `IF`, `WHILE`…), car elles servent de constantes dans le code.

Critères d'acceptation (si B ou C) :
- [ ] Avec la même graine, le bot obtient exactement les mêmes résultats qu'avant.
- [ ] Les textes affichés au joueur ne changent pas.
- [ ] Les tests passent et le résumé est dans la PR.

### T-029 · Supprimer le `changed` en double en fin de `play_line()` et resserrer les tests

- Statut : à faire
- Priorité : P3
- Assignée à : -
- Dépend de : T-003
- Fichiers probables : `scripts/core/combat.gd`, `tests/run_tests.gd`
- Demande : relecture T-003 (2e passage), `rapports/20261219-T-003-relecture-2.md`

Contexte : quand le combat se termine pendant `play_line()` (victoire directe, ou mort par `@surcharge`, `TIMEOUT`, `frapper moi`), `_check_victory()` et `_damage_player()` émettent déjà `changed` avant `finished`. `play_line()` l'émet une seconde fois (`combat.gd:264-266`), ce qui reconstruit l'interface pour rien. Sans effet sur le résultat du jeu.

À faire :
- Supprimer le `changed.emit()` redondant dans la branche `if over or _check_victory():` de `play_line()`.
- Resserrer les assertions de `tests/run_tests.gd` : `seen == [true]` sur échec sans `try_catch`, `seen == [false]` sur victoire par brûlure (`END_OF_PLAYER_TURN`) et sur victoire directe pendant `play_line()`.

Critères d'acceptation :
- [ ] Un test vérifie qu'un seul `changed` est émis quand le combat se termine pendant `play_line()`, et il échoue si on remet le doublon.
- [ ] Avec la même graine, le bot obtient exactement les mêmes résultats qu'avant la tâche.
- [ ] Les tests passent et le résumé est dans la PR.

### T-030 · Rendre lisibles la main et les mots-clés pendant le tour ennemi

- Statut : à faire
- Priorité : P3
- Assignée à : -
- Dépend de : T-003
- Fichiers probables : `scripts/ui/main.gd`
- Demande : esthétique T-003 (2e passage), `rapports/20261219-T-003-esthetique-2.md`

Contexte : pendant la résolution du tour, la main et les mots-clés cumulent deux assombrissements (`darkened(0.55)` du style désactivé de `_token_button()` et `LOCKED_ALPHA = 0.35`). Contraste effectif mesuré : 1,37:1 (`ACTION`) et 1,29:1 (`CIBLE`), plus bas que les boutons `effacer` et `EXÉCUTER` (3,55:1). Le joueur voit que la main est verrouillée mais ne peut pas lire ses cartes pour préparer son prochain coup. Par ailleurs le titre `// MOTS-CLÉS  (toujours disponibles)` reste affiché alors que les mots-clés sont verrouillés.

À faire :
- Ne plus cumuler les deux assombrissements : relever `LOCKED_ALPHA` (0,70 à 0,75) ou ne pas assombrir le texte quand l'opacité est déjà réduite. Viser un contraste d'environ 3,0 à 3,5:1 pendant le verrouillage, tout en gardant la main nettement « éteinte ».
- Garder une référence au titre des mots-clés et le faire basculer en `// MOTS-CLÉS  [verrouillé]` pendant `_input_locked()`.
- Vérifier avec des ennemis brûlés que `EXEC_COL` (`#ffe066`) ne se confond pas avec `FUNC` (`#ffd75e`) et `SEP` (`#f2f26b`) ; sinon éclaircir `EXEC_COL` (par exemple `#fff0a8`).

Critères d'acceptation :
- [ ] Sur les captures `04a` à `04c`, les cartes et mots-clés verrouillés atteignent au moins 3:1 de contraste (mesure jointe à la PR) et restent visiblement inactifs.
- [ ] Le titre des mots-clés n'affiche plus « toujours disponibles » pendant le verrouillage, et revient à la normale au tour du joueur (`04d`).
- [ ] Captures avant et après jointes à la PR.
- [ ] Les tests passent et le résumé est dans la PR.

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
