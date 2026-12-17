class_name GameDB
extends RefCounted
## 게임 표(data/game_data.json)를 읽고, 전투가 쓰는 표 도우미를 모아 둔 곳.
## 원래 engine.js의 heroById·equipStats·rankedUlt 같은 함수를 그대로 옮겼어요.

const DATA_PATH := "res://data/game_data.json"

static var _cache = null


## 게임 표 전체. 처음 부를 때 한 번만 읽어요.
static func data() -> Dictionary:
	if _cache == null:
		_cache = load_json(DATA_PATH)
	return _cache


static func load_json(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("못 읽음: %s" % path)
		return {}
	var txt := f.get_as_text()
	var v = JSON.parse_string(txt)
	if v == null:
		push_error("JSON 형식 오류: %s" % path)
		return {}
	return v


static func hero_by_id(d: Dictionary, id):
	for h in d.get("heroes", []):
		if h.get("id") == id:
			return h
	for m in d.get("mobs", []):
		if m.get("id") == id:
			return m
	return null


static func list_find(list, id):
	if list is Array:
		for x in list:
			if x is Dictionary and x.get("id") == id:
				return x
	return null


static func skill_by_id(d: Dictionary, id):
	return list_find(JS.g(d.get("skills"), "list"), id)


static func potion_by_id(d: Dictionary, id):
	return list_find(JS.g(d.get("potions"), "list"), id)


static func crystal_by_id(d: Dictionary, id):
	return list_find(JS.g(d.get("crystals"), "list"), id)


# ───── 장비 ─────
static func equip_def(d: Dictionary, id):
	return list_find(JS.g(d.get("equip"), "list"), id)


static func equip_value(d: Dictionary, it) -> float:
	var df = equip_def(d, JS.g(it, "id")) if it != null else null
	if df == null:
		return 0.0
	var v: Array = df.v
	var gi := clampi(int(JS.num(JS.orv(JS.g(it, "grade"), 1))) - 1, 0, v.size() - 1)
	return JS.num(v[gi])


static func equip_stats(d: Dictionary, eq) -> Dictionary:
	var s := {"atk": 0.0, "hp": 0.0, "def": 0.0, "spd": 0.0}
	if eq is Array:
		for it in eq:
			var df = equip_def(d, it.get("id")) if it is Dictionary else null
			if df != null:
				s[df.stat] = s[df.stat] + equip_value(d, it)
	return s


# ───── 합성(별) 배율 ─────
static func grade_step(d: Dictionary, star, grade, k: String) -> float:
	var M: Dictionary = d.recruit.merge
	var a: Array = JS.orv(M.get(k), M.get("mul"))
	var g0 := mini(int(JS.num(JS.orv(grade, 1))), a.size())
	var g := mini(a.size(), g0 + int(JS.num(JS.orv(star, 1))) - 1)
	return float(a[g - 1]) / float(a[g0 - 1])


static func star_mul(d: Dictionary, star, grade = null) -> float:
	var M = JS.g(d.get("recruit"), "merge")
	if M != null and JS.truthy(M.get("byGrade")):
		return grade_step(d, star, grade, "mul")
	var arr
	if M != null and JS.truthy(grade) and JS.truthy(M.get("mulByGrade")) and JS.truthy(JS.g(M.mulByGrade, str(int(grade)))):
		arr = M.mulByGrade[str(int(grade))]
	elif M != null:
		arr = M.get("mul")
	else:
		arr = d.recruit.get("starMul")
	var i := int(JS.num(JS.orv(star, 1))) - 1
	var v = JS.idx(arr, i)
	if JS.truthy(v):
		return float(v)
	v = arr[arr.size() - 1]
	return float(v) if JS.truthy(v) else 1.0


static func star_arr(d: Dictionary, star, k: String, grade) -> float:
	var M = JS.g(d.get("recruit"), "merge")
	var a = M.get(k) if M != null else null
	if M != null and JS.truthy(M.get("byGrade")):
		return grade_step(d, star, grade, k)
	if JS.truthy(a):
		var v = JS.idx(a, int(JS.num(JS.orv(star, 1))) - 1)
		if JS.truthy(v):
			return float(v)
		v = a[a.size() - 1]
		return float(v) if JS.truthy(v) else 1.0
	return star_mul(d, star)


static func crit_chance(d: Dictionary, h) -> float:
	var C = d.get("crit")
	if not JS.truthy(C) or h == null:
		return 0.0
	if h.get("crit") != null:
		return float(h.crit)
	if JS.truthy(h.get("passive")) and h.passive.get("kind") == "crit":
		return float(h.passive.v)
	return JS.num(JS.g(C.base, h.get("role")))


static func hero_grade(d: Dictionary, id) -> int:
	var h = hero_by_id(d, id)
	return int(JS.num(JS.orv(JS.g(h, "grade"), 1))) if h != null else 1


# ───── 궁극기 칸 ─────
static func hero_ult(h, alt):
	if h == null:
		return null
	var u2 = h.get("ult2")
	if JS.truthy(alt) and JS.truthy(u2) and not JS.truthy(u2.get("off")):
		return u2
	return h.get("ult")


static func rank_left(R: Dictionary, k: String, n) -> int:
	var r: Dictionary = R[k]
	return maxi(0, int(JS.jround((float(r.max) - float(r.base)) / float(r.per))) - int(JS.num(n)))


static func rank_seed(u: Dictionary, extra: int) -> int:
	var s: float = JS.num(JS.orv(u.get("uid"), 1)) * 7919.0 + JS.num(JS.orv(u.get("star"), 1)) * 131.0 + float(extra)
	var si := int(s)
	for ch in String(u.get("id")):
		si = JS.i32(si * 31 + ch.unicode_at(0))
	si = absi(si)
	return si if si != 0 else 1


static func rank_cards(d: Dictionary, u: Dictionary, rnd: JS.Rng) -> Array:
	var h = hero_by_id(d, u.get("id"))
	var HU = hero_ult(h, u.get("alt"))
	var R = HU.get("ranks") if JS.truthy(HU) else null
	if not JS.truthy(R):
		return []
	var rk: Dictionary = JS.orv(u.get("rk"), {})
	var C: Dictionary = JS.orv(JS.g(JS.orv(d.get("skills"), {}), "rankCard"), {})
	var ks := []
	for k in R.keys():
		if rank_left(R, k, rk.get(k)) > 0:
			ks.append(k)
	var i := ks.size() - 1
	while i > 0:
		var j := int(floor(rnd.next() * (i + 1)))
		var t = ks[i]
		ks[i] = ks[j]
		ks[j] = t
		i -= 1
	var out := []
	for k in ks.slice(0, int(JS.num(JS.orv(C.get("n"), 2)))):
		var two := 2 if rnd.next() < JS.num(C.get("two")) else 1
		out.append({"key": k, "n": mini(rank_left(R, k, rk.get(k)), two)})
	return out


static func rank_apply(d: Dictionary, u: Dictionary, c) -> void:
	var h = hero_by_id(d, u.get("id"))
	var HU = hero_ult(h, u.get("alt"))
	var R = HU.get("ranks") if JS.truthy(HU) else null
	if not JS.truthy(R) or c == null or not R.has(c.key):
		return
	if not JS.truthy(u.get("rk")):
		u["rk"] = {}
	var rk: Dictionary = u.rk
	rk[c.key] = JS.num(rk.get(c.key)) + mini(int(c.n), rank_left(R, c.key, rk.get(c.key)))


static func rank_random(d: Dictionary, u: Dictionary, times: int):
	var rnd := JS.make_rng(rank_seed(u, 17))
	for i in times:
		var c := rank_cards(d, u, rnd)
		if c.size() > 0:
			rank_apply(d, u, c[int(floor(rnd.next() * c.size()))])
	return u.get("rk")


static func ranked_ult(d: Dictionary, h: Dictionary, rk, alt):
	var U = hero_ult(h, alt)
	var R = U.get("ranks") if JS.truthy(U) else null
	if not JS.truthy(R) or not JS.truthy(rk):
		return U
	var o: Dictionary = U.duplicate(false)
	if JS.truthy(U.get("win")):
		o["win"] = U.win.duplicate(false)
	if JS.truthy(U.get("trig")):
		o["trig"] = U.trig.duplicate(false)
	for k in R.keys():
		var n := JS.num(rk.get(k))
		var r: Dictionary = R[k]
		if n == 0.0 or not JS.truthy(r.get("f")):
			continue
		var v: float = float(r.base) + float(r.per) * n
		v = minf(v, float(r.max)) if float(r.per) > 0.0 else maxf(v, float(r.max))
		var p: PackedStringArray = String(r.f).split(".")
		var box = o.get(p[0]) if p.size() > 1 else o
		var f: String = p[p.size() - 1]
		if box is Dictionary and (typeof(box.get(f)) == TYPE_FLOAT or typeof(box.get(f)) == TYPE_INT):
			box[f] = float(box[f]) * v / float(r.base)
			if f in ["targets", "tgN", "hits", "chain", "n"] or r.f == "trig.n":
				box[f] = JS.jround(box[f])
	return o
