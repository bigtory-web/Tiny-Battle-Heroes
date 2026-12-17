extends SceneTree
## 밸런스용 봇 돌리기: 힘 곡선 표(Bot.power_curve, 원작 powerCurve와 같음)를 JSON으로 내요.
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/bot_run.gd -- c=1 t=easy runs=20 [out=C:/경로/파일.json]
##   c = 챕터(1~3), t = easy·normal·hard, runs = 시드 수(1~runs), 업그레이드는 안 찍음(대시보드와 같음)
## 원작처럼 영웅 둘째 궁극기(alt)는 Math.random이라 돌릴 때마다 조금 다를 수 있어요.


func _init() -> void:
	var a := {"c": "1", "t": "easy", "runs": "20", "out": ""}
	for s in OS.get_cmdline_user_args():
		var i: int = s.find("=")
		if i > 0:
			a[s.substr(0, i)] = s.substr(i + 1)
	var data: Dictionary = GameDB.load_json("res://data/base_c%s_%s.json" % [a.c, a.t])
	if data.is_empty():
		quit(1)
		return
	var t0 := Time.get_ticks_msec()
	var rows := Bot.power_curve(data, {"runs": int(a.runs), "meta": {"mode": "meta", "nodes": {}}})
	var txt := JSON.stringify({"chapter": int(a.c), "diff": a.t, "runs": int(a.runs), "rows": rows})
	print(txt)
	if a.out != "":
		var f := FileAccess.open(a.out, FileAccess.WRITE)
		if f == null:
			push_error("못 씀: %s" % a.out)
			quit(1)
			return
		f.store_string(txt)
	printerr("%d판 %.1f초" % [int(a.runs), (Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)
