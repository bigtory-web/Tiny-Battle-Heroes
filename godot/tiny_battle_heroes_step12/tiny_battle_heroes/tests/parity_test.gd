extends SceneTree
## 웹 버전과 같은 결과가 나오는지 확인하는 테스트.
## 실행: godot --headless --path . -s tests/parity_test.gd
## tests/cases.json 은 원래 JavaScript 엔진으로 만든 기대값이에요.

const EPS := 1e-6

var fails := 0
var first_diff := ""


func _init() -> void:
	var data := GameDB.data()
	var cases = GameDB.load_json("res://tests/cases.json")
	var ok := 0
	for c in cases:
		first_diff = ""
		var res := Battle.run(data, c.ally, c.enemy, c.opts)
		var exp_: Dictionary = c.expect
		if _same(exp_, res, "") :
			ok += 1
		else:
			fails += 1
			if fails <= 10:
				print("case %d (stage %s) differs at %s" % [int(c.i), str(c.stage), first_diff])
	print("parity: %d / %d same" % [ok, cases.size()])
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
