extends SceneTree
## 리셋 값·횟수가 원작 engine.js와 같은 값을 내는지 확인해요.
## 실행: godot --headless --path . -s tests/reroll_test.gd
## tests/reroll_cases.json 은 원작 JavaScript로 만든 기대값이에요.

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
	var C: Array = GameDB.load_json("res://tests/reroll_cases.json")
	for c in C:
		var base: Dictionary = GameDB.load_json("res://data/base_c%d_easy.json" % int(c.c))
		var d: Dictionary = Rules.meta_data(base, c.nodes)
		var nm := "%s c%d " % [c.tag, int(c.c)]
		_check(nm + "refresh", c.refresh, [0, 1, 2].map(func(n): return Rules.refresh_price(d, n)))
		_check(nm + "refreshMax", c.refreshMax, Rules.refresh_max(d))
		var lp := []
		for k in 3:
			lp.append([0, 5, 12].map(func(n): return Rules.loot_reroll_price(d, k, n)))
		_check(nm + "loot", c.loot, lp)
		_check(nm + "rmax", c.rmax, [1, 5, 10].map(func(p): return Rules.reroll_max(d, p)))
		_check(nm + "ev", c.ev, [1, 5, 10].map(func(p): return Rules.event_rerolls(d, p)))
		_check(nm + "fairy", c.fairy, [1, 5, 10].map(func(p): return Rules.event_rerolls(d, p, "fairy")))
		_check(nm + "dais", c.dais, [1, 5, 10].map(func(p): return Rules.dais_rerolls(d, p)))
		_check(nm + "merch", c.merch, [1, 5, 10].map(func(p): return Rules.merch_rerolls(d, "merchant", p)))
		_check(nm + "swamp", c.swamp, [1, 5, 10].map(func(p): return Rules.merch_rerolls(d, "swampShop", p)))
		_check(nm + "crystal", c.crystal, [1, 5, 10].map(func(p): return Rules.merch_rerolls(d, "crystalShop", p)))
		_check(nm + "cost", c.cost, ["merchant", "swampShop", "crystalShop"].map(func(k): return Rules.merch_reroll_cost(d, k)))
	print("reroll: %d / %d same" % [total - fails, total])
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
