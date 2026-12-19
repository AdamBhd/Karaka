class_name Content
extends RefCounted
## Tout le contenu du jeu : jetons, règles, déblocages, reliques, ennemis, combats.
## Pour ajouter ou équilibrer quelque chose, c'est ici que ça se passe.

const BASE_RULES: Array[StringName] = [&"prog_stmt", &"stmt_instr", &"instr_base"]
const BASE_KEYWORDS: Array[StringName] = [&"ennemi", &"moi"]
## Ordre d'affichage des mots-clés et touches associées.
const KEYWORD_ORDER: Array[StringName] = [&"ennemi", &"moi", &"si", &"tant_que", &"faire", &"pv", &"reg_a", &"reg_b", &"store_a", &"store_b"]
const KEYWORD_KEYS := "QWERTYUIOP"

const STARTING_DECK: Array[StringName] = [
	&"frapper", &"frapper", &"frapper", &"frapper",
	&"bruler", &"bruler",
	&"proteger", &"proteger", &"proteger",
	&"reparer",
	&"ennemis", &"ennemis",
]

const ENCOUNTERS := [
	[&"zombie", &"zombie"],
	[&"firewall"],
	[&"linter"],
	[&"fork_bomb"],
	[&"memory_leak"],
]
const TUTORIAL_ENCOUNTER := [&"hello_world"]

## Ordre de pioche du tutoriel (le dernier de la liste est pioché en premier).
const TUTORIAL_DECK: Array[StringName] = [
	&"frapper", &"bruler", &"proteger", &"frapper",
	&"reparer", &"frapper", &"bruler", &"proteger", &"frapper",
]

const REGISTER_MAX := 255
const LOOP_MAX_ITERATIONS := 5
const TIMEOUT_DAMAGE := 6
const COMPLEXITY_STEP := 0.25
const DISCARDS_PER_COMBAT := 3
const MAX_FUNCTIONS := 2
const MAX_FUNCTION_LENGTH := 5

## Rythme de la résolution d'un tour dans l'interface (secondes). Aucun effet sur la logique.
const TURN_PAUSE_AFTER_LINE := 0.8       # après la phrase du joueur, avant la suite du tour
const TURN_PAUSE_AFTER_BURN := 0.5       # après la brûlure des ennemis (si elle a eu lieu)
const TURN_PAUSE_BEFORE_ENEMY := 0.3     # l'ennemi est mis en évidence, puis il agit
const TURN_PAUSE_AFTER_ENEMY := 0.45     # entre deux ennemis

static var _tokens: Dictionary = {}
static var _rules: Dictionary = {}


# ================================================================ jetons

static func token(id: StringName) -> TokenDef:
	_ensure()
	return _tokens[id]


static func has_token(id: StringName) -> bool:
	_ensure()
	return _tokens.has(id)


