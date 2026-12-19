# Architecture de Karaka

Karaka est un roguelike deckbuilder au tour par tour. Chaque attaque est une phrase faite de jetons (cartes et mots-clés), validée par une grammaire formelle puis exécutée par un interpréteur. Une phrase invalide échoue et le joueur perd son tour.

Ce fichier décrit l'état actuel du code (v0.3, nom de projet encore « Syntax POC » dans `project.godot`). Il sert de contexte à tout agent (Claude, Gemini) ou humain qui travaille sur le dépôt. Si tu modifies l'architecture, mets ce fichier à jour dans le même commit.

## Stack

- **Moteur :** Godot 4.6.2, version standard (pas .NET, qui ne peut pas exporter vers le web).
- **Langage :** GDScript avec types statiques (`var x: int`, `-> void`). Pas de C#.
- **Rendu :** GL Compatibility (requis pour le web et les appareils mobiles modestes).
- **Résolution de base :** 1280×720, `stretch/mode = canvas_items`, `aspect = expand`.
- **Plateformes visées :** web (itch.io) pour les tests, puis Steam (Windows, Linux, Steam Deck), puis mobile (Android, iOS), puis peut-être Switch. Jeu payant en achat unique, sans microtransactions.

## Lancer et tester

```
# Ouvrir le jeu : importer project.godot dans Godot 4.6.2, puis F5.

# Tests de logique + simulation d'équilibrage par le bot (headless) :
godot --headless --path . --script res://tests/run_tests.gd -- --runs=120

# Même chose avec un bot naïf (une seule instruction simple par tour) :
godot --headless --path . --script res://tests/run_tests.gd -- --runs=120 --simple
```

Le script de tests doit finir sans échec avant tout commit. Il affiche aussi le taux de victoire du bot, le combat où il meurt, et des statistiques (longueur des phrases, catégories utilisées, TIMEOUT, OVERFLOW, plus gros coup).

Le script quitte avec le code 1 si un test échoue, ou si une erreur d'exécution interrompt directement `_init()` (garde-fou `_process` : sans lui, Godot ne s'arrêterait pas). Ce garde-fou ne couvre pas une erreur d'exécution dans une fonction appelée par les tests : elle n'interrompt pas `_init()` et le code de sortie peut rester à 0. En local, il faut donc lire la sortie et chercher `SCRIPT ERROR`. L'intégration continue (`.github/workflows/tests.yml`) lance les mêmes tests avec `--runs=30` sur chaque push et chaque pull request, avec Godot 4.6.2 Linux (somme SHA-512 vérifiée) et un `--import` préalable ; elle échoue aussi si le journal contient `SCRIPT ERROR`, ce qui rattrape ces erreurs dans les fonctions appelées.

Repères d'équilibrage actuels : le bot complet gagne environ 69 % des runs, le bot `--simple` 0 %, et le plus gros coup observé est de 220 dégâts.

## Arborescence

```
project.godot              Configuration Godot (autoloads, fenêtre, rendu)
export_presets.cfg         Préréglage « Web » (sans threads, exclut tests/ et scripts/debug/)
scenes/main.tscn           Scène unique : un Control qui porte scripts/ui/main.gd
scripts/
  autoload/
    event_bus.gd           Signaux globaux (combat_started, reward_offered, ide_requested, run_ended)
    game_state.gd          Enchaînement d'une run : tutoriel, combats, récompenses, écran IDE
  core/                    Logique de jeu pure, AUCUNE dépendance à l'interface
    token_def.gd           Resource TokenDef : un jeton (carte ou mot-clé)
    grammar_rule.gd        Resource GrammarRule : une règle lhs := rhs + sa sémantique
    syntax_parser.gd       Parseur descendant récursif avec retour arrière
    interpreter.gd         Exécute l'arbre syntaxique, calcule la complexité
    execution_context.gd   Multiplicateur et conditions en cours pendant l'exécution
    combat.gd              Un combat : main, pioche, ligne, cible, registres, tours, ennemis
    enemy.gd               Un ennemi : PV, bouclier, brûlure, intentions, contrainte
    run_state.gd           Ce qui survit entre les combats (PV, deck, déblocages, reliques, fonctions)
  data/
    content.gd             TOUT le contenu et les constantes d'équilibrage
  ui/
    main.gd                Interface terminal, entièrement construite en code
    sfx_player.gd          Joue res://sfx/<nom>.wav s'il existe
  debug/
    capture.gd             Parcours automatisé avec captures d'écran (exclu de l'export)
shaders/crt.gdshader       Effet écran cathodique (lignes de balayage, vignette, scintillement)
sfx/*.wav                  Effets sonores faits uniquement de bruit
fonts/DejaVuSansMono.ttf   Police intégrée (licence libre, voir LICENSE-DejaVu.txt)
tests/
  run_tests.gd             89 tests + lancement du bot
  bot.gd                   Bot guidé par la grammaire, pour l'équilibrage
```

