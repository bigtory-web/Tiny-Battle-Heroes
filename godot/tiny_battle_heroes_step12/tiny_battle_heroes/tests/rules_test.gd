extends SceneTree
## 캠페인 규칙(Rules)이 원작 engine.js와 같은 값을 내는지 확인해요.
## 실행: godot --headless --path . -s tests/rules_test.gd
## tests/rules_cases.json 은 원작 JavaScript로 만든 기대값이에요.

const EPS := 1e-6

var fails := 0
var total := 0
var first_diff := ""


func _check(name: String, exp_, got) -> void:
	total += 1
	first_diff = ""
	if not _same(exp_, got, ""):
		fails += 1
		if fails <= 12:
			print("%s differs at %s" % [name, first_diff])


func _rng(seed) -> Callable:
	var r := JS.make_rng(seed)
	return func() -> float: return r.next()


func _init() -> void:
	var base: Dictionary = GameDB.load_json("res://data/run_ch1.json")
	var C: Dictionary = GameDB.load_json("res://tests/rules_cases.json")
	for c in C.stageTeam:
		var d := base.duplicate()
		d.runSeed = c.rs
		_check("stageTeam rs%d plv%d n%d" % [c.rs, c.plv, c.n], c.st, Rules.stage_team(d, int(c.n), null, int(c.plv)))
	for c in C.loot:
		var d := base.duplicate()
		d.runSeed = c.rs
		var st := Rules.stage_team(d, int(c.n), null, int(c.plv))
		var r := _rng(c.seed)
		var pool := Rules.loot_pool(d, st, r, int(c.plv))
		_check("lootPool plv%d n%d" % [c.plv, c.n], c.pool, pool)
		_check("lootPick plv%d n%d" % [c.plv, c.n], c.pick, Rules.loot_pick(d, pool, int(c.plv), r, int(c.n)))
	for c in C.shop:
		var owned: Array = c.owned.duplicate(true)
		_check("rollShop seed%d" % c.seed, c.res, Rules.roll_shop(base, _rng(c.seed), int(c.plv), owned, c.team, int(c.n)))
	for c in C.scroll:
		_check("rollScroll seed%d" % c.seed, c.res, Rules.roll_scroll(base, _rng(c.seed), int(c.plv), c.owned.duplicate(true)))
	for c in C.camp:
		var stars := []
		var ids := Rules.roll_campfire(base, _rng(c.seed), int(c.plv), int(c.n), stars)
		_check("campfire seed%d" % c.seed, {"ids": c.ids, "stars": c.stars}, {"ids": ids, "stars": stars})
	for c in C.level:
		_check("playerLevel %d" % c.xp, c.res, Rules.player_level(base, int(c.xp)))
	for c in C.perk:
		var p := Rules.perk(base, int(c.lv))
		_check("perk %d" % c.lv, c.res, {"field": p.field, "skillSlots": p.skillSlots, "shopSlots": p.shopSlots, "campfire": p.campfire, "clearGold": p.clearGold, "bag": p.bag})
	for c in C.reward:
		_check("stageReward n%d plv%d" % [c.n, c.plv], c.res, Rules.stage_reward(base, int(c.n), int(c.plv)))
	for c in C.lossGold:
		_check("lossGold %s" % str(c), c.res, Rules.loss_gold(base, int(c.n), int(c.kills), int(c.streak), float(c.frac)))
	for c in C.gain:
		Rules.random = _rng(c.seed)
		var units := []
		for s in c.seq:
			Rules.gain_unit(base, units, s[0], int(s[1]))
		_check("gainUnit seed%d" % c.seed, c.units, units)
	Rules.random = Callable()
	print("rules: %d / %d same" % [total - fails, total])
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
