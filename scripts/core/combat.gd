class_name Combat
extends RefCounted
## Un combat : pioche, main, ligne de commande, tours du joueur et des ennemis.
## Aucune dépendance à l'interface : l'UI écoute les signaux et appelle les méthodes publiques.

signal log_line(text: String, kind: String)   # kind : cmd, ok, err, info, enemy, dmg
signal changed
signal command_failed(message: String)
signal command_succeeded
signal player_hit(amount: int)
signal enemy_hit(index: int, amount: int)
signal tutorial_message(text: String)
signal finished(victory: bool)

enum Mode { NORMAL, TUTORIAL, PREVIEW }
## Étapes de la fin d'un tour, jouées une à une par next_step() (ou toutes d'un coup par finish_turn()).
## END_OF_PLAYER_TURN : relique garbage_collector et brûlure des ennemis.
## ENEMY : un ennemi agit (son index est dans la clé "index").
## NEW_TURN : début du tour suivant du joueur (bouclier remis à 0, main complétée).
enum Step { NONE, END_OF_PLAYER_TURN, ENEMY, NEW_TURN }

var run: RunState
var rng: RandomNumberGenerator
var mode: Mode = Mode.NORMAL
var enemies: Array[Enemy] = []
var draw_pile: Array[StringName] = []
var discard_pile: Array[StringName] = []
var exhausted: Array[StringName] = []
## La main garde ses positions pendant tout le tour : un jeton placé sur la ligne
## reste à sa place (marqué « utilisé »), donc les numéros du clavier ne bougent pas.
var hand: Array[TokenDef] = []
var hand_used: Array[bool] = []
var line: Array[TokenDef] = []
## Pour chaque jeton de la ligne : index dans la main, ou -1 pour un mot-clé.
var line_src: Array[int] = []
var target_index: int = 0
var discards_left: int = Content.DISCARDS_PER_COMBAT
var player_shield: int = 0
var leak: int = 0
var turn: int = 0
var over: bool = false
var victory: bool = false
var catch_available: bool = false
var last_error: String = ""
## Total des effets produits (dégâts infligés, bouclier, soin) : sert aux registres (->A).
var effect_total: int = 0
var timeouts: int = 0
var overflows: int = 0
## Vrai entre la fin de la phrase du joueur et le début de son tour suivant.
## Pendant ce temps, les actions du joueur sont refusées.
var resolving: bool = false
var _next_step: Step = Step.NONE
## Prochain ennemi à examiner, et nombre d'ennemis qui jouent ce tour
## (les processus créés pendant le tour ennemi n'agissent qu'au tour suivant).
var _enemy_cursor: int = 0
var _enemy_count: int = 0


func _init(p_run: RunState, enemy_ids: Array, p_rng: RandomNumberGenerator, p_mode: Mode = Mode.NORMAL) -> void:
	run = p_run
	rng = p_rng
	mode = p_mode
	if mode == Mode.PREVIEW:
		return
	for id in enemy_ids:
		enemies.append(Enemy.new(Content.enemy_def(id)))
	if mode == Mode.TUTORIAL:
		draw_pile = Content.TUTORIAL_DECK.duplicate()
	else:
		draw_pile = run.deck.duplicate()
		_shuffle(draw_pile)
	catch_available = run.has_relic(&"try_catch")
	if not run.has_relic(&"cache_l1"):
		run.registers = {"A": 0, "B": 0}


func start() -> void:
	var names: PackedStringArray = []
	for e in enemies:
		names.append(e.name)
	say("connexion établie avec : %s" % ", ".join(names), "enemy")
	_start_player_turn()


# ================================================================ état

func has_intellisense() -> bool:
	return mode == Mode.TUTORIAL or run.has_relic(&"intellisense")


func alive_enemy_indices() -> Array[int]:
	var out: Array[int] = []
	for i in enemies.size():
		if enemies[i].alive():
			out.append(i)
	return out


## L'ennemi visé par le mot-clé « ennemi » : celui sélectionné, ou le premier vivant.
func current_target() -> int:
	if target_index >= 0 and target_index < enemies.size() and enemies[target_index].alive():
		return target_index
	var alive := alive_enemy_indices()
	return alive[0] if not alive.is_empty() else -1


