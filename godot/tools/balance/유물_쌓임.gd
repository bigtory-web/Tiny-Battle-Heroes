extends SceneTree
## 유물 쌓임 재기(원작 밸런스/유물_쌓임.js를 Godot 엔진으로, 2026-12-17)
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/유물_쌓임.gd [-- --seeds=40] [--only=id,a+b] [--with=영웅id] [--set=id.키=값,...] [--lv=1] [--nohero]
##   → 화면(콘솔)에만 표를 내요(원작과 같음). --set은 파일은 안 고치고 값만 바꿔 잼
## 풀 영웅 13명에서 5명 무작위 팀끼리 거울 대결. 한쪽만 유물을 들고, 반대쪽 5명 체력·공격·방어를 몇 % 올려야 비기는지 = 유물 값.

var D: Dictionary
var SEEDS := 40
var LV := 1
var heroes := []


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "=") or a.begins_with(k + "="):   # 다른 스크립트처럼 키=값도 받아요
			return a.substr(k.length() + 3)
	return d


func _rel(id) -> Dictionary:
	return GameDB.skill_by_id(D, id)


func _mk(id: String, kn: float) -> Array:
	var out := []
	for x in id.split("+"):
		var mx: float = _rel(x).max
		out.append({"id": x, "keep": {"n": mx if kn < 0 else JS.jround(mx * kn)}})
	return out


func _place(L: Array) -> Array:
	var S := JS.jsort(L.duplicate(), func(a, b): return (0 if a.range == "melee" else 1) - (0 if b.range == "melee" else 1))
	var out := []
	for i in S.size():
		out.append({"id": S[i].id, "slot": i, "level": LV, "star": 1})
	return out


func _pick(s: int, pool: Array, n: int) -> Array:
	var r := JS.make_rng(s * 131 + 7)
	var L := pool.duplicate()
	var t := []
	for k in n:
		var i := int(floorf(r.next() * L.size()))
		t.append(L[i])
		L.remove_at(i)
	return t


func _all_up(u: BattleUnit, m: float) -> void:
	u.maxHp *= 1 + m
	u.hp *= 1 + m
	u.atk *= 1 + m
	u.def *= 1 + m


func _left(S: Array) -> float:
	var a := 0.0
	for u in S:
		a += maxf(0.0, u.hp if u.alive else 0.0)
	return a


func _score(id: String, kn: float, m: float, team_of: Callable) -> float:
	var w := 0.0
	var n := 0
	for s in range(1, SEEDS + 1):
		for sw in [0, 1]:
			var t: Array = team_of.call(s)
			var o := {"seed": s * 7 + 3}
			o["enemySkills" if sw else "skills"] = _mk(id, kn)
			var b := Battle.new(D, t, t.duplicate(true), o)
			var X: Array = b.E if sw else b.A
			var Y: Array = b.A if sw else b.E
			var M0 := 0.0
			for u in X:
				M0 += u.maxHp
			for u in Y:
				_all_up(u, m)
			while b.result == null and b.t < 120:
				b.step()
			w += (_left(X) - _left(Y)) / M0
			n += 1
	return 0.5 + w / n


func _value(id: String, kn: float, team_of: Callable) -> float:
	var lo := -0.2
	var hi := 3.0
	if _score(id, kn, hi, team_of) > 0.5:
		return INF
	if _score(id, kn, lo, team_of) < 0.5:
		return -INF
	for i in 8:
		var m := (lo + hi) / 2
		if _score(id, kn, m, team_of) > 0.5:
			lo = m
		else:
			hi = m
	return (lo + hi) / 2


## 한 판에 쌓이는 횟수(0에서 시작) — 아군 쪽에만 유물
func _gain(id: String, team_of: Callable) -> Dictionary:
	var g := 0.0
	var n := 0
	var T := 0.0
	for s in range(1, SEEDS + 1):
		var t: Array = team_of.call(s)
		var r := Battle.run(D, t, t.duplicate(true), {"seed": s * 7 + 3, "skills": _mk(id, 0)})
		var k = r.relics[0] if r.relics.size() else null
		g += k.keep.n if k != null and k.keep != null else 0.0
		T += JS.num(r.time)
		n += 1
	return {"g": g / n, "t": T / n}


func _pct(x: float) -> String:
	if is_inf(x):
		return "300%+" if x > 0 else "-20%-"
	return BalRec.num(JS.jround(x * 1000) / 10) + "%"


func _r1(x: float) -> String:
	return BalRec.num(JS.jround(x * 10) / 10)


func _init() -> void:
	D = GameDB.data()
	SEEDS = int(_arg("seeds", "40"))
	var ONLY := Array(_arg("only", "").split(",", false))
	LV = int(_arg("lv", "1"))
	for x in _arg("set", "").split(",", false):
		var kv := x.split("=")
		var ik := kv[0].split(".")
		_rel(ik[0])[ik[1]] = float(kv[1])
	for id in D.recruit.pool:
		heroes.append(GameDB.list_find(D.heroes, id))
	var WITH := []
	for id in _arg("with", "").split("+", false):
		for h in heroes:
			if h.id == id:
				WITH.append(h)
				break
	var team_rand := func(s): return _place(WITH + _pick(s, heroes.filter(func(h): return not WITH.has(h)), 5 - WITH.size()))
	var with_h := func(h): return func(s): return _place([h] + _pick(s, heroes.filter(func(x): return x != h), 4))
	var without_h := func(h): return func(s): return _place(_pick(s, heroes.filter(func(x): return x != h), 5))
	var ids: Array = ONLY if ONLY.size() else D.skills.pool
	print("| 유물 | 최대 | 한 판에 쌓임 | 최대까지 판 수 | 값(0번) | 값(절반) | 값(끝) |\n|---|---|---|---|---|---|---|")
	for id in ids:
		var d := _rel(id.split("+")[0])
		var g := _gain(id, team_rand)
		var names := []
		for x in id.split("+"):
			names.append(_rel(x).name)
		print("| %s | %s | %s | %s | %s | %s | %s |" % [" + ".join(names), BalRec.num(d.max), _r1(g.g), _r1(d.max / g.g) if g.g else "∞", _pct(_value(id, 0, team_rand)), _pct(_value(id, 0.5, team_rand)), _pct(_value(id, -1, team_rand))])
	if not (OS.get_cmdline_user_args().has("--nohero") or OS.get_cmdline_user_args().has("nohero")) and not ONLY.size():
		var stk := ids.filter(func(id): return _rel(id).get("kind") == "stack")
		var hn := []
		for id in stk:
			hn.append(_rel(id).name)
		print("\n영웅이 있을 때 / 없을 때 한 판에 쌓이는 횟수 (쌓임 유물)\n| 영웅 | " + " | ".join(hn) + " |\n|---|---|---|---|---|")
		for h in heroes:
			var cells := []
			for id in stk:
				cells.append(_r1(_gain(id, with_h.call(h)).g) + " / " + _r1(_gain(id, without_h.call(h)).g))
			print("| " + h.name + " | " + " | ".join(cells) + " |")
	quit(0)
