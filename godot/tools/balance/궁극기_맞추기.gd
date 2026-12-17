extends SceneTree
## 영웅별 궁극기 위력(hero.ultPow) 찾기(원작 밸런스/궁극기_맞추기.js를 Godot 엔진으로, 2026-12-17)
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/궁극기_맞추기.gd -- job=guardian [seeds=120] [names=아이리스,셀레네] [off=100] [rebase] [check] [root=경로]
##   → 밸런스/궁극기_맞추기/<job>.json
## 목표(궁극기 점수 ÷ 1000, 1성): 직업 평균 기사 60 · 마법사 80 · 서포터 70 · 전사·궁수·암살자 30, 등급 한 칸마다 +12%
## 측정: 실제 길이 전투(양쪽 체력 ×0.6) + 크게 섞기(판마다 팀원 무작위 + 자리별 체력·공격 ±25%)
## 그 영웅만 궁극기를 끈 쪽(noUlt)을 몇 레벨 올려야 비기는지 → 능력치 가격표 점수 → ÷ 1000
## 원작보다 20~30배 느려요(같은 판 수). 시험은 seeds·names를 줄여서

const JOBS := ["guardian", "warrior", "archer", "mage", "bard", "assassin"]
const JN := {"guardian": "기사", "warrior": "전사", "archer": "궁수", "mage": "마법사", "bard": "서포터", "assassin": "암살자"}
const PN := {"guardian": "수호자", "warrior": "전사", "archer": "궁수", "mage": "마법사", "bard": "음유시인", "assassin": "암살자"}
const TARGET := {"guardian": 60, "mage": 80, "bard": 70, "warrior": 30, "archer": 30, "assassin": 30}
const GF := [1, 1.12, 1.24, 1.36]
const HPK := 0.6
const JIT := 0.25
const ITER := 10
const MLO := -0.6
const MHI := 6.0
const LV := 1

var D: Dictionary
var G: float
var GL: float
var SEEDS := 120
var OFF := 0
var byJob := {}
var REP := {}
var PR: Dictionary


static func iso_now() -> String:
	var u := Time.get_unix_time_from_system()
	return Time.get_datetime_string_from_unix_time(int(u)) + ".%03dZ" % int(fmod(u, 1.0) * 1000)


static func flag(k: String) -> bool:
	var u := OS.get_cmdline_user_args()
	return u.has(k) or u.has("--" + k)


func B_(id) -> String:
	return "_b_" + id


func unit1(id) -> BattleUnit:
	return Battle.new(D, [{"id": id, "slot": 0, "level": LV, "star": 1}], [{"id": id, "slot": 0, "level": 1}], {"seed": 1}).A[0]


func team_for(j: String) -> Array:
	var ids := ["guardian", "warrior", "archer", "mage", "assassin" if j == "assassin" else "bard"]
	var slots := [0, 1, 3, 6, 4]
	var out := []
	for i in 5:
		out.append({"id": B_(REP[ids[i]]), "slot": slots[i], "level": LV, "star": 1})
	return out


func all_up(u: BattleUnit, m: float) -> void:
	u.maxHp *= 1 + m
	u.hp *= 1 + m
	u.atk *= 1 + m
	u.def *= 1 + m


func team_of(t: Array, idx: int, s: int) -> Array:
	var r := JS.make_rng(s * 131 + 7)
	var out := []
	for i in t.size():
		if i == idx:
			out.append(t[i])
		else:
			var L: Array = byJob[GameDB.hero_by_id(D, t[i].id).job]
			var x: Dictionary = t[i].duplicate()
			x.id = B_(L[floori(r.next() * L.size())])
			out.append(x)
	return out


func _left(S: Array) -> float:
	var a := 0.0
	for u in S:
		a += maxf(0.0, u.hp if u.alive else 0.0)
	return a


func score(t0: Array, idx: int, m: float) -> float:
	var w := 0.0
	var n := 0
	for s in range(1 + OFF, SEEDS + OFF + 1):
		for sw in [0, 1]:
			var t := team_of(t0, idx, s)
			var tX := t.map(func(x): return x.duplicate())
			var tY := []
			for i in t.size():
				var y: Dictionary = t[i].duplicate()
				if i == idx:
					y.noUlt = true
				tY.append(y)
			var o := {"seed": s * 7 + 3}
			var b := Battle.new(D, tY, tX, o) if sw else Battle.new(D, tX, tY, o)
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
			all_up(Y[idx], m)
			while b.result == null and b.t < 90:
				b.step()
			w += (_left(X) - _left(Y)) / M0
			n += 1
	return 0.5 + w / n


