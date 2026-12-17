extends SceneTree
## 챕터·난이도 자료가 원작 engine.js와 같은 값을 내는지 확인해요.
## 실행: godot --headless --path . -s tests/chapters_test.gd
## tests/chapters_cases.json 은 원작 JavaScript로 만든 기대값이에요.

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
	var C: Dictionary = GameDB.load_json("res://tests/chapters_cases.json")
	for c in C.stage:
		var d := _run(c.c, c.t).duplicate()
		d.runSeed = c.rs
		_check("stageTeam c%d %s rs%d plv%d n%d" % [c.c, c.t, c.rs, c.plv, c.n], c.st, Rules.stage_team(d, int(c.n), null, int(c.plv)))
	for c in C.event:
		var d := _run(c.c, c.t).duplicate()
		d.runSeed = c.rs
		_check("rollEvent c%d %s plv%d n%d" % [c.c, c.t, c.plv, c.n], c.ev, Rules.roll_event(d, int(c.n), _rng(c.seed), int(c.plv), {"team": []}))
	for c in C.crys:
		var d := _run(c.c, c.t)
		_check("crystalStart c%d" % c.c, c.start, Rules.crystal_start(d, _rng(c.seed)))
		_check("crystalCells c%d" % c.c, c.cells, Rules.crystal_cells(d, _rng(int(c.seed) + 1)))
	for c in C.shop:
		var d := _run(c.c, "easy")
		_check("rollPotions c%d plv%d" % [c.c, c.plv], c.pot, Rules.roll_potions(d, _rng(c.seed), int(c.plv)))
		_check("rollCrystals c%d plv%d" % [c.c, c.plv], c.cry, Rules.roll_crystals(d, _rng(int(c.seed) + 1), int(c.plv)))
		var sell := []
		for x in d.crystals.list:
			sell.append(Rules.crystal_sell_price(d, x.id))
		_check("crystalSell", c.sell, sell)
	print("chapters: %d / %d same" % [total - fails, total])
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
