extends SceneTree
## 속성 꼬리표 있음 vs 뺌(원작 밸런스/꼬리표_비교.js를 Godot 엔진으로, 2026-12-17)
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/꼬리표_비교.gd [-- seeds=60] [root=경로]
##   → 밸런스/꼬리표_비교.md
## 있음 = 불씨 [불] 불 아군만 · 서리 손아귀 [얼음] 얼음 아군만 · 화상 유물 불 영웅 뺌(예전 규칙)
## 뺌   = 불씨·서리 손아귀 아군 전체 · 화상 유물 불 영웅도 받음(지금 데이터·지금 엔진)
## 원작은 엔진 사본에서 "화상 유물 불 영웅 뺌" 줄을 지워 '뺌' 엔진을 만들었어요(require(tmp)).
##   그 줄은 2026-12-04에 엔진에서 없어져서 원작은 지금 시작하자마자 멈춰요("엔진 불 제외 줄을 못 찾음").
##   여기서는 '있음' 전투만 만든 뒤 불 영웅의 화상 유물(relBurn)을 지워 예전 줄과 같게 해요(열 유물은 전투 시작 때 한 번만 걸려서 같음).

const RELICS := ["kindle", "rime", "burnhuman"]
const WIN := [[0, 5], [5, 10], [10, 20], [20, 999]]

var SEEDS := 60
var DT := 0.0
var Dnow: Dictionary
var Dtag: Dictionary
var LOW := []


## JS toFixed와 같은 글자(정확한 2진 값에서 반올림, 딱 반이면 위로)
static func fixed(x: float, d: int) -> String:
	var neg := x < 0
	if neg:
		x = -x
	var b := PackedByteArray()
	b.resize(8)
	b.encode_double(0, x)
	var bits := b.decode_s64(0)
	var e := (bits >> 52) & 0x7FF
	var m := bits & 0xFFFFFFFFFFFFF
	if e:
		m |= 1 << 52
		e -= 1075
	else:
		e = -1074
	var mp := m * int(pow(10, d))  # shortcut: d는 2까지만(m×10^d가 int64 안), 더 필요하면 큰 수로
	var n := 0
	if e >= 0:
		n = mp << e
	elif -e <= 62:
		n = mp >> -e
		if mp - (n << -e) >= (1 << (-e - 1)):
			n += 1
	var s := str(n)
	if d > 0:
		s = s.lpad(d + 1, "0")
		s = s.insert(s.length() - d, ".")
	return ("-" if neg else "") + s


## 전투 만들기. tag = 예전 엔진(화상 유물이 불 영웅은 뺌)
func battle(D: Dictionary, tag: bool, a: Array, e: Array, o: Dictionary) -> Battle:
	var b := Battle.new(D, a, e, o)
	if tag:
		for x in b.A + b.E:
			if x.el == "fire":
				x.relBurn = null
	return b


func pick_of(r: JS.Rng, L: Array):
	return L[floori(r.next() * L.size())]


func by_el(el: String) -> Array:
	return LOW.filter(func(h): return h.get("el") == el)


func place(L: Array) -> Array:
	var front := [0, 1, 2, 3, 4, 5]
	var back := [8, 7, 6, 5, 4, 3]
	var used := {}
	var out := []
	for h in L:
		var Q: Array = front if h.get("range") == "melee" else back
		for x in Q:
			if not used.has(x):
				used[x] = true
				out.append(x)
				break
	return out


func deck(kind: String, r: JS.Rng) -> Array:
	var out := []
	var ids := {}
	var take := func(L: Array) -> void:
		var h = pick_of(r, L.filter(func(x): return not ids.has(x.id)))
		ids[h.id] = true
		out.append(h)
	if kind == "섞음":
		take.call(by_el("fire"))
		take.call(by_el("fire"))
		take.call(by_el("water"))
		take.call(by_el("water"))
		take.call(LOW)
	else:
		for i in 5:
			take.call(by_el("fire" if kind == "불만" else "water"))
	return out


func rand5(r: JS.Rng, like: Array) -> Array:
	return like.map(func(h): return pick_of(r, LOW.filter(func(x): return JS.orv(x.get("grade"), 1) == JS.orv(h.get("grade"), 1))))


