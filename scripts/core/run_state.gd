class_name RunState
extends RefCounted
## Tout ce qui survit d'un combat à l'autre pendant une run.

var hp: int = 50
var max_hp: int = 50
var deck: Array[StringName] = []
var feature_ids: Array[StringName] = []
var relic_ids: Array[StringName] = []
## Fonctions définies par le joueur : id -> TokenDef
var functions: Dictionary = {}
var encounter_index: int = 0
var base_slots: int = 6
var hand_size: int = 5
var registers: Dictionary = {"A": 0, "B": 0}
var tutorial: bool = false


func _init() -> void:
	deck = Content.STARTING_DECK.duplicate()


func token(id: StringName) -> TokenDef:
	if functions.has(id):
		return functions[id]
	return Content.token(id)


func has_relic(id: StringName) -> bool:
	return relic_ids.has(id)


func has_feature(id: StringName) -> bool:
	return feature_ids.has(id)


## Les règles actives : de base + déblocages + reliques.
func rules() -> Array[GrammarRule]:
	var ids: Array[StringName] = Content.BASE_RULES.duplicate()
	for f in feature_ids:
		for r in Content.features()[f].get("rules", []):
			if not ids.has(r):
				ids.append(r)
	for relic_id in relic_ids:
		for r in Content.relics()[relic_id].get("rules", []):
			if not ids.has(r):
				ids.append(r)
	var out: Array[GrammarRule] = []
	for id in ids:
		out.append(Content.rule(id))
	return out


## Les mots-clés disponibles, dans l'ordre d'affichage.
func keywords() -> Array[TokenDef]:
	var ids := {}
	for k in Content.BASE_KEYWORDS:
		ids[k] = true
	for f in feature_ids:
		for k in Content.features()[f].get("keywords", []):
			ids[k] = true
	for relic_id in relic_ids:
		for k in Content.relics()[relic_id].get("keywords", []):
			ids[k] = true
	var out: Array[TokenDef] = []
	for k in Content.KEYWORD_ORDER:
		if ids.has(k):
			out.append(Content.token(k))
	return out


func unlock_feature(id: StringName) -> void:
	if has_feature(id):
		return
	feature_ids.append(id)
	for c in Content.features()[id].get("cards", []):
		deck.append(c)


func add_relic(id: StringName) -> void:
	if has_relic(id):
		return
	relic_ids.append(id)
	for c in Content.relics()[id].get("cards", []):
		deck.append(c)


func heal(amount: int) -> void:
	hp = mini(max_hp, hp + amount)


# ================================================================ fonctions (def)

func max_functions() -> int:
	return Content.MAX_FUNCTIONS


func can_define_function() -> bool:
	return has_feature(&"def") and functions.size() < max_functions()


## Vérifie qu'un corps de fonction est valide. Retourne { ok, error }.
func validate_function_body(body: Array) -> Dictionary:
	if body.is_empty():
		return {"ok": false, "error": "corps vide"}
	if body.size() > Content.MAX_FUNCTION_LENGTH:
		return {"ok": false, "error": "%d jetons maximum" % Content.MAX_FUNCTION_LENGTH}
	var cards := 0
	var needed := {}
	var tokens: Array = []
	for id in body:
		var t := token(id)
		if t.category == "FUNC":
			return {"ok": false, "error": "une fonction ne peut pas en appeler une autre"}
		if not t.keyword:
			cards += 1
			needed[id] = needed.get(id, 0) + 1
		tokens.append(t)
	if cards == 0:
		return {"ok": false, "error": "il faut au moins une carte de ton deck"}
	for id in needed:
		if deck.count(id) < needed[id]:
			return {"ok": false, "error": "pas assez de %s dans ton deck" % token(id).label}
	var result := SyntaxParser.new(rules()).parse(tokens, "instr")
	if not result["ok"]:
		return {"ok": false, "error": String(result["error"])}
	return {"ok": true, "error": ""}


## Fusionne les cartes du corps en une nouvelle carte-fonction. Retourne le jeton créé.
func define_function(body: Array) -> TokenDef:
	var n := functions.size() + 1
	while functions.has(StringName("fn%d" % n)):
		n += 1
	var id := StringName("fn%d" % n)
	var t := Content.make_function(id, "f%d()" % n, body)
	functions[id] = t
	for b in body:
		if not token(b).keyword:
			deck.erase(b)
	deck.append(id)
	return t


## L'arbre syntaxique du corps d'une fonction (analysé avec les règles actuelles).
func function_ast(f: TokenDef) -> Dictionary:
	var tokens: Array = []
	for id in f.body:
		tokens.append(token(id))
	var result := SyntaxParser.new(rules()).parse(tokens, "instr")
	if not result["ok"]:
		return {}
	return result["ast"]


## Copie pour l'aperçu (les fonctions sont partagées, elles ne changent pas).
func copy() -> RunState:
	var r := RunState.new()
	r.hp = hp
	r.max_hp = max_hp
	r.deck = deck.duplicate()
	r.feature_ids = feature_ids.duplicate()
	r.relic_ids = relic_ids.duplicate()
	r.functions = functions
	r.encounter_index = encounter_index
	r.base_slots = base_slots
	r.hand_size = hand_size
	r.registers = registers.duplicate()
	r.tutorial = tutorial
	return r
