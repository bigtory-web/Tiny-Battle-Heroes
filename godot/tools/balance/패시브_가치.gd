extends SceneTree
## 영웅별 패시브(3성 스킬) 가치(원작 밸런스/패시브_가치.js를 Godot 엔진으로, 2026-12-17)
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/패시브_가치.gd -- job=guardian [seeds=120] [off=0] [fit] [names=…] [slope] [rebase] [set=[{"dur":0.5},{"pow":1,"v":0.4}]] [root=경로]
##   → 밸런스/패시브_가치/<job>.json
## 궁극기_맞추기와 같은 측정(실제 길이 전투 + 크게 섞기 + 기준 팀원 고정)을 전원 3성으로, 그 영웅만 패시브를 끈 쪽(noPas)과 비교
## 결과: 패시브 = 그 영웅 체력·공격·방어를 몇 % 올린 것과 같은지. fit = 등급 목표에 패시브 위력(hero.pasPow) 맞추기
## 원작보다 20~30배 느려요(같은 판 수). 시험은 seeds·names를 줄여서

const JOBS := ["guardian", "warrior", "archer", "mage", "bard", "assassin"]
const JN := {"guardian": "기사", "warrior": "전사", "archer": "궁수", "mage": "마법사", "bard": "서포터", "assassin": "암살자"}
const PN := {"guardian": "수호자", "warrior": "전사", "archer": "궁수", "mage": "마법사", "bard": "음유시인", "assassin": "암살자"}
const HPK := 0.6
const JIT := 0.25
const ITER := 10
const MLO := -0.6
const MHI := 6.0
const LV := 1
const PT := [10, 20, 40, 60]  # 등급 목표(능력치 %). 처음 25·50·100·150 → 65명 중 10명만 맞아 낮춤

var D: Dictionary
var G: float
var GL: float
var SEEDS := 120
var OFF := 0
var SLOPE := false
var byJob := {}
var REP := {}


static func iso_now() -> String:
	var u := Time.get_unix_time_from_system()
	return Time.get_datetime_string_from_unix_time(int(u)) + ".%03dZ" % int(fmod(u, 1.0) * 1000)


static func flag(k: String) -> bool:
	var u := OS.get_cmdline_user_args()
	return u.has(k) or u.has("--" + k)


func B_(id) -> String:
	return "_b_" + id


func unit1(id) -> BattleUnit:
	return Battle.new(D, [{"id": id, "slot": 0, "level": LV, "star": 3}], [{"id": id, "slot": 0, "level": 1}], {"seed": 1}).A[0]


func team_for(j: String) -> Array:
	var ids := ["guardian", "warrior", "archer", "mage", "assassin" if j == "assassin" else "bard"]
	var slots := [0, 1, 3, 6, 4]
	var out := []
	for i in 5:
		out.append({"id": B_(REP[ids[i]]), "slot": slots[i], "level": LV, "star": 3})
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
					y.noPas = true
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
	if SLOPE:  # 비기는 점 대신 기울기로 환산 = (패시브 켠 우세) ÷ (상대 -30%~+100% 평균 기울기). 곡선이 평평해도 값이 안 튐
		var a := score(t, idx, 0) - 0.5
		var k := (score(t, idx, -0.3) - score(t, idx, 1)) / 1.3
		if k < 0.01:
			return INF if a > 0 else -INF
		return GL * (a / k) / G
	var lo := MLO
	var hi := MHI
	# 켬이 이기면 0 위로만(팀원 섞기로 생기는 거꾸로 구간을 피함)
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


func pct_of(h: Dictionary) -> float:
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
	return lv * 999 if absf(lv) == INF else JS.jround(lv * G / GL * 1000) / 10