func team(L: Array) -> Array:
	var p := place(L)
	var out := []
	for i in L.size():
		out.append({"id": L[i].id, "slot": p[i], "level": 1, "star": 1})
	return out


func measure(D: Dictionary, tag: bool, kind: String) -> Dictionary:
	var sc := 0.0
	var n := 0
	var dmg := [0.0, 0.0, 0.0, 0.0]
	var sec := [0.0, 0.0, 0.0, 0.0]
	for s in range(1, SEEDS + 1):
		var r := JS.make_rng(s * 977 + kind.length())
		var A := deck(kind, r)
		var B := rand5(r, A)
		var sk := RELICS.map(func(id): return {"id": id})
		for sw in [0, 1]:
			var o := {"seed": s, "skills": sk, "enemySkills": sk}
			var b := battle(D, tag, team(B), team(A), o) if sw else battle(D, tag, team(A), team(B), o)
			var X: Array = b.E if sw else b.A
			var Y: Array = b.A if sw else b.E
			var M0 := 0.0
			for v in X + Y:
				M0 += v.maxHp
			var last := 0.0
			var wi := 0
			while b.result == null and b.t < 90:
				b.step()
				var d := 0.0
				for v in X:
					d += v.stats.dealt
				while wi < WIN.size() - 1 and b.t >= WIN[wi][1]:
					wi += 1
				dmg[wi] += d - last
				sec[wi] += DT
				last = d
			sc += 0.5 + (_left(X) - _left(Y)) / M0
			n += 1
	var dps := []
	for i in WIN.size():
		dps.append(dmg[i] / sec[i] if sec[i] > 0 else 0.0)
	return {"score": sc / n, "dps": dps}


func _left(S: Array) -> float:
	var a := 0.0
	for v in S:
		a += maxf(0.0, v.hp) if v.alive else 0.0
	return a


## JS b.grade - a.grade (등급이 없으면 NaN → 같은 것으로)
func _gr(h) -> float:
	var g = h.get("grade")
	return NAN if g == null else float(g)


## 2) 모으기
func gather(goal: String, s: int) -> Array:
	var r := JS.make_rng(s * 31 + goal.length())
	var rnd := r.next
	var T := []
	var out := []
	for n in range(1, 11):
		var lv := int(Dnow.campaign.gradeLv[n - 1])
		var ex := T.map(func(h): return h.id)
		var offer := []
		for k in 3:
			var id := Rules.pick_hero_by_grade(Dnow, rnd, lv, ex + offer.map(func(h): return h.id), "")
			offer.append(GameDB.hero_by_id(Dnow, id))
		var gl := JS.jsort(offer.filter(func(h): return h.get("el") == goal), func(a, b): return _gr(b) - _gr(a))
		var g = gl[0] if gl.size() else null
		var best = g if g != null else JS.jsort(offer.duplicate(), func(a, b): return _gr(b) - _gr(a))[0]
		if T.size() < 5:
			T.append(best)
		elif g != null:
			var pairs := []
			for j in T.size():
				if T[j].get("el") != goal:
					pairs.append([T[j], j])
			JS.jsort(pairs, func(a, b): return _gr(a[0]) - _gr(b[0]))
			if pairs.size():
				T[pairs[0][1]] = g
		var cnt := T.filter(func(h): return h.get("el") == goal).size()
		out.append({"tag": cnt, "free": T.size() if cnt > 0 else 0})
	return out


