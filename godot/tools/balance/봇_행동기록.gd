extends SceneTree
## 봇 행동 기록(원작 밸런스/봇_행동기록.js를 Godot 엔진으로, 2026-12-17)
## 봇이 스테이지마다 무엇을 했는지(전투·이벤트·상점·전리품·레벨업·패배) 모아 웹페이지로 봐요.
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/봇_행동기록.gd [-- --seeds=20] [--ch=1] [root=경로]
##   → 밸런스/행동기록/data.json(목록·이름표) + data_<챕터>_<난이도>.json(기록) + 밸런스/기록/봇_행동기록_*.json
## 보기: http://localhost:8765/밸런스/행동기록/index.html
## 설정: 챕터(기본 1장) × 난이도 3, 업그레이드 안 찍음(대시보드와 같음), 종은 안 울림(봇 기본)
## 자료는 godot/data/base_c<챕터>_<난이도>.json(= 원작 difficultyData(chapterData(D, 챕터), 난이도))

const OUT := "밸런스/행동기록"


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "=") or a.begins_with(k + "="):   # 다른 스크립트처럼 키=값도 받아요
			return a.split("=")[1]
	return d


## 이름표: 화면에 영어 id 대신 한글 이름을 보여 주려고
func _name_map(list) -> Dictionary:
	var L := []
	if list is Array:
		L = list
	elif list is Dictionary:
		for k in list:
			var x := {"id": k}
			x.merge(list[k], true)
			L.append(x)
	var m := {}
	for x in L:
		if x is Dictionary and x.get("id") != null and JS.truthy(x.get("name")):
			m[x.id] = x.name
	return m


func _r2(x):
	return JS.jround(float(x) * 100) / 100.0 if (x is float or x is int) else x


func _init() -> void:
	var D: Dictionary = GameDB.data()
	var SEEDS := int(_arg("seeds", "20"))
	var CHS := []
	for c in _arg("ch", "1").split(","): # 기본 1장만. 셋 다: --ch=1,2,3
		CHS.append(int(c))
	var ev := {"fork": "갈림길"}
	var info: Dictionary = JS.orv(D.events.get("info"), {})
	for k in info:
		ev[k] = info[k].name
	var tags := {}
	var races: Dictionary = JS.orv(D.get("races"), {})
	for k in races:
		tags["r:" + k] = races[k]
	tags.merge(JS.orv(JS.g(D.get("elements"), "names"), {}), true) # 양탄자 꼬리표: 'r:종족' 또는 속성
	var names := {"heroes": _name_map(D.heroes), "relics": _name_map(D.skills.list), "crystals": _name_map(JS.g(D.get("crystals"), "list")), "potions": _name_map(JS.g(D.get("potions"), "list")), "events": ev, "tags": tags}
	var combos := []
	var summary := {}
	var t0 := Time.get_ticks_msec()
	for ch in CHS:
		for df in ["easy", "normal", "hard"]:
			var d: Dictionary = GameDB.load_json("res://data/base_c%d_%s.json" % [ch, df])
			var runs := []
			for s in range(1, SEEDS + 1):
				var R := Bot.campaign(d, {"seed": s, "meta": {"mode": "meta", "nodes": {}}, "trace": true})
				for t in R.trace:
					if t.k == "loot": # 원작은 없는 id·amt(undefined)를 JSON에서 빼요. Godot는 null이라 같은 글자가 되게 지움
						for k in ["id", "amt"]:
							if t.get(k) == null:
								t.erase(k)
					for k in t:
						t[k] = _r2(t[k])
				runs.append({"seed": s, "cleared": R.cleared, "total": R.total, "time": JS.jround(R.time), "battleTime": JS.jround(R.battleTime), "idleTime": JS.jround(R.idleTime), "resets": R.runs.size(), "trace": R.trace})
			var names10 := {}
			var losses := {}
			for r in runs:
				for t in r.trace:
					if t.k == "battle":
						names10[int(t.s)] = t.name
						if not JS.truthy(t.win):
							losses[int(t.s)] = losses.get(int(t.s), 0) + 1
			var st := names10.keys()
			st.sort() # 원작 배열 forEach 순서(빈칸 건너뜀)
			for i in st:
				summary["챕터" + str(ch) + " " + df + " " + str(names10[i])] = {"판당패배": _r2(float(losses.get(i, 0)) / SEEDS)}
			combos.append({"chapter": ch, "diff": df, "file": "data_" + str(ch) + "_" + df + ".json"})
			BalRec.write(OUT + "/data_" + str(ch) + "_" + df + ".json", BalRec.json(runs)) # 조합마다 파일을 나눠 페이지가 고른 것만 읽어요
			print("챕터 ", ch, " ", df, " 완료 ", "%.1f초" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var rec := BalRec.save("봇_행동기록", summary, {"chapters": CHS, "seeds": SEEDS, "meta": "none", "bell": "never"})
	BalRec.write(OUT + "/data.json", BalRec.json({"at": rec.rec.at, "commit": rec.rec.commit, "seeds": SEEDS, "names": names, "combos": combos}))
	print("저장: ", OUT + "/data.json + data_챕터_난이도.json 9개 | 기록: ", rec.file)
	quit(0)