## Flux général

```
main.gd (UI)
   │  appelle
   ▼
GameState (autoload) ──crée──► Combat ──utilise──► SyntaxParser ──produit──► arbre (AST)
   │                              │                                           │
   │ émet via EventBus            │ émet des signaux                          ▼
   ▼                              │ (changed, log_line, player_hit...)    Interpreter
main.gd écoute                    ▼                                           │
                             main.gd se rafraîchit                appelle apply_action,
                                                                  read/write_register... sur Combat
```

1. `GameState.new_run()` crée un `RunState` (PV 50, deck de départ, aucun déblocage).
2. `GameState` crée un `Combat` pour chaque rencontre de `Content.ENCOUNTERS` et l'annonce par `EventBus.combat_started`.
3. Le joueur place des jetons sur la ligne. `main.gd` appelle `Combat.place_from_hand`, `place_keyword`, `unplace`, etc.
4. Sur Entrée, `Combat.play_line()` joue la phrase seule :
   - valide la ligne avec `SyntaxParser` (grammaire courante de la run);
   - si invalide : la ligne est défaussée et le tour est perdu (sauf relique `try_catch`);
   - sinon : calcule la complexité, consomme les cartes, lance `Interpreter.run(ast, multiplicateur)`;
   - si le tour se termine, `resolving` passe à vrai : la résolution du tour commence.
5. La résolution est une suite d'étapes (`Combat.Step`), jouées une à une par `next_step()` :
   - `END_OF_PLAYER_TURN` : relique `garbage_collector`, puis brûlure des ennemis;
   - `ENEMY` (une étape par ennemi vivant, clé `index`) : l'ennemi remet son bouclier à 0 et joue son intention. Les ennemis créés pendant ce tour (fork) n'agissent qu'au tour suivant;
   - `NEW_TURN` : `_start_player_turn()` (bouclier du joueur remis à 0, main complétée), `resolving` repasse à faux.

   `upcoming_step()` annonce l'étape suivante sans la jouer (pour mettre l'ennemi en évidence avant qu'il agisse). `finish_turn()` joue toutes les étapes restantes sans attendre, et `execute()` = `play_line()` + `finish_turn()` : c'est le chemin synchrone des tests, du bot et de l'aperçu. Pendant la résolution, toutes les actions du joueur (`place_from_hand`, `place_keyword`, `unplace`, `clear_line`, `discard_from_hand`, `select_target`, `execute`) sont refusées. `changed` est émis quand la résolution commence (phrase jouée, ligne vide ou échec), puis une seule fois par étape jouée (jamais hors résolution); si le combat se termine, `resolving` est déjà faux au moment de cette émission.
6. À la fin du combat, `GameState` propose un déblocage de langage et une relique, soigne de 10 PV, puis ouvre l'écran IDE si `def` est débloqué.

Règle importante : `scripts/core/` ne doit jamais référencer de nœud d'interface. L'interface lit l'état et écoute les signaux. C'est ce qui permet au bot et aux tests de jouer des combats entiers en headless, et ce qui rendra possible une interface mobile différente.

## La grammaire

### Terminaux (catégories de jetons)

| Catégorie | Exemples | Source |
|---|---|---|
| `ACTION` | `frapper()`, `bruler()`, `proteger()`, `reparer()` | cartes |
| `CIBLE` | `ennemi`, `moi` (mots-clés), `ennemis` (carte) | les deux |
| `MODIF` | `@puissant` (x2), `@surcharge` (x3, coûte 3 PV) | cartes |
| `COND` | `pv<50%`, `cible.brule`, `cible.bouclier`, `A>0` | cartes |
| `SI`, `TANTQUE`, `FAIRE` | `si`, `tant_que`, `faire` | mots-clés |
| `BOUCLE` | `pour(2)`, `pour(3)` | cartes (relique `boucle_for`) |
| `SEP` | `;` | mot-clé |
| `STORE` | `->A`, `->B` | mots-clés |
| `REG` | `$A`, `$B` | mots-clés |
| `FUNC` | `fn1`, `fn2` (fonctions définies par le joueur) | cartes |