func select_target(index: int) -> void:
	if resolving:
		return
	if index >= 0 and index < enemies.size() and enemies[index].alive():
		target_index = index
		changed.emit()


func cycle_target() -> void:
	var alive := alive_enemy_indices()
	if alive.is_empty():
		return
	var pos := alive.find(current_target())
	select_target(alive[(pos + 1) % alive.size()])


func max_slots() -> int:
	var s := run.base_slots - leak
	if run.has_relic(&"overclock"):
		s += 1
	return maxi(2, s)


func program_text(tokens: Array = line) -> String:
	var parts: PackedStringArray = []
	for t in tokens:
		parts.append((t as TokenDef).label)
	return " ".join(parts)


# ================================================================ actions du joueur

## Place la carte n° index de la main. Si elle est déjà sur la ligne, la retire.
func place_from_hand(index: int) -> bool:
	if over or resolving or index < 0 or index >= hand.size():
		return false
	if hand_used[index]:
		return unplace(line_src.find(index))
	if line.size() >= max_slots():
		return false
	hand_used[index] = true
	line.append(hand[index])
	line_src.append(index)
	changed.emit()
	return true


func place_keyword(t: TokenDef) -> bool:
	if over or resolving or line.size() >= max_slots():
		return false
	line.append(t)
	line_src.append(-1)
	changed.emit()
	return true


func unplace(line_index: int) -> bool:
	if over or resolving or line_index < 0 or line_index >= line.size():
		return false
	var src := line_src[line_index]
	if src >= 0:
		hand_used[src] = false
	line.remove_at(line_index)
	line_src.remove_at(line_index)
	changed.emit()
	return true


func clear_line() -> void:
	if resolving:
		return
	for src in line_src:
		if src >= 0:
			hand_used[src] = false
	line.clear()
	line_src.clear()
	changed.emit()


## Défausse une carte de la main et la remplace sur place (les numéros ne bougent pas).
func discard_from_hand(index: int) -> bool:
	if over or resolving or discards_left <= 0 or index < 0 or index >= hand.size() or hand_used[index]:
		return false
	discards_left -= 1
	var old := hand[index]
	discard_pile.append(old.id)
	var fresh := _draw_one()
	if fresh != null:
		hand[index] = fresh
		say("gc : %s défaussé, %s pioché (%d défausse(s) restante(s))" % [old.label, fresh.label, discards_left], "info")
	else:
		hand.remove_at(index)
		hand_used.remove_at(index)
		for i in line_src.size():
			if line_src[i] > index:
				line_src[i] -= 1
		say("gc : %s défaussé (pioche vide)" % old.label, "info")
	changed.emit()
	return true


## Vérifie la ligne sans l'exécuter. Retourne { ok, error, ast }.
func validate(tokens: Array = line) -> Dictionary:
	if tokens.is_empty():
		return {"ok": false, "error": "ligne vide", "ast": {}}
	for e in enemies:
		if e.alive() and not e.constraint.is_empty() and not check_constraint(e.constraint["id"], tokens):
			return {"ok": false, "error": "LINT ERROR [%s] : %s" % [e.name, e.constraint["text"]], "ast": {}}
	var result := SyntaxParser.new(run.rules()).parse(tokens)
	if not result["ok"]:
		return {"ok": false, "error": "SYNTAX ERROR : " + String(result["error"]), "ast": {}}
	return {"ok": true, "error": "", "ast": result["ast"]}


## Simule la ligne sans rien changer. Retourne { ok, error, complexity, multiplier, text }.
func preview(tokens: Array = line) -> Dictionary:
	var v := validate(tokens)
	if not v["ok"]:
		return {"ok": false, "error": v["error"], "complexity": 0, "multiplier": 1.0, "text": ""}
	var sim := _clone_for_preview()
	var c := Interpreter.complexity(v["ast"], run)
	var mult := Interpreter.complexity_multiplier(c, run)
	Interpreter.new(sim).run(v["ast"], mult)
	return {"ok": true, "error": "", "complexity": c, "multiplier": mult, "text": _describe_diff(sim)}