func _avg(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s / a.size()


func _init() -> void:
	var a := BalRec.args({"job": "", "seeds": "120", "off": "0", "names": "", "set": ""})
	var JOB_: String = a.job
	SEEDS = int(a.seeds)  # 30판은 판 묶음마다 결과가 2배까지 달라서 120판(대부분 ±10%)
	OFF = int(a.off)  # 시드 묶음 바꾸기(흔들림 보기)
	SLOPE = flag("slope")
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
	# 팀원은 '기준 팀원'(궁극기_맞추기와 같은 파일)으로 고정. 다시 찍으려면 rebase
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
	var FIT := flag("fit")
	var IDS = a.names.split(",") if a.names != "" else null
	var L: Array = heroes.filter(func(h): return h.job == JOB_ and (IDS == null or IDS.has(h.name)))
	var t0 := Time.get_ticks_msec()
	var OUT := []
	# set='[{"dur":0.5},{"pow":1,"v":0.4}]' (names 한 명): 패시브 숫자 후보를 차례로 재기만 함(pow = pasPow)
	if a.set != "":
		var hh: Dictionary = GameDB.hero_by_id(D, L[0].id)
		var P0 = hh.get("passive")
		var w0 = hh.get("pasPow")
		for c in JSON.parse_string(a.set):
			var f: Dictionary = c.duplicate()
			f.erase("pow")
			var P1: Dictionary = P0.duplicate()
			P1.merge(f, true)
			hh.passive = P1
			hh.pasPow = JS.orv(c.get("pow"), w0)
			print(L[0].name, " 목표 ", PT[int(JS.orv(L[0].get("grade"), 1)) - 1], " ", BalRec.json(c), " → ", BalRec.num(pct_of(L[0])), "%")
		quit(0)
		return
	for h in L:
		var hh: Dictionary = GameDB.hero_by_id(D, h.id)
		var p00: float = JS.orv(hh.get("pasPow"), 1)
		var tgt: int = PT[int(JS.orv(h.get("grade"), 1)) - 1]
		var tries := []
		var ev := func(p: float) -> float:
			hh.pasPow = p
			var r := pct_of(h)
			tries.append([JS.jround(p * 1000) / 1000, r])
			printerr(h.name, " ×", "%.2f" % p, " → ", BalRec.num(r), "% (목표 ", tgt, ")")
			return r
		var r0: float = ev.call(p00)
		var res := {"pow": p00, "pct": r0}
		if FIT:
			if r0 <= 0:
				res.note = "패시브가 손해 — 스킬 내용 문제"
			else:
				var lo := 0.1
				var hi := 6.0
				var best := [p00, r0]
				if r0 < tgt:
					lo = p00
				else:
					hi = p00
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
				res = {"pow": JS.jround(best[0] * 100) / 100, "pct": best[1]}
				if lo > 5 and best[1] < tgt * 0.85:
					res.note = "위력 ×6으로도 모자람 — 스킬 내용 문제"
				if hi < 0.12 and best[1] > tgt * 1.15:
					res.note = "위력 ×0.1로도 셈 — 스킬 내용 문제"
		if p00 == 1:
			hh.erase("pasPow")
		else:
			hh.pasPow = p00
		var o := {"id": h.id, "name": h.name, "grade": JS.orv(h.get("grade"), 1)}
		var pk = JS.g(h.get("passive"), "kind")
		if pk != null:  # JS undefined는 JSON에서 빠짐
			o.pas = pk
		o.target = tgt
		o.tries = tries
		o.merge(res)
		OUT.append(o)
	var OF := "밸런스/패시브_가치/" + JOB_ + ".json"
	var full := BalRec.root().path_join(OF)
	var prev := []
	if IDS != null and FileAccess.file_exists(full):
		for o in JSON.parse_string(FileAccess.get_file_as_string(full)).heroes:
			if not IDS.has(o.name):
				prev.append(o)
	BalRec.write(OF, BalRec.json({"job": JOB_, "seeds": SEEDS, "off": OFF, "fit": FIT, "at": iso_now(), "heroes": prev + OUT}, 1))
	print(JN[JOB_], " 끝 ", BalRec.num(JS.jround((Time.get_ticks_msec() - t0) / 1000.0)), "초")
	for o in OUT:
		print(JN[JOB_], " ", o.name, " 등급 ", BalRec.num(o.grade), " ", o.get("pas", ""), " 목표 ", o.target, " → 위력 ", BalRec.num(o.pow), " ", BalRec.num(o.pct), "% ", o.get("note", ""))
	quit(0)
