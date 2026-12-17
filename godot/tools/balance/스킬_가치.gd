extends SceneTree
## 영웅별 스킬 가치(궁극기·패시브)(원작 밸런스/스킬_가치.js를 Godot 엔진으로, 2026-12-17)
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/스킬_가치.gd [-- stage=1|2|3] [mix=jitter|team|none] [root=경로]
##   → 밸런스/스킬_가치.md + 밸런스/기록/스킬_가치_<날짜>.json
## 방법: 표준 팀 거울 전에서 그 영웅 자리만 한쪽은 스킬 켬, 다른 쪽은 그 영웅만 끔(noUlt / noPas). 끈 쪽을 몇 레벨 올려야 비기는지 = 스킬 가치(레벨) → 능력치 가격표 점수로
## 궁극기는 1성, 패시브는 3성(data.gradeEffects.passiveOn)에서 따로 잼
## 원작보다 20~30배 느려요(1단계도 1~2시간쯤)

const JOBS := ["guardian", "warrior", "archer", "mage", "bard", "assassin"]
const JN := {"guardian": "수호자", "warrior": "전사", "archer": "궁수", "mage": "마법사", "bard": "음유시인", "assassin": "암살자"}
const GN := {1: "일반", 2: "고급", 3: "희귀", 4: "전설"}
const LV := 1
const ITER := 11
const MLO := -0.6
const MHI := 6.0  # 상대 그 영웅 체력·공격·방어 −60% ~ +600%(= +24레벨) 안에서 찾음

var D: Dictionary
var G: float
var GL: float
var MM: Array
var PSTAR := 3
var STAGE := 1
var SEEDS := 10
var MIX := "jitter"
var U := {}
var REP := {}
var byJob := {}
var PR: Dictionary


func unit1(id) -> BattleUnit:
	return Battle.new(D, [{"id": id, "slot": 0, "level": LV, "star": 1}], [{"id": id, "slot": 0, "level": 1}], {"seed": 1}).A[0]


