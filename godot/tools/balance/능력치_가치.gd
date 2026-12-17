extends SceneTree
## 능력치 가치(원작 밸런스/능력치_가치.js를 Godot 엔진으로, 2026-12-17) → 밸런스/능력치_가치.md + 기록
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/능력치_가치.gd [-- root=<결과 쓸 폴더>]
## 같은 팀끼리 싸우게 하고(거울 전), 한쪽 팀 전원에게 능력치 하나만 +10% 주었을 때 이기는 비율이 얼마나 오르나를 잰다.
## 팀은 기본 영웅 풀에서 5명씩 무작위, 레벨 5, 1성.

const RC := [52, 100, 150, 210, 262, 314, 366]
const N := 300
const LVL := 5

var D: Dictionary
var teams := []


## 원작 STATS(이름 → 바꾸기)
func _buff(k: String, u: BattleUnit) -> void:
	match k:
		"체력 +10%":
			u.maxHp *= 1.1
			u.hp *= 1.1
		"공격력 +10%":
			u.atk *= 1.1
		"방어 +10%":
			u.def *= 1.1
		"공격 속도 +10%":
			u.interval /= 1.1
		"치명타 확률 +10%":
			u.crit *= 1.1
		"이동 속도 +10%":
			u.spd *= 1.1
		"궁극기 충전 +10%":
			u.enMul = JS.num(JS.orv(u.enMul, 1)) * 1.1
		"사거리 +1칸":
			var ci := 0
			for i in RC.size():
				if absf(RC[i] - u.reach) < absf(RC[ci] - u.reach):
					ci = i
			u.reach = RC[mini(RC.size() - 1, ci + 1)]


## JS 숫자 글자(무한대는 Infinity)
func _n(v) -> String:
	if (v is float) and is_inf(v):
		return "Infinity" if v > 0 else "-Infinity"
	return BalRec.num(v)


## 원작 rng: 파크-밀러(16807)
func _rng(s: int) -> Callable:
	var st := [s]
	return func() -> float:
		st[0] = (st[0] * 16807) % 2147483647
		return (st[0] - 1) / 2147483646.0


func _win(k: String) -> float:
	var w := 0
	var n := 0
	for i in teams.size():
		var t: Array = teams[i]
		for side in ["A", "E"]:
			var b := Battle.new(D, t.map(func(x): return x.duplicate()), t.map(func(x): return x.duplicate()), {"seed": i * 2 + 1})
			if k != "":
				for u in (b.A if side == "A" else b.E):
					_buff(k, u)
			while b.result == null and b.t < 120:
				b.step()
			if b.result != null:
				n += 1
				if (b.result == "win") == (side == "A"):
					w += 1
	return float(w) / n


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	D = GameDB.data()
	var pool: Array = D.recruit.pool
	for i in N:
		var r := _rng(i + 7)
		var L := pool.duplicate()
		var t := []
		for k in 5:
			var id = L.pop_at(int(floor(r.call() * L.size())))
			t.append({"id": id, "slot": [0, 1, 2, 3, 6][k], "level": LVL, "star": 1})
		teams.append(t)
	var base := _win("")
	var md := "# 능력치 가치 (거울 전)\n\n- 같은 팀끼리 싸우고, 한쪽 팀 전원에게 능력치 하나만 올려 준 뒤 이긴 비율. 팀 " + str(N) + "개 × 양쪽 번갈아(" + str(N * 2) + "판), 기본 영웅 풀에서 5명 무작위, 레벨 " + str(LVL) + ", 1성, 유물·시너지 없음.\n- 아무것도 안 올렸을 때 이긴 비율: " + _n(JS.jround(base * 1000) / 10) + "% (같은 팀이라 50% 근처가 정상)\n\n| 올린 능력치 | 이긴 비율 | 50%보다 |\n|---|---|---|\n"
	var res := []
	for k in ["체력 +10%", "공격력 +10%", "방어 +10%", "공격 속도 +10%", "치명타 확률 +10%", "이동 속도 +10%", "궁극기 충전 +10%", "사거리 +1칸"]:
		res.append([k, _win(k)])
	JS.jsort(res, func(a, b): return b[1] - a[1])
	for e in res:
		var w: float = e[1]
		md += "| " + e[0] + " | " + _n(JS.jround(w * 1000) / 10) + "% | " + ("+" if w >= 0.5 else "") + _n(JS.jround((w - 0.5) * 1000) / 10) + "%p |\n"
	var K: String = _n(D.battle.defK)
	md += "\n## 공식으로 본 관계\n\n- 받는 피해 = 1 − 방어 ÷ (방어 + " + K + "). 버티는 힘(실질 체력) = 체력 ÷ (1 − 감소율) = 체력 × (1 + 방어 ÷ " + K + ").\n- 그래서 방어 " + K + "이 늘 때마다 실질 체력이 처음 체력만큼(×1) 늘어요. 방어가 낮은 영웅일수록 방어 10%의 가치가 작아요.\n- 평타 DPS = 공격력 ÷ 공격 간격 × (1 + 치명 확률 × (치명 배율 − 1)). 공격력 +10%와 공격 속도 +10%는 평타에서는 같은 값이고, 궁극기 피해는 공격력만 키워요.\n"
	var v := {}
	for e in res:
		v[e[0]] = {"이긴비율": e[1]}
	# shortcut: 기록 JSON의 이긴비율은 BalRec.num이 14자리로 써서 원작(17자리)과 끝자리가 다를 수 있음, rec.gd 숫자 글자를 고치면 같아짐
	var s := BalRec.save("능력치_가치", v, {"팀": N, "레벨": LVL})
	md += "\n기록: 밸런스/기록/" + s.file + "\n" + BalRec.compare_md(s.prev, s.rec)
	BalRec.write("밸런스/능력치_가치.md", md)
	print(md)
	printerr(str(roundi((Time.get_ticks_msec() - t0) / 1000.0)) + "초")
	quit(0)
