extends SceneTree
## 장비 규칙이 원작 engine.js와 같은 값을 내는지 확인해요.
## 실행: godot --headless --path . -s tests/equip_test.gd
## tests/equip_cases.json 은 원작 JavaScript로 만든 기대값이에요.

const EPS := 1e-6

var fails := 0
var total := 0
var first_diff := ""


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


func _init() -> void:
	var base: Dictionary = GameDB.load_json("res://data/run_ch1.json")
	var C: Dictionary = GameDB.load_json("res://tests/equip_cases.json")
	for c in C.price:
		_check("equipPrice g%d" % c.g, c.p, Rules.equip_price(base, {"grade": int(c.g)}))
		_check("equipSellPrice g%d" % c.g, c.s, Rules.equip_sell_price(base, {"grade": int(c.g)}))
	for c in C.shop:
		_check("rollShopEquip seed%d" % c.seed, c.res, Rules.roll_shop_equip(base, _rng(c.seed), int(c.plv), int(c.gn)))
	for c in C.stats:
		var eq := []
		for it in c.eq:
			eq.append({"id": it.id, "grade": int(it.grade)} if it != null else null)
		_check("equipStats", c.res, GameDB.equip_stats(base, eq))
	var HID := ["bear", "knight", "fox"]
	for c in C.ops:
		var r := JS.make_rng(c.seed)
		var units := []
		for k in 6:
			var hid = HID[int(floor(r.next() * 3))]
			units.append({"uid": k + 1, "id": hid, "star": 1 + int(floor(r.next() * 2))})
		var bag := []
		for s in c.steps:
			var a := int(s.a)
			var b := int(s.b)
			var it := {"id": s.it.id, "grade": int(s.it.grade)}
			var U = Rules._unit(units, a)
			var res = null
			match int(s.op):
				0: res = Rules.equip_put(base, U, int(s.slot), it)
				1:
					var m = Rules.merge_units(base, units, a, b, bag)
					res = m.uid if m != null else null
				2:
					var x = Rules.transcend(base, units, a, b, bag)
					res = x.kind if x != null else null
				_:
					if U != null:
						Rules.equip_back(U, bag)
			_check("op%d res seed%d" % [int(s.op), c.seed], s.res, res)
			_check("op%d units seed%d" % [int(s.op), c.seed], s.units, units)
			_check("op%d bag seed%d" % [int(s.op), c.seed], s.bag, bag)
	print("equip: %d / %d same" % [total - fails, total])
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
