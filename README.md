# Syntax POC v0.3

Prototype Godot 4.6 (GDScript) : un roguelike où chaque attaque est une phrase faite de jetons, validée par une grammaire. Une phrase invalide échoue et le tour est perdu.

## Lancer

1. Ouvrir Godot 4.6 **standard** (pas la version .NET : elle ne peut pas exporter vers le web).
2. « Importer », choisir `project.godot`, puis F5.

## Contrôles

| Action | Souris | Clavier |
|---|---|---|
| Placer une carte de la main | clic | `1` à `9` (retaper le chiffre la retire) |
| Défausser une carte (gc) | clic droit | `Maj` + `1` à `9` |
| Placer un mot-clé | clic | `Q` `W` `E` `R` `T` `Y` `U` `I` `O` `P` |
| Choisir la cible | clic sur un ennemi | `Tab` |
| Retirer le dernier jeton | clic sur le jeton de la ligne | `Retour arrière` |
| Vider la ligne | « effacer » | `Échap` |
| Exécuter | « EXÉCUTER » | `Entrée` |

## Règles

- **Cartes et mots-clés.** Les cartes (actions, modificateurs, conditions, boucles, fonctions) sont piochées dans ton deck. Les mots-clés (`ennemi`, `moi`, `si`, `;`, `->A`, `$A`...) sont toujours disponibles et illimités.
- **Main persistante.** Les cartes non utilisées restent en main. Au début du tour, la main est complétée à 5 cartes.
- **Défausses.** 3 par combat : la carte est remplacée sur place par une nouvelle.
- **Erreur.** Une phrase invalide fait perdre le tour, et les cartes de la ligne sont défaussées.
- **Complexité.** Chaque règle de grammaire utilisée dans la phrase ajoute +0,25 au multiplicateur (x1 pour une règle, x1,5 pour trois, etc.). Le corps des fonctions compte aussi.
- **Registres.** `instr ->A` range le total de l'instruction (dégâts infligés, bouclier ou soin) dans A. `ACTION $A CIBLE` utilise la valeur de A, puis vide A. Les registres sont sur 8 bits : au-delà de 255, OVERFLOW (la valeur repart à 0, modulo 256).
- **Boucles.** `pour(n)` répète n fois. `tant_que COND instr` répète tant que la condition est vraie : si elle l'est encore après 5 tours de boucle, TIMEOUT (-6 PV). `faire instr tant_que COND` s'exécute au moins une fois.
- **Fonctions (def).** Entre les combats, l'écran IDE fusionne jusqu'à 5 jetons en une fonction. Les cartes utilisées quittent le deck. 2 fonctions maximum, et une fonction s'épuise après un appel (elle revient au combat suivant).

## Contenu

- **Tutoriel** de 4 tours (optionnel) contre `hello_world`.
- **5 combats :**
  - deux `process_zombie`;
  - `firewall` (gros bouclier, la brûlure passe à travers);
  - `lint.strict` (une contrainte par tour);
  - `fork_bomb` (crée des `child_process`);
  - `memory_leak` (boss qui réduit ta ligne).
- **5 déblocages de langage** (un au choix après chaque combat) : modificateurs, conditions, séquence, variables, fonctions.
- **11 reliques** (une au choix après chaque combat), dont `intellisense` : vérification de la phrase en direct et aperçu des effets.
- **Aucune musique.** Les sons de `sfx/` sont faits uniquement de bruit (clics, souffle, statique). On peut les remplacer en gardant les mêmes noms de fichiers.

## Organisation du code

| Fichier | Rôle |
|---|---|
| `scripts/data/content.gd` | Tout le contenu et les constantes d'équilibrage. |
| `scripts/core/syntax_parser.gd` | Le parseur : vérifie la ligne et construit l'arbre syntaxique. |
| `scripts/core/interpreter.gd` | Exécute l'arbre selon la sémantique de chaque règle, et calcule la complexité. |
| `scripts/core/combat.gd` | Main, pioche, ligne, cible, registres, aperçu, tours, ennemis. Aucune dépendance à l'interface. |
| `scripts/core/run_state.gd` | Ce qui survit entre les combats : PV, deck, déblocages, reliques, fonctions, registres. |
| `scripts/autoload/game_state.gd` | Enchaîne tutoriel, combats, récompenses et écran IDE. |
| `scripts/ui/main.gd` | L'interface terminal, construite en code. |
| `tests/run_tests.gd`, `tests/bot.gd` | Tests et bot d'équilibrage. |

### Ajouter un jeton ou une règle

- Un jeton : une ligne `_tok(...)` (carte) ou `_kw(...)` (mot-clé) dans `content.gd`.
- Une règle : une ligne `_rule(...)` avec une sémantique, puis le `match` correspondant dans `interpreter.gd`. Les règles doivent commencer par un terminal ou être récursives à droite (`instr := MODIF instr`, jamais `instr := instr MODIF` en premier).

## Tests et équilibrage

```
godot --headless --path . --script res://tests/run_tests.gd -- --runs=120
```

Le script lance 55 tests de logique, puis fait jouer des runs complètes à un bot. Le bot génère toutes les phrases que permettent la grammaire et sa main, simule chacune et garde la meilleure. Il choisit ses récompenses au hasard. Il affiche son taux de victoire et le combat où il meurt. Cible actuelle : environ 70 % pour le bot, qui joue sans jamais faire d'erreur.

## Export web (itch.io)

Le préréglage « Web » est configuré sans threads, donc pas besoin de l'option SharedArrayBuffer sur itch. La police DejaVu Sans Mono est incluse dans `fonts/` (licence libre, voir `LICENSE-DejaVu.txt`), parce qu'un navigateur n'a pas accès aux polices installées sur l'ordinateur.