Les mots-clés sont illimités et toujours disponibles une fois débloqués. Les cartes viennent de la main (5 cartes, main persistante, 3 défausses par combat). Chaque jeton, carte ou mot-clé, prend une place sur la ligne (6 places de base, +1 avec `overclock`, -1 par fuite de `memory_leak`, minimum 2).

### Règles

Non-terminaux : `prog`, `stmt`, `instr`. Symbole de départ : `prog`.

| id | Règle | Sémantique | Débloquée par |
|---|---|---|---|
| `prog_stmt` | `prog := stmt` | `pass` | base |
| `stmt_instr` | `stmt := instr` | `pass` | base |
| `instr_base` | `instr := ACTION CIBLE` | `base` | base |
| `rule_modif` | `instr := MODIF instr` | `modif` | déblocage « modif » |
| `rule_cond` | `instr := SI COND instr` | `cond` (x2 si vrai, ignorée si faux) | déblocage « cond » |
| `rule_seq` | `prog := stmt SEP prog` | `seq` | déblocage « seq » |
| `rule_store` | `stmt := instr STORE` | `store` | déblocage « vars » |
| `rule_reg` | `instr := ACTION REG CIBLE` | `base_reg` | déblocage « vars » |
| `rule_call` | `instr := FUNC` | `call` | déblocage « def » |
| `rule_for` | `instr := BOUCLE instr` | `loop` | relique `boucle_for` |
| `rule_while` | `instr := TANTQUE COND instr` | `while` | relique `boucle_while` |
| `rule_dowhile` | `instr := FAIRE instr TANTQUE COND` | `dowhile` | relique `boucle_do_while` |
| `rule_dangling` | `instr := ACTION` | `dangling` (cible au hasard, +50 %) | relique `dangling_pointer` |

Contrainte du parseur : une règle doit commencer par un terminal ou être récursive à droite (`instr := MODIF instr`). Jamais de récursivité à gauche (`instr := instr MODIF`), le parseur bouclerait. En cas d'erreur, le message est basé sur la position la plus loin atteinte et le symbole attendu à cet endroit.

## Modèle d'exécution

- **Arbre syntaxique.** Un nœud est un `Dictionary` : `{"kind": "node", "rule": GrammarRule, "children": [...]}` ou `{"kind": "token", "token": TokenDef}`.
- **Complexité.** Nombre de règles utilisées dans l'arbre, sauf les règles `pass` (le corps des fonctions appelées compte aussi). Multiplicateur = `1 + 0,25 × (complexité − 1)`, ou `+0,40` par règle avec la relique `optimiseur`.
- **ExecutionContext.** Porte le multiplicateur et la pile de conditions. `modif` et `cond` le clonent avant de descendre dans l'arbre.
- **Registres A et B.** Entiers sur 8 bits. `->A` écrit le total réellement produit par l'instruction (dégâts infligés après bouclier, bouclier gagné, PV soignés). `$A` lit la valeur, la passe comme valeur de base de l'action, puis vide le registre. Au-delà de 255 : OVERFLOW, modulo 256. Remis à 0 au début de chaque combat, sauf avec `cache_l1`.
- **Boucles.** `pour(n)` répète n fois. `tant_que` et `faire ... tant_que` s'arrêtent dès que la condition est fausse. Après 5 itérations avec une condition encore vraie : TIMEOUT, 6 dégâts au joueur.
- **Fonctions (`def`).** Définies dans l'écran IDE entre deux combats : 2 maximum, corps de 5 jetons maximum qui doit former une `instr` valide (donc sans `;` ni `->A`), au moins une carte du deck, pas d'appel de fonction dans une fonction (`RunState.validate_function_body`). Les cartes du corps quittent le deck. Une fonction appelée s'épuise jusqu'au combat suivant (sauf relique `pile_appels`).
- **Aperçu (relique `intellisense`).** `Combat.preview()` clone le combat (`Mode.PREVIEW`), exécute la phrase sur le clone et décrit la différence. Le clone ne doit jamais émettre d'effet visible ni toucher au vrai `RunState`.

## Contenu (`scripts/data/content.gd`)

Tout le contenu passe par des fonctions utilitaires :

- `_tok(id, label, catégorie, description, champs)` : une carte;
- `_kw(...)` : un mot-clé;
- `_rule(id, lhs, rhs, sémantique, description)` : une règle;
- dictionnaires pour les déblocages (`modif`, `cond`, `seq`, `vars`, `def`), les 11 reliques et les ennemis.

