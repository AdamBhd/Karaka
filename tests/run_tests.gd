extends SceneTree
## Tests de la logique (sans interface) + simulation de runs par un bot.
## Lancer :  godot --headless --path . --script res://tests/run_tests.gd
## Options après « -- » :  --runs=200  (nombre de runs simulées)

var _passed := 0
var _failed := 0
## Passe à vrai quand _init arrive au bout. Une erreur d'exécution interrompt
## _init avant quit() : sans ce garde-fou, Godot ne s'arrêterait jamais.
var _termine := false


func _init() -> void:
	var runs := 150
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.trim_prefix("--runs="))
		if a == "--simple":
			Bot.simple_mode = true
	_test_parser()
	_test_execution()
	_test_v02()
	_test_v03()
	if runs > 0:
		Bot.simulate(runs, self)
	print("\n==== %d réussis, %d échoués ====" % [_passed, _failed])
	_termine = true
	quit(1 if _failed > 0 else 0)


## Première frame après _init : si _init a été interrompu, on quitte en échec.
func _process(_delta: float) -> bool:
	if not _termine:
		printerr("==== tests interrompus par une erreur d'exécution ====")
		quit(1)
		return true
	return false


func check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  ok   ", label)
	else:
		_failed += 1
		print("  FAIL ", label)


static func toks(ids: Array) -> Array:
	var out: Array = []
	for id in ids:
		out.append(Content.token(id))
	return out


func _run_with(features: Array = [], relics: Array = []) -> RunState:
	var run := RunState.new()
	for f in features:
		run.unlock_feature(f)
	for r in relics:
		run.add_relic(r)
	return run


func _parse(features: Array, ids: Array, relics: Array = []) -> Dictionary:
	return SyntaxParser.new(_run_with(features, relics).rules()).parse(toks(ids))


func _combat(features: Array = [], relics: Array = [], enemies: Array = [&"dummy"], seed_value: int = 42) -> Combat:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var c := Combat.new(_run_with(features, relics), enemies, rng)
	c.start()
	return c


## Met directement une ligne (sans passer par la main) et l'exécute.
func _exec(c: Combat, ids: Array) -> void:
	c.clear_line()
	for t in toks(ids):
		c.line.append(t)
		c.line_src.append(-1)
	c.execute()


# ---------------------------------------------------------------- parseur

func _test_parser() -> void:
	print("parseur")
	check(_parse([], [&"frapper", &"ennemi"]).ok, "ACTION CIBLE")
	var r := _parse([], [&"ennemi", &"frapper"])
	check(not r.ok and "position 1" in r.error, "ordre inversé refusé : " + r.error)
	r = _parse([], [&"frapper"])
	check(not r.ok and "incomplète" in r.error, "ACTION seule : " + r.error)
	check(_parse([&"seq"], [&"frapper", &"ennemi", &"pv", &"bruler", &"ennemis"]).ok, "séquence ;")
	check(_parse([&"cond"], [&"si", &"c_brule", &"frapper", &"ennemi"]).ok, "si COND instr")
	check(not _parse([&"cond"], [&"si", &"frapper", &"ennemi"]).ok, "si sans condition refusé")
	check(_parse([&"modif", &"cond"], [&"si", &"c_pv_bas", &"puissant", &"frapper", &"ennemi"]).ok, "si + modif imbriqués")
	check(_parse([&"vars"], [&"frapper", &"ennemi", &"store_a"]).ok, "instr ->A")
	check(_parse([&"vars"], [&"proteger", &"reg_a", &"moi"]).ok, "ACTION $A CIBLE")
	check(_parse([&"vars", &"seq"], [&"frapper", &"ennemi", &"store_a", &"pv", &"proteger", &"reg_a", &"moi"]).ok, "->A ; $A dans la même phrase")
	check(_parse([], [&"tant_que", &"c_brule", &"frapper", &"ennemi"], [&"boucle_while"]).ok, "tant_que")
	check(_parse([], [&"faire", &"frapper", &"ennemi", &"tant_que", &"c_pv_bas"], [&"boucle_do_while"]).ok, "faire ... tant_que")
	check(_parse([], [&"pour3", &"frapper", &"ennemi"], [&"boucle_for"]).ok, "pour(3)")
	check(_parse([], [&"frapper"], [&"dangling_pointer"]).ok, "dangling_pointer")
	var ok := _parse([&"modif"], [&"puissant", &"frapper", &"ennemi"])
	check(SyntaxParser.describe(ok.ast) == "instr := MODIF instr  ›  instr := ACTION CIBLE", "description : " + SyntaxParser.describe(ok.ast))


# ---------------------------------------------------------------- exécution