## Joue la phrase puis toute la fin du tour, sans attendre (tests, bot, aperçu).
func execute() -> void:
	if over or resolving:
		return
	play_line()
	finish_turn()


## Joue seulement la phrase du joueur. Si le tour se termine, la résolution commence
## (resolving = vrai) : l'interface la joue ensuite étape par étape avec next_step(),
## ou d'un coup avec finish_turn().
func play_line() -> void:
	if over or resolving:
		return
	if line.is_empty():
		say("$ (ligne vide) : tour passé", "info")
		_end_player_turn()
		return
	say("$ " + program_text(), "cmd")
	var v := validate()
	if not v["ok"]:
		_fail(v["error"])
		return
	last_error = ""
	var c := Interpreter.complexity(v["ast"], run)
	var mult := Interpreter.complexity_multiplier(c, run)
	say("[OK] %s" % SyntaxParser.describe(v["ast"]), "ok")
	say("     complexité %d  ·  x%s" % [c, _fmt(mult)], "ok")
	command_succeeded.emit()
	_consume_line()
	Interpreter.new(self).run(v["ast"], mult)
	if over or _check_victory():
		changed.emit()
		return
	_end_player_turn()


## Joue toutes les étapes restantes de la résolution, sans attendre.
func finish_turn() -> void:
	while resolving:
		next_step()


func _fail(message: String) -> void:
	last_error = message
	say(message, "err")
	command_failed.emit(message)
	if catch_available:
		catch_available = false
		say("try_catch : erreur interceptée, ton tour n'est pas perdu.", "ok")
		clear_line()
		return
	say("le tour est perdu, et les cartes de la ligne sont défaussées.", "err")
	_consume_line()
	_end_player_turn()


## Retire de la main les cartes utilisées sur la ligne (défausse, ou épuisement pour les fonctions).
func _consume_line() -> void:
	var used: Array[int] = []
	for src in line_src:
		if src >= 0:
			used.append(src)
	used.sort()
	used.reverse()
	for i in used:
		var t := hand[i]
		if t.category == "FUNC" and not run.has_relic(&"pile_appels"):
			exhausted.append(t.id)
		else:
			discard_pile.append(t.id)
		hand.remove_at(i)
		hand_used.remove_at(i)
	line.clear()
	line_src.clear()


# ================================================================ effets (appelés par l'interpréteur)

func apply_action(action: TokenDef, target_mode: String, ctx: ExecutionContext, value_override: int = -1) -> void:
	if over:
		return
	var targets := _resolve_targets(target_mode)
	if targets.is_empty():
		say("  %s : aucune cible valide" % action.label, "info")
		return
	var base: int = action.value if value_override < 0 else value_override
	for t in targets:
		if over:
			return
		var mult := ctx.multiplier
		var skipped := false
		for c in ctx.conditions:
			if condition_true(c.condition, t):
				mult *= 2.0
				say("  si %s : vrai, x2" % c.label, "ok")
			else:
				say("  si %s : faux, instruction ignorée" % c.label, "info")
				skipped = true
				break
		if skipped:
			continue
		var amount := int(round(base * mult))
		match action.effect:
			"damage":
				if t == -1:
					effect_total += _damage_player(amount, action.label + " -> moi")
				else:
					effect_total += _damage_enemy(t, amount, action.label)
					if action.burn > 0 and enemies[t].alive():
						var b := int(round(action.burn * mult))
						enemies[t].burn += b
						say("  %s brûle (+%d)" % [enemies[t].name, b], "dmg")
			"shield":
				effect_total += amount
				if t == -1:
					player_shield += amount
					say("  %s -> moi : +%d bouclier" % [action.label, amount], "ok")
				else:
					enemies[t].shield += amount
					say("  %s -> %s : +%d bouclier... pour l'ennemi" % [action.label, enemies[t].name, amount], "info")
			"heal":
				if t == -1:
					var before := run.hp
					run.heal(amount)
					effect_total += run.hp - before
					say("  %s -> moi : +%d PV" % [action.label, run.hp - before], "ok")
				else:
					var e := enemies[t]
					var gained := mini(amount, e.max_hp - e.hp)
					e.hp += gained
					effect_total += gained
					say("  %s -> %s : +%d PV... pour l'ennemi" % [action.label, e.name, gained], "info")


