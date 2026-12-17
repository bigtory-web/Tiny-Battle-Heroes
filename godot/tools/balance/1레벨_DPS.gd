extends SceneTree
## 1레벨 DPS 표(원작 밸런스/1레벨_DPS.js를 Godot 엔진으로, 2026-12-17)
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/1레벨_DPS.gd [-- root=경로]
##   → 밸런스/1레벨_DPS.md + 밸런스/기록/1레벨_DPS_*.json

const JOB := {"guardian": "수호", "warrior": "전사", "archer": "궁수", "mage": "마법", "bard": "음유", "assassin": "암살"}
const RG := {"melee": "근", "mid": "중", "long": "장", "far": "최장"}


## (+x.toFixed(n))
# shortcut: 반올림을 Math.round로 함(toFixed와는 딱 .5 경계 몇 개에서만 다름), 표가 원작과 어긋나면 고쳐요
func _fixed(x: float, n: int) -> float:
	var p := pow(10.0, n)
	return JS.jround(x * p) / p


func _init() -> void:
	var D: Dictionary = GameDB.data()
	var dummy := "knight"
	var T := 30.0
	var rows := []
	for h in D.heroes:
		if JS.truthy(h.get("mob")):
			continue
		var dealt := 0.0
		var ults := 0.0
		var N := 5
		for s in range(1, N + 1):
			var b := Battle.new(D, [{"id": h.id, "slot": 0, "level": 1, "star": 1}], [{"id": dummy, "slot": 0, "level": 1, "mul": {"hp": 1e4, "atk": 0}}], {"seed": s})
			b.E[0].def = 0
			b.E[0].el = "none"
			b.E[0].el2 = null
			while b.result == null and b.t < T:
				b.step()
			dealt += b.A[0].stats.dealt
			ults += b.A[0].stats.ults
		var u: BattleUnit = Battle.new(D, [{"id": h.id, "slot": 0, "level": 1, "star": 1}], [{"id": dummy, "slot": 0, "level": 1}], {"seed": 1}).A[0]
		rows.append({"id": h.id, "name": h.name, "grade": int(JS.orv(h.get("grade"), 1)), "job": h.job, "range": h.range, "hp": JS.jround(u.maxHp), "atk": JS.jround(u.atk), "iv": _fixed(u.interval, 2),
			"crit": JS.jround(u.crit * 100), "base": JS.jround(u.atk / u.interval), "dps": JS.jround(dealt / N / T), "ults": _fixed(ults / N, 1)})
	JS.jsort(rows, func(a, b): return (a.grade - b.grade) if a.grade != b.grade else (b.dps - a.dps))
	var md := "# 영웅 1레벨 DPS (1성)\n\n- 평타 DPS = 공격력 ÷ 공격 간격(공식)\n- 실측 DPS = 혼자 30초 동안 허수아비(체력 매우 큼, 공격 0, 방어 0, 속성 없음)를 때린 피해 ÷ 30초, 5판 평균. 걸어가는 시간·궁극기·패시브·치명타 포함, 팀 시너지·유물은 없음\n\n| 등급 | 영웅 | 직업 | 사거리 | 체력 | 공격력 | 공격 간격 | 치명 | 평타 DPS | 실측 DPS | 궁극기 횟수 |\n|---|---|---|---|---|---|---|---|---|---|---|\n"
	var n := BalRec.num
	for r in rows:
		md += "| %s | %s | %s | %s | %s | %s | %s | %s%% | %s | %s | %s |\n" % [r.grade, r.name, JOB.get(r.job, r.job), RG.get(r.range, r.range), n.call(r.hp), n.call(r.atk), n.call(r.iv), n.call(r.crit), n.call(r.base), n.call(r.dps), n.call(r.ults)]
	var by := {}
	for r in rows:
		if not by.has(r.grade):
			by[r.grade] = []
		by[r.grade].append(r)
	md += "\n## 등급별 실측 DPS\n\n| 등급 | 영웅 수 | 평균 | 가장 낮음 | 가장 높음 |\n|---|---|---|---|---|\n"
	var gs := by.keys()
	gs.sort() # JS 객체의 숫자 키 순서
	for g in gs:
		var L: Array = by[g]
		var sum := 0.0
		for r in L:
			sum += r.dps
		var lo = L[-1]
		var hi = L[0]
		md += "| %s | %d | %s | %s %s | %s %s |\n" % [g, L.size(), n.call(JS.jround(sum / L.size())), lo.name, n.call(lo.dps), hi.name, n.call(hi.dps)]
	var v := {}
	for r in rows:
		v[r.name] = {"실측DPS": r.dps, "평타DPS": r.base, "체력": r.hp, "공격력": r.atk}
	var s := BalRec.save("1레벨_DPS", v, {"초": T, "판": 5})
	md += "\n기록: 밸런스/기록/" + s.file + "\n" + BalRec.compare_md(s.prev, s.rec)
	BalRec.write("밸런스/1레벨_DPS.md", md)
	print(md.split("## 등급별")[1])
	print(rows.size())
	quit(0)
