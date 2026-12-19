class_name Enemy
extends RefCounted

var id: StringName
var name: String
var kind: String
var hp: int
var max_hp: int
var shield: int = 0
var burn: int = 0
var intents: Array = []
var intent_index: int = 0
## Contrainte active (linter) : { id, text } ou vide.
var constraint: Dictionary = {}


func _init(def: Dictionary) -> void:
	id = def["id"]
	name = def["name"]
	kind = def["kind"]
	hp = def["hp"]
	max_hp = hp
	intents = def["intents"]


func clone() -> Enemy:
	var e := Enemy.new({"id": id, "name": name, "kind": kind, "hp": max_hp, "intents": intents})
	e.hp = hp
	e.shield = shield
	e.burn = burn
	e.intent_index = intent_index
	e.constraint = constraint
	return e


func alive() -> bool:
	return hp > 0


func current_intent() -> Dictionary:
	return intents[intent_index % intents.size()]


## Retourne les dégâts réellement subis.
func take_damage(amount: int, ignore_shield: bool = false) -> int:
	var dealt := amount
	if not ignore_shield:
		var absorbed := mini(shield, amount)
		shield -= absorbed
		dealt = amount - absorbed
	hp = maxi(0, hp - dealt)
	return dealt


func intent_text() -> String:
	var i := current_intent()
	match String(i["type"]):
		"attack":
			return "attaque %d" % i["value"]
		"defend":
			return "bouclier %d" % i["value"]
		"attack_defend":
			return "attaque %d + bouclier %d" % [i["value"], i["shield"]]
		"leak":
			return "fuite mémoire (-1 emplacement) + attaque %d" % i["value"]
		"charge":
			return "compile quelque chose de gros..."
		"spawn":
			return "fork() : crée un child_process"
	return "?"
