# T-003 : équilibrage

**Verdict : identique.** Le bot donne exactement les mêmes statistiques sur `main` et sur `tache/T-003-tour-deux-phases` (mêmes graines, 120 et 300 parties, bot complet et `--simple`). Aucun changement d'équilibre.

## Méthode
Copies temporaires (`git archive`) de `main` et de la branche, import Godot, puis `run_tests.gd -- --runs=N [--simple]`. Aucun fichier suivi modifié.

## Diff de `scripts/data/content.gd`
Seul ajout : quatre constantes d'affichage `TURN_PAUSE_AFTER_LINE` (0.8), `TURN_PAUSE_AFTER_BURN` (0.5), `TURN_PAUSE_BEFORE_ENEMY` (0.3), `TURN_PAUSE_AFTER_ENEMY` (0.45). Aucune valeur existante modifiée.

## Chiffres (main = branche, ligne par ligne)
| Mesure | 120 complet | 300 complet | 120 simple | 300 simple |
|---|---|---|---|---|
| Victoires | 83/120 (69 %) | 219/300 (73 %) | 0/120 | 0/300 |
| Combats atteints | [120,120,111,97,94] | [300,300,287,243,239] | [120,120,40,8,7] | [300,300,100,29,18] |
| Timeouts | 85 | 225 | 0 | 0 |
| Overflows | 9 | 22 | 0 | 0 |
| Appels de fonction | 173 | 527 | 53 | 173 |
| Complexité max | 10 | 10 | 4 | 4 |
| Plus gros coup | 220 | 220 | 81 | 81 |
| Ligne détaillée full/len/lines/use_* | identique | identique | identique | identique |

Avant = après dans chaque case (comparaison faite sur les 8 sorties complètes). Tests : main 55 réussis, branche 73 réussis (les 18 en plus sont les tests T-003), 0 échec des deux côtés.

## Problèmes
Aucun lié à T-003. Remarque hors tâche : le bot complet fait 69 % sur 120 parties et 73 % sur 300, dans la cible 60-75 %. Le bot simple reste à 0 %, écart déjà connu.
