class_name GrammarRule
extends Resource
## Une règle de production :  lhs := rhs[0] rhs[1] ...
## Les symboles en minuscules (prog, instr) sont des non-terminaux.
## Les symboles en majuscules (ACTION, CIBLE...) sont des catégories de jetons.

@export var id: StringName
@export var lhs: String = ""
@export var rhs: PackedStringArray = PackedStringArray()
## Ce que l'interpréteur fait quand cette règle a été utilisée.
## pass, seq, base, modif, cond, loop, dangling
@export var semantic: String = ""
@export_multiline var description: String = ""
## Jetons ajoutés au deck quand la règle est débloquée.
@export var unlock_tokens: Array[StringName] = []


func display() -> String:
	return "%s := %s" % [lhs, " ".join(rhs)]