func self_cost(amount: int, source: String) -> void:
	say("  %s te coûte %d PV" % [source, amount], "dmg")
	_damage_player(amount, source, true)


func timeout(cond_label: String) -> void:
	timeouts += 1
	say("  TIMEOUT : %s toujours vrai après %d tours de boucle, -%d PV" % [cond_label, Content.LOOP_MAX_ITERATIONS, Content.TIMEOUT_DAMAGE], "err")
	_damage_player(Content.TIMEOUT_DAMAGE, "timeout", true)


## Lit un registre et le vide.
func read_register(r: String) -> int:
	var v: int = run.registers.get(r, 0)
	run.registers[r] = 0
	say("  lecture de %s = %d" % [r, v], "info")
	return v


## Registres 8 bits : au-delà de 255, la valeur déborde (modulo 256).
func write_register(r: String, value: int) -> void:
	var v := maxi(0, value)
	if v > Content.REGISTER_MAX:
		overflows += 1
		var wrapped := v % (Content.REGISTER_MAX + 1)
		say("  OVERFLOW : %d ne tient pas dans %s, il devient %d" % [v, r, wrapped], "err")
		v = wrapped
	run.registers[r] = v
	say("  %s = %d" % [r, v], "ok")


func _resolve_targets(target_mode: String) -> Array[int]:
	var alive := alive_enemy_indices()
	var out: Array[int] = []
	match target_mode:
		"front":
			var t := current_target()
			if t >= 0:
				out.append(t)
		"all":
			out = alive
		"self":
			out.append(-1)
		"random":
			if not alive.is_empty():
				out.append(alive[rng.randi_range(0, alive.size() - 1)])
	return out


func condition_true(condition: String, target: int) -> bool:
	match condition:
		"low_hp":
			return run.hp * 2 < run.max_hp
		"burning":
			return target >= 0 and target < enemies.size() and enemies[target].burn > 0
		"shielded":
			return target >= 0 and target < enemies.size() and enemies[target].shield > 0
		"reg_a":
			return int(run.registers.get("A", 0)) > 0
	return false


func check_constraint(id: String, tokens: Array) -> bool:
	match id:
		"max4":
			return tokens.size() <= 4
		"no_self":
			for t in tokens:
				if t.id == &"moi":
					return false
		"no_repeat_action":
			var seen := {}
			for t in tokens:
				if t.category == "ACTION":
					if seen.has(t.id):
						return false
					seen[t.id] = true
		"no_shield":
			for t in tokens:
				if t.id == &"proteger":
					return false
		"no_burn":
			for t in tokens:
				if t.id == &"bruler":
					return false
	return true


func _damage_enemy(index: int, amount: int, source: String) -> int:
	var e := enemies[index]
	var shield_before := e.shield
	var dealt := e.take_damage(amount)
	var absorbed := shield_before - e.shield
	var extra: String = " (bouclier absorbe %d)" % absorbed if absorbed > 0 else ""
	say("  %s -> %s : %d dégâts%s" % [source, e.name, dealt, extra], "dmg")
	enemy_hit.emit(index, dealt)
	if not e.alive():
		say("  %s : processus terminé." % e.name, "ok")
	return dealt


func _damage_player(amount: int, source: String, ignore_shield: bool = false) -> int:
	var absorbed := 0 if ignore_shield else mini(player_shield, amount)
	player_shield -= absorbed
	var dealt := amount - absorbed
	run.hp = maxi(0, run.hp - dealt)
	var extra: String = " (bouclier absorbe %d)" % absorbed if absorbed > 0 else ""
	if not ignore_shield:
		say("  %s : tu subis %d dégâts%s" % [source, dealt, extra], "enemy")
	player_hit.emit(dealt)
	if run.hp <= 0 and not over:
		over = true
		victory = false
		_stop_resolving()
		say("SEGFAULT : ton processus a été terminé.", "err")
		changed.emit()
		finished.emit(false)
	return dealt


