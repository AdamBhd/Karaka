class_name Bot
extends RefCounted
## Un bot qui joue des runs complètes pour tester la stabilité et donner une idée de l'équilibrage.
## Il génère les phrases possibles à partir de la grammaire (pas au hasard), simule chacune
## avec l'aperçu du combat, et garde celle qui donne le meilleur résultat.

const MAX_CANDIDATES := 600
static var simple_mode := false


static func simulate(count: int, tests) -> void:
	print("simulation de %d runs par un bot" % count)
	var wins := 0
	var reached := [0, 0, 0, 0, 0]
	var stuck := 0
	var stats := {"timeouts": 0, "overflows": 0, "calls": 0, "max_complexity": 0, "max_damage_line": 0}
	var t0 := Time.get_ticks_msec()
	for n in count:
		var rng := RandomNumberGenerator.new()
		rng.seed = n
		var run := RunState.new()
		var won := true
		for enc in Content.encounter_count():
			reached[enc] += 1
			var c := Combat.new(run, Content.encounter(enc), rng)
			c.start()
			var guard := 0
			while not c.over and guard < 80:
				guard += 1
				_play_turn(c, stats)
			stats["timeouts"] += c.timeouts
			stats["overflows"] += c.overflows
			if guard >= 80:
				stuck += 1
			if not c.victory:
				won = false
				break
			if enc + 1 < Content.encounter_count():
				_take_rewards(run, rng)
		if won:
			wins += 1
	var ms := Time.get_ticks_msec() - t0
	print("  combats atteints : %s" % str(reached))
	print("  victoires : %d/%d (%.0f %%)  ·  %.1f s" % [wins, count, 100.0 * wins / count, ms / 1000.0])
	print("  timeouts %d · overflows %d · appels de fonction %d · complexité max %d · plus gros coup %d" % [
		stats["timeouts"], stats["overflows"], stats["calls"], stats["max_complexity"], stats["max_damage_line"]])
	var keys := stats.keys()
	keys.sort()
	var extra: PackedStringArray = []
	for k in keys:
		if String(k).begins_with("len_") or String(k).begins_with("use_") or k in ["lines", "full"]:
			extra.append("%s=%d" % [k, stats[k]])
	print("  " + " ".join(extra))
	tests.check(stuck == 0, "aucun combat bloqué")


static func _play_turn(c: Combat, stats: Dictionary) -> void:
	# cible : l'ennemi vivant avec le moins de PV
	var best_t := -1
	for i in c.alive_enemy_indices():
		if best_t < 0 or c.enemies[i].hp < c.enemies[best_t].hp:
			best_t = i
	c.select_target(best_t)
	var best: Array = []
	var best_score := -INF
	var hp_before := _enemy_hp(c)
	for cand in generate(c):
		var tokens: Array = []
		for item in cand:
			tokens.append(item[0])
		if simple_mode and tokens.size() > 2:
			continue
		var v := c.validate(tokens)
		if not v["ok"]:
			continue
		var s := _score(c, v["ast"])
		if s > best_score:
			best_score = s
			best = cand
	# défausse si la meilleure phrase est mauvaise
	if best_score < 3.0 and c.discards_left > 0:
		for i in c.hand.size():
			if c.hand[i].category != "ACTION":
				c.discard_from_hand(i)
				return
	c.clear_line()
	for item in best:
		if item[1] >= 0:
			c.place_from_hand(item[1])
		else:
			c.place_keyword(item[0])
	if not c.line.is_empty():
		var key := "len_%d" % c.line.size()
		stats[key] = stats.get(key, 0) + 1
		stats["lines"] = stats.get("lines", 0) + 1
		if c.line.size() >= c.max_slots():
			stats["full"] = stats.get("full", 0) + 1
		var cx_key := ""
		for t in c.line:
			if t.category in ["STORE", "SEP", "SI", "MODIF", "BOUCLE", "FUNC", "TANTQUE", "FAIRE", "REG"]:
				stats["use_" + t.category] = stats.get("use_" + t.category, 0) + 1
		var v2 := c.validate()
		if v2["ok"]:
			stats["max_complexity"] = maxi(stats["max_complexity"], Interpreter.complexity(v2["ast"], c.run))
		for t in c.line:
			if t.category == "FUNC":
				stats["calls"] += 1
	c.execute()
	stats["max_damage_line"] = maxi(stats["max_damage_line"], hp_before - _enemy_hp(c))


