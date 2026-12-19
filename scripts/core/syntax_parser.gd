class_name SyntaxParser
extends RefCounted
## Le parseur : vérifie qu'une ligne de jetons respecte les règles que le joueur possède,
## et construit l'arbre syntaxique (AST) qui sera exécuté.
##
## C'est un parseur descendant récursif avec retour arrière : simple, et suffisant
## pour des lignes de quelques jetons. Les règles doivent rester récursives à droite
## (instr := MODIF instr, pas instr := instr MODIF), sinon il boucle.
##
## Format de l'AST :
##   noeud  { "kind": "node", "rule": GrammarRule, "children": [...] }
##   feuille { "kind": "leaf", "token": TokenDef, "pos": int }

const START_SYMBOL := "prog"
const END_SYMBOL := "FIN"
const MAX_DEPTH := 64

var _by_lhs: Dictionary = {}
var _tokens: Array = []
var _furthest: int = -1
var _expected: Dictionary = {}


func _init(rules: Array) -> void:
	for r in rules:
		var rule: GrammarRule = r
		if not _by_lhs.has(rule.lhs):
			_by_lhs[rule.lhs] = []
		_by_lhs[rule.lhs].append(rule)


## Retourne { ok: bool, ast: Dictionary, error: String, error_pos: int }
## start : symbole de départ ("prog" pour une ligne, "instr" pour le corps d'une fonction).
func parse(tokens: Array, start: String = START_SYMBOL) -> Dictionary:
	_tokens = tokens
	_furthest = -1
	_expected = {}
	if tokens.is_empty():
		return {"ok": false, "ast": {}, "error": "ligne vide", "error_pos": 0}
	if not _by_lhs.has(start):
		return {"ok": false, "ast": {}, "error": "symbole de départ inconnu : " + start, "error_pos": 0}
	for result in _parse_symbol(start, 0, 0):
		if result[1] == tokens.size():
			return {"ok": true, "ast": result[0], "error": "", "error_pos": -1}
		_note(result[1], END_SYMBOL)
	return {"ok": false, "ast": {}, "error": _error_message(), "error_pos": _furthest}


func is_terminal(symbol: String) -> bool:
	return not _by_lhs.has(symbol)


func _parse_symbol(symbol: String, pos: int, depth: int) -> Array:
	if depth > MAX_DEPTH:
		return []
	if is_terminal(symbol):
		if pos < _tokens.size():
			var tok: TokenDef = _tokens[pos]
			if tok.category == symbol:
				return [[{"kind": "leaf", "token": tok, "pos": pos}, pos + 1]]
		_note(pos, symbol)
		return []
	var out: Array = []
	for r in _by_lhs[symbol]:
		var rule: GrammarRule = r
		for seq in _parse_sequence(rule.rhs, 0, pos, depth + 1):
			out.append([{"kind": "node", "rule": rule, "children": seq[0]}, seq[1]])
	return out


func _parse_sequence(rhs: PackedStringArray, index: int, pos: int, depth: int) -> Array:
	if index == rhs.size():
		return [[[], pos]]
	var out: Array = []
	for first in _parse_symbol(rhs[index], pos, depth):
		for rest in _parse_sequence(rhs, index + 1, first[1], depth):
			var children: Array = [first[0]]
			children.append_array(rest[0])
			out.append([children, rest[1]])
	return out


func _note(pos: int, symbol: String) -> void:
	if pos > _furthest:
		_furthest = pos
		_expected = {}
	if pos == _furthest:
		_expected[symbol] = true


func _error_message() -> String:
	var names: PackedStringArray = []
	for sym in _expected.keys():
		names.append(symbol_name(sym))
	names.sort()
	var expected := " ou ".join(names)
	if _furthest >= _tokens.size():
		return "phrase incomplète : il manque %s à la fin" % expected
	var tok: TokenDef = _tokens[_furthest]
	return "« %s » inattendu en position %d, attendu : %s" % [tok.label, _furthest + 1, expected]


static func symbol_name(symbol: String) -> String:
	match symbol:
		"FIN":
			return "la fin de la ligne"
		"SEP":
			return "un ;"
		"SI":
			return "un si"
		"TANTQUE":
			return "un tant_que"
		"FAIRE":
			return "un faire"
		"STORE":
			return "un ->A ou ->B"
		"REG":
			return "un $A ou $B"
		"FUNC":
			return "une fonction"
		"ACTION", "CIBLE", "COND", "BOUCLE":
			return "une " + symbol
	return "un " + symbol


## Les règles utilisées, dans l'ordre de l'arbre (pour l'afficher au joueur).
static func describe(ast: Dictionary) -> String:
	var parts: PackedStringArray = []
	_collect_rules(ast, parts)
	return "  ›  ".join(parts)


static func _collect_rules(node: Dictionary, parts: PackedStringArray) -> void:
	if node.get("kind", "") != "node":
		return
	var rule: GrammarRule = node["rule"]
	if rule.semantic != "pass":
		parts.append(rule.display())
	for child in node["children"]:
		_collect_rules(child, parts)
