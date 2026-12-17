extends SceneTree
## 밸런스 기준표(원작 밸런스/기준표.js를 Godot 엔진으로, 2026-12-17) → 밸런스/기준표.md + 기록
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/기준표.gd [-- stage=1|2|3 root=<결과 쓸 폴더>]
## A. 직업별 레벨 성장(공식)  B. 직업별 능력치 가치(레벨 환산, 거울 전)  C. 업그레이드 한 번의 가치  D. 등급·별의 가치
## 단계: 1 = 시드 10, 2 = 시드 100, 3 = 시드 200 (시드 하나 = 양쪽 바꿔 2판)

const JOBS := ["guardian", "warrior", "archer", "mage", "bard", "assassin"]
const JN := {"guardian": "수호자", "warrior": "전사", "archer": "궁수", "mage": "마법사", "bard": "음유시인", "assassin": "암살자"}
const RC := [52, 100, 150, 210, 262, 314, 366]
const LV := 1
const ITER := 8
const MLO := -0.6
const MHI := 1.5 # 상대 영웅 체력·공격·방어 −60% ~ +150% 안에서 찾음

var D: Dictionary
var SEEDS := 0
var G := 0.0
var GL := 0.0
var LVLO := 0.0
var LVHI := 0.0
var JOB := {}
# [이름, 메모, 바꾸기 키, 포인트 함수 키, 스킬 켬에서만, 포인트 단위]
var STATS := [
	["체력·공격·방어 +25%", "검산: 1.0이어야 함", "all", "", false, ""],
	["체력 +20%", "", "hp", "hp", false, "체력"],
	["공격력 +20%", "", "atk", "atk", false, "공격력"],
	["방어 +20%", "", "def", "def", false, "방어"],
	["공격 속도 +20%", "", "spd", "20", false, "공격 속도 %"],
	["치명 확률 +10%p", "", "crit", "10", false, "치명 %p"],
	["사거리 +1칸", "", "reach", "1", false, "사거리 칸"],
	["이동 속도 +20%", "", "move", "20", false, "이동 속도 %"],
	["궁극기 충전 +20%", "", "en", "20", true, "궁극기 충전 %"],
]


func _n(v) -> String:
	if (v is float) and is_inf(v):
		return "Infinity" if v > 0 else "-Infinity"
	return BalRec.num(v)


func r0(x: float) -> float: return JS.jround(x)
func r1(x: float) -> float: return JS.jround(x * 10) / 10
func r2(x: float) -> float: return JS.jround(x * 100) / 100
func sg(x: float) -> String: return ("+" if x >= 0 else "") + _n(x)


