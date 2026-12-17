extends SceneTree
## 봇(Bot.campaign)이 원작 engine.js campaign과 같은 기록을 내는지 확인해요.
## 실행: godot --headless --path . -s tests/bot_test.gd
## tests/bot_cases.json 은 원작 JavaScript로 만든 기대값이에요(tools/gen_bot_cases.js).
## 판마다 행동 기록(trace)을 한 줄씩 비교하고, 다르면 처음 다른 줄을 보여 줘요. 그다음 결과 전체(기록·영웅·이벤트 수 등)를 비교해요.

const EPS := 1e-6

var fails := 0
var total := 0
var first_diff := ""


func _check(name: String, exp_, got) -> bool:
	total += 1
	first_diff = ""
	if _same(exp_, got, ""):
		return true
	fails += 1
	if fails <= 12:
		print("%s differs at %s" % [name, first_diff])
	return false


func _init() -> void:
	var all: Dictionary = GameDB.load_json("res://tests/bot_cases.json")
	for c in all.campaign:
		var name := "c%d %s seed%d" % [c.c, c.t, c.seed]
		var base: Dictionary = GameDB.load_json("res://data/base_c%d_%s.json" % [c.c, c.t])
		var r := JS.make_rng(c.mr)
		Rules.random = func() -> float: return r.next()
		var got := Bot.campaign(base, {"seed": int(c.seed), "meta": {"mode": "meta", "nodes": {}}, "maxHours": c.maxHours, "trace": true})
		Rules.random = Callable()
		got.erase("owned")
		var et: Array = c.res.trace
		var gt: Array = got.trace
		var ok := true
		for i in mini(et.size(), gt.size()):
			if not _same(et[i], gt[i], ""):
				_check("%s trace[%d] (%s)" % [name, i, et[i].k], et[i], gt[i])
				ok = false
				break
		if ok and et.size() != gt.size():
			_check("%s trace size" % name, et.size(), gt.size())
			ok = false
		if ok:
			_check(name, c.res, got)
	# 힘 곡선 표 (지금 자료는 둘째 궁극기가 꺼져 있어 Math.random이 결과를 안 바꿔요)
	var pc: Dictionary = all.powerCurve
	var pcd: Dictionary = GameDB.load_json("res://data/base_c%d_%s.json" % [pc.c, pc.t])
	_check("powerCurve c%d %s runs%d" % [pc.c, pc.t, pc.runs], pc.rows, Bot.power_curve(pcd, {"runs": int(pc.runs), "meta": {"mode": "meta", "nodes": {}}}))
	print("bot: %d / %d same" % [total - fails, total])
	quit(0 if fails == 0 else 1)


func _same(a, b, path: String) -> bool:
	if a == null and b == null:
		return true
	# 원작 NaN은 JSON에서 null이 돼요
	if a == null and (b is float and is_nan(b)):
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
			# JSON에 없는 키와 null은 같게 봐요 (JavaScript undefined)
			if av == null and (bv == null or (bv is bool and bv == false and not a.has(k))):
				continue
			if not _same(av, bv, path + "." + str(k)):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			first_diff = "%s size %d vs %d" % [path, a.size(), b.size()]
			return false
		for i in a.size():
			if not _same(a[i], b[i], "%s[%d]" % [path, i]):
				return false
		return true
	if (a is float or a is int) and (b is float or b is int):
		var fa := float(a)
		var fb := float(b)
		if absf(fa - fb) <= EPS * maxf(1.0, absf(fa)):
			return true
		first_diff = "%s: %s vs %s" % [path, str(a), str(b)]
		return false
	if a is bool and b is bool:
		if a == b:
			return true
	elif typeof(a) == typeof(b) and a == b:
		return true
	elif str(a) == str(b):
		return true
	first_diff = "%s: %s vs %s" % [path, str(a), str(b)]
	return false
