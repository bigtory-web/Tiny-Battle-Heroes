extends SceneTree
## 이벤트 규칙이 원작 engine.js와 같은 값을 내는지 확인해요.
## 실행: godot --headless --path . -s tests/events_test.gd
## tests/events_cases.json 은 원작 JavaScript로 만든 기대값이에요.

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
	var C: Dictionary = GameDB.load_json("res://tests/events_cases.json")
	for c in C.event:
		var d := base.duplicate()
		d.runSeed = c.rs
		var o: Dictionary = c.opts.duplicate(true)
		_check("rollEvent rs%d plv%d n%d %s" % [c.rs, c.plv, c.n, str(c.opts.keys())], c.ev, Rules.roll_event(d, int(c.n), _rng(c.seed), int(c.plv), o))
	for c in C.stageEv:
		var d := base.duplicate()
		d.runSeed = c.rs
		_check("stageTeam ev %s n%d" % [c.ev.kind, c.n], c.st, Rules.stage_team(d, int(c.n), c.ev, int(c.plv)))
	for c in C.merchant:
		_check("merchant seed%d" % c.seed, c.res, Rules.roll_merchant(base, int(c.n), _rng(c.seed), int(c.plv), c.owned.duplicate(true)))
	for c in C.groll:
		_check("grollCost n%d" % c.n, c.cost, Rules.groll_cost(base, int(c.n), int(c.plv)))
		_check("grollSpins", c.spins, Rules.groll_spins(base, int(c.plv)))
		_check("groll fixed n%d plv%d" % [c.n, c.plv], c.fixed, Rules.roll_groll(base, int(c.n), null, int(c.plv), c.owned.duplicate(true)))
		_check("groll seeded %d" % c.seed, c.seeded, Rules.roll_groll(base, int(c.n), _rng(c.seed), int(c.plv), c.owned.duplicate(true)))
	for c in C.dais:
		_check("dais %d" % c.seed, c.res, Rules.roll_dais(base, _rng(c.seed), c.get("not")))
	for c in C.daisCell:
		_check("daisCell %d" % c.seed, c.res, Rules.roll_dais_cell(base, _rng(c.seed), c.pads))
	for c in C.mobLoot:
		_check("mobLoot", c.res, Rules.mob_loot(c.st, c.units))
	for c in C.trans:
		var r := JS.make_rng(c.seed)
		var ids := ["bear", "knight", "fox", "candle", "wolf"]
		var units := []
		for k in 6:
			units.append({"uid": k + 1, "id": ids[int(floor(r.next() * ids.size()))], "star": 1})
		for s in c.steps:
			var A = Rules._unit(units, int(s.a))
			var M = Rules._unit(units, int(s.m))
			_check("canTranscend", s.can, Rules.can_transcend(base, A, M))
			var res = Rules.transcend(base, units, int(s.a), int(s.m))
			_check("transcend kind", s.kind, res.kind if res != null else null)
			_check("transcend units", s.units, units)
			var sk := []
			for u in units:
				sk.append(Rules.unit_skills(base, u))
			_check("unitSkills", s.sk, sk)
	Rules.random = Callable()
	print("events: %d / %d same" % [total - fails, total])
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
