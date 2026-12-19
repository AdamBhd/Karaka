class_name Interpreter
extends RefCounted
## Parcourt l'arbre syntaxique et applique les effets.
## Chaque règle a une "sémantique" : c'est ici qu'on décide ce que fait chaque forme de phrase.

var combat: Combat


func _init(p_combat: Combat) -> void:
	combat = p_combat


func run(ast: Dictionary, base_multiplier: float) -> void:
	var ctx := ExecutionContext.new()
	ctx.multiplier = base_multiplier
	_exec(ast, ctx)


## Complexité d'une phrase : nombre de règles utilisées (le corps des fonctions compte aussi).
static func complexity(node: Dictionary, run_state: RunState) -> int:
	if node.get("kind", "") != "node":
		return 0
	var rule: GrammarRule = node["rule"]
	var c := 0 if rule.semantic == "pass" else 1
	for child in node["children"]:
		c += complexity(child, run_state)
	if rule.semantic == "call":
		var f: TokenDef = node["children"][0]["token"]
		c += complexity(run_state.function_ast(f), run_state)
	return c


static func complexity_multiplier(c: int, run_state: RunState) -> float:
	var step := Content.COMPLEXITY_STEP
	if run_state.has_relic(&"optimiseur"):
		step += 0.15
	return 1.0 + step * maxi(0, c - 1)


func _exec(node: Dictionary, ctx: ExecutionContext) -> void:
	if combat.over or node.is_empty():
		return
	var rule: GrammarRule = node["rule"]
	var ch: Array = node["children"]
	match rule.semantic:
		"pass":
			_exec(ch[0], ctx)
		"seq":
			_exec(ch[0], ctx)
			_exec(ch[2], ctx)
		"base":
			var action: TokenDef = ch[0]["token"]
			var target: TokenDef = ch[1]["token"]
			combat.apply_action(action, target.target_mode, ctx)
		"base_reg":
			var action2: TokenDef = ch[0]["token"]
			var reg: TokenDef = ch[1]["token"]
			var target2: TokenDef = ch[2]["token"]
			var v := combat.read_register(reg.register)
			combat.apply_action(action2, target2.target_mode, ctx, v)
		"modif":
			var modif: TokenDef = ch[0]["token"]
			var c2: ExecutionContext = ctx.clone()
			c2.multiplier *= modif.multiplier
			if modif.self_damage > 0:
				combat.self_cost(modif.self_damage, modif.label)
			_exec(ch[1], c2)
		"cond":
			var cond: TokenDef = ch[1]["token"]
			var c3: ExecutionContext = ctx.clone()
			c3.conditions.append(cond)
			_exec(ch[2], c3)
		"store":
			var store: TokenDef = ch[1]["token"]
			var before := combat.effect_total
			_exec(ch[0], ctx)
			combat.write_register(store.register, combat.effect_total - before)
		"call":
			var f: TokenDef = ch[0]["token"]
			combat.say("  appel de %s" % f.label, "info")
			_exec(combat.run.function_ast(f), ctx)
		"loop":
			var loop: TokenDef = ch[0]["token"]
			for i in loop.repeat:
				_exec(ch[1], ctx)
		"while":
			_while(ch[1]["token"], ch[2], ctx, false)
		"dowhile":
			_while(ch[3]["token"], ch[1], ctx, true)
		"dangling":
			var lone: TokenDef = ch[0]["token"]
			var c4: ExecutionContext = ctx.clone()
			c4.multiplier *= 1.5
			combat.apply_action(lone, "random", c4)
		_:
			push_error("Sémantique inconnue : %s" % rule.semantic)


func _while(cond: TokenDef, body: Dictionary, ctx: ExecutionContext, do_first: bool) -> void:
	var iterations := 0
	if do_first:
		_exec(body, ctx)
		iterations = 1
	while not combat.over and combat.condition_true(cond.condition, combat.current_target()):
		if iterations >= Content.LOOP_MAX_ITERATIONS:
			combat.timeout(cond.label)
			return
		_exec(body, ctx)
		iterations += 1
	if not combat.over:
		combat.say("  boucle terminée (%s faux) après %d tour(s)" % [cond.label, iterations], "info")