static func _enemy_hp(c: Combat) -> int:
	var s := 0
	for e in c.enemies:
		s += e.hp
	return s


static func _score(c: Combat, ast: Dictionary) -> float:
	var sim := c._clone_for_preview()
	var cx := Interpreter.complexity(ast, c.run)
	Interpreter.new(sim).run(ast, Interpreter.complexity_multiplier(cx, c.run))
	var s := 0.0
	var incoming := 0
	for i in c.enemies.size():
		var a := c.enemies[i]
		var b := sim.enemies[i]
		s += a.hp - b.hp
		s += (b.burn - a.burn) * 1.5
		if a.alive() and not b.alive():
			s += 8
		if b.alive():
			var intent := b.current_intent()
			incoming += int(intent.get("value", 0))
	var shield_gain := sim.player_shield - c.player_shield
	s += mini(shield_gain, incoming) * 1.0
	var hp_delta := sim.run.hp - c.run.hp
	if hp_delta > 0 and c.run.hp < c.run.max_hp * 0.6:
		s += hp_delta
	elif hp_delta < 0:
		s += hp_delta * 2.0
	s += (int(sim.run.registers["A"]) + int(sim.run.registers["B"])) * 0.3
	if sim.over and not sim.victory:
		s -= 1000
	return s


## Toutes les phrases que la grammaire permet avec la main et les mots-clés,
## jusqu'à la longueur de la ligne. Chaque élément : [TokenDef, index dans la main ou -1].
static func generate(c: Combat) -> Array:
	var rules := c.run.rules()
	var by_lhs := {}
	for r in rules:
		if not by_lhs.has(r.lhs):
			by_lhs[r.lhs] = []
		by_lhs[r.lhs].append(r)
	var out: Array = []
	_expand(["prog"], [], {}, by_lhs, c, c.run.keywords(), c.max_slots(), out)
	return out


static func _expand(pending: Array, produced: Array, used: Dictionary, by_lhs: Dictionary, c: Combat, keywords: Array, max_len: int, out: Array) -> void:
	if out.size() >= MAX_CANDIDATES:
		return
	if pending.is_empty():
		out.append(produced.duplicate())
		return
	if produced.size() + pending.size() > max_len:
		return
	var sym: String = pending[0]
	var rest := pending.slice(1)
	if by_lhs.has(sym):
		for r in by_lhs[sym]:
			var next: Array = Array(r.rhs)
			next.append_array(rest)
			_expand(next, produced, used, by_lhs, c, keywords, max_len, out)
		return
	var seen := {}
	for k in keywords:
		if k.category == sym:
			produced.append([k, -1])
			_expand(rest, produced, used, by_lhs, c, keywords, max_len, out)
			produced.pop_back()
	for i in c.hand.size():
		var t: TokenDef = c.hand[i]
		if t.category != sym or used.has(i) or seen.has(t.id):
			continue
		seen[t.id] = true
		used[i] = true
		produced.append([t, i])
		_expand(rest, produced, used, by_lhs, c, keywords, max_len, out)
		produced.pop_back()
		used.erase(i)


static func _take_rewards(run: RunState, rng: RandomNumberGenerator) -> void:
	var feats: Array = []
	for id in Content.features().keys():
		if not run.has_feature(id):
			feats.append(id)
	if not feats.is_empty():
		run.unlock_feature(feats[rng.randi_range(0, feats.size() - 1)])
	var relics: Array = []
	for id in Content.relics().keys():
		if not run.has_relic(id) and id != &"intellisense":
			relics.append(id)
	if not relics.is_empty():
		run.add_relic(relics[rng.randi_range(0, relics.size() - 1)])
	run.heal(10)
	if run.can_define_function():
		for body in [[&"puissant", &"frapper", &"ennemi"], [&"si", &"c_brule", &"frapper", &"ennemi"], [&"pour2", &"frapper", &"ennemi"], [&"bruler", &"ennemis"], [&"frapper", &"ennemis"]]:
			if run.validate_function_body(body).ok:
				run.define_function(body)
				break
