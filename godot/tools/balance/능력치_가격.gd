extends SceneTree
## 직업별 능력치 가격표 + 직업 × 등급 × 성급 가치(원작 밸런스/능력치_가격.js를 Godot 엔진으로, 2026-12-17) → 밸런스/능력치_가격.md + 기록
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/능력치_가격.gd [-- stage=1|2|3 mix=jitter|team|none root=<결과 쓸 폴더>]
## 방법: 직업 대표 영웅 한 명의 능력치를 조금 올렸을 때 몇 레벨과 같은지(거울 전, 기준표 B와 같은 방법) → 1의 가격(레벨) → 직업 평균 영웅 = 1000점이 되게 환산
## 실측 열은 가장 최근 기준표 기록(밸런스/기록/기준표_*.json)에서 읽어요.

const JOBS := ["guardian", "warrior", "archer", "mage", "bard", "assassin"]
const JN := {"guardian": "수호자", "warrior": "전사", "archer": "궁수", "mage": "마법사", "bard": "음유시인", "assassin": "암살자"}
const LV := 1
const ITER := 10
const MLO := -0.6
const MHI := 1.5
# 재는 변화: [키, 이름, 1의 이름]. 간격은 "초당 공격 수(1 ÷ 간격)"를 능력치로 보고 재요.
const ST := [["hp", "체력 +20%", "체력 1"], ["atk", "공격력 +20%", "공격력 1"], ["def", "방어 +20%", "방어 1"], ["spd", "공격 속도 +20%", "간격 −0.1초"], ["crit", "치명 +10%p", "치명 1%p"]]

var D: Dictionary
var SEEDS := 0
var MIX := ""
var G := 0.0
var GL := 0.0
var JOB := {}
var U := {}
var byJob := {}
var heroById := {}


func _n(v) -> String:
	if (v is float) and is_inf(v):
		return "Infinity" if v > 0 else "-Infinity"
	return BalRec.num(v)


func r0(x: float) -> float: return JS.jround(x)
func r1(x: float) -> float: return JS.jround(x * 10) / 10
func r2(x: float) -> float: return JS.jround(x * 100) / 100
func r3(x: float) -> float: return JS.jround(x * 1000) / 1000
func sg(x: float) -> String: return ("+" if x >= 0 else "") + _n(x)


