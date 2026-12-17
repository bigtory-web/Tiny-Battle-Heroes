extends SceneTree
## 밸런스 대시보드 CSV 만들기(원작 밸런스/대시보드_데이터.js를 Godot 엔진으로, 2026-12-17)
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/dashboard_data.gd [-- out=밸런스/대시보드]
##   out은 저장소 맨 위 기준 폴더. heroes.csv·curve.csv·stat_value.csv 3개를 써요.

const JN := {"guardian": "수호자", "warrior": "전사", "archer": "궁수", "mage": "마법사", "bard": "음유시인", "assassin": "암살자"}
const RG := {"melee": "근거리", "mid": "중거리", "long": "장거리", "far": "최장거리"}
const DN := {"easy": "EASY", "normal": "NORMAL", "hard": "HARD"}


## JS 숫자 글자와 같게(정수면 소수점 없이)
func _v(v) -> String:
	if v is float and v == floorf(v) and absf(v) < 1e15:
		return str(int(v))
	var s := str(v)
	if v is String and (s.contains(",") or s.contains("\"") or s.contains("\n")):
		return "\"" + s.replace("\"", "\"\"") + "\""
	return s


func _csv(rows: Array, cols: Array) -> String:
	var out := [",".join(cols)]
	for r in rows:
		var a := []
		for c in cols:
			a.append(_v(r[c]))
		out.append(",".join(a))
	return "\n".join(out) + "\n"


func _write(dir: String, name: String, txt: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join(name), FileAccess.WRITE)
	f.store_string(txt)


func _init() -> void:
	var a := {"out": "밸런스/대시보드"}
	for s in OS.get_cmdline_user_args():
		var i: int = s.find("=")
		if i > 0:
			a[s.substr(0, i)] = s.substr(i + 1)
	var root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var OUT: String = a.out if a.out.is_absolute_path() else root.path_join(a.out)
	var D: Dictionary = GameDB.data()
	var K: float = D.battle.defK
	var CM: float = D.get("crit", {}).get("mul", 2)

	# 1) 영웅 1레벨: 능력치 + 실측 DPS(혼자 30초 허수아비, 방어 0·속성 없음, 5판)
	var heroes := []
	for h in D.heroes:
		if h.get("mob") or not JN.has(h.get("job", "")):
			continue
		var dealt := 0.0
		var N := 5
		var T := 30.0
		for s in range(1, N + 1):
			var b := Battle.new(D, [{"id": h.id, "slot": 0, "level": 1, "star": 1}], [{"id": "knight", "slot": 0, "level": 1, "mul": {"hp": 1e4, "atk": 0}}], {"seed": s})
			b.E[0].def = 0
			b.E[0].el = "none"
			b.E[0].el2 = null
			while b.result == null and b.t < T:
				b.step()
			dealt += b.A[0].stats.dealt
		var u: BattleUnit = Battle.new(D, [{"id": h.id, "slot": 0, "level": 1, "star": 1}], [{"id": "knight", "slot": 0, "level": 1}], {"seed": 1}).A[0]
		heroes.append({"hero": h.name, "grade": h.get("grade", 1), "job": JN[h.job], "range": RG.get(h.range, h.range),
			"hp": JS.jround(u.maxHp), "atk": JS.jround(u.atk), "def": JS.jround(u.def), "interval": JS.jround(u.interval * 100) / 100.0, "crit": JS.jround(u.crit * 100),
			"base_dps": JS.jround(u.atk / u.interval * (1 + u.crit * (CM - 1))), "dps": JS.jround(dealt / N / T), "ehp": JS.jround(u.maxHp * (1 + u.def / K))})
	_write(OUT, "heroes.csv", _csv(heroes, ["hero", "grade", "job", "range", "hp", "atk", "def", "interval", "crit", "base_dps", "dps", "ehp"]))

	# 2) 힘 곡선: 챕터 3 × 난이도 3, 업그레이드 안 찍음, 봇 20판(첫 판)
	var curve := []
	for ch in range(1, 4):
		for df in ["easy", "normal", "hard"]:
			var d: Dictionary = GameDB.load_json("res://data/base_c%d_%s.json" % [ch, df])
			for r in Bot.power_curve(d, {"runs": 20, "meta": {"mode": "meta", "nodes": {}}}):
				curve.append({"chapter": ch, "difficulty": DN[df], "stage": r.name, "step": r.stage + 1, "boss": 1 if r.boss else 0, "clear_rate": JS.jround(r.clearRate * 100), "first_win": JS.jround(r.firstWin * 100),
					"tries": JS.jround(r.tries * 10) / 10.0, "my_power": r.myPow, "foe_power": r.foePow, "ratio": r.ratio, "hp_left": r.hpLeft, "player_level": r.plv})
	_write(OUT, "curve.csv", _csv(curve, ["chapter", "difficulty", "stage", "step", "boss", "clear_rate", "first_win", "tries", "my_power", "foe_power", "ratio", "hp_left", "player_level"]))

	# 3) 능력치 가치(기준표 B): 최신 기록 JSON의 L 줄(엔진 안 씀, 파일만 읽음)
	var sv := []
	var rd: String = root.path_join("밸런스/기록")
	var recs := []
	if DirAccess.dir_exists_absolute(rd):
		for f in DirAccess.get_files_at(rd):
			if f.begins_with("기준표_"):
				recs.append(f)
	recs.sort()
	recs.reverse()
	var re := RegEx.create_from_string("^L (스킬끔|스킬켬) (.+)$")
	for f in recs:
		var R: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(rd.path_join(f)))
		for row in R.values:
			var m := re.search(row)
			if m == null:
				continue
			for st in R.values[row]:
				sv.append({"mode": "스킬 끔" if m.get_string(1) == "스킬끔" else "스킬 켬", "job": m.get_string(2), "stat": st, "lv_equiv": R.values[row][st], "stage": R.settings["단계"]})
		if sv.size():
			break
	if sv.is_empty():
		push_warning("기준표 기록에 L 줄이 없어요: node 밸런스/기준표.js 먼저")
	_write(OUT, "stat_value.csv", _csv(sv, ["mode", "job", "stat", "lv_equiv", "stage"]))
	print("heroes ", heroes.size(), " curve ", curve.size(), " stat_value ", sv.size())
	quit(0)