func _init() -> void:
	SEEDS = int(BalRec.args({"seeds": "60"}).seeds)
	Dnow = GameDB.load_json(GameDB.DATA_PATH)
	Dtag = GameDB.load_json(GameDB.DATA_PATH)
	GameDB.list_find(Dtag.skills.list, "kindle").tag = {"el": "fire"}
	GameDB.list_find(Dtag.skills.list, "rime").tag = {"el": "water"}
	var V := [["있음", Dtag, true], ["뺌", Dnow, false]]
	var P: Array = Dnow.heroes.filter(func(h): return Dnow.recruit.pool.has(h.id))
	LOW = P.filter(func(h): return JS.orv(h.get("grade"), 1) <= 2)
	# 원작은 여기서 빈 목록을 뽑다 멈춰요. Godot는 오류가 나도 이어서 엉뚱한 표를 써서 먼저 알리고 끝냄
	if by_el("fire").size() < 5 or by_el("water").size() < 5:
		printerr("시험 풀(recruit.pool)에 일반·고급 불·얼음 영웅이 5명씩 없어서 덱을 못 만들어요(원작도 여기서 멈춤)")
		quit(1)
		return
	# 시간 칸: 한 step의 길이를 엔진에서 읽음
	var b0 := Battle.new(Dnow, [{"id": LOW[0].id, "slot": 0, "level": 1}], [{"id": LOW[0].id, "slot": 0, "level": 1}], {"seed": 1})
	var t0 := b0.t
	b0.step()
	DT = b0.t - t0
	var md := "# 속성 꼬리표 있음 vs 뺌 (" + Time.get_date_string_from_system(true) + ")\n\n- 있음 = 불씨 [불] 불 아군만 · 서리 손아귀 [얼음] 얼음 아군만 · 화상 유물은 불 영웅 뺌. 뺌 = 불씨·서리 손아귀 아군 전체 · 화상 유물 불 영웅도.\n- 숫자는 지금 그대로(화상 수치 하나·냉기 쌓이는 초).\n\n## 1. 덱 힘\n\n- 일반·고급 1성 5명. 불만·얼음만은 그 속성 5명, 섞음은 불 2 + 얼음 2 + 아무나 1. 상대는 같은 등급 무작위 5명(시험 풀). 양쪽 다 불씨·서리 손아귀·인간의 횃불. 판 " + str(SEEDS) + "개 × 자리 바꿈.\n- 점수 = 남은 체력으로 본 이김 정도(0.5 비김, 1 완승). 초당 피해 = 덱 쪽이 그 시간대에 준 피해 ÷ 초.\n\n| 덱 | 꼬리표 | 점수 | 초당 피해 0~5초 | 5~10초 | 10~20초 | 20초~ |\n|---|---|---|---|---|---|---|\n"
	for kind in ["불만", "얼음만", "섞음"]:
		for v in V:
			var m := measure(v[1], v[2], kind)
			var line: String = "| " + kind + " | " + v[0] + " | " + fixed(m.score, 2) + " | " + " | ".join(m.dps.map(func(x): return BalRec.num(JS.jround(x)))) + " |"
			md += line + "\n"
			print(line)
	md += "\n## 2. 모으기 쉬움\n\n- 스테이지 1~10마다 영웅 3명이 나오고(실제 등급 표) 1명을 고름: 목표 속성 먼저, 없으면 높은 등급. 5칸이 차면 목표 속성이 아닌 가장 낮은 등급과 바꿈. 판 " + str(SEEDS * 4) + "개 평균.\n- 가정: 한 스테이지에 1명만 얻음, 상점·별 합치기·되팔기 없음.\n- 칸 = 그 스테이지에서 유물(불씨 / 서리 손아귀)이 힘을 주는 아군 수(최대 5).\n\n| 목표 | 꼬리표 | " + " | ".join(range(1, 11).map(func(i): return "s" + str(i))) + " |\n|---|---|" + "---|".repeat(10) + "\n"
	var POOL0: Array = Dnow.recruit.pool
	var ALL: Array = Dnow.heroes.filter(func(h): return not JS.truthy(h.get("mob")) and h.get("art") != false).map(func(h): return h.id)  # 정식 풀(5속성)이면 어떨지도 같이
	for pp in [[POOL0, "시험 풀(불·얼음 " + str(POOL0.size()) + "명)"], [ALL, "정식 풀(5속성 " + str(ALL.size()) + "명)"]]:
		Dnow.recruit.pool = pp[0]
		for gg in [["fire", pp[1] + " 불(불씨)"], ["water", pp[1] + " 얼음(서리 손아귀)"]]:
			var S := []
			for i in SEEDS * 4:
				S.append(gather(gg[0], i + 1))
			for kt in [["tag", "있음"], ["free", "뺌"]]:
				var av := []
				for n in 10:
					var sum := 0.0
					for o in S:
						sum += o[n][kt[0]]
					av.append(fixed(sum / S.size(), 1))
				var line: String = "| " + gg[1] + " | " + kt[1] + " | " + " | ".join(av) + " |"
				md += line + "\n"
				print(line)
	Dnow.recruit.pool = POOL0
	BalRec.write("밸런스/꼬리표_비교.md", md)
	print("\n" + md)
	quit(0)