func lv_equiv(t: Array, idx: int) -> float:
	var lo := MLO
	var hi := MHI
	# 궁극기 켬이 이기면 0 위로만(팀원 섞기로 생기는 거꾸로 구간을 피함)
	if score(t, idx, 0) > 0.5:
		lo = 0
	else:
		hi = 0
	if score(t, idx, hi) > 0.5:
		return INF
	if score(t, idx, lo) < 0.5:
		return -INF
	for i in ITER:
		var m := (lo + hi) / 2
		if score(t, idx, m) > 0.5:
			lo = m
		else:
			hi = m
	return GL * (lo + hi) / 2 / G


## 1레벨 = 그 영웅 체력·공격·방어 점수 × G/GL (능력치 가격표 최신 기록)
func pts_per_lv(h: Dictionary) -> float:
	var p: Dictionary = PR.values["가격 " + PN[h.job]]
	var u := unit1(h.id)
	return G / GL * (u.maxHp * p["체력 1"] + u.atk * p["공격력 1"] + u.def * p["방어 1"])


## 그 영웅의 궁극기 비율(%), 위력 pow
func ratio(h: Dictionary, pw: float) -> float:
	var hh: Dictionary = GameDB.hero_by_id(D, h.id)
	hh.ultPow = pw
	var base := team_for(h.job)
	var idx := -1
	for i in base.size():
		if base[i].id == B_(REP[h.job]):
			idx = i
			break
	var t1 := base.duplicate()
	t1[idx] = base[idx].duplicate()
	t1[idx].id = h.id
	var lv := lv_equiv(t1, idx)
	return 999.0 if lv == INF else -999.0 if lv == -INF else lv * pts_per_lv(hh) / 10