func _test_execution() -> void:
	print("exécution")
	var c := _combat()
	_exec(c, [&"frapper", &"ennemi"])
	check(c.enemies[0].hp == 8, "frapper ennemi : 14 -> 8 (%d)" % c.enemies[0].hp)

	c = _combat([&"modif"])
	_exec(c, [&"puissant", &"frapper", &"ennemi"])
	# complexité 2 -> x1.25, @puissant x2 : 6 * 2.5 = 15
	check(c.enemies[0].hp == 0 and c.victory, "@puissant + complexité : 15 dégâts")

	c = _combat([&"cond"])
	_exec(c, [&"si", &"c_pv_bas", &"frapper", &"ennemi"])
	check(c.enemies[0].hp == 14, "condition fausse : ignorée")

	c = _combat([&"cond"])
	c.run.hp = 10
	_exec(c, [&"si", &"c_pv_bas", &"frapper", &"ennemi"])
	check(c.enemies[0].hp == 0, "condition vraie : x2 (et x1.25)")

	c = _combat()
	_exec(c, [&"bruler", &"ennemi"])
	check(c.enemies[0].hp == 8 and c.enemies[0].burn == 2, "brûlure en fin de tour (PV %d)" % c.enemies[0].hp)

	c = _combat([&"seq"], [], [&"dummy", &"dummy"])
	_exec(c, [&"frapper", &"ennemis", &"pv", &"frapper", &"ennemi"])
	# complexité 3 (seq + 2 base) -> x1.5 : 9 partout, puis 9 sur le premier
	check(c.enemies[0].hp == 0 and c.enemies[1].hp == 5, "séquence + ennemis[*] (%d, %d)" % [c.enemies[0].hp, c.enemies[1].hp])

	c = _combat()
	_exec(c, [&"proteger", &"moi"])
	check(c.run.hp == c.run.max_hp, "proteger moi absorbe l'attaque")


# ---------------------------------------------------------------- v0.2

func _test_v02() -> void:
	print("v0.2 : main, défausse, cible, aperçu, tutoriel")
	var c := _combat()
	check(c.hand.size() == 5, "main de 5 cartes")
	var h1 := c.hand[1]
	var h3 := c.hand[3]
	c.place_from_hand(1)
	c.place_from_hand(3)
	check(c.line.size() == 2 and c.line[0] == h1 and c.line[1] == h3, "indices stables : les cartes 2 puis 4 sont bien placées")
	c.place_from_hand(1)
	check(c.line.size() == 1 and c.line[0] == h3 and not c.hand_used[1], "retaper le même numéro retire la carte")
	c.clear_line()

	var before: Array = c.hand.duplicate()
	c.place_from_hand(0)
	var first := c.hand[0]
	c.place_keyword(Content.token(&"ennemi"))
	if first.category == "ACTION":
		c.execute()
		var kept := 0
		for t in before.slice(1):
			if c.hand.has(t):
				kept += 1
		check(kept == 4 and c.hand.size() == 5, "main persistante : 4 cartes gardées, 1 piochée")
	else:
		check(true, "main persistante (test sauté : pas d'action en position 1)")

	c = _combat()
	var n := c.hand.size()
	var old := c.hand[2]
	check(c.discard_from_hand(2) and c.discards_left == 2 and c.hand.size() == n, "défausse : remplacée sur place, 2 restantes")
	check(c.discard_pile.has(old.id), "la carte défaussée est dans la défausse")
	c.discards_left = 0
	check(not c.discard_from_hand(0), "plus de défausse disponible")

	c = _combat([], [], [&"dummy", &"dummy"])
	c.select_target(1)
	_exec(c, [&"frapper", &"ennemi"])
	check(c.enemies[0].hp == 14 and c.enemies[1].hp == 8, "sélection de la cible : le 2e ennemi est frappé")

	c = _combat([&"modif"])
	var hp := c.enemies[0].hp
	c.clear_line()
	for t in toks([&"puissant", &"frapper", &"ennemi"]):
		c.line.append(t)
		c.line_src.append(-1)
	var p := c.preview()
	check(p.ok and c.enemies[0].hp == hp and "TERMINÉ" in p.text, "aperçu sans effet sur le vrai combat : " + p.text)
	c.clear_line()
	for t in toks([&"ennemi", &"frapper"]):
		c.line.append(t)
		c.line_src.append(-1)
	check(not c.preview().ok, "aperçu d'une phrase invalide : refusé")

	c = _combat()
	_exec(c, [&"ennemi", &"frapper"])
	check(c.turn == 2 and c.run.hp < c.run.max_hp, "erreur : tour perdu")
	c = _combat([], [&"try_catch"])
	_exec(c, [&"ennemi", &"frapper"])
	check(c.turn == 1, "try_catch : première erreur interceptée")

	c = _combat([], [], [&"dummy_linter"])
	c.enemies[0].constraint = {"id": "max4", "text": "4 jetons maximum"}
	c.run.unlock_feature(&"seq")
	_exec(c, [&"frapper", &"ennemi", &"pv", &"frapper", &"ennemi"])
	check(c.turn == 2 and c.enemies[0].hp == 42, "linter : contrainte violée = échec")

	var rng := RandomNumberGenerator.new()
	var t := Combat.new(RunState.new(), Content.TUTORIAL_ENCOUNTER, rng, Combat.Mode.TUTORIAL)
	var msgs: Array = []
	t.tutorial_message.connect(func(m): msgs.append(m))
	t.start()
	check(t.has_intellisense() and msgs.size() == 1 and t.hand[0].id == &"frapper" and t.hand[1].id == &"proteger", "tutoriel : main scriptée, message, intellisense prêté")

	c = _combat([], [], [&"fork_bomb"])
	_exec(c, [])
	check(c.enemies.size() == 2 and c.enemies[1].name == "child_process", "fork_bomb crée un child_process")

	c = _combat([], [], [&"memory_leak"])
	var slots := c.max_slots()
	_exec(c, [&"proteger", &"moi"])
	_exec(c, [&"proteger", &"moi"])
	check(c.max_slots() == slots - 1, "memory_leak retire un emplacement")


