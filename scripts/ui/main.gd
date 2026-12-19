extends Control
## Interface "terminal". Construite entièrement en code pour rester lisible et facile à modifier.
## Clavier :
##   1-9          placer une carte de la main (retaper le chiffre la retire)
##   Maj + 1-9    défausser la carte (gc)
##   Q W E R ...  placer un mot-clé
##   Tab          changer de cible
##   Retour arr.  retirer le dernier jeton · Échap vider la ligne · Entrée exécuter

const BG := Color("#070a08")
const PANEL := Color("#0a120d")
const FG := Color("#b8ffcb")
const DIM := Color("#4f7a5e")
const FAINT := Color("#1f3a2a")
const ERR := Color("#ff4d4d")
const WARN := Color("#ffb347")
const OK_COL := Color("#4cff7a")
const ENEMY_COL := Color("#ff9e5e")
## Réservée à la résolution du tour : ennemi qui s'exécute, badge de phase. Ne pas réutiliser ailleurs.
const EXEC_COL := Color("#ffe066")
## Boutons désactivés : lisibles, mais clairement éteints.
const DISABLED_FG := Color("#5c6f63")
const DISABLED_BG := Color("#0c110e")
const DISABLED_BORDER := Color("#2a3a30")
## Opacité de la main et des mots-clés pendant la résolution du tour.
const LOCKED_ALPHA := 0.35
const CAT_COLORS := {
	"ACTION": Color("#4cff7a"),
	"CIBLE": Color("#4cd6ff"),
	"MODIF": Color("#ffb347"),
	"COND": Color("#ff6fd8"),
	"SI": Color("#c792ea"),
	"TANTQUE": Color("#c792ea"),
	"FAIRE": Color("#c792ea"),
	"SEP": Color("#f2f26b"),
	"BOUCLE": Color("#f2f26b"),
	"STORE": Color("#7fdbca"),
	"REG": Color("#7fdbca"),
	"FUNC": Color("#ffd75e"),
}
const LEGEND := [["ACTION", "ACTION"], ["CIBLE", "CIBLE"], ["MODIF", "MODIF"], ["COND", "COND"], ["SI", "contrôle"], ["BOUCLE", "BOUCLE / ;"], ["STORE", "registres"], ["FUNC", "fonction"]]
const LOG_COLORS := {
	"cmd": Color("#ffffff"),
	"ok": Color("#4cff7a"),
	"err": Color("#ff4d4d"),
	"info": Color("#6f9a7e"),
	"enemy": Color("#ff9e5e"),
	"dmg": Color("#f2f26b"),
}

var combat: Combat
var font: Font
var sfx: SfxPlayer

var shake_root: Control
var header: RichTextLabel
var grammar_box: RichTextLabel
var relic_box: RichTextLabel
var deck_label: Label
var tutorial_panel: PanelContainer
var tutorial_label: Label
var enemy_row: HBoxContainer
var enemy_panels: Array[Control] = []
var log_box: RichTextLabel
var status_label: RichTextLabel
var line_row: HBoxContainer
var keyword_row: HFlowContainer
var hand_row: HFlowContainer
var hand_title: Label
var exec_button: Button
var clear_button: Button
var fx_layer: Control
var flash: ColorRect
var overlay: Control
var overlay_box: VBoxContainer

var _pending_feature: StringName = &""
var _relic_choices: Array = []
var _ide_body: Array[StringName] = []
var _keywords: Array[TokenDef] = []
## Résolution du tour en cours d'affichage (entrées bloquées), et ennemi qui agit (-1 sinon).
var _resolving_ui: bool = false
var _acting_enemy: int = -1


func _ready() -> void:
	_build_theme()
	_build_layout()
	sfx = SfxPlayer.new()
	add_child(sfx)
	EventBus.combat_started.connect(_on_combat_started)
	EventBus.reward_offered.connect(_on_reward_offered)
	EventBus.ide_requested.connect(_on_ide_requested)
	EventBus.run_ended.connect(_on_run_ended)
	if "--capture" in OS.get_cmdline_user_args():
		var cap: Node = load("res://scripts/debug/capture.gd").new()
		add_child(cap)
	_show_start_menu()


func _show_start_menu() -> void:
	log_box.clear()
	_append("SYNTAX_POC v0.3  ·  compilateur de combat", "cmd")
	_append("chaque attaque est une phrase. une phrase invalide ne fait rien et ton tour est perdu.", "info")
	_clear_overlay()
	overlay_box.add_child(_overlay_title("// SYNTAX_POC v0.3", "Premier lancement? Le tutoriel prend 4 tours."))
	var a := _choice_button("> commencer avec le tutoriel")
	a.pressed.connect(_start_run.bind(true))
	overlay_box.add_child(a)
	var b := _choice_button("> commencer sans tutoriel")
	b.pressed.connect(_start_run.bind(false))
	overlay_box.add_child(b)
	overlay.visible = true


func _start_run(tutorial: bool) -> void:
	sfx.play("enter")
	overlay.visible = false
	_clear_overlay()
	GameState.new_run(_seed_from_args(), tutorial)


func _seed_from_args() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			return int(a.trim_prefix("--seed="))
	return -1