static func _ensure() -> void:
	if not _tokens.is_empty():
		return
	# ---- cartes : ACTION
	_tok(&"frapper", "frapper()", "ACTION", "6 dégâts.", {"effect": "damage", "value": 6})
	_tok(&"bruler", "bruler()", "ACTION", "3 dégâts + 3 brûlure. La brûlure ignore le bouclier et fait des dégâts à chaque fin de tour (-1 par tour).", {"effect": "damage", "value": 3, "burn": 3})
	_tok(&"proteger", "proteger()", "ACTION", "5 bouclier. Le bouclier absorbe les dégâts jusqu'à ton prochain tour.", {"effect": "shield", "value": 5})
	_tok(&"reparer", "reparer()", "ACTION", "Rend 4 PV.", {"effect": "heal", "value": 4})
	# ---- cartes : CIBLE spéciale
	_tok(&"ennemis", "ennemis[*]", "CIBLE", "Tous les ennemis.", {"target_mode": "all"})
	# ---- cartes : MODIF
	_tok(&"puissant", "@puissant", "MODIF", "Double l'effet de l'instruction.", {"multiplier": 2.0})
	_tok(&"surcharge", "@surcharge", "MODIF", "Triple l'effet, mais te coûte 3 PV.", {"multiplier": 3.0, "self_damage": 3})
	# ---- cartes : COND
	_tok(&"c_pv_bas", "pv<50%", "COND", "Vrai si tes PV sont sous 50 %.", {"condition": "low_hp"})
	_tok(&"c_brule", "cible.brule", "COND", "Vrai si la cible brûle.", {"condition": "burning"})
	_tok(&"c_bouclier", "cible.bouclier", "COND", "Vrai si la cible a du bouclier.", {"condition": "shielded"})
	_tok(&"c_reg_a", "A>0", "COND", "Vrai si le registre A n'est pas vide.", {"condition": "reg_a"})
	# ---- cartes : BOUCLE
	_tok(&"pour2", "pour(2)", "BOUCLE", "Exécute l'instruction qui suit 2 fois.", {"repeat": 2})
	_tok(&"pour3", "pour(3)", "BOUCLE", "Exécute l'instruction qui suit 3 fois.", {"repeat": 3})

	# ---- mots-clés
	_kw(&"ennemi", "ennemi", "CIBLE", "L'ennemi sélectionné (clic sur un ennemi, ou Tab).", {"target_mode": "front"})
	_kw(&"moi", "moi", "CIBLE", "Toi-même.", {"target_mode": "self"})
	_kw(&"si", "si", "SI", "si COND instr : si la condition est vraie, effet x2. Sinon, l'instruction est ignorée.", {})
	_kw(&"tant_que", "tant_que", "TANTQUE", "Répète tant que la condition est vraie (5 fois maximum). Encore vraie après 5 tours de boucle : TIMEOUT.", {})
	_kw(&"faire", "faire", "FAIRE", "faire instr tant_que COND : exécute au moins une fois, puis répète tant que la condition est vraie.", {})
	_kw(&"pv", ";", "SEP", "Sépare deux instructions.", {})
	_kw(&"store_a", "->A", "STORE", "Range dans A le total de l'instruction (dégâts, bouclier ou soin). Registre 8 bits : au-delà de 255, OVERFLOW.", {"register": "A"})
	_kw(&"store_b", "->B", "STORE", "Range dans B le total de l'instruction. Registre 8 bits : au-delà de 255, OVERFLOW.", {"register": "B"})
	_kw(&"reg_a", "$A", "REG", "ACTION $A CIBLE : l'action utilise la valeur de A au lieu de sa valeur de base, puis A est vidé.", {"register": "A"})
	_kw(&"reg_b", "$B", "REG", "ACTION $B CIBLE : l'action utilise la valeur de B au lieu de sa valeur de base, puis B est vidé.", {"register": "B"})

	# ---- règles
	_rule(&"prog_stmt", "prog", ["stmt"], "pass", "Un programme est une instruction.")
	_rule(&"stmt_instr", "stmt", ["instr"], "pass", "")
	_rule(&"instr_base", "instr", ["ACTION", "CIBLE"], "base", "Une ACTION suivie d'une CIBLE.")
	_rule(&"rule_seq", "prog", ["stmt", "SEP", "prog"], "seq", "Plusieurs instructions séparées par ; dans le même tour.")
	_rule(&"rule_modif", "instr", ["MODIF", "instr"], "modif", "Un modificateur devant une instruction.")
	_rule(&"rule_cond", "instr", ["SI", "COND", "instr"], "cond", "si COND instr : x2 si vrai, ignorée si faux.")
	_rule(&"rule_store", "stmt", ["instr", "STORE"], "store", "Ranger le résultat d'une instruction dans un registre.")
	_rule(&"rule_reg", "instr", ["ACTION", "REG", "CIBLE"], "base_reg", "Utiliser un registre comme valeur d'une action.")
	_rule(&"rule_call", "instr", ["FUNC"], "call", "Appeler une fonction que tu as définie.")
	_rule(&"rule_for", "instr", ["BOUCLE", "instr"], "loop", "pour(n) instr : répète n fois.")
	_rule(&"rule_while", "instr", ["TANTQUE", "COND", "instr"], "while", "tant_que COND instr : répète tant que vrai, 5 fois max, sinon TIMEOUT.")
	_rule(&"rule_dowhile", "instr", ["FAIRE", "instr", "TANTQUE", "COND"], "dowhile", "faire instr tant_que COND : au moins une fois.")
	_rule(&"rule_dangling", "instr", ["ACTION"], "dangling", "Une ACTION seule vise un ennemi au hasard, +50 %.")


static func _tok(id: StringName, label: String, category: String, desc: String, props: Dictionary) -> TokenDef:
	var t := TokenDef.new()
	t.id = id
	t.label = label
	t.category = category
	t.description = desc
	for key in props:
		t.set(key, props[key])
	_tokens[id] = t
	return t