# ---------------------------------------------------------------- v0.3

func _test_v03() -> void:
	print("v0.3 : complexité, variables, boucles, def")
	var run := _run_with([&"modif", &"cond"])
	var ast: Dictionary = SyntaxParser.new(run.rules()).parse(toks([&"si", &"c_brule", &"puissant", &"frapper", &"ennemi"])).ast
	var cx := Interpreter.complexity(ast, run)
	check(cx == 3 and is_equal_approx(Interpreter.complexity_multiplier(cx, run), 1.5), "complexité 3 -> x1.5")
	run.add_relic(&"optimiseur")
	check(is_equal_approx(Interpreter.complexity_multiplier(cx, run), 1.8), "optimiseur : x1.8")

	var c := _combat([&"vars"], [], [&"dummy_big"])
	_exec(c, [&"frapper", &"ennemi", &"store_a"])
	# complexité 2 : 6 * 1.25 = 7.5 -> 8 dégâts
	check(c.run.registers["A"] == 8, "->A garde les dégâts infligés (A=%d)" % c.run.registers["A"])
	var shield_before := c.player_shield
	_exec(c, [&"proteger", &"reg_a", &"moi"])
	check(c.run.registers["A"] == 0, "$A vide le registre après lecture")

	c = _combat([&"vars"])
	c.run.registers["A"] = 250
	_exec(c, [&"proteger", &"reg_a", &"moi", &"store_a"])
	# complexité 2 (store + base_reg) -> x1.25 : 313 de bouclier -> OVERFLOW -> 313 % 256 = 57
	check(c.run.registers["A"] == 57 and c.overflows == 1, "OVERFLOW 8 bits (A=%d)" % c.run.registers["A"])

	c = _combat([], [&"boucle_while"])
	c.run.hp = 20
	_exec(c, [&"tant_que", &"c_pv_bas", &"proteger", &"moi"])
	check(c.timeouts == 1, "tant_que jamais faux : TIMEOUT")

	c = _combat([], [&"boucle_while"])
	c.run.hp = 22
	_exec(c, [&"tant_que", &"c_pv_bas", &"reparer", &"moi"])
	check(c.timeouts == 0, "tant_que qui se termine (soin jusqu'à 50 %)")

	c = _combat([], [&"boucle_do_while"])
	_exec(c, [&"faire", &"frapper", &"ennemi", &"tant_que", &"c_pv_bas"])
	check(c.enemies[0].hp < 14 and c.timeouts == 0, "faire ... tant_que : exécuté au moins une fois")

	c = _combat([], [&"boucle_for"])
	_exec(c, [&"pour2", &"frapper", &"ennemi"])
	# complexité 2 -> 7.5 -> 8, deux fois = 16 >= 14
	check(c.enemies[0].hp == 0, "pour(2)")

	# def
	run = _run_with([&"def", &"modif"])
	check(run.can_define_function(), "def débloqué : on peut définir une fonction")
	check(not run.validate_function_body([&"ennemi", &"moi"]).ok, "corps sans carte refusé")
	check(not run.validate_function_body([&"ennemi", &"frapper"]).ok, "corps invalide refusé")
	var deck_size := run.deck.size()
	var body: Array = [&"puissant", &"frapper", &"ennemi"]
	check(run.validate_function_body(body).ok, "corps valide accepté")
	var f := run.define_function(body)
	check(run.deck.size() == deck_size - 1 and run.deck.has(f.id) and run.deck.count(&"frapper") == 3, "fusion : 2 cartes retirées, 1 fonction ajoutée")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	c = Combat.new(run, [&"dummy_big"], rng)
	c.start()
	c.clear_line()
	c.hand[0] = f
	c.place_from_hand(0)
	c.execute()
	# appel(1) + modif(1) + base(1) = 3 -> x1.5 ; @puissant x2 : 6 * 3 = 18
	check(c.enemies[0].hp == 34 - 18, "appel de fonction : 18 dégâts (PV %d)" % c.enemies[0].hp)
	check(c.exhausted.has(f.id), "la fonction s'épuise après l'appel")
