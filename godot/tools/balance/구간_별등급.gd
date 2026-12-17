extends SceneTree
## 구간별 별·등급(원작 밸런스/구간_별등급.js를 Godot 엔진으로, 2026-12-17)
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/구간_별등급.gd [-- --new | --tier [--g2=1.43] [--g3=…]]
##   → 화면(콘솔)에만 표를 내요(원작과 같음). 자료 파일은 안 고쳐요(복사본에서만 바꿈)
## 20스테이지 임시 데이터로 봇을 돌려 구간별 출전 팀의 별·등급 구성과 영웅 한 명 평균 힘(1성 일반 = 100)을
## 지금 배율 vs 제안 배율로 비교.

const HG := [[75, 25, 0, 0], [70, 28, 2, 0], [65, 30, 5, 0], [60, 32, 8, 0], [55, 34, 11, 0], [50, 35, 15, 0], [45, 36, 16, 3], [40, 36, 20, 4], [35, 36, 24, 5], [30, 37, 27, 6], [25, 37, 30, 8], [20, 36, 34, 10], [20, 31, 37, 12], [20, 29, 36, 15], [20, 28, 35, 17], [20, 26, 34, 20], [20, 25, 33, 22], [20, 23, 32, 25], [20, 22, 31, 27], [20, 20, 30, 30]] # 밸런스/등급확률_20스테이지.md


func _seg(s: int) -> String:
	return "초반" if s <= 6 else ("중반" if s <= 13 else "후반")


## 영웅 한 명 평균 힘(1성 일반 = 100)
## 표 밖(4성 이상 등)은 원작처럼 NaN
func _idx(L: Array, P: Dictionary) -> String:
	var a := 0.0
	for c in L:
		var arr = P.sg.get(c[1], []) if P.has("sg") else P.s
		a += _at(arr, c[0] - 1) * _at(P.g, c[1] - 1)
	return BalRec.num(JS.jround(a / L.size() * 100))


func _at(arr: Array, i: int) -> float:
	return float(arr[i]) if i >= 0 and i < arr.size() else NAN


func _init() -> void:
	var argv := OS.get_cmdline_user_args()
	var D0: Dictionary = GameDB.data()
	var D: Dictionary = D0.duplicate(true)
	D.campaign.perChapter = 20
	D.campaign.bossAt = [10, 20]
	D.player.heroGrade = HG.duplicate(true)
	D.campaign.gradeLv = range(1, HG.size() + 1)
	D.campaign.enemyLv = D0.campaign.enemyLv.slice(0, 20) # 예전 3챕터용 30칸의 앞 20칸(임시)
	var NEWMODE := argv.has("--new") # 제안 배율을 실제로 넣고 돌림
	if NEWMODE:
		D.recruit.merge.mul = [1, 1.4, 2.0]
		D.recruit.starMul = [1, 1.4, 2.0]
		var GC := [1, 1.03, 1.12, 1.13]
		var GN := [1, 1.1, 1.2, 1.3]
		for h in D.heroes:
			if JS.truthy(h.get("mob")) or not JS.truthy(h.get("job")):
				continue
			var gi := int(JS.orv(h.get("grade"), 1)) - 1
			var k: float = GN[gi] / GC[gi]
			h.hp *= k
			h.atk *= k
			h.def *= k
	var TIER := argv.has("--tier") # 등급마다 다른 별 배율 + 등급 한 칸 +12%
	var TS := {1: [1, 1.25, 1.6], 2: [1, 1.3, 1.75], 3: [1, 1.4, 2.0], 4: [1, 1.5, 2.3]}
	for a in argv:
		if a.begins_with("--g2="):
			TS[2][1] = float(a.split("=")[1])
			break
	for a in argv:
		if a.begins_with("--g3="):
			TS[2][2] = float(a.split("=")[1])
			break
	var TG := [1, 1.12, 1.24, 1.36]
	if TIER:
		var ts_str := {}
		for k in TS:
			ts_str[str(k)] = TS[k]
		D.recruit.merge.mulByGrade = ts_str
		var GC := [1, 1.03, 1.12, 1.13]
		for h in D.heroes:
			if JS.truthy(h.get("mob")) or not JS.truthy(h.get("job")):
				continue
			var gi := int(JS.orv(h.get("grade"), 1)) - 1
			var k: float = TG[gi] / GC[gi]
			h.hp *= k
			h.atk *= k
			h.def *= k
	# 원작 판 수 인자 /^d+$/는 숫자가 아닌 글자 d만 맞아서(오타) 늘 200판, 'd'·'dd'면 NaN(0판). 그대로 따라 함
	var N := 200
	for a in argv:
		if RegEx.create_from_string("^d+$").search(a):
			N = -1
			break
	var A := {}
	var reach := []
	for sd in range(1, N + 1):
		var r := Bot.campaign(D, {"seed": sd})
		reach.append(r.cleared)
		var last := {} # 스테이지마다 마지막 도전 팀
		for x in r.log:
			if JS.truthy(x.get("comp")):
				last[int(x.stage)] = x.comp
		var sts := last.keys()
		sts.sort() # JS 객체의 숫자 키 순서
		for st in sts:
			var g := _seg(st + 1)
			if not A.has(g):
				A[g] = {"n": 0, "star": {1: 0, 2: 0, 3: 0}, "grade": {1: 0, 2: 0, 3: 0, 4: 0}, "comp": []}
			A[g].n += 1
			for c in last[st]:
				var s := int(c[0])
				var gr := int(c[1])
				A[g].star[s] = A[g].star.get(s, NAN) + 1 # 4성 이상은 원작처럼 NaN(표에는 1~3성만)
				A[g].grade[gr] = A[g].grade.get(gr, NAN) + 1
				A[g].comp.append([s, gr])
	var CUR := {"s": [1, 1.8, 3.2], "g": [1, 1.03, 1.12, 1.13]}
	var NEW := {"s": [1, 1.4, 2.0], "g": [1, 1.1, 1.2, 1.3]}
	var TIERP := {"sg": TS, "g": TG}
	var rsum := 0.0
	var full := 0
	for x in reach:
		rsum += x
		if x >= 20:
			full += 1
	var avg := ("%.1f" % (float(rsum) / N)) if N > 0 else "NaN"
	print(" ".join(["[등급별 별 배율로 돌림]" if TIER else ("[제안 배율로 돌림]" if NEWMODE else "[지금 배율로 돌림]"), "봇", "NaN" if N < 0 else str(N), "판, 도달 평균", avg, "/ 20, 20 깬 판", str(full)]))
	for g in ["초반", "중반", "후반"]:
		if not A.has(g):
			continue
		var a: Dictionary = A[g]
		var tot: int = a.comp.size()
		var ss := []
		for s in [1, 2, 3]:
			ss.append(str(int(JS.jround(100.0 * a.star[s] / tot))) + "%")
		var gg := []
		for x in [1, 2, 3, 4]:
			gg.append(str(int(JS.jround(100.0 * a.grade[x] / tot))) + "%")
		print(" ".join([g, "| 팀 수", str(a.n), "| 별 1·2·3성", " ".join(ss), "| 등급 일반·고급·희귀·전설", " ".join(gg), "| 영웅 한 명 평균 힘: 지금", str(_idx(a.comp, CUR)), "· 제안", str(_idx(a.comp, NEW)), "· 등급별 별", str(_idx(a.comp, TIERP))]))
	quit(0)