func _avg(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s / a.size()


func _init() -> void:
	var a := BalRec.args({"job": "", "seeds": "120", "off": "0", "names": ""})
	var JOB_: String = a.job
	SEEDS = int(a.seeds)  # 30판은 판 묶음마다 결과가 2배까지 달라서 120판(대부분 ±10%)
	OFF = int(a.off)  # 시드 묶음 바꾸기(흔들림 보기)
	if JOB_ == "":
		printerr("job=guardian|warrior|archer|mage|bard|assassin")
		quit(1)
		return
	D = GameDB.data()
	G = D.growth.perLevel
	GL = 1 + G * (LV - 1)
	var heroes: Array = D.heroes.filter(func(h): return not JS.truthy(h.get("mob")) and JOBS.has(h.get("job")))
	for h in heroes:
		if not byJob.has(h.job):
			byJob[h.job] = []
		byJob[h.job].append(h.id)
	# 팀원은 '기준 팀원'(한 번 찍어 둔 영웅 데이터)으로 고정: 다른 영웅 스킬을 바꿔도 결과가 따라 움직이지 않게. 다시 찍으려면 rebase
	var BF := "밸런스/궁극기_맞추기/기준_팀원.json"
	var bfull := BalRec.root().path_join(BF)
	if flag("rebase") or not FileAccess.file_exists(bfull):
		BalRec.write(BF, BalRec.json({"at": iso_now(), "heroes": heroes}, 1))
	for h in JSON.parse_string(FileAccess.get_file_as_string(bfull)).heroes:
		var c: Dictionary = h.duplicate()
		c.id = B_(h.id)
		D.heroes.append(c)
	for j in JOBS:
		var L := []
		for h in heroes:
			if h.job == j:
				L.append({"h": h, "u": unit1(h.id)})
		var hp := _avg(L.map(func(x): return x.u.maxHp))
		var at := _avg(L.map(func(x): return x.u.atk))
		var iv := _avg(L.map(func(x): return x.u.interval))
		var ds := L.map(func(x): return {"id": x.h.id, "d": absf(log(x.u.maxHp / hp)) + absf(log(x.u.atk / at)) + absf(log(x.u.interval / iv))})
		REP[j] = JS.jsort(ds, func(p, q): return p.d - q.d)[0].id
	var pF: String = BalRec.list("능력치_가격")[-1]
	PR = JSON.parse_string(FileAccess.get_file_as_string(BalRec.root().path_join("밸런스/기록").path_join(pF)))
	var IDS = a.names.split(",") if a.names != "" else null
	var L: Array = heroes.filter(func(h): return h.job == JOB_ and (IDS == null or IDS.has(h.name)))
	var mf := _avg(heroes.filter(func(h): return h.job == JOB_).map(func(h): return GF[int(JS.orv(h.get("grade"), 1)) - 1]))  # names여도 직업 전체 등급 평균
	var t0 := Time.get_ticks_msec()
	var OUT := []
	for h in L:
		var tgt: float = TARGET[JOB_] * GF[int(JS.orv(h.get("grade"), 1)) - 1] / mf
		var tries := []
		var ev := func(p: float) -> float:
			var r := ratio(h, p)
			tries.append([JS.jround(p * 1000) / 1000, JS.jround(r)])
			printerr(JN[JOB_], " ", h.name, " 위력 ×", "%.2f" % p, " → ", BalRec.num(JS.jround(r)), "% (목표 ", BalRec.num(JS.jround(tgt)), "%)")
			return r
		var p0: float = JS.orv(GameDB.hero_by_id(D, h.id).get("ultPow"), 1)  # 지금 데이터 위력에서 시작
		var r0: float = ev.call(p0)
		var res := {}
		if flag("check"):  # 지금 위력 그대로 한 번만 재기
			res = {"pow": p0, "ratio": JS.jround(r0), "note": ""}
		elif r0 <= 0 or absf(r0) == 999:
			res = {"pow": null, "note": "못 잼(너무 셈)" if r0 >= 999 else "궁극기가 손해 — 스킬 내용 문제"}
		else:  # 로그 이분 탐색(측정이 흔들려도 범위 안에서 안 튐), 가장 가까운 값을 씀
			var lo := 0.1
			var hi := 6.0
			var best := [p0, r0]
			if r0 < tgt:
				lo = p0
			else:
				hi = p0
			var i := 0
			while i < 7 and absf(best[1] - tgt) > tgt * 0.07:
				var p := sqrt(lo * hi)
				var r: float = ev.call(p)
				if absf(r - tgt) < absf(best[1] - tgt):
					best = [p, r]
				if r < tgt:
					lo = p
				else:
					hi = p
				i += 1
			res = {"pow": JS.jround(best[0] * 100) / 100, "ratio": JS.jround(best[1])}
			if lo > 5 and best[1] < tgt * 0.85:
				res.note = "위력 ×6으로도 모자람 — 스킬 내용 문제"
			if hi < 0.12 and best[1] > tgt * 1.15:
				res.note = "위력 ×0.1로도 셈 — 스킬 내용 문제"
		GameDB.hero_by_id(D, h.id).erase("ultPow")
		var o := {"id": h.id, "name": h.name, "grade": JS.orv(h.get("grade"), 1), "target": JS.jround(tgt), "tries": tries}
		o.merge(res)
		OUT.append(o)
	var OF := "밸런스/궁극기_맞추기/" + JOB_ + ".json"
	var full := BalRec.root().path_join(OF)
	var prev := []
	if IDS != null and FileAccess.file_exists(full):  # names: 그 영웅만 다시 재고 나머지 결과는 그대로
		for o in JSON.parse_string(FileAccess.get_file_as_string(full)).heroes:
			if not IDS.has(o.name):
				prev.append(o)
	BalRec.write(OF, BalRec.json({"job": JOB_, "seeds": SEEDS, "target": TARGET[JOB_], "at": iso_now(), "heroes": prev + OUT}, 1))
	print(JN[JOB_], " 끝 ", BalRec.num(JS.jround((Time.get_ticks_msec() - t0) / 1000.0)), "초")
	for o in OUT:
		print(o.name, " 등급 ", BalRec.num(o.grade), " 목표 ", BalRec.num(o.target), " → 위력 ", BalRec.num(o.pow) if o.pow != null else "null", " ", (BalRec.num(o.ratio) + "%") if o.get("ratio") != null else "", " ", o.get("note", ""))
	quit(0)
