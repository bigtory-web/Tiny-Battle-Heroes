class_name BalRec
## 밸런스 스크립트 공용(원작 밸런스/기록.js를 Godot로, 2026-12-17)
## - root(): 결과를 쓸 저장소 맨 위. 실행 인자 root=경로 로 바꿀 수 있어요(원작과 비교할 때 스크래치 폴더로)
## - args(기본값): `-- 키=값` 인자 읽기
## - save(이름, 값들, 설정) → 밸런스/기록/<이름>_<날짜_시각>_<커밋>.json, 같은 이름 바로 전 기록을 돌려줘요
## - compare_md(전, 지금, 열들) → "지난번과 비교" 표(md)
## - num(v), json(v, 들여쓰기) → JS와 같은 숫자·JSON 글자(정수는 소수점 없이)


static func args(def: Dictionary = {}) -> Dictionary:
	var a := def.duplicate()
	for s in OS.get_cmdline_user_args():
		var i: int = s.find("=")
		if i > 0:
			a[s.substr(0, i)] = s.substr(i + 1)
	return a


static func root() -> String:
	var r: String = args().get("root", "")
	if r != "":
		return r
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()


static func write(rel: String, txt: String) -> void:
	var p := root().path_join(rel)
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(txt)


## JS Number → 글자
static func num(v) -> String:
	if v is int:
		return str(v)
	if v is float:
		if is_nan(v):
			return "NaN"
		if v == floorf(v) and absf(v) < 1e21:
			return str(int(v))
		var s := var_to_str(v)   # str()은 14자리라 JS(가장 짧은 자리)와 끝자리가 달라요
		var e := s.find("e")
		if e >= 0:   # 1.5e-07 → JS 꼴 1.5e-7
			var sg := s.substr(e + 1, 1)
			return s.substr(0, e) + "e" + ("-" if sg == "-" else "+") + str(int(s.substr(e + 2 if sg in ["-", "+"] else e + 1)))
		return s
	return str(v)


## JSON.stringify(v, null, ind)와 같은 글자(ind = 들여쓰기 칸 수, 0이면 한 줄)
static func json(v, ind := 0, _pad := "") -> String:
	if v == null:
		return "null"
	if v is bool:
		return "true" if v else "false"
	if v is int or v is float:
		return "null" if (v is float and (is_nan(v) or is_inf(v))) else num(v)
	if v is String or v is StringName:
		return JSON.stringify(str(v))
	var nl := "\n" if ind > 0 else ""
	var p2 := _pad + " ".repeat(ind)
	var sep := ": " if ind > 0 else ":"
	if v is Array:
		if v.is_empty():
			return "[]"
		var a := []
		for x in v:
			a.append(p2 + json(x, ind, p2))
		return "[" + nl + (",%s" % nl).join(a) + nl + _pad + "]"
	if v is Dictionary:
		if v.is_empty():
			return "{}"
		var a := []
		for k in v:
			a.append(p2 + JSON.stringify(str(k)) + sep + json(v[k], ind, p2))
		return "{" + nl + (",%s" % nl).join(a) + nl + _pad + "}"
	return JSON.stringify(v)


static func _stamp() -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_system()) + 9 * 3600)
	return "%04d-%02d-%02d_%02d%02d" % [d.year, d.month, d.day, d.hour, d.minute]


## 커밋 표시: 규칙·데이터(godot/data, godot/scripts/core)를 고친 채면 +고침
static func _commit() -> String:
	var top := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var o := []
	if OS.execute("git", ["-C", top, "rev-parse", "--short", "HEAD"], o) != 0 or o.is_empty():
		return "?"
	var h := str(o[0]).strip_edges()
	var o2 := []
	OS.execute("git", ["-C", top, "status", "--porcelain", "godot/data", "godot/scripts/core"], o2)
	return h + ("+고침" if o2.size() and str(o2[0]).strip_edges() != "" else "")


static func list(name: String) -> Array:
	var dir := root().path_join("밸런스/기록")
	var out := []
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			if f.begins_with(name + "_") and f.ends_with(".json"):
				out.append(f)
	out.sort()
	return out


static func save(name: String, values: Dictionary, settings: Dictionary = {}) -> Dictionary:
	var dir := root().path_join("밸런스/기록")
	DirAccess.make_dir_recursive_absolute(dir)
	var L := list(name)
	var prev = null
	if L.size():
		prev = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(L[-1])))
	var rec := {"name": name, "at": _stamp(), "commit": _commit(), "settings": settings, "values": values}
	if prev is Dictionary and json(prev.values) == json(values) and json(prev.settings) == json(settings):
		return {"prev": prev, "rec": rec, "file": L[-1] + " (지난번과 같아서 새로 안 남김)"}
	var f: String = name + "_" + rec.at + "_" + str(rec.commit).replace("+", "-").replace("?", "nogit") + ".json"   # "?"는 윈도우 파일 이름에 못 써요
	var fa := FileAccess.open(dir.path_join(f), FileAccess.WRITE)
	fa.store_string(json(rec, 1))
	return {"prev": prev, "rec": rec, "file": f}


static func _r2(x: float) -> String:
	return num(JS.jround(x * 100) / 100.0)


static func compare_md(prev, rec: Dictionary, cols = null) -> String:
	if not (prev is Dictionary):
		return "\n## 지난번과 비교\n\n첫 기록이에요. 다음에 돌리면 여기에 바뀐 값이 나와요.\n"
	var md: String = "\n## 지난번과 비교\n\n지난 기록 " + str(prev.at) + " (" + str(prev.commit) + ") → 이번 " + str(rec.at) + " (" + str(rec.commit) + "). 바뀐 칸만 보여요.\n\n| 줄 | 값 | 전 | 지금 | 차이 |\n|---|---|---|---|---|\n"
	var n := 0
	for row in rec.values:
		for c in (cols if cols != null else rec.values[row].keys()):
			var a = prev.values.get(row, {}).get(c) if prev.values.get(row) is Dictionary else null
			var b = rec.values[row].get(c)
			if not (a is float or a is int) or not (b is float or b is int) or absf(float(a) - float(b)) < 1e-9:
				continue
			n += 1
			md += "| " + str(row) + " | " + str(c) + " | " + _r2(a) + " | " + _r2(b) + " | " + ("+" if b > a else "") + _r2(b - a) + ((" (" + ("+" if b > a else "") + num(JS.jround((float(b) / a - 1) * 100)) + "%)") if a != 0 else "") + " |\n"
	return md if n else md.split("| 줄 |")[0] + "바뀐 값이 없어요.\n"
