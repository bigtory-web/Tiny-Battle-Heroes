extends SceneTree
## 평타 직업 궁극기 필요 에너지(hero.ultCost)를 "한 판에 몇 번"으로 맞추기
## 원작 밸런스/궁극기_횟수.js를 Godot 엔진으로(2026-12-17). 결과 글자는 원작과 같아요.
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/balance/궁극기_횟수.gd [-- seeds=120] [names=키츠,팽] [root=경로]
##   → 밸런스/궁극기_횟수.json

const THREE := ["팽", "로빈", "아이리스", "캐넌", "섀도", "레이븐"]
const JOBS := ["guardian", "warrior", "archer", "mage", "bard"]
const SLOTS := [0, 1, 3, 6, 4]

var D: Dictionary
var N := 120
var byJob := {}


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


static func iso_now() -> String:
	var u := Time.get_unix_time_from_system()
	return Time.get_datetime_string_from_unix_time(int(u)) + ".%03dZ" % int(fmod(u, 1.0) * 1000)


## 그 영웅 필요 에너지를 cost로 두고 거울전 N판, 한 판 평균 궁극기 횟수
func casts(h: Dictionary, cost: int) -> float:
	var keep = h.get("ultCost")
	var jobs := JOBS.duplicate()
	if h.job == "assassin":
		jobs[4] = "assassin"
	var idx := jobs.find(h.job)
	h.ultCost = cost
	var c := 0
	for s in range(1, N + 1):
		var r := JS.make_rng(s * 131 + 7)
		var team := []
		for i in jobs.size():
			var L: Array = byJob[jobs[i]]
			team.append({"id": h.id if i == idx else L[floori(r.next() * L.size())], "slot": SLOTS[i], "level": 1, "star": 1})
		var b := Battle.new(D, team, team.map(func(x): return x.duplicate()), {"seed": s * 7 + 3})
		for u in b.A + b.E:
			u.maxHp *= 0.6
			u.hp *= 0.6
		while b.result == null and b.t < 90:
			b.step()
		c += b.A[idx].stats.ults
	if keep == null:
		h.erase("ultCost")
	else:
		h.ultCost = keep
	return float(c) / N


func _init() -> void:
	var a := BalRec.args({"seeds": "120", "names": ""})
	N = int(a.seeds)
	var IDS = a.names.split(",") if a.names != "" else null
	D = GameDB.data()
	for h in D.heroes:
		if not h.get("mob"):
			if not byJob.has(h.job):
				byJob[h.job] = []
			byJob[h.job].append(h.id)
	var OUT := []
	for h in D.heroes:
		if JS.truthy(h.get("mob")) or not ["warrior", "archer", "assassin"].has(h.job) or (JS.truthy(h.get("ult")) and JS.truthy(h.ult.get("trig"))) or (IDS != null and not IDS.has(h.name)):
			continue
		var want := 3 if THREE.has(h.name) else 2
		var grid := []
		for c in range(100, 14, -5):
			grid.append([c, casts(h, c)])
		# 0.05 안쪽이면 더 높은(드문) 값
		var pick := func(w: float) -> Array:
			var best: Array = grid[0]
			for i in range(1, grid.size()):
				if absf(grid[i][1] - w) < absf(best[1] - w) - 0.05:
					best = grid[i]
			return best
		var p: Array = pick.call(want)
		var tier := want
		var note := ""
		if want == 3 and p[1] < 2.6:
			p = pick.call(2)
			tier = 2
			note = "3번 안 나옴 → 2번"
		var o := {"name": h.name, "job": h.job, "grade": JS.orv(h.get("grade"), 1), "want": want, "tier": tier, "cost": p[0], "casts": fixed(p[1], 2).to_float(), "at100": fixed(grid[0][1], 2).to_float(), "note": note}
		OUT.append(o)
		print(o.name, " ", o.job, " 목표 ", want, "번 → 필요 에너지 ", o.cost, " ", BalRec.num(o.casts), "번 (100일 때 ", BalRec.num(o.at100), "번) ", note)
	var OF := "밸런스/궁극기_횟수.json"
	var prev := []
	var full := BalRec.root().path_join(OF)
	if IDS != null and FileAccess.file_exists(full):
		for o in JSON.parse_string(FileAccess.get_file_as_string(full)).heroes:
			if not IDS.has(o.name):
				prev.append(o)
	BalRec.write(OF, BalRec.json({"seeds": N, "at": iso_now(), "heroes": prev + OUT}, 1))
	quit(0)
