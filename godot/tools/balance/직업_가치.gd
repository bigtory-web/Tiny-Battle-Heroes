extends SceneTree
## 직업 가치(조합 안)(원작 밸런스/직업_가치.js를 Godot 엔진으로, 2026-12-17)
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/직업_가치.gd [-- --seeds=120] [root=경로]
##   → 밸런스/직업_가치.md
## 1성 일반 무작위 5명 팀에서 한 자리만 재는 직업 vs 전사. 재는 영웅 체력·공격 ×k로 비기는 k → 팀 안 가치 = 1 ÷ k.

const JOBS := ["guardian", "warrior", "assassin", "bard", "archer", "mage"]

var D: Dictionary
var SEEDS := 120
var H1 := []


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "=") or a.begins_with(k + "="):   # 다른 스크립트처럼 키=값도 받아요
			return a.split("=")[1]
	return d


func _by_job(j: String) -> Array:
	return H1.filter(func(h): return h.job == j)


func _pick_of(r: JS.Rng, L: Array):
	return L[int(floorf(r.next() * L.size()))]


func _unit1(id) -> BattleUnit:
	return Battle.new(D, [{"id": id, "slot": 0, "level": 1}], [{"id": id, "slot": 0, "level": 1}], {"seed": 1}).A[0]


func _fval(u: BattleUnit) -> float:
	var cm = JS.g(D.battle.get("crit"), "mul")
	var k: float = (float(cm) - 1) if (cm is float or cm is int) else NAN # (mul - 1 || 1)
	if not JS.truthy(k):
		k = 1
	return sqrt(u.maxHp * (1 + u.def / D.battle.defK) * u.atk / u.interval * (1 + JS.orv(u.crit, 0.0) * k))


## 자리: 근접 앞(0·1·2), 원거리 뒤(8·7·6), 넘치면 가운데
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
	for s in range(1, SEEDS + 1):
		var r := JS.make_rng(s * 131 + 7)
		var others := []
		for i in 4:
			others.append(_pick_of(r, H1))
		var X = _pick_of(r, _by_job(job))
		var W = _pick_of(r, _by_job("warrior"))
		out.append({"s": s, "others": others, "X": X, "W": W})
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
			var LA: Array = c.others + [c.X]
			var LB: Array = c.others + [c.W]
			var pa := _place(LA)
			var pb := _place(LB)
			var tA := []
			var tB := []
			for i in LA.size():
				tA.append({"id": LA[i].id, "slot": pa[i], "level": 1, "star": 1})
			for i in LB.size():
				tB.append({"id": LB[i].id, "slot": pb[i], "level": 1, "star": 1})
			var o := {"seed": c.s * 7 + 3, "statsOnly": true}
			var b := Battle.new(D, tB, tA, o) if sw else Battle.new(D, tA, tB, o)
			var X: Array = b.E if sw else b.A
			var Y: Array = b.A if sw else b.E
			var u: BattleUnit = X[4]
			u.maxHp *= k
			u.hp *= k
			u.atk *= k
			var M0 := _sum_hp(X, false) + _sum_hp(Y, false)
			while b.result == null and b.t < 90:
				b.step()
			w += (_sum_hp(X, true) - _sum_hp(Y, true)) / M0 * 2
			n += 1
	return 0.5 + w / n


func _tie_k(C: Array) -> float:
	var lo := log(0.2)
	var hi := log(5.0)
	if _score(C, 5) < 0.5:
		return INF
	if _score(C, 0.2) > 0.5:
		return 0
	for i in 12:
		var m := (lo + hi) / 2
		if _score(C, exp(m)) > 0.5:
			hi = m
		else:
			lo = m
	return exp((lo + hi) / 2)


func _init() -> void:
	D = GameDB.data()
	SEEDS = int(_arg("seeds", "120"))
	H1 = D.heroes.filter(func(h): return not JS.truthy(h.get("mob")) and int(JS.orv(h.get("grade"), 1)) == 1 and JOBS.has(h.get("job")))
	var r2 := func(x): return ("Infinity" if x > 0 else "-Infinity") if is_inf(x) else BalRec.num(JS.jround(x * 100) / 100.0)
	var md := "# 직업 가치 — 조합 안 (" + Time.get_date_string_from_system(true) + ")\n\n- 1성 일반 영웅, 무작위 5명 팀에서 한 자리만 재는 직업 vs 전사. 판 " + str(SEEDS) + "개 × 양쪽 자리 바꿈. 스킬 끔, 직업 효과 남김.\n- 잰 가치 = 비기려고 재는 영웅 체력·공격에 곱한 k의 역수(전사 = 1). 식 가치 = √(버티는 힘 × DPS)의 같은 영웅끼리 비.\n- 식이 못 세는 몫 = 잰 가치 ÷ 식 가치. 1보다 크면 식보다 실제가 값짐(사거리·자리·직업 효과 등).\n\n| 직업 | 식 가치 | 잰 가치 | 식이 못 세는 몫 | 일반 영웅 수 |\n|---|---|---|---|---|\n"
	for j in JOBS:
		var C := _cases(j)
		var fx := 0.0
		for c in C:
			fx += _fval(_unit1(c.X.id)) / _fval(_unit1(c.W.id))
		fx /= C.size()
		var k = null if j == "warrior" else _tie_k(C)
		var mv: float = 1.0 if k == null else 1.0 / k
		var line := "| %s | %s | %s | %s | %d |" % [D.jobs[j], r2.call(fx), "1 (기준)" if k == null else r2.call(mv), "—" if k == null else r2.call(mv / fx), _by_job(j).size()]
		md += line + "\n"
		print(line)
	BalRec.write("밸런스/직업_가치.md", md)
	print("\n" + md)
	quit(0)
