extends Node
## Orchestration de la run : tutoriel, combats, récompenses, écran IDE (def).

const HEAL_BETWEEN_COMBATS := 10

var run: RunState
var combat: Combat
var rng := RandomNumberGenerator.new()
var in_tutorial: bool = false


func new_run(seed_value: int = -1, tutorial: bool = false) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	run = RunState.new()
	run.tutorial = tutorial
	in_tutorial = tutorial
	if tutorial:
		_start_combat(Content.TUTORIAL_ENCOUNTER, Combat.Mode.TUTORIAL)
	else:
		start_next_combat()


func start_next_combat() -> void:
	_start_combat(Content.encounter(run.encounter_index), Combat.Mode.NORMAL)


func _start_combat(enemy_ids: Array, mode: Combat.Mode) -> void:
	combat = Combat.new(run, enemy_ids, rng, mode)
	combat.finished.connect(_on_combat_finished)
	EventBus.combat_started.emit(combat)
	combat.start()


func _on_combat_finished(victory: bool) -> void:
	if not victory:
		EventBus.run_ended.emit(false)
		return
	if in_tutorial:
		in_tutorial = false
		run.hp = run.max_hp
		run.registers = {"A": 0, "B": 0}
		start_next_combat.call_deferred()
		return
	run.encounter_index += 1
	if run.encounter_index >= Content.encounter_count():
		EventBus.run_ended.emit(true)
		return
	EventBus.reward_offered.emit(roll_features(2), roll_relics(2))


func roll_features(count: int) -> Array:
	var pool: Array = []
	for id in Content.features().keys():
		if not run.has_feature(id):
			pool.append(id)
	return _pick(pool, count)


func roll_relics(count: int) -> Array:
	var pool: Array = []
	for id in Content.relics().keys():
		if not run.has_relic(id):
			pool.append(id)
	return _pick(pool, count)


func _pick(pool: Array, count: int) -> Array:
	var copy := pool.duplicate()
	var out: Array = []
	while out.size() < count and not copy.is_empty():
		out.append(copy.pop_at(rng.randi_range(0, copy.size() - 1)))
	return out


## feature_id ou relic_id peuvent être &"" si rien n'a été choisi.
func choose_rewards(feature_id: StringName, relic_id: StringName) -> void:
	if feature_id != &"":
		run.unlock_feature(feature_id)
	if relic_id != &"":
		run.add_relic(relic_id)
	run.heal(HEAL_BETWEEN_COMBATS)
	if run.can_define_function():
		EventBus.ide_requested.emit()
	else:
		start_next_combat()


## Appelé par l'écran IDE quand le joueur a fini (avec ou sans nouvelle fonction).
func finish_ide() -> void:
	start_next_combat()
