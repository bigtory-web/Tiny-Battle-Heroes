extends SceneTree
## 사거리 1칸의 가치(조합 안)(원작 밸런스/사거리_가치.js를 Godot 엔진으로, 2026-12-17)
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/사거리_가치.gd [-- --seeds=120] [root=경로]
##   → 밸런스/사거리_가치.md
## 직업_가치와 같은 팀(1성 일반 무작위 5명, 스킬 끔). 한 영웅만 A쪽 사거리 +1칸, B쪽 같은 영웅 체력·공격 ×k로 비기는 k → 1칸 = (k − 1).

const JOBS := ["guardian", "warrior", "assassin", "bard", "archer", "mage"]
const RC := [52, 100, 150, 210, 262, 314, 366] # 능력치_가치.js의 칸

var D: Dictionary
var SEEDS := 120
var H1 := []
var reach_info := {}


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "=") or a.begins_with(k + "="):   # 다른 스크립트처럼 키=값도 받아요
			return a.split("=")[1]
	return d


func _pick_of(r: JS.Rng, L: Array):
	return L[int(floorf(r.next() * L.size()))]


func _up_one(reach: float) -> int:
	var ci := 0
	for i in RC.size():
		if absf(RC[i] - reach) < absf(RC[ci] - reach):
			ci = i
	return RC[mini(RC.size() - 1, ci + 1)]


func _place(L: Array) -> Array:
	var used := {}
	var out := []
	for h in L:
		for s in ([0, 1, 2, 3, 4, 5] if h.range == "melee" else [8, 7, 6, 5, 4, 3]):
			if not used.has(s):
				used[s] = true
				out.append(s)
				break
	return out


func _cases(job: String) -> Array:
	var out := []
	var J := H1.filter(func(h): return h.job == job)
	for s in range(1, SEEDS + 1):
		var r := JS.make_rng(s * 131 + 7)
		var L := []
		for i in 4:
			L.append(_pick_of(r, H1))
		L.append(_pick_of(r, J))
		out.append({"s": s, "L": L})
	return out


func _sum_hp(S: Array, left: bool) -> float:
	var a := 0.0
	for v in S:
		a += maxf(0.0, v.hp if v.alive else 0.0) if left else v.maxHp
	return a


func _score(C: Array, k: float) -> float:
	var w := 0.0
	var n := 0
	for c in C:
		for sw in [0, 1]:
			var p := _place(c.L)
			var t := []
			for i in c.L.size():
				t.append({"id": c.L[i].id, "slot": p[i], "level": 1, "star": 1})
			var b := Battle.new(D, t, t.duplicate(true), {"seed": c.s * 7 + 3, "statsOnly": true})
			var X: Array = b.E if sw else b.A
			var Y: Array = b.A if sw else b.E
			var r0: float = X[4].reach
			X[4].reach = _up_one(r0)
			reach_info[c.L[4].job] = [r0, X[4].reach]
			Y[4].maxHp *= k
			Y[4].hp *= k
			Y[4].atk *= k
			var M0 := _sum_hp(X, false) + _sum_hp(Y, false)
			while b.result == null and b.t < 90:
				b.step()
			w += (_sum_hp(X, true) - _sum_hp(Y, true)) / M0 * 2
			n += 1
	return 0.5 + w / n


func _tie_k(C: Array) -> float:
	var lo := log(0.5)
	var hi := log(4.0)
	if _score(C, 4) > 0.5:
		return INF
	if _score(C, 0.5) < 0.5:
		return 0.5
	for i in 12:
		var m := (lo + hi) / 2
		if _score(C, exp(m)) > 0.5:
			lo = m
		else:
			hi = m
	return exp((lo + hi) / 2)


func _init() -> void:
	D = GameDB.data()
	SEEDS = int(_arg("seeds", "120"))
	H1 = D.heroes.filter(func(h): return not JS.truthy(h.get("mob")) and int(JS.orv(h.get("grade"), 1)) == 1 and JOBS.has(h.get("job")))
	var pc := func(x): return ("+" if x >= 0 else "") + BalRec.num(JS.jround(x * 100)) + "%"
	var rcs := []
	for v in RC:
		rcs.append(str(v))
	var md := "# 사거리 1칸의 가치 — 조합 안 (" + Time.get_date_string_from_system(true) + ")\n\n- 직업_가치.js와 같은 팀(1성 일반 무작위 5명, 스킬 끔). 한 영웅만 사거리 +1칸, 상대 쪽 같은 영웅 체력·공격 ×k로 비김. 판 " + str(SEEDS) + "개 × 양쪽.\n- 칸 = " + " · ".join(rcs) + "(능력치_가치.js와 같음).\n\n| 직업 | 사거리 지금 → +1칸 | 1칸 = 체력·공격 |\n|---|---|---|\n"
	for j in JOBS:
		var C := _cases(j)
		var k := _tie_k(C)
		var ri: Array = reach_info.get(j, [])
		# shortcut: 원작은 ri가 비면 "NaN → undefined"를 써요. 판이 1개 이상이면 늘 차서 따라 하지 않음
		var line := "| %s | %s → %s | %s |" % [D.jobs[j], BalRec.num(JS.jround(ri[0])), BalRec.num(ri[1]), "+300% 넘음" if k == INF else pc.call(k - 1)]
		md += line + "\n"
		print(line)
	BalRec.write("밸런스/사거리_가치.md", md)
	print("\n" + md)
	quit(0)