func _avg(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s / a.size()


func r0(x: float) -> float:
	return JS.jround(x)


func r2(x: float) -> float:
	return JS.jround(x * 100) / 100


func sg(x: float) -> String:
	return ("+" if x >= 0 else "") + BalRec.num(x)


func gr(h: Dictionary) -> int:
	return int(JS.orv(h.get("grade"), 1))


func team_for(j: String) -> Array:
	var ids := ["guardian", "warrior", "archer", "mage", "assassin" if j == "assassin" else "bard"]
	var slots := [0, 1, 3, 6, 4]
	var out := []
	for i in 5:
		out.append({"id": REP[ids[i]], "slot": slots[i], "level": LV, "star": 1})
	return out


func all_up(u: BattleUnit, m: float) -> void:
	u.maxHp *= 1 + m
	u.hp *= 1 + m
	u.atk *= 1 + m
	u.def *= 1 + m


func team_of(t: Array, idx: int, s: int) -> Array:
	if MIX != "team":
		return t
	var r := JS.make_rng(s * 131 + 7)
	var out := []
	for i in t.size():
		if i == idx:
			out.append(t[i])
		else:
			var L: Array = byJob[GameDB.hero_by_id(D, t[i].id).job]
			var x: Dictionary = t[i].duplicate()
			x.id = L[floori(r.next() * L.size())]
			out.append(x)
	return out


func _left(S: Array) -> float:
	var a := 0.0
	for u in S:
		a += maxf(0.0, u.hp if u.alive else 0.0)
	return a


## 켠 쪽과 끈 쪽(off = {noUlt} / {noPas}) 거울 전. 끈 쪽 그 영웅을 m만큼 올림. 0.5 = 비김
func score(t0: Array, idx: int, off: Dictionary, m: float) -> float:
	var w := 0.0
	var n := 0
	for s in range(1, SEEDS + 1):
		for sw in [0, 1]:
			var t := team_of(t0, idx, s)
			var tX := t.map(func(x): return x.duplicate())
			var tY := []
			for i in t.size():
				var y: Dictionary = t[i].duplicate()
				if i == idx:
					y.merge(off, true)
				tY.append(y)
			var o := {"seed": s * 7 + 3}
			var b := Battle.new(D, tY, tX, o) if sw else Battle.new(D, tX, tY, o)
			if MIX == "jitter":
				var r := JS.make_rng(s * 977 + 11)
				for i in b.A.size():
					var fh := 0.9 + 0.2 * r.next()
					var fa := 0.9 + 0.2 * r.next()
					for v in [b.A[i], b.E[i]]:
						v.maxHp *= fh
						v.hp *= fh
						v.atk *= fa
			var X: Array = b.E if sw else b.A
			var Y: Array = b.A if sw else b.E
			var M0 := 0.0
			for u in X:
				M0 += u.maxHp
			all_up(Y[idx], m)
			while b.result == null and b.t < 90:
				b.step()
			w += (_left(X) - _left(Y)) / M0
			n += 1
	return 0.5 + w / n


func lv_equiv(t: Array, idx: int, off: Dictionary) -> float:
	var lo := MLO
	var hi := MHI
	if score(t, idx, off, hi) > 0.5:
		return INF
	if score(t, idx, off, lo) < 0.5:
		return -INF
	for i in ITER:
		var m := (lo + hi) / 2
		if score(t, idx, off, m) > 0.5:
			lo = m
		else:
			hi = m
	return GL * (lo + hi) / 2 / G


func stat_pts(h: Dictionary):
	var k: String = h.name + "(" + JN[h.job] + " " + str(gr(h)) + "등급)"
	var V = PR.values.get("영웅 1성")
	return V.get(k) if V is Dictionary else null


func price_of(j: String):
	return PR.values.get("가격 " + JN[j])


## 레벨 1단계 = 체력·공격·방어 ×(1 + G/GL). 그 영웅(star 배율 포함)의 세 능력치 점수 × G/GL = 1레벨의 점수
func pts_per_lv(h: Dictionary, star: int) -> float:
	var p = price_of(h.job)
	if not JS.truthy(p):
		return NAN
	var u: BattleUnit = U[h.id]
	var m: float = MM[star - 1]
	return G / GL * m * (u.maxHp * p["체력 1"] + u.atk * p["공격력 1"] + u.def * p["방어 1"])


## 팀에 특정 종족·속성 아군이 있어야 센 스킬(표준 팀에선 값이 낮게 나올 수 있음)
func cond(h: Dictionary) -> bool:
	var ul = h.get("ult")
	var ps = h.get("passive")
	return (JS.truthy(ul) and (JS.truthy(ul.get("race")) or JS.truthy(ul.get("forestHaste")))) or (JS.truthy(ps) and ["forestHeal", "ultBeastEnergy"].has(ps.get("kind")))


func fmt_lv(v: float) -> String:
	return "못 잼(너무 셈)" if v == INF else "못 잼(손해)" if v == -INF else sg(r2(v))


func pts(v: float, h: Dictionary, star: int):
	return r0(v * pts_per_lv(h, star)) if is_finite(v) else null


func _s(v) -> String:
	return "—" if v == null else BalRec.num(v)


func _fail(msg: String) -> void:
	printerr(msg)
	quit(1)


func _init() -> void:
	var a := BalRec.args({"stage": "1", "mix": "jitter"})
	STAGE = int(a.stage)
	SEEDS = {1: 10, 2: 100, 3: 200}.get(STAGE, 0)
	if not SEEDS:
		_fail("stage는 1, 2, 3 중 하나")
		return
	MIX = a.mix
	if not ["jitter", "team", "none"].has(MIX):
		_fail("mix는 jitter, team, none 중 하나")
		return
	D = GameDB.data()
	G = D.growth.perLevel
	GL = 1 + G * (LV - 1)
	MM = JS.orv(JS.g(D.recruit.get("merge"), "mul"), D.recruit.get("starMul"))
	PSTAR = int(JS.orv(JS.g(JS.g(D.get("gradeEffects"), "passiveOn"), "star"), 3))
	var heroes: Array = D.heroes.filter(func(h): return not JS.truthy(h.get("mob")) and JOBS.has(h.get("job")))
	for h in heroes:
		U[h.id] = unit1(h.id)
		if not byJob.has(h.job):
			byJob[h.job] = []
		byJob[h.job].append(h.id)
	# 대표 영웅·표준 팀(능력치_가격과 같은 방법)
	for j in JOBS:
		var L: Array = heroes.filter(func(h): return h.job == j).map(func(h): return {"h": h, "u": U[h.id]})
		var hp := _avg(L.map(func(x): return x.u.maxHp))
		var at := _avg(L.map(func(x): return x.u.atk))
		var iv := _avg(L.map(func(x): return x.u.interval))
		var ds := L.map(func(x): return {"id": x.h.id, "d": absf(log(x.u.maxHp / hp)) + absf(log(x.u.atk / at)) + absf(log(x.u.interval / iv))})
		REP[j] = JS.jsort(ds, func(p, q): return p.d - q.d)[0].id
	# 능력치 가격표(가장 최근 기록)
	var PL := BalRec.list("능력치_가격")
	if PL.is_empty():
		_fail("능력치_가격 기록이 없어요. 먼저 node 밸런스/능력치_가격.js")
		return
	var pF: String = PL[-1]
	PR = JSON.parse_string(FileAccess.get_file_as_string(BalRec.root().path_join("밸런스/기록").path_join(pF)))

	var t0 := Time.get_ticks_msec()
	var R := []
	for j in JOBS:
		var base := team_for(j)
		var idx := -1
		for i in base.size():
			if base[i].id == REP[j]:
				idx = i
				break
		if absf(score(base, idx, {}, 0) - 0.5) > 1e-9:
			_fail("검산 실패: 스킬 켬끼리 거울 전이 비김이 아님 " + JN[j])
			return
		for h in heroes:
			if h.job != j:
				continue
			var t1 := base.duplicate()
			t1[idx] = base[idx].duplicate()
			t1[idx].id = h.id
			var t3 := t1.duplicate()
			t3[idx] = t1[idx].duplicate()
			t3[idx].star = PSTAR
			var ult: float = lv_equiv(t1, idx, {"noUlt": true}) if JS.truthy(h.get("ult")) else 0.0
			var pas = lv_equiv(t3, idx, {"noPas": true}) if JS.truthy(h.get("passive")) and h.passive.get("kind") != "none" else null
			R.append({"h": h, "ult": ult, "pas": pas, "sp": stat_pts(h)})
			printerr(".")

	for r in R:
		var h: Dictionary = r.h
		r.ultP = pts(r.ult, h, 1)
		r.pasP = 0 if r.pas == null else pts(r.pas, h, PSTAR)
		var s1 = r.sp
		var p = price_of(h.job)
		var u: BattleUnit = U[h.id]
		var s3 = null if s1 == null or not JS.truthy(p) else s1 + (MM[PSTAR - 1] - 1) * (u.maxHp * p["체력 1"] + u.atk * p["공격력 1"] + u.def * p["방어 1"])
		r.tot1 = s1 + r.ultP if s1 != null and r.ultP != null else null
		r.tot3 = s3 + r.ultP * (pts_per_lv(h, PSTAR) / pts_per_lv(h, 1)) + r.pasP if s3 != null and r.ultP != null and r.pasP != null else null
		r.s3 = s3

	var md := "# 영웅별 스킬 가치 (2026-11-28)\n\n"
	md += "- 표준 팀(수호·전사·궁수·마법 + 음유, 암살을 잴 땐 음유 대신 암살) 거울 전, 레벨 " + str(LV) + ". 그 직업 자리에 그 영웅을 넣고, 한쪽만 그 영웅의 스킬을 끈 뒤 끈 쪽을 몇 레벨 올려야 비기는지 쟀어요. 나머지 4명은 양쪽 다 스킬 켬.\n"
	md += "- **궁극기는 1성, 패시브는 " + str(PSTAR) + "성**에서 잼(지금 규칙상 패시브는 " + str(PSTAR) + "성부터 켜져요). 패시브를 잴 땐 궁극기는 양쪽 다 켬.\n"
	md += "- 점수 = 그 레벨 × 그 영웅의 1레벨 점수(능력치 가격표 " + str(PR.at) + " " + str(PR.commit) + " 기준). 능력치 점수와 같은 단위라 더할 수 있어요. 1000점 = 직업 평균 1성 영웅의 능력치(가상).\n"
	md += "- 측정 단계: **" + str(STAGE) + "단계** (시드 " + str(SEEDS) + "개 × 양쪽 = 한 번 잴 때 " + str(SEEDS * 2) + "판). 판 섞기: " + {"jitter": "판마다 자리별 체력·공격 ±10%(양쪽 같게)", "team": "판마다 나머지 4명을 각 직업 무작위 영웅으로", "none": "안 섞음"}[MIX] + ".\n"
	md += "- 🔗 = 팀에 특정 종족·속성 아군이 있어야 센 스킬이라, 표준 팀에선 값이 낮게 나왔을 수 있어요. \"못 잼(너무 셈)\" = 끈 쪽을 +" + BalRec.num(r2(GL * MHI / G)) + "레벨 올려도 못 따라감.\n\n"
	md += "## 1. 영웅별\n\n| 직업 | 등급 | 영웅 | 궁극기 | 궁극기 (레벨) | 궁극기 점수 | 패시브 (" + str(PSTAR) + "성, 레벨) | 패시브 점수 | 능력치 점수(1성) | 합계 1성 | 합계 " + str(PSTAR) + "성 |\n|---|---|---|---|---|---|---|---|---|---|---|\n"
	for r in R:
		var h: Dictionary = r.h
		var un = h.get("ultName")
		if not JS.truthy(un):
			un = h.ult.get("kind") if JS.truthy(h.get("ult")) else null
		if not JS.truthy(un):
			un = "—"
		md += "| " + JN[h.job] + " | " + GN[gr(h)] + " | " + h.name + (" 🔗" if cond(h) else "") + " | " + str(un) + " | " + fmt_lv(r.ult) + " | " + _s(r.ultP) + " | " + ("없음" if r.pas == null else fmt_lv(r.pas)) + " | " + ("0" if r.pas == null else _s(r.pasP)) + " | " + _s(r.sp) + " | " + ("—" if r.tot1 == null else BalRec.num(r0(r.tot1))) + " | " + ("—" if r.tot3 == null else BalRec.num(r0(r.tot3))) + " |\n"
	var GR := []
	for h in heroes:
		if not GR.has(gr(h)):
			GR.append(gr(h))
	GR.sort()
	var cell := func(j: String, g: int, key: String) -> String:
		var V := []
		for r in R:
			if r.h.job == j and gr(r.h) == g and r[key] != null:
				V.append(r[key])
		return BalRec.num(r0(_avg(V))) + " (" + str(V.size()) + "명)" if V.size() else "—"
	var head := "| 직업 | " + " | ".join(GR.map(func(g): return GN[g])) + " |\n|---|" + "|".join(GR.map(func(_g): return "---")) + "|\n"
	var rows := func(key: String) -> String:
		return "\n".join(JOBS.map(func(j): return "| " + JN[j] + " | " + " | ".join(GR.map(func(g): return cell.call(j, g, key))) + " |"))
	md += "\n## 2. 직업 × 등급 평균\n\n### 궁극기 점수\n\n" + head + rows.call("ultP") + "\n"
	md += "\n### 합계 1성 (능력치 + 궁극기)\n\n" + head + rows.call("tot1") + "\n"
	md += "\n### 합계 " + str(PSTAR) + "성 (능력치 + 궁극기 + 패시브)\n\n" + head + rows.call("tot3") + "\n"
	md += "\n## 3. 같은 종류 궁극기끼리\n\n"
	var KG := {}
	for r in R:
		var k = r.h.ult.get("kind") if JS.truthy(r.h.get("ult")) else null
		if JS.truthy(k):
			if not KG.has(k):
				KG[k] = []
			KG[k].append(r)
	var ent := []
	for k in KG:
		if KG[k].size() > 1:
			ent.append([k, KG[k]])
	JS.jsort(ent, func(x, y): return y[1].size() - x[1].size())
	for e in ent:
		var v: Array = JS.jsort(e[1], func(x, y): return JS.num(y.ultP) - JS.num(x.ultP))
		md += "- **" + str(e[0]) + "** (" + str(v.size()) + "명): " + " · ".join(v.map(func(r): return r.h.name + "(" + JN[r.h.job] + " " + GN[gr(r.h)] + ") " + (fmt_lv(r.ult) if r.ultP == null else BalRec.num(r.ultP) + "점"))) + "\n"

	var vals := {}
	for r in R:
		var h: Dictionary = r.h
		vals[h.name + "(" + JN[h.job] + " " + str(gr(h)) + "등급)"] = {"궁극기레벨": r2(r.ult) if is_finite(r.ult) else ("Infinity" if r.ult > 0 else "-Infinity"),
			"패시브레벨": null if r.pas == null else r2(r.pas) if is_finite(r.pas) else ("Infinity" if r.pas > 0 else "-Infinity"), "궁극기점수": r.ultP, "패시브점수": r.pasP}
	var sv := BalRec.save("스킬_가치", vals, {"레벨": LV, "단계": STAGE, "시드": SEEDS, "탐색": ITER, "섞기": MIX, "가격표": pF})
	md += BalRec.compare_md(sv.prev, sv.rec, ["궁극기점수", "패시브점수"]) + "\n기록: `밸런스/기록/" + sv.file + "`\n"
	BalRec.write("밸런스/스킬_가치.md", md)
	printerr("\n", BalRec.num(r0((Time.get_ticks_msec() - t0) / 1000.0)), "초")
	print(md)
	quit(0)