func _check_victory() -> bool:
	if over:
		return true
	if alive_enemy_indices().is_empty():
		over = true
		victory = true
		_stop_resolving()
		say("tous les processus ennemis sont terminés.", "ok")
		changed.emit()
		finished.emit(true)
		return true
	return false


# ================================================================ déroulement des tours

func _start_player_turn() -> void:
	turn += 1
	player_shield = 0
	_refill_hand()
	for e in enemies:
		if e.alive() and e.kind == "linter":
			var all := Content.constraints()
			e.constraint = all[rng.randi_range(0, all.size() - 1)]
	say("--- tour %d · %d emplacements ---" % [turn, max_slots()], "info")
	if mode == Mode.TUTORIAL:
		var steps := Content.tutorial_steps()
		if steps.has(turn):
			tutorial_message.emit(steps[turn])
	changed.emit()


## La phrase du joueur est jouée : la résolution du tour commence.
## Émet changed : l'interface voit resolving = vrai (ligne vide, échec, phrase jouée).
func _end_player_turn() -> void:
	if over:
		return
	resolving = true
	_next_step = Step.END_OF_PLAYER_TURN
	changed.emit()


## Arrête la résolution (combat terminé ou nouveau tour).
func _stop_resolving() -> void:
	resolving = false
	_next_step = Step.NONE


## Décrit la prochaine étape sans la jouer : { "step": Step, "index": int }.
## "index" est l'ennemi qui va agir (ou -1). step vaut Step.NONE hors résolution.
func upcoming_step() -> Dictionary:
	if not resolving or over:
		return {"step": Step.NONE, "index": -1}
	if _next_step == Step.ENEMY:
		var idx := _next_acting_enemy()
		if idx >= 0:
			return {"step": Step.ENEMY, "index": idx}
		return {"step": Step.NEW_TURN, "index": -1}
	return {"step": _next_step, "index": -1}


## Joue la prochaine étape de la résolution et la décrit : { "step": Step, "index": int }.
## Émet changed une seule fois par étape jouée (aucune fois hors résolution) :
## si le combat se termine, c'est _damage_player() ou _check_victory() qui l'émet.
func next_step() -> Dictionary:
	var info := upcoming_step()
	match info["step"]:
		Step.END_OF_PLAYER_TURN:
			_resolve_end_of_player_turn()
			if not over:
				changed.emit()
		Step.ENEMY:
			_enemy_act(info["index"])
			_enemy_cursor = info["index"] + 1
			if not over:
				changed.emit()
		Step.NEW_TURN:
			_stop_resolving()
			_start_player_turn()   # émet changed
		_:
			_stop_resolving()
	return info


func _resolve_end_of_player_turn() -> void:
	if run.has_relic(&"garbage_collector") and hand.size() > 0:
		player_shield += hand.size()
		say("garbage_collector : +%d bouclier" % hand.size(), "ok")
	# brûlure
	for i in enemies.size():
		var e := enemies[i]
		if e.alive() and e.burn > 0:
			var dealt := e.take_damage(e.burn, true)
			say("%s brûle : %d dégâts" % [e.name, dealt], "dmg")
			enemy_hit.emit(i, dealt)
			e.burn -= 1
			if not e.alive():
				say("%s : processus terminé." % e.name, "ok")
	if _check_victory():
		return
	_next_step = Step.ENEMY
	_enemy_cursor = 0
	_enemy_count = enemies.size()


## Prochain ennemi vivant qui doit encore agir ce tour, ou -1.
func _next_acting_enemy() -> int:
	for idx in range(_enemy_cursor, _enemy_count):
		if enemies[idx].alive():
			return idx
	return -1