static func _kw(id: StringName, label: String, category: String, desc: String, props: Dictionary) -> void:
	var t := _tok(id, label, category, desc, props)
	t.keyword = true


## Crée le jeton d'une fonction définie par le joueur (pas enregistré globalement : il vit dans la run).
static func make_function(id: StringName, label: String, body: Array) -> TokenDef:
	_ensure()
	var t := TokenDef.new()
	t.id = id
	t.label = label
	t.category = "FUNC"
	var labels: PackedStringArray = []
	for b in body:
		labels.append(token(b).label)
	t.description = "def %s : %s\nS'épuise après un appel (revient au prochain combat)." % [label, " ".join(labels)]
	t.body.assign(body)
	return t


# ================================================================ règles

static func rule(id: StringName) -> GrammarRule:
	_ensure()
	return _rules[id]


static func _rule(id: StringName, lhs: String, rhs: Array, semantic: String, desc: String) -> void:
	var r := GrammarRule.new()
	r.id = id
	r.lhs = lhs
	r.rhs = PackedStringArray(rhs)
	r.semantic = semantic
	r.description = desc
	_rules[id] = r


# ================================================================ déblocages (récompenses de fin de combat)

static func features() -> Dictionary:
	return {
		&"modif": {
			"name": "Modificateurs",
			"desc": "instr := MODIF instr",
			"rules": [&"rule_modif"], "cards": [&"puissant", &"surcharge"], "keywords": [],
		},
		&"cond": {
			"name": "Conditions",
			"desc": "instr := si COND instr  (x2 si vrai, ignorée si faux)",
			"rules": [&"rule_cond"], "cards": [&"c_pv_bas", &"c_brule", &"c_bouclier"], "keywords": [&"si"],
		},
		&"seq": {
			"name": "Séquence",
			"desc": "prog := stmt ; prog  (plusieurs instructions par tour)",
			"rules": [&"rule_seq"], "cards": [], "keywords": [&"pv"],
		},
		&"vars": {
			"name": "Variables",
			"desc": "stmt := instr ->A  et  instr := ACTION $A CIBLE. Deux registres 8 bits qui persistent entre les tours.",
			"rules": [&"rule_store", &"rule_reg"], "cards": [&"c_reg_a"], "keywords": [&"store_a", &"store_b", &"reg_a", &"reg_b"],
		},
		&"def": {
			"name": "Fonctions",
			"desc": "instr := FUNC. Entre les combats, fusionne des cartes de ton deck en une fonction (2 maximum).",
			"rules": [&"rule_call"], "cards": [], "keywords": [],
		},
	}


# ================================================================ reliques

static func relics() -> Dictionary:
	return {
		&"intellisense": {"name": "intellisense", "desc": "La ligne te dit en direct si ta phrase compile, et te montre l'aperçu de ses effets."},
		&"try_catch": {"name": "try_catch", "desc": "La première erreur de chaque combat est interceptée : ton tour n'est pas perdu."},
		&"garbage_collector": {"name": "garbage_collector", "desc": "Fin de tour : +1 bouclier par carte restée dans ta main."},
		&"dangling_pointer": {"name": "dangling_pointer", "desc": "Nouvelle règle : instr := ACTION. Sans cible, l'action vise un ennemi au hasard avec +50 %.", "rules": [&"rule_dangling"]},
		&"overclock": {"name": "overclock", "desc": "Ta ligne de commande gagne 1 emplacement."},
		&"boucle_for": {"name": "boucle_for", "desc": "Nouvelle règle : instr := pour(n) instr. Ajoute pour(2) et pour(3) à ton deck.", "rules": [&"rule_for"], "cards": [&"pour2", &"pour3"]},
		&"boucle_while": {"name": "boucle_while", "desc": "Nouvelle règle : instr := tant_que COND instr. Attention au TIMEOUT. Ajoute cible.brule.", "rules": [&"rule_while"], "keywords": [&"tant_que"], "cards": [&"c_brule"]},
		&"boucle_do_while": {"name": "boucle_do_while", "desc": "Nouvelle règle : instr := faire instr tant_que COND. Ajoute pv<50%.", "rules": [&"rule_dowhile"], "keywords": [&"faire", &"tant_que"], "cards": [&"c_pv_bas"]},
		&"cache_l1": {"name": "cache_l1", "desc": "Tes registres A et B ne sont plus vidés entre les combats."},
		&"pile_appels": {"name": "pile_appels", "desc": "Tes fonctions ne s'épuisent plus après un appel."},
		&"optimiseur": {"name": "optimiseur", "desc": "Chaque règle utilisée dans une phrase ajoute +0,15 de plus au multiplicateur de complexité."},
	}


