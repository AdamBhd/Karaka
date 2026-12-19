# Rapports des agents

Chaque agent du pipeline écrit ici. L'analyste lit ces fichiers pour produire ses synthèses.

## Nom des fichiers

`<AAAAMMJJ>-<tâche>-<rôle>.md`, par exemple `20261219-T-003-qa.md`.

- Hors tâche (playtest, revue générale), remplacer la tâche par le type de session : `20261219-playtest-noob.md`.
- Rôles : `qa`, `relecture`, `esthetique`, `equilibrage`, `noob`, `synthese`.
- Si un agent repasse sur la même tâche après des corrections, ajouter `-2`, `-3` : `20261219-T-003-qa-2.md`.

Les captures d'écran vont dans `captures/<tâche>/` (ou `captures/main/` pour une revue générale).

## Format

```
# T-XXX · <rôle>

Verdict : <une ligne>

## Problèmes

### [bloquant] Titre court
Preuve : sortie de test, capture, fichier:ligne ou statistique.
Détail : ce qui se passe, et ce qui devrait se passer.

### [majeur] ...
### [mineur] ...

## Autres remarques
(facultatif)
```

Gravités : `bloquant` (empêche de livrer la tâche), `majeur` (à corriger bientôt), `mineur` (cosmétique ou confort), `suggestion` (idée, sans obligation).

Un problème sans preuve n'est pas un problème : l'analyste l'écarte.