# ================================================================ construction de l'interface

func _build_theme() -> void:
	# Police intégrée au projet (le navigateur n'a pas accès aux polices installées sur l'ordinateur).
	font = load("res://fonts/DejaVuSansMono.ttf")
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 15
	th.set_color("font_color", "Label", FG)
	th.set_color("default_color", "RichTextLabel", FG)
	th.set_color("font_color", "Button", FG)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", DISABLED_FG)
	th.set_stylebox("normal", "Button", _box(PANEL, DIM))
	th.set_stylebox("hover", "Button", _box(Color("#13261a"), FG))
	th.set_stylebox("pressed", "Button", _box(Color("#1c3a26"), FG))
	th.set_stylebox("disabled", "Button", _box(DISABLED_BG, DISABLED_BORDER))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_stylebox("panel", "PanelContainer", _box(PANEL, FAINT))
	th.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	th.set_stylebox("panel", "TooltipPanel", _box(Color("#0d1a12"), FG))
	th.set_color("font_color", "TooltipLabel", FG)
	theme = th


func _box(bg: Color, border: Color, width: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


func _build_layout() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	shake_root = Control.new()
	shake_root.set_anchors_preset(PRESET_FULL_RECT)
	add_child(shake_root)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	shake_root.add_child(margin)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	margin.add_child(cols)

	# -------- colonne de gauche : grammaire, reliques, légende
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(320, 0)
	left.add_theme_constant_override("separation", 4)
	cols.add_child(left)

	left.add_child(_title("// GRAMMAIRE"))
	grammar_box = _rich()
	grammar_box.fit_content = true
	grammar_box.add_theme_font_size_override("normal_font_size", 13)
	left.add_child(_panel(grammar_box))

	left.add_child(_title("// RELIQUES"))
	relic_box = _rich()
	relic_box.size_flags_vertical = SIZE_EXPAND_FILL
	relic_box.add_theme_font_size_override("normal_font_size", 13)
	var relic_panel := _panel(relic_box)
	relic_panel.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(relic_panel)

	left.add_child(_title("// CATÉGORIES"))
	var legend := _rich()
	legend.fit_content = true
	legend.add_theme_font_size_override("normal_font_size", 13)
	var parts: PackedStringArray = []
	for i in LEGEND.size():
		var entry: Array = LEGEND[i]
		parts.append("[color=#%s]■ %s[/color]" % [CAT_COLORS[entry[0]].to_html(false), entry[1]])
	legend.text = "  ".join(parts.slice(0, 4)) + "\n" + "  ".join(parts.slice(4))
	left.add_child(_panel(legend))

	deck_label = Label.new()
	deck_label.add_theme_color_override("font_color", DIM)
	deck_label.add_theme_font_size_override("font_size", 13)
	left.add_child(deck_label)
	var help := Label.new()
	help.text = "1-9 carte · Maj+1-9 défausser · Q W E... mot-clé\nTab cible · Retour arr. retirer · Échap vider"
	help.add_theme_color_override("font_color", FAINT.lightened(0.25))
	help.add_theme_font_size_override("font_size", 12)
	left.add_child(help)

	# -------- colonne de droite : combat
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)

	header = _rich()
	header.fit_content = true
	header.add_theme_font_size_override("normal_font_size", 16)
	right.add_child(header)

	tutorial_panel = PanelContainer.new()
	tutorial_panel.add_theme_stylebox_override("panel", _box(Color("#1a1a08"), CAT_COLORS["SEP"], 1))
	tutorial_label = Label.new()
	tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_label.add_theme_color_override("font_color", CAT_COLORS["SEP"])
	tutorial_label.add_theme_font_size_override("font_size", 14)
	tutorial_panel.add_child(tutorial_label)
	tutorial_panel.visible = false
	right.add_child(tutorial_panel)

	enemy_row = HBoxContainer.new()
	enemy_row.add_theme_constant_override("separation", 10)
	enemy_row.custom_minimum_size = Vector2(0, 118)
	right.add_child(enemy_row)

	log_box = _rich()
	log_box.scroll_following = true
	log_box.size_flags_vertical = SIZE_EXPAND_FILL
	log_box.add_theme_font_size_override("normal_font_size", 13)
	var log_panel := _panel(log_box)
	log_panel.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(log_panel)

	status_label = _rich()
	status_label.fit_content = true
	status_label.add_theme_font_size_override("normal_font_size", 13)
	right.add_child(status_label)

	var cmd := HBoxContainer.new()
	cmd.add_theme_constant_override("separation", 6)
	right.add_child(cmd)
	var prompt := Label.new()
	prompt.text = "$"
	prompt.add_theme_font_size_override("font_size", 22)
	cmd.add_child(prompt)
	line_row = HBoxContainer.new()
	line_row.size_flags_horizontal = SIZE_EXPAND_FILL
	line_row.add_theme_constant_override("separation", 5)
	line_row.custom_minimum_size = Vector2(0, 36)
	cmd.add_child(line_row)
	clear_button = Button.new()
	clear_button.text = "effacer"
	clear_button.pressed.connect(_on_clear)
	clear_button.focus_mode = FOCUS_NONE
	cmd.add_child(clear_button)
	exec_button = Button.new()
	exec_button.text = "EXÉCUTER [Entrée]"
	exec_button.add_theme_stylebox_override("normal", _box(Color("#0f2416"), OK_COL, 2))
	exec_button.pressed.connect(_on_execute)
	exec_button.focus_mode = FOCUS_NONE
	cmd.add_child(exec_button)

	right.add_child(_title("// MOTS-CLÉS  (toujours disponibles)"))
	keyword_row = HFlowContainer.new()
	keyword_row.add_theme_constant_override("h_separation", 6)
	keyword_row.add_theme_constant_override("v_separation", 6)
	right.add_child(keyword_row)

	hand_title = _title("// MAIN")
	right.add_child(hand_title)
	hand_row = HFlowContainer.new()
	hand_row.add_theme_constant_override("h_separation", 6)
	hand_row.add_theme_constant_override("v_separation", 6)
	hand_row.custom_minimum_size = Vector2(0, 36)
	right.add_child(hand_row)

	# -------- couches par-dessus : effets, voile CRT, écrans de choix
	fx_layer = Control.new()
	fx_layer.set_anchors_preset(PRESET_FULL_RECT)
	fx_layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fx_layer)

	flash = ColorRect.new()
	flash.set_anchors_preset(PRESET_FULL_RECT)
	flash.color = Color(1, 0.1, 0.1, 0.0)
	flash.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(flash)

	overlay = ColorRect.new()
	(overlay as ColorRect).color = Color(0, 0, 0, 0.85)
	overlay.set_anchors_preset(PRESET_FULL_RECT)
	overlay.visible = false
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	overlay.add_child(center)
	var box_panel := PanelContainer.new()
	box_panel.add_theme_stylebox_override("panel", _box(PANEL, FG, 2))
	center.add_child(box_panel)
	overlay_box = VBoxContainer.new()
	overlay_box.add_theme_constant_override("separation", 8)
	overlay_box.custom_minimum_size = Vector2(720, 0)
	box_panel.add_child(overlay_box)

	var crt := ColorRect.new()
	crt.set_anchors_preset(PRESET_FULL_RECT)
	crt.mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/crt.gdshader")
	crt.material = mat
	add_child(crt)