Constantes d'équilibrage : `REGISTER_MAX = 255`, `LOOP_MAX_ITERATIONS = 5`, `TIMEOUT_DAMAGE = 6`, `COMPLEXITY_STEP = 0.25`, `DISCARDS_PER_COMBAT = 3`, `MAX_FUNCTIONS = 2`, `MAX_FUNCTION_LENGTH = 5`. Rythme de l'affichage du tour (sans effet sur la logique) : `TURN_PAUSE_AFTER_LINE = 0.8`, `TURN_PAUSE_AFTER_BURN = 0.5`, `TURN_PAUSE_BEFORE_ENEMY = 0.3`, `TURN_PAUSE_AFTER_ENEMY = 0.45` (secondes).

Pour ajouter une mécanique de langage :
1. le ou les jetons dans `content.gd`;
2. la règle avec un nom de sémantique;
3. le `match` de cette sémantique dans `Interpreter._exec`;
4. au besoin, son effet dans `Combat`;
5. des tests dans `tests/run_tests.gd`, puis une simulation du bot pour vérifier l'équilibrage.

Le bot (`tests/bot.gd`) génère ses phrases à partir des règles de la run. Une nouvelle règle est donc automatiquement jouée par le bot, sans code supplémentaire, tant qu'elle respecte la forme des règles existantes.

## Interface (`scripts/ui/main.gd`)

- Construite entièrement en code (pas de scènes éditées à la main), thème terminal vert sur noir défini par des constantes en tête de fichier.
- Colonne de gauche : grammaire active, reliques, légende des couleurs par catégorie, aide.
- En-tête : PV, bouclier, tour, défausses restantes, registres.
- Centre : ennemis cliquables (intention et cible sélectionnée), journal, ligne de commande, mots-clés, main.
- Contrôles clavier : `1` à `9` (main), `Maj` + chiffre (défausser), `Q` à `P` (mots-clés), `Tab` (cible), `Retour arrière`, `Échap`, `Entrée`.
- Effets : tremblement, flash, glitch, textes flottants, shader CRT.
- Résolution du tour (`_on_execute`, qu'on peut attendre avec `await`) : `play_line()`, rafraîchissement de l'en-tête (le bouclier gagné est visible), pause, puis chaque étape avec `next_step()` et un `await` par étape. L'ennemi qui agit est encadré dans la couleur réservée `EXEC_COL`, son intention est précédée du badge inversé `>> exécute` (le repère `< cible` reste affiché), et il est nommé dans la ligne d'état (`fin du tour joueur...` puis `tour ennemi : X.exe s'exécute...`). L'en-tête porte un badge de phase (`[TOUR JOUEUR]`, `FIN DU TOUR`, `TOUR ENNEMI`). Les entrées sont ignorées tant que `_input_locked()` est vrai : boutons désactivés (style `disabled` lisible), main et mots-clés atténués, titre de la main marqué « verrouillé ». Les durées sont les constantes `TURN_PAUSE_*` de `content.gd`.
- Changement de combat : `_on_combat_started()` remet `_resolving_ui` et `_acting_enemy` à zéro et vide `fx_layer` (`_clear_fx()`, appelé aussi à chaque écran superposé). Après chaque `await`, `_on_execute()` s'arrête sans toucher à l'état de l'interface si `combat` a changé.

## Règles du projet (à respecter par tous les agents)

1. **Aucune musique, aucun son mélodique.** Uniquement des effets sonores faits de bruit (clics, souffle, statique). Ne jamais ajouter de piste musicale, de jingle ni de note tonale.
2. **Direction artistique code / ordinateur.** Terminal, IDE, processus, mémoire. Pas de magie, de runes ni de fantasy.
3. **Textes du jeu en français** (l'anglais viendra par une localisation, plus tard). Identifiants du code en anglais ; commentaires en français.
4. **`scripts/core/` reste indépendant de l'interface.**
5. **Tout le contenu et l'équilibrage passent par `content.gd`.** Pas de nombres magiques ailleurs.
6. **Pas de récursivité à gauche dans la grammaire.**
7. **Les tests passent avant chaque commit.** Toute nouvelle mécanique vient avec ses tests.
8. **Aucune dépendance externe** (pas de plugin, pas d'addon) sans accord d'Adam. Les ressources ajoutées doivent avoir une licence compatible avec une vente commerciale, et la licence est ajoutée au dépôt.
9. **Penser mobile.** Toute nouvelle interaction doit avoir un équivalent tactile (pas de survol obligatoire, pas de clic droit obligatoire à terme).

## Problèmes connus

Voir `TODO_PIPELINE.md` pour le détail et l'état de chaque tâche. En résumé :

- `->A` et `;` augmentent la complexité sans coûter de carte.
- Les fonctions combinées aux boucles produisent des coups démesurés.
- Le projet s'appelle encore « Syntax POC ».