# ================================================================ ennemis

static func enemy_def(id: StringName) -> Dictionary:
	match id:
		# ---- ennemis réservés aux tests automatisés (stats fixes, indépendantes de l'équilibrage)
		&"dummy":
			return {"id": id, "name": "dummy", "hp": 14, "kind": "", "intents": [
				{"type": "attack", "value": 3}, {"type": "attack", "value": 4}, {"type": "defend", "value": 4}]}
		&"dummy_big":
			return {"id": id, "name": "dummy_big", "hp": 34, "kind": "", "intents": [{"type": "attack", "value": 4}]}
		&"dummy_linter":
			return {"id": id, "name": "dummy_linter", "hp": 42, "kind": "linter", "intents": [{"type": "attack", "value": 4}]}
		&"hello_world":
			return {"id": id, "name": "hello_world", "hp": 24, "kind": "", "intents": [
				{"type": "attack", "value": 2},
				{"type": "attack", "value": 3},
			]}
		&"zombie":
			return {"id": id, "name": "process_zombie", "hp": 18, "kind": "", "intents": [
				{"type": "attack", "value": 4},
				{"type": "attack", "value": 5},
				{"type": "defend", "value": 5},
			]}
		&"child":
			return {"id": id, "name": "child_process", "hp": 9, "kind": "", "intents": [
				{"type": "attack", "value": 4},
			]}
		&"firewall":
			return {"id": id, "name": "firewall", "hp": 40, "kind": "", "intents": [
				{"type": "attack_defend", "value": 4, "shield": 10},
				{"type": "attack_defend", "value": 5, "shield": 10},
				{"type": "attack", "value": 11},
			]}
		&"linter":
			return {"id": id, "name": "lint.strict", "hp": 56, "kind": "linter", "intents": [
				{"type": "attack", "value": 9},
				{"type": "attack_defend", "value": 5, "shield": 10},
				{"type": "attack", "value": 13},
			]}
		&"fork_bomb":
			return {"id": id, "name": "fork_bomb", "hp": 50, "kind": "", "intents": [
				{"type": "spawn", "value": 0},
				{"type": "attack", "value": 7},
				{"type": "spawn", "value": 0},
				{"type": "attack", "value": 10},
			]}
		&"memory_leak":
			return {"id": id, "name": "memory_leak", "hp": 220, "kind": "boss", "intents": [
				{"type": "attack", "value": 10},
				{"type": "leak", "value": 6},
				{"type": "charge", "value": 0},
				{"type": "attack", "value": 30},
			]}
	push_error("Ennemi inconnu : %s" % id)
	return {}


## Contraintes que le linter impose à ta ligne, une par tour.
static func constraints() -> Array:
	return [
		{"id": "max4", "text": "4 jetons maximum"},
		{"id": "no_self", "text": "cible « moi » interdite"},
		{"id": "no_repeat_action", "text": "pas deux fois la même ACTION"},
		{"id": "no_shield", "text": "proteger() interdit"},
		{"id": "no_burn", "text": "bruler() interdit"},
	]


static func encounter(index: int) -> Array:
	return ENCOUNTERS[index]


static func encounter_count() -> int:
	return ENCOUNTERS.size()


## Messages du tutoriel, par numéro de tour.
static func tutorial_steps() -> Dictionary:
	return {
		1: "Une attaque est une phrase : une ACTION puis une CIBLE.\nPlace frapper() (clic ou touche de son numéro), puis le mot-clé ennemi (touche Q), puis Entrée.",
		2: "Les cartes que tu n'utilises pas restent dans ta main pour le prochain tour. Les mots-clés (ennemi, moi) sont toujours disponibles et illimités.\nProtège-toi : proteger() moi.",
		3: "L'ordre compte. Essaie moi proteger() : la ligne t'indique que ça ne compile pas (c'est la relique intellisense, prêtée pendant le tutoriel). Hors tutoriel, une phrase invalide fait perdre ton tour.",
		4: "Une carte ne te sert pas? Clic droit dessus (ou Maj + son numéro) pour la défausser et en piocher une autre. Tu as 3 défausses par combat.\nTermine hello_world!",
	}
