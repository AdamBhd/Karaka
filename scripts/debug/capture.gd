extends Node
## Outil de vérification : joue automatiquement et prend des captures d'écran.
## Lancer :  godot --path . -- --capture --out=/chemin/dossier --seed=3
## Pas utilisé en jeu normal.

var out_dir := "user://captures"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var main: Node = get_parent()
	await _frames(10)
	_shot("00_menu")
	_buttons(main.overlay_box)[0].pressed.emit()   # avec tutoriel
	await _frames(15)
	_shot("01_tutoriel")

	# tutoriel : frapper (touche 1) + ennemi (Q)
	main._on_place(0)
	main._on_keyword(0)
	await _frames(5)
	_shot("02_tutoriel_ligne")
	await main._on_execute()
	await _frames(5)
	# tour 3 : phrase invalide avec intellisense
	await main._on_execute()   # tour 2 : passe
	await _frames(5)
	main._on_keyword(1)  # moi
	var idx := _hand_index(GameState.combat, &"proteger")
	if idx >= 0:
		main._on_place(idx)
	await _frames(5)
	_shot("03_tutoriel_intellisense")
	await get_tree().create_timer(0.8).timeout

	# on termine le tutoriel et on saute au combat 2 avec plusieurs déblocages
	var c: Combat = GameState.combat
	c.clear_line()
	for e in c.enemies:
		e.hp = 1
	main._on_place(_hand_index(c, &"frapper"))
	main._on_keyword(0)
	await main._on_execute()
	await _frames(10)

	# combat 1 (deux process_zombie) : résolution du tour en étapes visibles
	c = GameState.combat
	c.hand[0] = Content.token(&"proteger")
	c.changed.emit()
	main._on_place(0)
	main._on_keyword(1)   # moi
	main._on_execute()    # pas d'await : on capture pendant la résolution
	await get_tree().create_timer(0.4).timeout
	_shot("04a_bouclier_apres_phrase")
	await _wait_acting(0)
	_shot("04b_ennemi_1_agit")
	await _wait_acting(1)
	_shot("04c_ennemi_2_agit")
	await _wait_resolved()
	await _frames(5)
	_shot("04d_nouveau_tour")

	c = GameState.combat
	for e in c.enemies:
		e.hp = 0
	c.enemies[0].hp = 1
	c.target_index = 0
	c.clear_line()
	var fi := _hand_index(c, &"frapper")
	if fi < 0:
		c.hand[0] = Content.token(&"frapper")
		fi = 0
	main._on_place(fi)
	main._on_keyword(0)
	await main._on_execute()
	await _frames(10)
	_shot("04_recompense")
	var run := GameState.run
	run.unlock_feature(&"vars")
	run.unlock_feature(&"cond")
	run.unlock_feature(&"seq")
	run.add_relic(&"intellisense")
	run.add_relic(&"boucle_while")
	run.unlock_feature(&"def")
	main._pending_feature = &"modif"
	main._finish_rewards(&"try_catch")
	await _frames(10)
	main._ide_add(&"si")
	main._ide_add(&"c_brule")
	main._ide_add(&"puissant")
	main._ide_add(&"frapper")
	main._ide_add(&"ennemi")
	await _frames(5)
	_shot("05_ide")
	main._ide_define()
	await _frames(15)

	c = GameState.combat
	c.hand[0] = Content.token(&"bruler")
	c.hand[1] = run.functions[&"fn1"]
	c.hand[2] = Content.token(&"proteger")
	c.changed.emit()
	await _frames(3)
	# bruler ennemi ->A ; f1() : la brûlure rend la condition vraie
	main._on_place(0)
	main._on_keyword(0)
	var kw := run.keywords()
	for i in kw.size():
		if kw[i].id == &"store_a":
			main._on_keyword(i)
	for i in kw.size():
		if kw[i].id == &"pv":
			main._on_keyword(i)
	main._on_place(1)
	await _frames(5)
	_shot("06_phrase_complexe")
	await main._on_execute()
	await _frames(8)
	_shot("07_execute")
	get_tree().quit()


## Attend que l'ennemi n° index soit mis en évidence (il va agir).
func _wait_acting(index: int) -> void:
	var main: Node = get_parent()
	for i in 600:
		if main._acting_enemy == index:
			return
		await get_tree().process_frame
	push_warning("capture : l'ennemi %d n'a jamais agi" % index)


## Attend la fin de la résolution du tour.
func _wait_resolved() -> void:
	var main: Node = get_parent()
	for i in 600:
		if not main._input_locked():
			return
		await get_tree().process_frame
	push_warning("capture : la résolution du tour ne se termine pas")


func _hand_index(c: Combat, id: StringName) -> int:
	for i in c.hand.size():
		if c.hand[i].id == id and not c.hand_used[i]:
			return i
	return -1


func _buttons(root: Node) -> Array:
	var out: Array = []
	for child in root.get_children():
		if child is Button:
			out.append(child)
	return out


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join(shot_name + ".png")
	img.save_png(path)
	print("capture : ", path)