func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", DIM)
	l.add_theme_font_size_override("font_size", 13)
	return l


func _rich() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.scroll_active = true
	r.selection_enabled = false
	return r


func _panel(child: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_child(child)
	return p


static func _hex(c: Color) -> String:
	return c.to_html(false)


func _colored(t: TokenDef) -> String:
	var col: Color = CAT_COLORS.get(t.category, FG)
	return "[color=#%s]%s[/color]" % [_hex(col), _escape(t.label)]


# ================================================================ rafraîchissement

func _on_combat_started(c: Combat) -> void:
	combat = c
	# une résolution du combat précédent a pu être interrompue pendant une pause :
	# le nouveau combat commence toujours avec les entrées libres et sans effets résiduels
	_resolving_ui = false
	_acting_enemy = -1
	_clear_fx()
	combat.log_line.connect(_append)
	combat.changed.connect(_refresh)
	combat.command_failed.connect(_on_command_failed)
	combat.command_succeeded.connect(_on_command_succeeded)
	combat.player_hit.connect(_on_player_hit)
	combat.enemy_hit.connect(_on_enemy_hit)
	combat.tutorial_message.connect(_on_tutorial_message)
	tutorial_panel.visible = combat.mode == Combat.Mode.TUTORIAL
	_append("", "info")
	if combat.mode == Combat.Mode.TUTORIAL:
		_append("=== tutoriel ===", "cmd")
	else:
		_append("=== combat %d/%d ===" % [GameState.run.encounter_index + 1, Content.encounter_count()], "cmd")


func _refresh() -> void:
	if combat == null:
		return
	var run := GameState.run
	var hp_col: Color = ERR if run.hp * 2 < run.max_hp else FG
	var stage := "tutoriel" if combat.mode == Combat.Mode.TUTORIAL else "combat %d/%d" % [run.encounter_index + 1, Content.encounter_count()]
	var shield_col: Color = CAT_COLORS["CIBLE"] if combat.player_shield > 0 else DIM
	var t := "[color=#%s]%s[/color]  PV [color=#%s]%s %d/%d[/color]  bouclier [color=#%s]%d[/color]  tour %d  gc %d" % [
		_hex(DIM), stage, _hex(hp_col), _bar(run.hp, run.max_hp, 12), run.hp, run.max_hp,
		_hex(shield_col), combat.player_shield, combat.turn, combat.discards_left,
	]
	if run.has_feature(&"vars"):
		t += "  [color=#%s]A=%d B=%d[/color]" % [_hex(CAT_COLORS["STORE"]), run.registers["A"], run.registers["B"]]
	if combat.catch_available:
		t += "  [color=#%s]try_catch[/color]" % _hex(OK_COL)
	t += "  " + _phase_badge()
	header.text = t
	_refresh_grammar()
	_refresh_relics()
	_refresh_enemies()
	_refresh_line()
	_refresh_keywords()
	_refresh_hand()
	_refresh_status()
	deck_label.text = "pioche %d · défausse %d · épuisées %d · deck %d" % [combat.draw_pile.size(), combat.discard_pile.size(), combat.exhausted.size(), run.deck.size()]


## Badge de phase à droite de l'en-tête : sobre pendant le tour du joueur, inversé pendant la résolution.
func _phase_badge() -> String:
	if combat.over:
		return ""
	if not _input_locked():
		return "[color=#%s][lb]TOUR JOUEUR][/color]" % _hex(DIM)
	if _acting_enemy >= 0:
		return _inverted(" TOUR ENNEMI ", EXEC_COL)
	return _inverted(" FIN DU TOUR ", WARN)


## Texte sombre sur fond coloré (repère qui ne dépend pas seulement de la teinte).
func _inverted(text: String, bg: Color) -> String:
	return "[bgcolor=#%s][color=#%s]%s[/color][/bgcolor]" % [_hex(bg), _hex(BG), _escape(text)]


func _refresh_grammar() -> void:
	var lines: PackedStringArray = []
	for r in GameState.run.rules():
		lines.append(_rule_bbcode(r))
	grammar_box.text = "\n".join(lines)


func _rule_bbcode(r: GrammarRule) -> String:
	var parts: PackedStringArray = []
	for sym in r.rhs:
		if CAT_COLORS.has(sym):
			parts.append("[color=#%s]%s[/color]" % [_hex(CAT_COLORS[sym]), _sym_label(sym)])
		else:
			parts.append(sym)
	return "%s := %s" % [r.lhs.rpad(6), " ".join(parts)]


func _sym_label(sym: String) -> String:
	match sym:
		"SI":
			return "si"
		"TANTQUE":
			return "tant_que"
		"FAIRE":
			return "faire"
		"SEP":
			return ";"
		"STORE":
			return "->X"
		"REG":
			return "$X"
	return sym


func _refresh_relics() -> void:
	var run := GameState.run
	var lines: PackedStringArray = []
	for f in run.feature_ids:
		var feat: Dictionary = Content.features()[f]
		lines.append("[color=#%s]+ %s[/color]" % [_hex(OK_COL), feat["name"]])
	for id in run.relic_ids:
		var relic: Dictionary = Content.relics()[id]
		lines.append("[color=#%s]%s[/color]\n[color=#%s]%s[/color]" % [_hex(WARN), relic["name"], _hex(DIM), relic["desc"]])
	for f in run.functions.values():
		lines.append("[color=#%s]%s[/color] [color=#%s]%s[/color]" % [_hex(CAT_COLORS["FUNC"]), f.label, _hex(DIM), f.description.get_slice("\n", 0)])
	relic_box.text = "[color=#%s](aucune)[/color]" % _hex(DIM) if lines.is_empty() else "\n".join(lines)


func _refresh_enemies() -> void:
	for child in enemy_row.get_children():
		child.queue_free()
	enemy_panels.clear()
	var target := combat.current_target()
	for i in combat.enemies.size():
		var e := combat.enemies[i]
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(196 if combat.enemies.size() > 3 else 260, 0)
		var selected := i == target and e.alive()
		var acting := i == _acting_enemy and e.alive()
		var border: Color = FAINT if not e.alive() else (Color.WHITE if selected else (ERR if e.kind == "boss" else ENEMY_COL))
		var bg: Color = Color("#101a12") if selected else PANEL
		var width := 2 if selected else 1
		if acting:
			border = EXEC_COL
			bg = Color("#1c1a08")
			width = 3
		p.add_theme_stylebox_override("panel", _box(bg, border, width))
		p.mouse_filter = MOUSE_FILTER_STOP
		p.gui_input.connect(_on_enemy_input.bind(i))
		p.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		var r := _rich()
		r.fit_content = true
		r.scroll_active = false
		r.mouse_filter = MOUSE_FILTER_IGNORE
		r.add_theme_font_size_override("normal_font_size", 13)
		var t: String
		if e.alive():
			var tag := "  [color=#%s]< cible[/color]" % _hex(Color.WHITE) if selected else ""
			t = "[color=#%s]> %s.exe[/color]%s\nPV %s %d/%d" % [_hex(ENEMY_COL), e.name, tag, _bar(e.hp, e.max_hp, 10), e.hp, e.max_hp]
			var status: PackedStringArray = []
			if e.shield > 0:
				status.append("[color=#%s]bouclier %d[/color]" % [_hex(CAT_COLORS["CIBLE"]), e.shield])
			if e.burn > 0:
				status.append("[color=#%s]brûlure %d[/color]" % [_hex(CAT_COLORS["SEP"]), e.burn])
			if not status.is_empty():
				t += "\n" + "  ".join(status)
			if acting:
				# l'intention en cours d'exécution, en badge inversé (lisible sans la couleur)
				t += "\n%s %s" % [_inverted(">> exécute", EXEC_COL), e.intent_text()]
			else:
				t += "\n[color=#%s]intention :[/color] %s" % [_hex(DIM), e.intent_text()]
			if not e.constraint.is_empty():
				t += "\n[color=#%s]LINT : %s[/color]" % [_hex(CAT_COLORS["COND"]), e.constraint["text"]]
		else:
			t = "[color=#%s]> %s.exe\n[lb]processus terminé][/color]" % [_hex(FAINT), e.name]
		r.text = t
		p.add_child(r)
		enemy_row.add_child(p)
		enemy_panels.append(p)


func _refresh_line() -> void:
	for child in line_row.get_children():
		child.queue_free()
	for i in combat.max_slots():
		if i < combat.line.size():
			var b := _token_button(combat.line[i], "")
			b.tooltip_text += "\n(clic pour retirer)"
			b.disabled = _input_locked()
			b.pressed.connect(_on_unplace.bind(i))
			line_row.add_child(b)
		else:
			var l := Label.new()
			l.text = "[ __ ]"
			l.add_theme_color_override("font_color", FAINT)
			line_row.add_child(l)
	exec_button.disabled = combat.over or _input_locked()
	clear_button.disabled = combat.over or _input_locked() or combat.line.is_empty()


func _refresh_keywords() -> void:
	for child in keyword_row.get_children():
		child.queue_free()
	_keywords = GameState.run.keywords()
	keyword_row.modulate.a = LOCKED_ALPHA if _input_locked() else 1.0
	var full := combat.line.size() >= combat.max_slots()
	for i in _keywords.size():
		var key := Content.KEYWORD_KEYS[i] if i < Content.KEYWORD_KEYS.length() else ""
		var b := _token_button(_keywords[i], key)
		b.disabled = full or combat.over or _input_locked()
		b.pressed.connect(_on_keyword.bind(i))
		keyword_row.add_child(b)


func _refresh_hand() -> void:
	for child in hand_row.get_children():
		child.queue_free()
	if _input_locked():
		hand_title.text = "// MAIN  [verrouillé jusqu'à ton prochain tour]"
	else:
		hand_title.text = "// MAIN  (clic droit ou Maj+chiffre : défausser · %d restante(s))" % combat.discards_left
	hand_row.modulate.a = LOCKED_ALPHA if _input_locked() else 1.0
	var full := combat.line.size() >= combat.max_slots()
	for i in combat.hand.size():
		var key := str(i + 1) if i < 9 else ""
		var b := _token_button(combat.hand[i], key)
		if combat.hand_used[i]:
			b.modulate = Color(1, 1, 1, 0.3)
			b.tooltip_text += "\n(sur la ligne : clic pour la retirer)"
			b.disabled = _input_locked()
		else:
			b.disabled = full or combat.over or _input_locked()
		b.pressed.connect(_on_place.bind(i))
		b.gui_input.connect(_on_hand_input.bind(i))
		hand_row.add_child(b)


func _refresh_status() -> void:
	if combat.over:
		status_label.text = ""
		return
	if _input_locked():
		if _acting_enemy >= 0 and _acting_enemy < combat.enemies.size():
			status_label.text = "[color=#%s]tour ennemi : %s.exe s'exécute...[/color]" % [_hex(EXEC_COL), _escape(combat.enemies[_acting_enemy].name)]
		else:
			status_label.text = "[color=#%s]fin du tour joueur...[/color]" % _hex(WARN)
		return
	if combat.has_intellisense() and not combat.line.is_empty():
		var p := combat.preview()
		if p["ok"]:
			status_label.text = "[color=#%s]intellisense : compile · complexité %d · x%s[/color]\n[color=#%s]aperçu : %s[/color]" % [
				_hex(OK_COL), p["complexity"], Combat._fmt(p["multiplier"]), _hex(FG), _escape(p["text"])]
		else:
			status_label.text = "[color=#%s]intellisense : %s[/color]" % [_hex(ERR), _escape(p["error"])]
		return
	if combat.last_error != "":
		status_label.text = "[color=#%s]%s[/color]" % [_hex(ERR), _escape(combat.last_error)]
	else:
		status_label.text = "[color=#%s]construis ta phrase, puis Entrée[/color]" % _hex(DIM)


func _token_button(tok: TokenDef, key: String) -> Button:
	var b := Button.new()
	var col: Color = CAT_COLORS.get(tok.category, FG)
	b.text = ("%s %s" % [key, tok.label]) if key != "" else tok.label
	var kind := "mot-clé" if tok.keyword else ("fonction" if tok.category == "FUNC" else "carte")
	b.tooltip_text = "%s  ·  %s (%s)\n%s" % [tok.label, tok.category, kind, tok.description]
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_hover_color", col.lightened(0.4))
	b.add_theme_color_override("font_disabled_color", col.darkened(0.55))
	var border := col.darkened(0.45)
	var normal := _box(PANEL, border)
	if tok.keyword:
		normal = _box(Color("#070b09"), border.darkened(0.2))
		normal.border_width_bottom = 2
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", _box(Color("#13261a"), col))
	b.add_theme_stylebox_override("pressed", _box(Color("#1c3a26"), col))
	b.add_theme_stylebox_override("disabled", _box(Color("#070a08"), border.darkened(0.5)))
	b.add_theme_font_size_override("font_size", 14)
	b.focus_mode = FOCUS_NONE
	return b


func _bar(value: int, maximum: int, width: int) -> String:
	var filled := 0 if maximum <= 0 else clampi(int(round(float(value) / maximum * width)), 0, width)
	return "[lb]" + "#".repeat(filled) + "-".repeat(width - filled) + "]"


func _append(text: String, kind: String) -> void:
	var col: Color = LOG_COLORS.get(kind, FG)
	log_box.append_text("[color=#%s]%s[/color]\n" % [_hex(col), _escape(text)])


func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


# ================================================================ entrées

## Vrai pendant la résolution du tour : toutes les entrées du joueur sont ignorées.
func _input_locked() -> bool:
	return _resolving_ui or (combat != null and combat.resolving)


func _on_place(i: int) -> void:
	if combat and not _input_locked() and combat.place_from_hand(i):
		sfx.play("key", -4.0)


func _on_keyword(i: int) -> void:
	if combat and not _input_locked() and i < _keywords.size() and combat.place_keyword(_keywords[i]):
		sfx.play("key", -6.0)


func _on_unplace(i: int) -> void:
	if combat and not _input_locked() and combat.unplace(i):
		sfx.play("key", -8.0)


func _on_discard(i: int) -> void:
	if combat and not _input_locked() and combat.discard_from_hand(i):
		sfx.play("shield", -4.0)


func _on_clear() -> void:
	if combat and not _input_locked() and not combat.line.is_empty():
		combat.clear_line()
		sfx.play("key", -8.0)


## Joue la phrase, puis la fin du tour étape par étape (avec des pauses pour voir chaque effet).
## Peut être attendue (await) : elle se termine quand le joueur peut rejouer.
func _on_execute() -> void:
	if combat == null or combat.over or overlay.visible or _input_locked():
		return
	sfx.play("enter")
	var c := combat
	_resolving_ui = true
	c.play_line()
	_refresh()   # en-tête à jour : bouclier, registres, PV après la phrase
	if c.resolving:
		await _pause(Content.TURN_PAUSE_AFTER_LINE)
	# Après chaque pause, si un autre combat a commencé (victoire par la brûlure au tutoriel,
	# défaite puis nouvelle run, récompense choisie vite), cette coroutine s'arrête sans
	# toucher à _resolving_ui ni à _acting_enemy : ils appartiennent au nouveau combat.
	while c.resolving and combat == c:
		var next := c.upcoming_step()
		match next["step"]:
			Combat.Step.END_OF_PLAYER_TURN:
				var has_effect := _end_of_turn_has_effect(c)
				c.next_step()
				if has_effect and c.resolving and combat == c:
					await _pause(Content.TURN_PAUSE_AFTER_BURN)
			Combat.Step.ENEMY:
				_acting_enemy = next["index"]
				_refresh()
				await _pause(Content.TURN_PAUSE_BEFORE_ENEMY)
				if combat != c:
					return
				c.next_step()
				if c.resolving and combat == c:
					await _pause(Content.TURN_PAUSE_AFTER_ENEMY)
				if combat != c:
					return
				_acting_enemy = -1
			_:
				c.next_step()
	if combat != c:
		return
	_acting_enemy = -1
	_resolving_ui = false
	_refresh()


## La brûlure ou garbage_collector vont-ils faire quelque chose? (sinon, pas de pause)
func _end_of_turn_has_effect(c: Combat) -> bool:
	if c.run.has_relic(&"garbage_collector") and c.hand.size() > 0:
		return true
	for e in c.enemies:
		if e.alive() and e.burn > 0:
			return true
	return false


func _pause(seconds: float) -> void:
	if not is_inside_tree():
		return
	await get_tree().create_timer(seconds).timeout


func _on_hand_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		_on_discard(i)


func _on_enemy_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if combat and not _input_locked():
			combat.select_target(i)
			sfx.play("key", -10.0)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.is_pressed() or event.is_echo() or overlay.visible or combat == null:
		return
	if _input_locked():
		get_viewport().set_input_as_handled()   # entrées ignorées pendant la résolution du tour
		return
	var k := event as InputEventKey
	var handled := true
	match k.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_on_execute()
		KEY_BACKSPACE:
			if not combat.line.is_empty():
				_on_unplace(combat.line.size() - 1)
		KEY_ESCAPE:
			_on_clear()
		KEY_TAB:
			combat.cycle_target()
		_:
			handled = false
			var digit := -1
			if k.keycode >= KEY_1 and k.keycode <= KEY_9:
				digit = k.keycode - KEY_1
			elif k.keycode >= KEY_KP_1 and k.keycode <= KEY_KP_9:
				digit = k.keycode - KEY_KP_1
			if digit >= 0:
				handled = true
				if k.shift_pressed:
					_on_discard(digit)
				else:
					_on_place(digit)
			else:
				var letter := OS.get_keycode_string(k.keycode).to_upper()
				var idx := Content.KEYWORD_KEYS.find(letter) if letter.length() == 1 else -1
				if idx >= 0:
					handled = true
					_on_keyword(idx)
	if handled:
		get_viewport().set_input_as_handled()


# ================================================================ effets

func _on_tutorial_message(text: String) -> void:
	tutorial_label.text = text
	tutorial_panel.visible = true


func _on_command_failed(_message: String) -> void:
	sfx.play("error")
	_shake(10.0, 0.3)
	_flash(Color(1, 0.1, 0.1), 0.25)


func _on_command_succeeded() -> void:
	sfx.play("compile", -2.0)


func _on_player_hit(amount: int) -> void:
	if amount <= 0:
		sfx.play("shield", -6.0)
		return
	sfx.play("hit")
	_shake(6.0 + amount * 0.4, 0.25)
	_flash(Color(1, 0.2, 0.1), 0.15)
	_float_text(header.global_position + Vector2(220, 0), "-%d" % amount, ERR)


func _on_enemy_hit(index: int, amount: int) -> void:
	if index < 0 or index >= enemy_panels.size():
		return
	var p := enemy_panels[index]
	if not is_instance_valid(p):
		return
	sfx.play("hit", -3.0)
	_shake(3.0 + amount * 0.2, 0.15)
	_float_text(p.global_position + Vector2(p.size.x * 0.6, 10), "-%d" % amount, CAT_COLORS["SEP"])
	_glitch(p)


func _shake(strength: float, duration: float) -> void:
	strength = minf(strength, 24.0)
	var tw := create_tween()
	var steps := 6
	for i in steps:
		var f := 1.0 - float(i) / steps
		tw.tween_property(shake_root, "position", Vector2(randf_range(-strength, strength), randf_range(-strength, strength)) * f, duration / steps)
	tw.tween_property(shake_root, "position", Vector2.ZERO, 0.04)


func _flash(color: Color, duration: float) -> void:
	flash.color = Color(color.r, color.g, color.b, 0.22)
	var tw := create_tween()
	tw.tween_property(flash, "color:a", 0.0, duration)


func _glitch(node: Control) -> void:
	var tw := create_tween()
	for i in 3:
		tw.tween_property(node, "modulate", Color(2.0, 0.6, 0.6, 1.0), 0.03)
		tw.tween_property(node, "modulate", Color(0.6, 2.0, 1.4, 0.8), 0.03)
	tw.tween_property(node, "modulate", Color.WHITE, 0.05)


func _float_text(pos: Vector2, text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", 28)
	fx_layer.add_child(l)
	l.position = pos
	var tw := l.create_tween()   # liée au texte : s'arrête s'il est retiré par _clear_fx()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", pos.y - 60, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


# ================================================================ récompenses

## Vide l'écran superposé avant d'en afficher un autre (ou de le fermer).
func _clear_overlay() -> void:
	_clear_fx()
	for child in overlay_box.get_children():
		overlay_box.remove_child(child)
		child.queue_free()


## Retire les textes flottants encore affichés (changement de combat, écran superposé).
func _clear_fx() -> void:
	for child in fx_layer.get_children():
		fx_layer.remove_child(child)
		child.queue_free()


func _on_reward_offered(feature_ids: Array, relic_ids: Array) -> void:
	sfx.play("win")
	_relic_choices = relic_ids
	_pending_feature = &""
	if feature_ids.is_empty():
		_show_relic_choice()
		return
	_clear_overlay()
	overlay_box.add_child(_overlay_title("// MISE À JOUR DU LANGAGE", "choisis ce que ton langage apprend"))
	for id in feature_ids:
		var f: Dictionary = Content.features()[id]
		var text := "%s\n%s" % [f["name"], f["desc"]]
		var extra := _token_list(f.get("cards", []), "+ cartes")
		extra += _token_list(f.get("keywords", []), "+ mots-clés")
		var b := _choice_button(text + extra)
		b.pressed.connect(_on_feature_chosen.bind(id))
		overlay_box.add_child(b)
	overlay.visible = true


func _token_list(ids: Array, prefix: String) -> String:
	if ids.is_empty():
		return ""
	var labels: PackedStringArray = []
	for t in ids:
		labels.append(Content.token(t).label)
	return "\n%s : %s" % [prefix, ", ".join(labels)]


func _on_feature_chosen(id: StringName) -> void:
	sfx.play("enter")
	_pending_feature = id
	_show_relic_choice()


func _show_relic_choice() -> void:
	if _relic_choices.is_empty():
		_finish_rewards(&"")
		return
	_clear_overlay()
	overlay_box.add_child(_overlay_title("// PATCH DISPONIBLE", "choisis une relique"))
	for id in _relic_choices:
		var relic: Dictionary = Content.relics()[id]
		var text := "%s\n%s" % [relic["name"], relic["desc"]]
		text += _token_list(relic.get("cards", []), "+ cartes")
		var b := _choice_button(text)
		b.pressed.connect(_finish_rewards.bind(id))
		overlay_box.add_child(b)
	overlay.visible = true


func _finish_rewards(relic_id: StringName) -> void:
	sfx.play("enter")
	overlay.visible = false
	_clear_overlay()
	GameState.choose_rewards(_pending_feature, relic_id)


# ================================================================ écran IDE (def)

func _on_ide_requested() -> void:
	_ide_body.clear()
	_show_ide()


func _show_ide() -> void:
	var run := GameState.run
	_clear_overlay()
	var fname := "f%d()" % (run.functions.size() + 1)
	overlay_box.add_child(_overlay_title("// IDE : def %s" % fname,
		"Fusionne des cartes de ton deck en une fonction (%d jetons max). Les cartes utilisées quittent ton deck; la fonction devient une seule carte qui s'épuise après chaque appel. Fonctions : %d/%d." % [
			Content.MAX_FUNCTION_LENGTH, run.functions.size(), run.max_functions()]))

	var body_label := _rich()
	body_label.fit_content = true
	body_label.add_theme_font_size_override("normal_font_size", 18)
	var parts: PackedStringArray = []
	for id in _ide_body:
		parts.append(_colored(run.token(id)))
	body_label.text = "def %s :  %s" % [fname, " ".join(parts) if not parts.is_empty() else "[color=#%s]...[/color]" % _hex(FAINT)]
	overlay_box.add_child(body_label)

	var status := _rich()
	status.fit_content = true
	var valid := false
	if _ide_body.is_empty():
		status.text = "[color=#%s]ajoute des jetons : le corps doit être une instr valide[/color]" % _hex(DIM)
	else:
		var v := run.validate_function_body(_ide_body)
		valid = v["ok"]
		if valid:
			var ast := run.function_ast(Content.make_function(&"tmp", fname, _ide_body))
			var cx := Interpreter.complexity(ast, run) + 1
			status.text = "[color=#%s]compile · complexité de l'appel %d · x%s[/color]" % [_hex(OK_COL), cx, Combat._fmt(Interpreter.complexity_multiplier(cx, run))]
		else:
			status.text = "[color=#%s]%s[/color]" % [_hex(ERR), _escape(v["error"])]
	overlay_box.add_child(status)

	overlay_box.add_child(_title("// CARTES DE TON DECK"))
	var cards := HFlowContainer.new()
	cards.add_theme_constant_override("h_separation", 6)
	cards.add_theme_constant_override("v_separation", 6)
	var seen := {}
	for id in run.deck:
		if seen.has(id) or run.token(id).category == "FUNC":
			continue
		seen[id] = true
		var avail := run.deck.count(id) - _ide_body.count(id)
		var b := _token_button(run.token(id), "")
		b.text = "%s x%d" % [run.token(id).label, avail]
		b.disabled = avail <= 0 or _ide_body.size() >= Content.MAX_FUNCTION_LENGTH
		b.pressed.connect(_ide_add.bind(id))
		cards.add_child(b)
	overlay_box.add_child(cards)

	overlay_box.add_child(_title("// MOTS-CLÉS"))
	var kws := HFlowContainer.new()
	kws.add_theme_constant_override("h_separation", 6)
	for k in run.keywords():
		var b := _token_button(k, "")
		b.disabled = _ide_body.size() >= Content.MAX_FUNCTION_LENGTH
		b.pressed.connect(_ide_add.bind(k.id))
		kws.add_child(b)
	overlay_box.add_child(kws)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	var back := Button.new()
	back.text = "retirer le dernier"
	back.disabled = _ide_body.is_empty()
	back.focus_mode = FOCUS_NONE
	back.pressed.connect(_ide_back)
	actions.add_child(back)
	var def_b := Button.new()
	def_b.text = "def %s" % fname
	def_b.disabled = not valid
	def_b.focus_mode = FOCUS_NONE
	def_b.add_theme_stylebox_override("normal", _box(Color("#0f2416"), OK_COL, 2))
	def_b.pressed.connect(_ide_define)
	actions.add_child(def_b)
	var skip := Button.new()
	skip.text = "passer"
	skip.focus_mode = FOCUS_NONE
	skip.pressed.connect(_ide_close)
	actions.add_child(skip)
	overlay_box.add_child(actions)
	overlay.visible = true


func _ide_add(id: StringName) -> void:
	sfx.play("key", -6.0)
	_ide_body.append(id)
	_show_ide()


func _ide_back() -> void:
	if not _ide_body.is_empty():
		_ide_body.pop_back()
	_show_ide()


func _ide_define() -> void:
	var f := GameState.run.define_function(_ide_body)
	sfx.play("compile")
	_append("def %s : fonction compilée et ajoutée à ton deck" % f.label, "ok")
	_ide_close()


func _ide_close() -> void:
	overlay.visible = false
	_clear_overlay()
	GameState.finish_ide()


# ================================================================ fin de run

func _on_run_ended(victory: bool) -> void:
	sfx.play("win" if victory else "lose")
	_clear_overlay()
	if victory:
		overlay_box.add_child(_overlay_title("// VICTOIRE", "tous les processus ennemis sont terminés. memory_leak est libéré."))
	else:
		overlay_box.add_child(_overlay_title("// SEGFAULT", "ton processus a été terminé au combat %d." % (GameState.run.encounter_index + 1)))
	var b := _choice_button("> nouvelle run")
	b.pressed.connect(_on_new_run)
	overlay_box.add_child(b)
	overlay.visible = true


func _on_new_run() -> void:
	overlay.visible = false
	_show_start_menu()


func _overlay_title(title: String, subtitle: String) -> Control:
	var v := VBoxContainer.new()
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 22)
	v.add_child(t)
	var s := Label.new()
	s.text = subtitle
	s.add_theme_color_override("font_color", DIM)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.custom_minimum_size = Vector2(700, 0)
	v.add_child(s)
	return v


func _choice_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(700, 0)
	b.focus_mode = FOCUS_NONE
	return b