func avg(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s / a.size()


func unit1(id: String, lv: int = 1) -> BattleUnit:
	return Battle.new(D, [{"id": id, "slot": 0, "level": lv, "star": 1}], [{"id": id, "slot": 0, "level": 1}], {"seed": 1}).A[0]


## 레벨이 바꾸는 세 능력치
func allUp(u: BattleUnit, m: float) -> void:
	u.maxHp *= 1 + m
	u.hp *= 1 + m
	u.atk *= 1 + m
	u.def *= 1 + m


func apply_stat(k: String, u: BattleUnit) -> void:
	match k:
		"all":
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
		"reach":
			var ci := 0
			for i in RC.size():
				if absf(RC[i] - u.reach) < absf(RC[ci] - u.reach):
					ci = i
			u.reach = RC[mini(RC.size() - 1, ci + 1)]
		"move":
			u.spd *= 1.2
		"en":
			u.enMul = JS.num(JS.orv(u.enMul, 1)) * 1.2


## 이 변화가 몇 포인트인가(그 영웅 기준)
func points(k: String, u: BattleUnit) -> float:
	match k:
		"hp":
			return u.maxHp * 0.2
		"atk":
			return u.atk * 0.2
		"def":
			return u.def * 0.2
	return float(k)


func dps(a: Dictionary, g: float) -> float: return a.atk * g / a.iv * (1 + a.crit * (_cm() - 1))
func ehp(a: Dictionary, g: float) -> float: return a.hp * g * (1 + a.def * g / float(D.battle.defK))
func pw(a: Dictionary, g: float) -> float: return sqrt(dps(a, g) * ehp(a, g))
func _cm() -> float: return float(JS.orv(JS.g(D.get("crit"), "mul"), 2))


func teamFor(j: String) -> Array:
	var ids := []
	for x in ["guardian", "warrior", "archer", "mage", "assassin" if j == "assassin" else "bard"]:
		ids.append(JOB[x].rep.id)
	var slots := [0, 1, 3, 6, 4]
	var out := []
	for i in ids.size():
		out.append({"id": ids[i], "slot": slots[i], "level": LV, "star": 1})
	return out


func _idx(t: Array, id: String) -> int:
	for i in t.size():
		if t[i].id == id:
			return i
	return -1


func _left(S: Array) -> float:
	var a := 0.0
	for u in S:
		a += maxf(0.0, u.hp if u.alive else 0.0)
	return a


## 끝났을 때 남은 체력 차이(X − Y, X 시작 체력 합으로 나눔)의 평균. 0.5 = 비김
func score(tX: Array, tY: Array, idx: int, fA: String, m: float, statsOnly: bool) -> float:
	var w := 0.0
	var n := 0
	for s in range(1, SEEDS + 1):
		for sw in [0, 1]:
			var o := {"seed": s * 7 + 3, "statsOnly": statsOnly}
			var cY := tY.map(func(x): return x.duplicate())
			var cX := tX.map(func(x): return x.duplicate())
			var b := Battle.new(D, cY, cX, o) if sw else Battle.new(D, cX, cY, o)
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


## X 쪽 변화가 상대 같은 영웅 레벨 몇 단계와 같은가
func lvEquiv(tX: Array, tY: Array, idx: int, fA: String, statsOnly: bool) -> float:
	var lo := MLO
	var hi := MHI
	if score(tX, tY, idx, fA, hi, statsOnly) > 0.5:
		return LVHI
	if score(tX, tY, idx, fA, lo, statsOnly) < 0.5:
		return LVLO
	for i in ITER:
		var m := (lo + hi) / 2
		if score(tX, tY, idx, fA, m, statsOnly) > 0.5:
			lo = m
		else:
			hi = m
	return GL * (lo + hi) / 2 / G


func _row(cells: Array) -> String:
	return " | ".join(cells)


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var a0 := BalRec.args({"stage": "1"})
	var STAGE := int(a0.stage)
	SEEDS = {1: 10, 2: 100, 3: 200}.get(STAGE, 0)
	if not SEEDS:
		push_error("stage는 1, 2, 3 중 하나")
		quit(1)
		return
	D = GameDB.data()
	var K: float = D.battle.defK
	var CM := _cm()
	G = D.growth.perLevel
	GL = 1 + G * (LV - 1)
	LVLO = r1(GL * MLO / G)
	LVHI = r1(GL * MHI / G)
	var heroes := []
	for h in D.heroes:
		if not JS.truthy(h.get("mob")) and JOBS.has(h.get("job", "")):
			heroes.append(h)
	var jh := ""
	for j in JOBS:
		jh += JN[j] + " | "
	jh = jh.trim_suffix(" | ")
	var jd := "|---|" + "|".join(JOBS.map(func(_j): return "---")) + "|"

	# 직업 평균 1레벨 능력치, 대표 영웅(평균에 가장 가까운 영웅)
	for j in JOBS:
		var L := []
		for h in heroes:
			if h.job == j:
				L.append({"h": h, "u": unit1(h.id)})
		var a := {"hp": avg(L.map(func(x): return x.u.maxHp)), "atk": avg(L.map(func(x): return x.u.atk)), "def": avg(L.map(func(x): return x.u.def)), "iv": avg(L.map(func(x): return x.u.interval)), "crit": avg(L.map(func(x): return x.u.crit)), "n": L.size()}
		var rep = null
		for x in L:
			var d: float = absf(log(x.u.maxHp / a.hp)) + absf(log(x.u.atk / a.atk)) + absf(log(x.u.interval / a.iv))
			if rep == null or d < rep.d:
				rep = {"id": x.h.id, "name": x.h.name, "d": d}
		a.rep = rep
		JOB[j] = a
	var md := "# 밸런스 기준표 (능력치만, 2026-11-27)\n\n스킬(궁극기·패시브)을 뺀 능력치 기준이에요. 직업 효과(궁수 대상 고정, 암살자 순간이동 등)는 남겼어요. 숫자는 지금 data.js 그대로이고, 이 표를 보고 직업 기본 능력치·레벨 성장·등급·별·업그레이드를 정해요.\n\n"
	md += "- 측정 단계: **" + str(STAGE) + "단계** (시드 " + str(SEEDS) + "개 × 양쪽 = 한 번 잴 때 " + str(SEEDS * 2) + "판). 1단계는 방향만 보는 빠른 확인이라 칸마다 ±0.3레벨쯤 흔들릴 수 있어요.\n\n"

	# ── A. 레벨 성장 (공식)
	md += "## A. 레벨이 오를 때 (공식)\n\n지금 규칙: 레벨마다 체력·공격·방어 × (1 + " + _n(G) + " × (레벨 − 1)). 공격 간격·치명·사거리·이동은 그대로.\n\n"
	md += "- 평타 DPS = 공격력 ÷ 공격 간격 × (1 + 치명 확률 × (치명 배율 " + _n(CM) + " − 1))\n- 실질 체력(버티는 힘) = 체력 × (1 + 방어 ÷ " + _n(K) + ")  ← 방어 " + _n(K) + "마다 체력 한 번만큼 더 버팀\n- 전투력 = √(평타 DPS × 실질 체력)\n\n"
	md += "### 직업 평균 1레벨 능력치\n\n| 직업 | 영웅 수 | 체력 | 공격력 | 방어 | 공격 간격 | 치명 | 평타 DPS | 실질 체력 | 전투력 | 대표 영웅(시뮬용) |\n|---|---|---|---|---|---|---|---|---|---|---|\n"
	for j in JOBS:
		var a: Dictionary = JOB[j]
		md += "| %s | %s | %s | %s | %s | %s | %s%% | %s | %s | %s | %s |\n" % [JN[j], a.n, _n(r0(a.hp)), _n(r0(a.atk)), _n(r0(a.def)), _n(r2(a.iv)), _n(r0(a.crit * 100)), _n(r1(dps(a, 1))), _n(r0(ehp(a, 1))), _n(r0(pw(a, 1))), a.rep.name]
	md += "\n### 레벨별 전투력 (1레벨 = 100)\n\n| 레벨 | " + jh + " | 직전 레벨보다 |\n" + jd + "---|\n"
	for L in range(1, 11):
		var g := 1 + G * (L - 1)
		var gp := 1 + G * (L - 2)
		md += "| " + str(L) + " | " + _row(JOBS.map(func(j): return _n(r0(pw(JOB[j], g) / pw(JOB[j], 1) * 100)))) + " | " + ("+" + _n(r0((pw(JOB.warrior, g) / pw(JOB.warrior, gp) - 1) * 100)) + "% (전사)" if L > 1 else "") + " |\n"
	md += "\n체력·공격이 같은 비율로 크고 방어도 커서, 실질 체력은 레벨 배율보다 조금 더 빨리 커요(방어 ÷ " + _n(K) + "이 커지니까). 오르는 폭(%)은 레벨이 높을수록 줄어요.\n\n"

	# ── B. 능력치 가치 (거울 전, 레벨 환산)
	var B := {}
	var MONO := {} # 상대 그 영웅을 +50%, +150% 올리면 상대가 우세해야 정상(아니면 그 열은 못 잼)
	for mode in ["off", "on"]:
		MONO[mode] = {}
		for j in JOBS:
			var t := teamFor(j)
			var idx := _idx(t, JOB[j].rep.id)
			MONO[mode][j] = score(t, t, idx, "", 0.5, mode == "off") < 0.5 and score(t, t, idx, "", MHI, mode == "off") < 0.5
	for mode in ["off", "on"]:
		for j in JOBS:
			for st in STATS:
				if st[4] and mode == "off":
					continue
				var t := teamFor(j)
				var idx := _idx(t, JOB[j].rep.id)
				if not B.has(mode):
					B[mode] = {}
				B[mode][j + "|" + st[0]] = lvEquiv(t, t, idx, st[2], mode == "off")
	var CHK: String = STATS[0][0]
	# 검산 줄이 0.5~1.5 밖이거나, 상대를 올려도 상대가 우세해지지 않으면 그 열은 못 믿음
	var bad := func(mode: String, j: String) -> bool:
		var c: float = B[mode][j + "|" + CHK]
		return not (c > 0.5 and c < 1.5) or not MONO[mode][j]
	var fmtL := func(v: float) -> String:
		return _n(LVHI) + " 이상" if v >= LVHI else (_n(LVLO) + " 이하" if v <= LVLO else sg(r2(v)))
	md += "## B. 능력치 가치 — 레벨로 환산 (레벨 " + str(LV) + ", 거울 전)\n\n"
	md += "- 표준 팀(수호자·전사·궁수·마법사 + 음유시인, 암살자를 잴 땐 음유시인 대신 암살자, 각 직업 대표 영웅, 레벨 " + str(LV) + ")끼리 싸워요. 한쪽은 그 직업 영웅 **한 명**에게만 능력치를 올리고, 다른 쪽은 같은 영웅의 체력·공격·방어를 같이 올려요(= 레벨). 둘이 비길 때 상대가 올린 양을 레벨 단계로 적었어요(이분 탐색).\n"
	md += "- 레벨 " + str(LV) + "에서 레벨 1단계 = 체력·공격·방어 +" + _n(r0(G / GL * 100)) + "%. 클수록 그 직업에게 값진 능력치예요. 맨 윗줄은 검산이라 1.0 근처가 맞고, 1.0에서 벗어난 만큼이 그 열의 흔들림이에요. 음수는 오히려 손해예요.\n\n"
	for mode in ["off", "on"]:
		var L := STATS.filter(func(s): return not (s[4] and mode == "off"))
		md += "### " + ("스킬 끔 (능력치만)" if mode == "off" else "스킬 켬 (궁극기·패시브 포함)") + "\n\n| 능력치 (레벨 단계) | " + jh + " |\n" + jd + "\n"
		for st in L:
			md += "| " + st[0] + (" (" + st[1] + ")" if st[1] != "" else "") + " | " + _row(JOBS.map(func(j): return "못 잼" if bad.call(mode, j) else fmtL.call(B[mode][j + "|" + st[0]]))) + " |\n"
		var X := JOBS.filter(func(j): return bad.call(mode, j))
		if X.size():
			md += "\n⚠ " + "·".join(X.map(func(j): return JN[j])) + ": 상대 영웅을 +50%나 +150% 올려도 상대가 우세해지지 않거나 검산 줄이 1.0에서 크게 벗어났어요. 이 열은 못 잰 것으로 봐요.\n"
		md += "\n**레벨 1단계를 이 능력치 하나로만 채우면** (그 직업 대표 영웅 레벨 " + str(LV) + " 기준, 위 값을 직선으로 늘린 어림값)\n\n| | " + jh + " |\n" + jd + "\n"
		for st in L:
			if st[3] == "":
				continue
			var unit_s: String = st[5].substr(st[5].rfind(" ") + 1) if (st[5].contains("%") or st[5].contains("칸")) else ""
			var cells := []
			for j in JOBS:
				var v: float = B[mode][j + "|" + st[0]]
				if bad.call(mode, j):
					cells.append("못 잼")
				elif v <= 0:
					cells.append("손해")
				elif v < 0.1:
					cells.append("거의 없음")
				else:
					var p := points(st[3], unit1(JOB[j].rep.id, LV)) / v
					cells.append(_n(r0(p) if p >= 10 else r1(p)) + unit_s)
			md += "| " + st[5] + " | " + _row(cells) + " |\n"
		var hp: Array = STATS[1]
		var at: Array = STATS[2]
		var cells2 := []
		for j in JOBS:
			if bad.call(mode, j):
				cells2.append("못 잼")
				continue
			var u := unit1(JOB[j].rep.id, LV)
			var vh: float = B[mode][j + "|" + hp[0]]
			var va: float = B[mode][j + "|" + at[0]]
			cells2.append("체력 값이 거의 없음" if vh < 0.1 else _n(r1((va / points(at[3], u)) / (vh / points(hp[3], u)))))
		md += "| 공격력 1 = 체력 | " + _row(cells2) + " |\n"
		md += "\n"

	# ── C. 업그레이드 한 번
	md += "## C. 업그레이드 한 번의 가치 (능력치 노드)\n\n- 한 단계 올렸을 때 그 능력치가 몇 % 오르는지, 공식 전투력(√(평타 DPS × 실질 체력))이 몇 % 오르는지, 그게 레벨 " + str(LV) + "→" + str(LV + 1) + " 한 번의 몇 %인지, 훈장 1개당 전투력 %.\n\n| 노드 | 대상 | 한 단계 | 전투력 ↑ | 레벨업 1번 대비 | 훈장(1단계) | 훈장 1개당 |\n|---|---|---|---|---|---|---|\n"
	var lvStep := pw(JOB.warrior, 1 + G * LV) / pw(JOB.warrior, 1 + G * (LV - 1)) - 1
	var SN := {"hp": "체력", "atk": "공격력", "def": "방어", "crit": "치명"}
	for Ln in D.meta.lines:
		for N in Ln.nodes:
			if not JS.truthy(N.get("hero")):
				continue
			var lj = Ln.get("job")
			var tgt: String = "팀 전체" if (lj == "all" or not JS.truthy(lj)) else JN.get(lj, lj)
			var a: Dictionary = JOB.get(lj, JOB.warrior) if lj is String else JOB.warrior
			var g := 1 + G * (LV - 1)
			var b := {"hp": a.hp, "atk": a.atk, "def": a.def, "iv": a.iv, "crit": a.crit}
			if N.hero == "crit":
				b.crit += N.add
			else:
				b[N.hero] = b.get(N.hero, NAN) * (1 + N.add)
			var up := pw(b, g) / pw(a, g) - 1
			var c: float = N.cost[0]
			md += "| %s | %s | %s +%s | +%s%% | %s%% | %s | %s%% |\n" % [N.name, tgt, SN.get(N.hero, N.hero), (_n(r1(N.add * 100)) + "%p" if N.hero == "crit" else _n(r1(N.add * 100)) + "%"), _n(r2(up * 100)), _n(r0(up / lvStep * 100)), _n(c), _n(r2(up * 100 / c))]
	md += "\n레벨업 1번(레벨 " + str(LV) + "→" + str(LV + 1) + ") = 전투력 +" + _n(r1(lvStep * 100)) + "%. 공식 전투력이라 사거리·공속이 궁극기에 주는 효과는 빠져요(B 표 참고).\n\n"

	# ── D. 등급·별
	var MM: Array = JS.g(D.recruit.get("merge"), "mul", D.recruit.get("starMul"))
	md += "## D. 등급과 별의 가치 (레벨 환산)\n\n### 별(성급) — 공식\n\n별은 체력·공격·방어에 같은 배율을 곱해서 레벨과 똑같이 셀 수 있어요. 레벨이 높을수록 레벨 1단계가 작아져서, 같은 별이 더 많은 레벨이 돼요.\n\n| 별 | 배율 | 레벨 1에서 | 레벨 5에서 | 레벨 10에서 |\n|---|---|---|---|---|\n"
	for s in range(2, MM.size() + 1):
		var mv: float = MM[s - 1]
		md += "| %d성 | ×%s | +%s레벨 | +%s레벨 | +%s레벨 |\n" % [s, _n(mv), _n(r1((mv - 1) / G)), _n(r1((1 + 4 * G) * (mv - 1) / G)), _n(r1((1 + 9 * G) * (mv - 1) / G))]
	md += "\n### 등급 — 영웅마다 대표 영웅과 바꿔 끼워 잼 (스킬 끔)\n\n표준 팀에서 그 직업 대표 영웅 자리에 그 영웅을 넣고, 상대는 대표 영웅 그대로 레벨만 올려서 비기는 지점을 찾았어요. 0 = 대표 영웅과 같음, +1 = 대표 영웅보다 레벨 1 센 것.\n\n"
	var HV := []
	for h in heroes:
		var tY := teamFor(h.job)
		var idx := _idx(tY, JOB[h.job].rep.id)
		var tX := []
		for i in tY.size():
			var x: Dictionary = tY[i].duplicate()
			if i == idx:
				x.id = h.id
			tX.append(x)
		HV.append({"id": h.id, "name": h.name, "job": h.job, "grade": float(JS.orv(h.get("grade"), 1)), "lv": 0.0 if h.id == JOB[h.job].rep.id else lvEquiv(tX, tY, idx, "", true)})
	var GR := []
	for x in HV:
		if not GR.has(x.grade):
			GR.append(x.grade)
	GR.sort()
	md += "| 직업 | " + _row(GR.map(func(g): return _n(g) + "등급")) + " | 등급 1단계당 |\n|---|" + "|".join(GR.map(func(_g): return "---")) + "|---|\n"
	for j in JOBS:
		var cells := []
		for g in GR:
			var L := HV.filter(func(x): return x.job == j and x.grade == g)
			cells.append({"v": avg(L.map(func(x): return x.lv)), "n": L.size(), "g": g} if L.size() else null)
		var ok := cells.filter(func(c): return c != null)
		var slope = (ok[-1].v - ok[0].v) / (ok[-1].g - ok[0].g) if ok.size() > 1 else null
		md += "| " + JN[j] + " | " + _row(cells.map(func(c): return sg(r2(c.v)) + " (" + str(c.n) + "명)" if c != null else "—")) + " | " + ("—" if slope == null else sg(r2(slope))) + " |\n"
	md += "\n등급 1단계당 = (가장 높은 등급 평균 − 가장 낮은 등급 평균) ÷ 등급 차이. 영웅 한 명씩 값은 기록 파일(D 영웅 줄)에 있어요.\n"
	printerr(str(roundi((Time.get_ticks_msec() - t0) / 1000.0)) + "초")

	var v := {}
	for j in JOBS:
		var a: Dictionary = JOB[j]
		v["A " + JN[j]] = {"체력": r0(a.hp), "공격력": r0(a.atk), "방어": r0(a.def), "공격간격": r2(a.iv), "평타DPS": r1(dps(a, 1)), "실질체력": r0(ehp(a, 1))}
	for mode in B:
		for k in B[mode]:
			var p: PackedStringArray = k.split("|")
			var mn: String = ("스킬끔 " if mode == "off" else "스킬켬 ") + JN[p[0]]
			if bad.call(mode, p[0]):
				if not v.has("못 잰 열"):
					v["못 잰 열"] = {}
				v["못 잰 열"][mn] = 1
				continue
			if not v.has("L " + mn):
				v["L " + mn] = {}
			v["L " + mn][p[1]] = r2(B[mode][k]) # L = 레벨 환산(2026-11-27부터. 그 전 B 줄은 체력 %)
	v["D 영웅"] = {}
	for x in HV:
		v["D 영웅"][x.name + "(" + JN[x.job] + " " + _n(x.grade) + "등급)"] = r2(x.lv)
	var s := BalRec.save("기준표", v, {"레벨": LV, "단계": STAGE, "시드": SEEDS, "탐색": ITER, "잣대": "레벨"})
	md += "\n기록: 밸런스/기록/" + s.file + "\n" + BalRec.compare_md(s.prev, s.rec)
	BalRec.write("밸런스/기준표.md", md)
	print(md)
	quit(0)
