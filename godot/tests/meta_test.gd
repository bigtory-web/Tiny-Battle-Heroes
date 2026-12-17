extends SceneTree
## 영구 강화(메타)·훈장이 원작 engine.js와 같은 값을 내는지 확인해요.
## 실행: godot --headless --path . -s tests/meta_test.gd
## tests/meta_cases.json 은 원작 JavaScript로 만든 기대값이에요.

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


func _init() -> void:
	var C: Dictionary = GameDB.load_json("res://tests/meta_cases.json")
	var cache := {}
	for c in C.meta:
		var k := "%d_%s" % [int(c.c), c.t]
		if not cache.has(k):
			cache[k] = GameDB.load_json("res://data/base_c%s.json" % k)
			cache[k].events.off.erase("merc")   # 2026-12-17 게임에선 용병을 껐지만(사용자: "떠돌이 용병은 기믹에서 일단 안나오게 해줘"), 이 시험은 원작 자료와 옮긴 규칙을 비교해요
		var d := Rules.meta_data(cache[k], c.nodes)
		var got := {"player": d.player, "shop": d.shop, "life": d.life, "recruit": d.recruit, "startGold": d.campaign.get("startGold"), "events": d.events, "heroBoost": d.heroBoost}
		_check("metaData c%s %s %d nodes" % [k, c.t, c.nodes.size()], c.res, got)
		# 강화 없는 자료는 run_c 파일과 같아야 해요
		if c.nodes.is_empty():
			var run: Dictionary = GameDB.load_json("res://data/run_c%s.json" % k)
			_check("metaData {} == run_c%s" % k, run.player, d.player)
	for c in C.medals:
		var d := Rules.meta_data(cache["%d_%s" % [int(c.c), c.t]], {})
		_check("metaMedals c%d %s %d %s" % [c.c, c.t, c.cleared, c.first], c.res, Rules.meta_medals(d, int(c.cleared), c.first))
	var d1 := Rules.meta_data(cache["1_easy"], {})
	for b in C.buy:
		var st := {"medals": int(b.medals0), "nodes": {}}
		for s in b.steps:
			_check("metaStatus " + s.id, s.status, Rules.meta_status(d1, st.nodes, s.id))
			var nx = Rules.meta_next(d1, st.nodes, s.id)
			_check("metaNext " + s.id, s.next, {"step": nx.step, "cost": nx.cost} if nx != null else null)
			_check("metaBuy " + s.id, s.ok, Rules.meta_buy(d1, st, s.id))
			_check("medals", s.medals, st.medals)
			_check("nodes", s.nodes, st.nodes)
	print("meta: %d / %d same" % [total - fails, total])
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
