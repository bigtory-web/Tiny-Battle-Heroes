extends SceneTree
## 유물 가치 맞추기(원작 밸런스/유물_맞추기.js를 Godot 엔진으로, 2026-12-17)
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/유물_맞추기.gd -- --ids=burnfront,burnarcher [--seeds=120] [--check] [--count=burnhuman] [root=경로]
##   → 밸런스/유물_맞추기.md (자료 파일은 안 고쳐요, 찾은 amount는 표에만)
## 목표: 유물 1개 = 같은 등급 영웅 0.5명분. 유물 쪽 vs 유물 없이 5명 전원 체력·공격·방어 +m 쪽, 비기는 m = 유물 가치.
## --check: 지금 amount 그대로 가치만 잼. --count=id: 그 유물 범위 인원을 0~5명으로 고정.

const HPK := 0.6
const JIT := 0.25
const GF := [1, 1.12, 1.24, 1.36]
const LV := 1
const JOBS := ["guardian", "warrior", "archer", "mage", "bard", "assassin"]

var D: Dictionary
var SEEDS := 120
var heroes := []
var covered := 0
var covered_n := 0


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "=") or a.begins_with(k + "="):   # 다른 스크립트처럼 키=값도 받아요
			return a.split("=")[1]
	return d


func _relic(id) -> Dictionary:
	return GameDB.skill_by_id(D, id)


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


func _team_rand(s: int) -> Array:
	return _place(_pick(s, heroes, 5))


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


func _score(id: String, m: float, team_of: Callable) -> float:
	var w := 0.0
	var n := 0
	for s in range(1, SEEDS + 1):
		for sw in [0, 1]:
			var t: Array = team_of.call(s)
			var o := {"seed": s * 7 + 3}
			o["enemySkills" if sw else "skills"] = [{"id": id}]
			var b := Battle.new(D, t, t.duplicate(true), o)
			var r := JS.make_rng(s * 977 + 11)
			for i in b.A.size():
				var fh := 1 - JIT + 2 * JIT * r.next()
				var fa := 1 - JIT + 2 * JIT * r.next()
				for v in [b.A[i], b.E[i]]:
					v.maxHp *= fh * HPK
					v.hp *= fh * HPK
					v.atk *= fa
			var X: Array = b.E if sw else b.A
			var Y: Array = b.A if sw else b.E
			var M0 := 0.0
			for u in X:
				M0 += u.maxHp
			for u in Y:
				_all_up(u, m)
			for u in X:
				if JS.truthy(u.relBurn):
					covered += 1
			covered_n += 1
			while b.result == null and b.t < 90:
				b.step()
			w += (_left(X) - _left(Y)) / M0
			n += 1
	return 0.5 + w / n


func _value(id: String, team_of: Callable) -> float:
	var lo := -0.3
	var hi := 1.0
	if _score(id, hi, team_of) > 0.5:
		return INF
	if _score(id, lo, team_of) < 0.5:
		return -INF
	for i in 9:
		var m := (lo + hi) / 2
		if _score(id, m, team_of) > 0.5:
			lo = m
		else:
			hi = m
	return (lo + hi) / 2


## Math.round(x * 1000) / 10 + '%'
func _pct(x: float) -> String:
	if is_inf(x):
		return ("Infinity" if x > 0 else "-Infinity") + "%"
	return BalRec.num(JS.jround(x * 1000) / 10) + "%"


func _r3(x: float) -> float:
	return JS.jround(x * 1000) / 1000


func _init() -> void:
	D = GameDB.data()
	SEEDS = int(_arg("seeds", "120"))
	heroes = D.heroes.filter(func(h): return not JS.truthy(h.get("mob")) and JOBS.has(h.get("job")))
	var avg_gf := 0.0
	for h in heroes:
		avg_gf += GF[int(JS.orv(h.get("grade"), 1)) - 1]
	avg_gf /= heroes.size()
	var md := "# 유물 맞추기 (" + Time.get_date_string_from_system(true) + ")\n\n- 목표: 같은 등급 영웅 0.5명분 = 팀 5명 능력치 +(0.5 × 등급 배율 ÷ (5 × 65명 평균 등급 배율 " + BalRec.num(_r3(avg_gf)) + ")). 판 " + str(SEEDS) + "개 × 양쪽.\n- 값 = 유물 없는 쪽 5명 체력·공격·방어를 몇 % 올려야 비기나.\n\n"
	var ids := Array(_arg("ids", "").split(",", false))
	var CHECK := (OS.get_cmdline_user_args().has("--check") or OS.get_cmdline_user_args().has("check"))
	var CNT := _arg("count", "")
	if ids.size():
		md += "| 유물 | 등급 | 목표 | amount 전 → 후 | 잰 값 | 평균 붙은 인원 |\n|---|---|---|---|---|---|\n"
		for id in ids:
			var d := _relic(id)
			var tgt: float = 0.5 * GF[int(d.grade) - 1] / (5 * avg_gf)
			var a0 = d.amount
			if not CHECK:
				var lo := 0.0
				var hi := 4.0
				for i in 10:
					d.amount = (lo + hi) / 2
					if _score(id, tgt, _team_rand) > 0.5:
						hi = d.amount
					else:
						lo = d.amount
				d.amount = _r3((lo + hi) / 2)
			covered = 0
			covered_n = 0
			var v := _value(id, _team_rand)
			var cv := float(covered) / covered_n if covered_n else 0.0
			var line := "| %s | %s | %s | %s → %s | %s | %s |" % [d.name, BalRec.num(d.grade), _pct(tgt), BalRec.num(a0), BalRec.num(d.amount), _pct(v), BalRec.num(JS.jround(cv * 100) / 100)]
			md += line + "\n"
			print(line)
	if CNT != "":
		var d := _relic(CNT)
		var ok := func(h) -> bool:
			if h.get("el") == "fire":
				return false
			var tg = d.get("tag")
			if not JS.truthy(tg):
				return true
			if JS.truthy(tg.get("job")):
				return h.get("job") == tg.job
			if JS.truthy(tg.get("race")):
				return h.get("race") == tg.race
			return h.get("el") == tg.get("el")
		var IN := heroes.filter(ok)
		var OUT := heroes.filter(func(h): return not ok.call(h))
		md += "\n## " + d.name + " 인원별 (amount " + BalRec.num(d.amount) + ")\n\n| 범위 안 인원 | 잰 값 | 1명당 |\n|---|---|---|\n"
		for k in range(0, 6):
			var v := _value(CNT, func(s): return _place(_pick(s, IN, k) + _pick(s + 5000, OUT, 5 - k)))
			var line := "| %d | %s | %s |" % [k, _pct(v), _pct(v / k) if k else "—"]
			md += line + "\n"
			print(line)
	BalRec.write("밸런스/유물_맞추기.md", md)
	print("\n" + md)
	quit(0)