func avg(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s / a.size()


func allUp(u: BattleUnit, m: float) -> void:
	u.maxHp *= 1 + m
	u.hp *= 1 + m
	u.atk *= 1 + m
	u.def *= 1 + m


func apply_stat(k: String, u: BattleUnit) -> void:
	match k:
		"chk":
			allUp(u, 0.25)
		"hp":
			u.maxHp *= 1.2
			u.hp *= 1.2
		"atk":
			u.atk *= 1.2
		"def":
			u.def *= 1.2
		"spd":
			u.interval /= 1.2
		"crit":
			u.crit += 0.1


## 이 변화가 능력치 몇 단위인가(직업 평균 기준)
func units(k: String, a: Dictionary) -> float:
	match k:
		"hp":
			return a.hp * 0.2
		"atk":
			return a.atk * 0.2
		"def":
			return a.def * 0.2
		"spd":
			return 1.2 / a.iv - 1 / a.iv
	return 0.1


func teamFor(j: String) -> Array:
	var ids := []
	for x in ["guardian", "warrior", "archer", "mage", "assassin" if j == "assassin" else "bard"]:
		ids.append(JOB[x].rep.id)
	var slots := [0, 1, 3, 6, 4]
	var out := []
	for i in ids.size():
		out.append({"id": ids[i], "slot": slots[i], "level": LV, "star": 1})
	return out


## 판 섞기 team: 잴 영웅 말고 나머지 4명을 각 직업의 무작위 영웅으로
func teamOf(t: Array, idx: int, s: int) -> Array:
	if MIX != "team":
		return t
	var r := JS.make_rng(s * 131 + 7)
	var out := []
	for i in t.size():
		if i == idx:
			out.append(t[i])
			continue
		var L: Array = byJob[heroById[t[i].id].job]
		var x: Dictionary = t[i].duplicate()
		x.id = L[int(floor(r.next() * L.size()))]
		out.append(x)
	return out


func _left(S: Array) -> float:
	var a := 0.0
	for u in S:
		a += maxf(0.0, u.hp if u.alive else 0.0)
	return a


func score(t0: Array, idx: int, fA: String, m: float) -> float:
	var w := 0.0
	var n := 0
	for s in range(1, SEEDS + 1):
		for sw in [0, 1]:
			var t := teamOf(t0, idx, s)
			var b := Battle.new(D, t.map(func(x): return x.duplicate()), t.map(func(x): return x.duplicate()), {"seed": s * 7 + 3, "statsOnly": true})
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
			if fA != "":
				apply_stat(fA, X[idx])
			allUp(Y[idx], m)
			while b.result == null and b.t < 90:
				b.step()
			w += (_left(X) - _left(Y)) / M0
			n += 1
	return 0.5 + w / n


func lvEquiv(t: Array, idx: int, fA: String) -> float:
	var lo := MLO
	var hi := MHI
	if score(t, idx, fA, hi) > 0.5:
		return INF
	if score(t, idx, fA, lo) < 0.5:
		return -INF
	for i in ITER:
		var m := (lo + hi) / 2
		if score(t, idx, fA, m) > 0.5:
			lo = m
		else:
			hi = m
	return GL * (lo + hi) / 2 / G


func _fin(x) -> bool:
	return (x is float or x is int) and not is_nan(x) and not is_inf(x)


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var a0 := BalRec.args({"stage": "1", "mix": "jitter"})
	var STAGE := int(a0.stage)
	SEEDS = {1: 10, 2: 100, 3: 200}.get(STAGE, 0)
	MIX = a0.mix
	if not SEEDS or not ["jitter", "team", "none"].has(MIX):
		push_error("stage는 1, 2, 3 중 하나, mix는 jitter, team, none 중 하나")
		quit(1)
		return
	D = GameDB.data()
	G = D.growth.perLevel
	GL = 1 + G * (LV - 1)
	var MM: Array = JS.g(D.recruit.get("merge"), "mul", D.recruit.get("starMul"))
	var heroes := []
	for h in D.heroes:
		heroById[h.id] = h
		if not JS.truthy(h.get("mob")) and JOBS.has(h.get("job", "")):
			heroes.append(h)
	for h in heroes:
		U[h.id] = Battle.new(D, [{"id": h.id, "slot": 0, "level": LV, "star": 1}], [{"id": h.id, "slot": 0, "level": 1}], {"seed": 1}).A[0]
		if not byJob.has(h.job):
			byJob[h.job] = []
		byJob[h.job].append(h.id)
	# 직업 평균, 대표 영웅(기준표와 같은 방법)
	for j in JOBS:
		var L := heroes.filter(func(h): return h.job == j).map(func(h): return {"h": h, "u": U[h.id]})
		var a := {"hp": avg(L.map(func(x): return x.u.maxHp)), "atk": avg(L.map(func(x): return x.u.atk)), "def": avg(L.map(func(x): return x.u.def)), "iv": avg(L.map(func(x): return x.u.interval)), "crit": avg(L.map(func(x): return x.u.crit)), "n": L.size()}
		var rep = null
		for x in L:
			var d: float = absf(log(x.u.maxHp / a.hp)) + absf(log(x.u.atk / a.atk)) + absf(log(x.u.interval / a.iv))
			if rep == null or d < rep.d:
				rep = {"id": x.h.id, "name": x.h.name, "d": d}
		a.rep = rep
		JOB[j] = a

	# 거울 전·이분 탐색
	var Lv := {}
	var BAD := {}
	for j in JOBS:
		var t := teamFor(j)
		var idx := -1
		for i in t.size():
			if t[i].id == JOB[j].rep.id:
				idx = i
				break
		var self_s := score(t, idx, "", 0)
		if absf(self_s - 0.5) > 1e-9:
			push_error("검산 실패: " + JN[j] + " 거울 전이 비김이 아님 " + _n(self_s))
			quit(1)
			return
		var chk := lvEquiv(t, idx, "chk")
		var mono := score(t, idx, "", 0.5) < 0.5 and score(t, idx, "", MHI) < 0.5 # 기준표 B의 "못 잼" 규칙
		BAD[j] = not (chk > 0.5 and chk < 1.5) or not mono
		Lv[j] = {"chk": chk}
		for s in ST:
			Lv[j][s[0]] = lvEquiv(t, idx, s[0])
	# 1의 가격(레벨), 직업 평균 영웅 = 1000점
	var P := {}
	for j in JOBS:
		if BAD[j]:
			continue
		var a: Dictionary = JOB[j]
		var p := {}
		for s in ST:
			var v: float = Lv[j][s[0]]
			p[s[0]] = v / units(s[0], a) if _fin(v) else NAN
		var parts := {"hp": a.hp * p.hp, "atk": a.atk * p.atk, "def": a.def * p.def, "spd": (1 / a.iv) * p.spd, "crit": a.crit * 100 * (p.crit / 100)}
		var tot := 0.0
		for k in parts:
			tot += parts[k]
		p.scale = 1000 / tot
		p.parts = parts
		p.tot = tot
		P[j] = p
		if not parts.values().all(_fin):
			BAD[j] = true
	# 영웅 가치(점). star: 체력·공격·방어 × 별 배율
	var value := func(h: Dictionary, star: int) -> float:
		var p: Dictionary = P[h.job]
		var u: BattleUnit = U[h.id]
		var m: float = MM[star - 1]
		return p.scale * (u.maxHp * m * p.hp + u.atk * m * p.atk + u.def * m * p.def + (1 / u.interval) * p.spd + u.crit * p.crit)
	for j in JOBS:
		if not BAD[j]:
			var a: Dictionary = JOB[j]
			var p: Dictionary = P[j]
			var v: float = p.scale * (a.hp * p.hp + a.atk * p.atk + a.def * p.def + (1 / a.iv) * p.spd + a.crit * p.crit)
			if absf(v - 1000) > 1e-6:
				push_error("검산 실패: 직업 평균 ≠ 1000 " + j + " " + _n(v))
				quit(1)
				return

	# 실측(기준표 D): 가장 최근 기준표 기록에서 읽어요
	var dL := BalRec.list("기준표")
	var DREC = JSON.parse_string(FileAccess.get_file_as_string(BalRec.root().path_join("밸런스/기록").path_join(dL[-1]))) if dL.size() else null
	var DV: Dictionary = DREC.values.get("D 영웅", {}) if DREC is Dictionary else {}
	var dOf := func(h: Dictionary):
		for k in DV:
			if k.begins_with(h.name + "(" + JN[h.job] + " "):
				return DV[k]
		return null

	# ── md
	var fmtP := func(j: String, s: Array) -> String:
		var v: float = P[j][s[0]]
		if not _fin(v):
			return "못 잼"
		var pt: float = v * P[j].scale * (1.0 if s[0] == "spd" else (0.01 if s[0] == "crit" else 1.0))
		if s[0] == "spd":
			var a: Dictionary = JOB[j]
			var d: float = (1 / (a.iv - 0.1) - 1 / a.iv)
			return _n(r0(d * v * P[j].scale)) + "점"
		return _n(r0(pt) if absf(pt) >= 10 else (r1(pt) if absf(pt) >= 1 else r2(pt))) + "점"
	var jh := " | ".join(JOBS.map(func(j): return JN[j]))
	var jd := "|---|" + "|".join(JOBS.map(func(_j): return "---")) + "|\n"
	var md := "# 직업별 능력치 가격표 (능력치만, 2026-11-28)\n\n스킬(궁극기·패시브)을 뺀 능력치만이에요. 직업 효과는 남겼어요. 숫자는 지금 data.js 그대로이고, 게임 숫자는 안 바꿨어요.\n\n"
	md += "- **1000점은 가상 기준이에요.** 직업마다 1레벨 1성 평균 영웅 = 1000점. 영웅 가치 = 능력치마다 (값 × 그 직업 가격)을 더한 것.\n"
	md += "- 직업끼리 1000점은 같은 힘이 아니에요(각자 자기 직업 기준). 직업 사이는 조합 대결로 따로 봐요.\n"
	md += "- 잰 방법: 표준 팀(수호·전사·궁수·마법 + 음유, 암살을 잴 땐 음유 대신 암살) 거울 전, 레벨 " + str(LV) + ". 직업 대표 영웅 한 명의 능력치를 올리고, 상대 같은 영웅의 레벨을 얼마나 올려야 비기는지(이분 탐색).\n"
	md += "- 측정 단계: **" + str(STAGE) + "단계** (시드 " + str(SEEDS) + "개 × 양쪽 = 한 번 잴 때 " + str(SEEDS * 2) + "판). 1단계는 방향만 보는 빠른 확인이에요.\n"
	md += "- 판 섞기: **" + {"jitter": "팀 그대로, 판마다 자리별 체력·공격 ±10%(양쪽 같게)", "team": "판마다 나머지 4명을 각 직업 무작위 영웅으로", "none": "안 섞음(예전 방식, 절벽 문제 있음)"}[MIX] + "** (--mix=" + MIX + ")\n"
	md += "- 대표 영웅: " + ", ".join(JOBS.map(func(j): return JN[j] + " " + JOB[j].rep.name)) + "\n\n"
	md += "## 1. 직업별 가격표 (1의 가치, 점)\n\n| | " + jh + " |\n" + jd
	for s in ST:
		md += "| " + s[2] + " | " + " | ".join(JOBS.map(func(j): return "못 잼" if BAD[j] else fmtP.call(j, s))) + " |\n"
	md += "| 공격력 1 = 체력 몇 | " + " | ".join(JOBS.map(func(j): return "못 잼" if BAD[j] else (_n(r1(P[j].atk / P[j].hp)) if P[j].hp > 0 else "체력 값 없음"))) + " |\n"
	md += "\n간격 −0.1초는 그 직업 평균 간격에서 0.1초 줄일 때예요(간격이 짧을수록 0.1초가 더 비싸요).\n"
	md += "\n### 1000점의 몫 (직업 평균 영웅의 능력치가 각각 몇 점을 차지하나)\n\n| | " + jh + " |\n" + jd
	for s in ST:
		md += "| " + s[2].get_slice(" ", 0).replace("간격", "공격 속도") + " | " + " | ".join(JOBS.map(func(j): return "못 잼" if BAD[j] else _n(r0(P[j].parts[s[0]] * P[j].scale)))) + " |\n"
	md += "| 직업 평균 능력치 | " + " | ".join(JOBS.map(func(j): return "체력 " + _n(r0(JOB[j].hp)) + " · 공 " + _n(r0(JOB[j].atk)) + " · 방 " + _n(r0(JOB[j].def)) + " · 간격 " + _n(r2(JOB[j].iv)) + " · 치명 " + _n(r0(JOB[j].crit * 100)) + "%")) + " |\n"
	md += "| 검산(체력·공격·방어 +25% = 1레벨, 1.0이 맞음) | " + " | ".join(JOBS.map(func(j): return _n(r2(Lv[j].chk)))) + " |\n"
	var X := JOBS.filter(func(j): return BAD[j])
	if X.size():
		md += "\n⚠ " + "·".join(X.map(func(j): return JN[j])) + ": 검산 줄이 0.5~1.5 밖이거나, 상대를 올려도 상대가 우세해지지 않았어요. 이 열은 못 잰 것으로 봐요.\n"
	md += "\n음수 몫은 그 능력치를 올리면 오히려 손해라는 뜻이에요(1단계는 흔들림이 있어요).\n"

	var GR := []
	for h in heroes:
		var g := float(JS.orv(h.get("grade"), 1))
		if not GR.has(g):
			GR.append(g)
	GR.sort()
	md += "\n## 2. 직업 × 등급 × 성급 가치 (점, 평균 · 최저~최대 · 영웅 수)\n\n"
	for s in range(1, MM.size() + 1):
		md += "### " + str(s) + "성 (체력·공격·방어 ×" + _n(MM[s - 1]) + ")\n\n| 직업 | " + " | ".join(GR.map(func(g): return _n(g) + "등급")) + " |\n|---|" + "|".join(GR.map(func(_g): return "---")) + "|\n"
		for j in JOBS:
			var cells := []
			for g in GR:
				if BAD[j]:
					cells.append("못 잼")
					continue
				var V := heroes.filter(func(h): return h.job == j and float(JS.orv(h.get("grade"), 1)) == g).map(func(h): return value.call(h, s))
				cells.append(_n(r0(avg(V))) + " · " + _n(r0(V.min())) + "~" + _n(r0(V.max())) + " · " + str(V.size()) + "명" if V.size() else "—")
			md += "| " + JN[j] + " | " + " | ".join(cells) + " |\n"
		md += "\n"

	md += "## 3. 영웅별 (1성)\n\n- 가치 = 가격표로 계산한 점수. 실측 = 기준표 D(대표 영웅 자리에 바꿔 끼워 잰 레벨, " + (str(DREC.at) + " " + str(DREC.commit) if DREC is Dictionary else "기록 없음") + "). 계산(레벨) = 가격표로 본 대표 영웅과의 차이를 레벨로.\n"
	md += "- ⚠ = 같은 직업·등급 평균에서 ±10% 밖. 계산과 실측이 0.3레벨 넘게 다르면 \"안 맞음\".\n\n| 직업 | 등급 | 영웅 | 체력 | 공격 | 방어 | 간격 | 치명 | 가치 | 계산(레벨) | 실측(레벨) | |\n|---|---|---|---|---|---|---|---|---|---|---|---|\n"
	var ROWS := []
	var miss := []
	for j in JOBS:
		for g in GR:
			var grp := heroes.filter(func(x): return x.job == j and float(JS.orv(x.get("grade"), 1)) == g)
			for h in grp:
				var u: BattleUnit = U[h.id]
				var head := "| %s | %s | %s | %s | %s | %s | %s | %s%% | " % [JN[j], _n(g), h.name, _n(r0(u.maxHp)), _n(r0(u.atk)), _n(r0(u.def)), _n(r2(u.interval)), _n(r0(u.crit * 100))]
				if BAD[j]:
					md += head + "못 잼 | | | |\n"
					continue
				var v: float = value.call(h, 1)
				var cl: float = (v - value.call(heroById[JOB[j].rep.id], 1)) / P[j].scale
				var ms = dOf.call(h)
				var grpAvg := avg(grp.map(func(x): return value.call(x, 1)))
				var out := absf(v / grpAvg - 1) > 0.1
				var off: bool = ms != null and absf(cl - ms) > 0.3
				if ms != null:
					miss.append(absf(cl - ms))
				ROWS.append({"name": h.name, "job": JN[j], "g": g, "v": r0(v)})
				md += head + _n(r0(v)) + (" ⚠" if out else "") + " | " + sg(r2(cl)) + " | " + ("—" if ms == null else sg(ms)) + " | " + ("안 맞음" if off else "") + " |\n"
	if miss.size():
		md += "\n계산 vs 실측 평균 차이 " + _n(r2(avg(miss))) + "레벨, 0.3레벨 넘게 다른 영웅 " + str(miss.filter(func(x): return x > 0.3).size()) + "명 / " + str(miss.size()) + "명.\n"

	var v := {}
	for j in JOBS:
		if BAD[j]:
			if not v.has("못 잰 직업"):
				v["못 잰 직업"] = {}
			v["못 잰 직업"][JN[j]] = 1
			continue
		var o := {}
		for s in ST:
			o[s[2]] = r3(P[j][s[0]] * P[j].scale * (0.01 if s[0] == "crit" else 1.0))
		v["가격 " + JN[j]] = o
	v["영웅 1성"] = {}
	for r in ROWS:
		v["영웅 1성"][r.name + "(" + r.job + " " + _n(r.g) + "등급)"] = r.v
	var sv := BalRec.save("능력치_가격", v, {"레벨": LV, "단계": STAGE, "시드": SEEDS, "탐색": ITER, "섞기": MIX})
	md += BalRec.compare_md(sv.prev, sv.rec) + "\n기록: `밸런스/기록/" + sv.file + "`\n"
	BalRec.write("밸런스/능력치_가격.md", md)
	printerr(str(roundi((Time.get_ticks_msec() - t0) / 1000.0)) + "초")
	print(md)
	quit(0)
