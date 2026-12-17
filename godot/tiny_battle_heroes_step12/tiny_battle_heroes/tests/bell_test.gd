extends SceneTree
## 종(분노) 규칙이 원작 engine.js와 같은 값을 내는지 확인해요.
## 실행: godot --headless --path . -s tests/bell_test.gd
## tests/bell_cases.json 은 원작 JavaScript로 만든 기대값이에요.

const EPS := 1e-6

var fails := 0
var total := 0
var first_diff := ""
var cache := {}


func _check(name: String, exp_, got) -> void:
	total += 1
	first_diff = ""
	if not _same(exp_, got, ""):
		fails += 1
		if fails <= 15:
			print("%s differs at %s" % [name, first_diff])


func _rng(seed) -> Callable:
	var r := JS.make_rng(seed)
	return func() -> float: return r.next()


func _run(c, t) -> Dictionary:
	var k := "%d_%s" % [int(c), str(t)]
	if not cache.has(k):
		cache[k] = GameDB.load_json("res://data/run_c%s.json" % k)
	return cache[k]


func _init() -> void:
	var C: Dictionary = GameDB.load_json("res://tests/bell_cases.json")
	for c in C.stage:
		var d := _run(c.c, c.t).duplicate()
		d.runSeed = c.rs
		_check("stageTeam c%d %s rs%d plv%d n%d bell%d" % [c.c, c.t, c.rs, c.plv, c.n, c.bell], c.st, Rules.stage_team(d, int(c.n), null, int(c.plv), int(c.bell)))
	for c in C.ev:
		var d := _run(c.c, c.t).duplicate()
		d.runSeed = c.rs
		_check("stageTeam ev %s c%d n%d" % [c.ev.kind, c.c, c.n], c.st, Rules.stage_team(d, int(c.n), c.ev, 3, 3))
	for c in C.fx:
		_check("bellFx c%d plv%d n%d b%d" % [c.c, c.plv, c.n, c.b], c.fx, Rules.bell_fx(_run(c.c, c.t), int(c.n), int(c.b), int(c.plv)))
	for c in C.gold:
		var g := []
		for f in 4:
			var row := []
			for to in [1, 2, 3, 4]:
				row.append(Rules.bell_gold(_run(c.c, c.t), int(c.n), f, to, int(c.plv)))
			g.append(row)
		_check("bellGold c%d plv%d n%d" % [c.c, c.plv, c.n], c.g, g)
	print("bell: %d / %d same" % [total - fails, total])
	quit(0 if fails == 0 else 1)


func _same(a, b, path: String) -> bool:
	if a == null and b == null:
		return true
	if a is Dictionary and b is Dictionary:
		var keys := {}
		for k in a.keys():
			keys[k] = true
		for k in b.keys():
			keys[k] = true
		for k in keys.keys():
			var av = a.get(k)
			var bv = b.get(k)
			if av == null and bv == null:
				continue
			if not _same(av, bv, path + "." + str(k)):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			first_diff = "%s size %d vs %d (%s vs %s)" % [path, a.size(), b.size(), str(a).left(200), str(b).left(200)]
			return false
		for i in a.size():
			if not _same(a[i], b[i], "%s[%d]" % [path, i]):
				return false
		return true
	if (a is float or a is int) and (b is float or b is int):
		if absf(float(a) - float(b)) <= EPS * maxf(1.0, absf(float(a))):
			return true
	elif typeof(a) == typeof(b) and a == b:
		return true
	elif str(a) == str(b):
		return true
	first_diff = "%s: %s vs %s" % [path, str(a), str(b)]
	return false
