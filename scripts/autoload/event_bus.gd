extends Node
## Signaux globaux entre la logique de la run et l'interface.

signal combat_started(combat: Combat)
signal reward_offered(feature_ids: Array, relic_ids: Array)
signal ide_requested
signal run_ended(victory: bool)
