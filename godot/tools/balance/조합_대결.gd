extends SceneTree
## 조합 대 조합(평타만)(원작 밸런스/조합_대결.js를 Godot 엔진으로, 2026-12-17)
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/조합_대결.gd [-- --stage=1|2|3] [root=경로]
##   → 밸런스/조합_대결.md + 밸런스/기록/조합_대결_*.json
## 5명 팀, 레벨 1, 1성, 스킬 끔(statsOnly), 직업마다 대표 영웅 한 종류. 모든 조합이 서로 한 번씩 붙어요.

const JOBS := ["guardian", "warrior", "archer", "mage", "bard", "assassin"]
const JN := {"guardian": "수호", "warrior": "전사", "archer": "궁수", "mage": "마법", "bard": "음유", "assassin": "암살"}

var D: Dictionary
var REP := {}
var SEEDS := 0


func _avg(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s / a.size()


func _unit1(id) -> BattleUnit:
	return Battle.new(D, [{"id": id, "slot": 0, "level": 1, "star": 1}], [{"id": id, "slot": 0, "level": 1}], {"seed": 1}).A[0]


## 자리: 사거리 long·far는 뒷줄(6·7·8)부터, 나머지는 앞줄(0·1·2)부터
func _place(jobs: Array) -> Array:
	var used := []
	var out := []
	for j in jobs:
		var h: Dictionary = REP[j]
		var back: bool = h.range == "long" or h.range == "far"
		for q in ([6, 7, 8, 3, 4, 5, 0, 1, 2] if back else [0, 1, 2, 3, 4, 5, 6, 7, 8]):
			if not used.has(q):
				used.append(q)
				out.append({"id": h.id, "slot": q, "level": 1, "star": 1})
				break
	return out


func _left(S: Array) -> float:
	var a := 0.0
	var m := 0.0
	for u in S:
		a += maxf(0.0, u.hp if u.alive else 0.0)
		m += u.maxHp
	return a / m


## X가 Y를 상대로: 승률(시간 초과는 0.5), 남은 체력 차
func _duel(tX: Array, tY: Array) -> Dictionary:
	var w := 0.0
	var d := 0.0
	var n := 0
	for s in range(1, SEEDS + 1):
		for sw in [0, 1]:
			var o := {"seed": s * 7 + 3, "statsOnly": true}
			var b := Battle.new(D, tY.duplicate(true), tX.duplicate(true), o) if sw else Battle.new(D, tX.duplicate(true), tY.duplicate(true), o)
			var X: Array = b.E if sw else b.A
			var Y: Array = b.A if sw else b.E
			while b.result == null and b.t < 90:
				b.step()
			var lx := _left(X)
			var ly := _left(Y)
			w += 1.0 if (lx > 0 and ly <= 0) else (0.0 if (ly > 0 and lx <= 0) else 0.5)
			d += lx - ly
			n += 1
	return {"w": w / n, "d": d / n}


func _rep(j: String, n: int) -> Array:
	var a := []
	a.resize(n)
	a.fill(j)
	return a


func _init() -> void:
	D = GameDB.data()
	var STAGE := 1
	var re := RegEx.create_from_string("^--stage=\\d$")
	for a in OS.get_cmdline_user_args():
		if re.search(a):
			STAGE = int(a.split("=")[1])
			break
	SEEDS = {1: 10, 2: 100, 3: 200}.get(STAGE, 0)
	if not SEEDS:
		push_error("--stage는 1, 2, 3 중 하나")
		quit(1)
		return
	for j in JOBS:
		var L := []
		for h in D.heroes:
			if not JS.truthy(h.get("mob")) and h.get("job") == j:
				L.append({"h": h, "u": _unit1(h.id)})
		var hp := []
		var atk := []
		var iv := []
		for x in L:
			hp.append(x.u.maxHp)
			atk.append(x.u.atk)
			iv.append(x.u.interval)
		var ah := _avg(hp)
		var aa := _avg(atk)
		var ai := _avg(iv)
		var M := []
		for x in L:
			M.append({"h": x.h, "d": absf(log(x.u.maxHp / ah)) + absf(log(x.u.atk / aa)) + absf(log(x.u.interval / ai))})
		JS.jsort(M, func(p, q): return p.d - q.d)
		REP[j] = M[0].h
	var TEAMS := []
	for j in JOBS:
		TEAMS.append([JN[j] + " 5", _rep(j, 5)])
	for j in JOBS:
		if j != "guardian":
			TEAMS.append(["수호 1 + " + JN[j] + " 4", ["guardian"] + _rep(j, 4)])
	for j in JOBS:
		if j != "guardian":
			TEAMS.append(["수호 2 + " + JN[j] + " 3", _rep("guardian", 2) + _rep(j, 3)])
	TEAMS.append(["직업 하나씩(암살 빼고)", ["guardian", "warrior", "archer", "mage", "bard"]])
	var N := TEAMS.size()
	var M := []
	for i in N:
		var row := []
		row.resize(N)
		M.append(row)
	var t0 := Time.get_ticks_msec()
	for i in N:
		for k in range(i + 1, N):
			var r := _duel(_place(TEAMS[i][1]), _place(TEAMS[k][1]))
			M[i][k] = r
			M[k][i] = {"w": 1 - r.w, "d": -r.d}
	var me := _duel(_place(TEAMS[N - 1][1]), _place(TEAMS[N - 1][1])) # 검산: 같은 팀끼리는 승률 0.5·체력 차 0
	if absf(me.w - 0.5) > 1e-9 or absf(me.d) > 1e-9:
		push_error("검산 실패: 같은 팀끼리 " + JSON.stringify(me))
		quit(1)
		return
	var rows := []
	for i in N:
		var ws := []
		var ds := []
		for x in M[i]:
			if x != null:
				ws.append(x.w)
				ds.append(x.d)
		rows.append({"i": i, "name": TEAMS[i][0], "w": _avg(ws), "d": _avg(ds)})
	JS.jsort(rows, func(a, b): return (b.w - a.w) if b.w != a.w else (b.d - a.d))
	var pc := func(x): return BalRec.num(JS.jround(x * 100)) + "%"
	var sg := func(x): return ("+" if x >= 0 else "") + BalRec.num(JS.jround(x * 100)) + "%"
	var r2 := func(x): return JS.jround(x * 100) / 100.0
	var md := "# 조합 대 조합 (평타만, 2026-11-28)\n\n5명 팀끼리 스킬 없이(궁극기·패시브 끔, 직업 효과는 남김) 싸운 결과예요. 레벨 1, 1성, 직업마다 대표 영웅 한 종류만 썼어요. 게임 숫자는 지금 data.js 그대로예요.\n\n"
	md += "- 측정 단계: **%d단계** (시드 %d개 × 양쪽 = 한 판 붙을 때 %d판). 조합 %d개가 서로 한 번씩.\n" % [STAGE, SEEDS, SEEDS * 2, N]
	var reps := []
	for j in JOBS:
		reps.append(JN[j] + " = " + REP[j].name)
	md += "- 대표 영웅: " + ", ".join(reps) + "\n- 자리: 사거리 긴 영웅은 뒷줄부터, 나머지는 앞줄부터 채움(적 배치 규칙과 같음).\n- 승률 = 다른 조합 전부를 상대로 한 평균. 체력 차 = 끝났을 때 남은 체력 비율(우리 − 상대) 평균. 90초 안에 안 끝나면 비김.\n\n"
	var lines := []
	for n in rows.size():
		var r = rows[n]
		lines.append("| %d | %s | %s | %s |" % [n + 1, r.name, pc.call(r.w), sg.call(r.d)])
	md += "## 순위\n\n| 순위 | 조합 | 평균 승률 | 평균 체력 차 |\n|---|---|---|---|\n" + "\n".join(lines) + "\n"
	var nums := []
	var dash := []
	for n in rows.size():
		nums.append(str(n + 1))
		dash.append("---")
	md += "\n## 서로 붙은 결과 (가로줄 조합이 세로줄 조합을 이긴 비율)\n\n번호는 위 순위예요.\n\n| | " + " | ".join(nums) + " |\n|---|" + "|".join(dash) + "|\n"
	for n in rows.size():
		var r = rows[n]
		var cells := []
		for c in rows:
			cells.append("·" if c.i == r.i else pc.call(M[r.i][c.i].w))
		md += "| %d %s | " % [n + 1, r.name] + " | ".join(cells) + " |\n"
	var v := {}
	for r in rows:
		v[r.name] = {"승률": r2.call(r.w), "체력차": r2.call(r.d)}
	var s := BalRec.save("조합_대결", v, {"stage": STAGE, "seeds": SEEDS, "level": 1})
	md += BalRec.compare_md(s.prev, s.rec)
	md += "\n기록: `밸런스/기록/" + s.file + "`\n"
	BalRec.write("밸런스/조합_대결.md", md)
	printerr("\n%d초" % JS.jround((Time.get_ticks_msec() - t0) / 1000.0))
	print(md)
	quit(0)