func _enemy_act(idx: int) -> void:
	var e := enemies[idx]
	e.shield = 0
	var intent := e.current_intent()
	var value: int = intent.get("value", 0)
	match String(intent["type"]):
		"attack":
			_damage_player(value, e.name + " attaque")
		"defend":
			e.shield += value
			say("%s : +%d bouclier" % [e.name, value], "enemy")
		"attack_defend":
			var sh: int = intent["shield"]
			e.shield += sh
			say("%s : +%d bouclier" % [e.name, sh], "enemy")
			_damage_player(value, e.name + " attaque")
		"leak":
			leak += 1
			say("%s : fuite mémoire, ta ligne perd 1 emplacement" % e.name, "enemy")
			_damage_player(value, e.name + " attaque")
		"charge":
			say("%s compile quelque chose... prochain tour : attaque lourde" % e.name, "enemy")
		"spawn":
			if alive_enemy_indices().size() < 5:
				enemies.append(Enemy.new(Content.enemy_def(&"child")))
				say("%s : fork() crée un child_process" % e.name, "enemy")
			else:
				say("%s : fork() échoue, trop de processus" % e.name, "enemy")
	e.intent_index += 1


func _refill_hand() -> void:
	while hand.size() < run.hand_size:
		var t := _draw_one()
		if t == null:
			break
		hand.append(t)
		hand_used.append(false)
	_ensure_action_in_hand()


func _draw_one() -> TokenDef:
	if draw_pile.is_empty():
		if discard_pile.is_empty():
			return null
		draw_pile = discard_pile.duplicate()
		discard_pile.clear()
		_shuffle(draw_pile)
		say("pioche remélangée", "info")
	return run.token(draw_pile.pop_back())


## Une main doit toujours contenir au moins une ACTION.
func _ensure_action_in_hand() -> void:
	if hand.is_empty() or mode == Mode.TUTORIAL:
		return
	for t in hand:
		if t.category == "ACTION":
			return
	for pile: Array[StringName] in [draw_pile, discard_pile]:
		for i in pile.size():
			if run.token(pile[i]).category == "ACTION":
				var swap := hand.size() - 1
				var out_id := hand[swap].id
				hand[swap] = run.token(pile[i])
				pile[i] = out_id
				return


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func say(text: String, kind: String) -> void:
	if mode != Mode.PREVIEW:
		log_line.emit(text, kind)


# ================================================================ aperçu

func _clone_for_preview() -> Combat:
	var r2 := run.copy()
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = rng.seed
	rng2.state = rng.state
	var c := Combat.new(r2, [], rng2, Mode.PREVIEW)
	for e in enemies:
		c.enemies.append(e.clone())
	c.player_shield = player_shield
	c.leak = leak
	c.target_index = target_index
	c.turn = turn
	return c


func _describe_diff(sim: Combat) -> String:
	var parts: PackedStringArray = []
	for i in mini(enemies.size(), sim.enemies.size()):
		var a := enemies[i]
		var b := sim.enemies[i]
		var bits: PackedStringArray = []
		if b.hp < a.hp:
			bits.append("-%d PV" % (a.hp - b.hp))
		elif b.hp > a.hp:
			bits.append("+%d PV" % (b.hp - a.hp))
		if a.shield != b.shield:
			bits.append("bouclier %d->%d" % [a.shield, b.shield])
		if b.burn > a.burn:
			bits.append("+%d brûlure" % (b.burn - a.burn))
		if not b.alive() and a.alive():
			bits.append("TERMINÉ")
		if not bits.is_empty():
			parts.append("%s : %s" % [a.name, ", ".join(bits)])
	var me: PackedStringArray = []
	if sim.run.hp != run.hp:
		var d := sim.run.hp - run.hp
		me.append(("+%d PV" % d) if d > 0 else ("%d PV" % d))
	if sim.player_shield != player_shield:
		me.append("+%d bouclier" % (sim.player_shield - player_shield))
	if not me.is_empty():
		parts.append("toi : " + ", ".join(me))
	for r in ["A", "B"]:
		if sim.run.registers[r] != run.registers[r]:
			parts.append("%s=%d" % [r, sim.run.registers[r]])
	if sim.timeouts > 0:
		parts.append("TIMEOUT")
	if sim.overflows > 0:
		parts.append("OVERFLOW")
	return "aucun effet" if parts.is_empty() else "  ·  ".join(parts)


static func _fmt(x: float) -> String:
	return ("%.2f" % x).trim_suffix("0").trim_suffix("0").trim_suffix(".")
