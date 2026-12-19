class_name ExecutionContext
extends RefCounted
## L'état qui descend dans l'arbre syntaxique pendant l'exécution.
## Chaque règle qui "enveloppe" une instruction (modificateur, condition)
## clone le contexte et l'enrichit avant de l'envoyer à son enfant.

var multiplier: float = 1.0
var conditions: Array[TokenDef] = []


func clone() -> ExecutionContext:
	var c := ExecutionContext.new()
	c.multiplier = multiplier
	c.conditions = conditions.duplicate()
	return c
