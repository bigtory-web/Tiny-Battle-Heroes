extends Node2D
## 캠페인 화면: 고른 챕터(1~3장)·난이도의 20스테이지를 편성 → 전투 → 전리품 룰렛 → 다음 스테이지 순서로 진행해요.
## 원작 index.html의 진행 흐름(시작 모닥불, 승리 보상, 패배 체력·위로금, 상점)을 따라요.
## 조작: 영웅을 끌어서 칸·백팩 사이로 옮기고, 누르면 상세 창이 열리고, 파는 건 상세 창의 판매 버튼이에요.

const W := 720.0
const FY := 40.0        # 전장을 그리는 위치(위 HUD 아래)
const OFF := 92.0       # 원작 전장 캔버스에서 칸·캐릭터를 내린 만큼
const FOOT := 26.0
const BGUP := 58.0
const SZ := 48.0        # 캐릭터 그림 크기
const PY := 440.0       # 아래 판 시작
var SAVE_PATH := ""   # 고른 저장 칸의 판 진행 (user://slotN/campaign_save.json)
const GRADE_COL := [Color("b9c3cf"), Color("5fb0ff"), Color("c07bff"), Color("ffb347")]
const NPC := {"fairy": "ev_fairy", "merchant": "ev_trader_anim", "groll": "ev_dealer_anim", "altar": "ev_seeress_anim", "dais": "ev_sheep_anim",
	"swampShop": "ev_swampshop_anim", "crystalShop": "ev_cryshop_anim"}
const EV_PHASE := {"merchant": "merch", "groll": "groll", "altar": "altar", "swampShop": "pshop", "crystalShop": "pshop"}
var PROG_PATH := ""   # 고른 저장 칸의 챕터·훈장·영구 강화 (user://slotN/progress.json)
const SET_PATH := "user://settings.json"   # 소리 설정은 칸과 상관없이 하나
const SLOTS := 3
var slot_info: Array = []
var slot_del := 0   # 지울지 묻고 있는 칸 (0 = 없음)
const DIFFS := ["easy", "normal", "hard"]
const EQ_STAT := {"atk": "공격력", "hp": "체력", "def": "방어", "spd": "공격 속도"}

var D: Dictionary
var S: Dictionary = {}
var phase := "prep"     # camp · prep · battle · roul · shop · over · clear · groll · merch · altar · evloot · merc
var st: Dictionary = {} # 지금 스테이지 적 팀
var battle: Battle
var bspeed := 1.0
var acc := 0.0
var R: Dictionary = {}  # 룰렛
var msg := ""
var msg_t := 0.0
var btns: Array = []
var fx := FxPlayer.new()   # 이펙트·떠오르는 숫자
var log_i := 0             # 전투 기록에서 이미 그린 곳
var ts_ult := {}           # 방금 쓴 보호막 궁극기 {uid, t}
var hstop := {}            # 맞을 때 멈칫 uid -> {t, max, flash}
var knocks := {}           # 넉백 미끄러짐 uid -> {dx, t}
var brk := {}              # 보호막 방울 깨짐 uid -> 남은 초
var had_sh := {}           # 지난 프레임에 보호막이 있었는지
var pzones := []           # 바닥 효과 {k: ember/thorn, src, x, y, r, t0, dur}
var combos := {}           # 연타 묶음 "a>b" -> {n, sum, t, pops, base, tok}
var wsil := {}             # 흰 실루엣 그림 모음
var sfx := SfxPlayer.new()  # 효과음
var last_gold := -1         # 골드가 늘었는지 줄었는지 보고 소리를 내요
var last_lv := -1
var drag = null         # { uid, from, pos }
var sel_uid := 0
var eq_sel := -1        # 장비 가방에서 고른 칸
var tex := {}
var font: Font
var bg: Texture2D
var last_result: Dictionary = {}
var rf := func() -> float: return randf()
var CHI: Dictionary = {}   # 챕터 정보(data/chapters.json)
var pick_c := 1
var pick_d := "easy"
var ch_why := ""
var base_cache := {}
var meta_tab := 0
var meta_back := "chsel"
const GAME_SIZE := Vector2i(880, 496)   # 판 화면: 왼쪽 백팩 + 전장 720 + 오른쪽 버튼 줄
const GAME_POS := Vector2(80, 14)       # 전장 좌표계(0, FY)가 놓이는 자리
var dps_on := true
var dex_open := false
var dex_tab := 0
var dex_sel := ""
var face_cache := {}
var pv_key := 0
var pv_units: Array = []   # 편성 그대로 만든 전투의 [아군, 적] 유닛 (위 막대·상세 창용)


func _ready() -> void:
	add_child(sfx)
	_migrate_old()
	var cfg = GameDB.load_json(SET_PATH) if FileAccess.file_exists(SET_PATH) else null
	sfx.mute = JS.truthy(cfg.get("mute", true)) if cfg is Dictionary else true   # 기본은 소리 끔
	AudioServer.set_bus_mute(0, sfx.mute)
	font = load("res://fonts/Galmuri11.woff2") if ResourceLoader.exists("res://fonts/Galmuri11.woff2") else ThemeDB.fallback_font
	CHI = GameDB.load_json("res://data/chapters.json")
	_to_slots()


# ───── 데이터·저장 ─────
func _data() -> Dictionary:
	var c := int(S.get("ch", 1))
	var t := str(S.get("diff", "easy"))
	var k := "%d_%s" % [c, t]
	if not base_cache.has(k):
		base_cache[k] = GameDB.load_json("res://data/base_c%s.json" % k)
	var m = S.get("meta")
	var d: Dictionary = Rules.meta_data(base_cache[k], m if m is Dictionary else {})   # 판 시작 때 찍어 둔 영구 강화
	d.runSeed = S.get("runSeed", 0)
	var bp := "res://assets/bg/%s" % str(_chap(c).get("bg", "bg_field.png")).get_file()
	bg = load(bp) if ResourceLoader.exists(bp) else null
	return d


func _chap(c: int) -> Dictionary:
	for x in CHI.get("chapters", []):
		if int(x.no) == c:
			return x
	return {}


# ───── 저장 칸 ─────
func _slot_file(n: int, file: String) -> String:
	return "user://slot%d/%s" % [n, file]


## 저장 칸이 생기기 전의 저장을 칸 1로 옮겨요(칸 1이 비어 있을 때만). 예전 파일은 .old 로 남겨요.
func _migrate_old() -> void:
	var files := ["campaign_save.json", "progress.json"]
	for file in files:
		if FileAccess.file_exists(_slot_file(1, file)):
			return
	var found := files.filter(func(x): return FileAccess.file_exists("user://" + x))
	if found.is_empty():
		return
	DirAccess.make_dir_recursive_absolute("user://slot1")
	for file in found:
		if DirAccess.copy_absolute("user://" + file, _slot_file(1, file)) != OK:
			for x in found:   # 반만 옮겨지지 않게 되돌리고 다음에 다시
				DirAccess.remove_absolute(_slot_file(1, x))
			return
	var p = GameDB.load_json("user://progress.json") if found.has("progress.json") else null
	if p is Dictionary and p.has("mute") and not FileAccess.file_exists(SET_PATH):
		var cf := FileAccess.open(SET_PATH, FileAccess.WRITE)
		if cf:
			cf.store_string(JSON.stringify({"mute": JS.truthy(p.mute)}))
			cf.close()
	for file in found:
		DirAccess.rename_absolute("user://" + file, "user://" + file + ".old")


func _to_slots() -> void:
	S = {}
	D = {}
	R = {}
	st = {}
	battle = null
	drag = null
	sel_uid = 0
	eq_sel = -1
	msg_t = 0.0
	_fx_reset()
	slot_del = 0
	slot_info = []
	for n in range(1, SLOTS + 1):
		slot_info.append(_slot_read(n))
	phase = "slots"


## 칸 화면에 보여 줄 것만 읽어요. 빈 칸이면 {}
func _slot_read(n: int) -> Dictionary:
	var sp := _slot_file(n, "campaign_save.json")
	var pp := _slot_file(n, "progress.json")
	var v = GameDB.load_json(sp) if FileAccess.file_exists(sp) else null
	if not (v is Dictionary and v.get("S") is Dictionary):
		return {}
	var s: Dictionary = v.S
	var c := int(s.get("ch", 1))
	var t := str(s.get("diff", "easy"))
	var d: Dictionary = GameDB.load_json("res://data/base_c%d_%s.json" % [c, t])
	var p = GameDB.load_json(pp) if FileAccess.file_exists(pp) else null
	var ids := []
	for u in s.get("units", []):
		if ids.size() < 3:
			ids.append(u.id)
	return {"ch": c, "diff": t, "ids": ids, "life": int(s.get("life", 0)), "max": int(d.life.max),
		"stage": Rules.stage_name(d, mini(int(s.get("stage", 0)), Rules.stage_count(d) - 1)),
		"medals": int(p.get("medals", 0)) if p is Dictionary else 0}


func _slot_open(n: int) -> void:
	DirAccess.make_dir_recursive_absolute("user://slot%d" % n)
	SAVE_PATH = _slot_file(n, "campaign_save.json")
	PROG_PATH = _slot_file(n, "progress.json")
	last_gold = -1
	last_lv = -1
	meta_tab = 0
	meta_back = "chsel"
	bspeed = 1.0
	phase = "prep"
	if not _load():
		_new_run(1, "easy")


func _slot_delete(n: int) -> void:
	for file in ["campaign_save.json", "progress.json"]:
		if FileAccess.file_exists(_slot_file(n, file)):
			DirAccess.remove_absolute(_slot_file(n, file))
	DirAccess.remove_absolute("user://slot%d" % n)
	_to_slots()


func _draw_slots() -> void:
	draw_rect(Rect2(0, 0, W, 680), Color("12101a"))
	_txt(Vector2(0, 92), "저장 칸", 26, Color("ffe27a"), W, HORIZONTAL_ALIGNMENT_CENTER)
	for i in SLOTS:
		var n := i + 1
		var q: Dictionary = slot_info[i]
		var r := Rect2(20 + i * 232, 130, 216, 330)
		var pic := Rect2(r.position + Vector2(10, 42), Vector2(196, 120))
		if q.is_empty():
			draw_rect(r, Color("0c0b12"))
			draw_rect(r, Color("2a2533"), false, 2.0)
			draw_rect(pic, Color("08070c"))
			_txt(Vector2(pic.position.x, pic.position.y + 84), "+", 64, Color(1, 1, 1, 0.12), pic.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			_txt(Vector2(r.position.x, r.position.y + 28), "칸 %d" % n, 16, Color("6f6a80"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			_txt(Vector2(r.position.x, r.position.y + 224), "빈 칸", 16, Color("6f6a80"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			draw_rect(r, Color("2a2533"))
			draw_rect(r, Color("ffd34d"), false, 2.0)
			_txt(Vector2(r.position.x, r.position.y + 28), "칸 %d" % n, 16, Color("fff8e6"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			var t := _tex("res://assets/bg/%s" % str(_chap(q.ch).get("bg", "bg_field.png")).get_file())
			if t:
				var tw := float(t.get_width())
				var sh := tw * pic.size.y / pic.size.x
				draw_texture_rect_region(t, pic, Rect2(0, t.get_height() - sh, tw, sh))
			var ids: Array = q.ids
			for k in ids.size():
				_hero_sprite(ids[k], Vector2(pic.get_center().x + (k - (ids.size() - 1) / 2.0) * 58, pic.end.y - 10), false, 64)
			var lines := [
				["%d장 %s" % [q.ch, _chap(q.ch).get("name", "")], Color("fff8e6")],
				["%s  ·  스테이지 %s" % [str(q.diff).to_upper(), q.stage], Color("a3a8c6")],
				["체력 %d/%d" % [q.life, q.max], Color("ff8a8f")],
				["훈장 %d" % q.medals, Color("ffd34d")],
			]
			for k in lines.size():
				_txt(Vector2(r.position.x, r.position.y + 198 + k * 30), lines[k][0], 13, lines[k][1], r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_button(Rect2(r.position.x, r.end.y + 14, 216, 48), "시작하기" if q.is_empty() else "이어 하기", "slot%d" % n, true, "yellow")
		_button(Rect2(r.position.x + 48, r.end.y + 76, 120, 34), "지우기", "sdel%d" % n, not q.is_empty(), "red")
	if slot_del > 0:
		btns = []   # 뒤에 깔린 버튼은 안 눌리게
		draw_rect(Rect2(0, 0, W, 680), Color(0, 0, 0, 0.7))
		var b := Rect2(W / 2 - 190, 240, 380, 190)
		draw_rect(b, Color("2a2533"))
		draw_rect(b, Color("17141d"), false, 2.0)
		_txt(Vector2(b.position.x, b.position.y + 56), "칸 %d을 지울까요?" % slot_del if slot_del != 2 else "칸 2를 지울까요?", 20, Color("fff8e6"), b.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_txt(Vector2(b.position.x, b.position.y + 94), "진행, 훈장, 영구 강화가 모두 없어져요.", 13, Color("a3a8c6"), b.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_button(Rect2(b.position.x + 40, b.position.y + 124, 140, 42), "지우기", "sdelok", true, "red")
		_button(Rect2(b.position.x + 200, b.position.y + 124, 140, 42), "취소", "sdelno", true, "gray")


# ───── 챕터·난이도 해금 (원작 chOk·diffOk) ─────
func _prog() -> Dictionary:
	var v = GameDB.load_json(PROG_PATH) if FileAccess.file_exists(PROG_PATH) else null
	var m: Dictionary = v if v is Dictionary else {}
	if not (m.get("cleared") is Dictionary):
		m.cleared = {}
	if not (m.get("open") is Dictionary):
		m.open = {}
	if not (m.get("nodes") is Dictionary):
		m.nodes = {}
	m.medals = int(JS.num(m.get("medals", 0)))
	for k in m.nodes:
		m.nodes[k] = int(m.nodes[k])
	return m


func _prog_save(m: Dictionary) -> void:
	var f := FileAccess.open(PROG_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(m))


func _ch_cleared(c: int) -> bool:
	return JS.truthy(_prog().cleared.get(str(c)))


## 챕터 N은 N-1을 어느 난이도로든 한 번 깨면 열려요
func _ch_ok(c: int) -> bool:
	if c <= 1 or _ch_cleared(c - 1):
		return true
	for k in _prog().open:
		if int(str(k).split(":")[0]) >= c:
			return true
	return false


## NORMAL은 그 챕터 EASY를, HARD는 그 챕터 NORMAL을 깨면 열려요
func _diff_ok(c: int, t: String) -> bool:
	var i := DIFFS.find(t)
	if i <= 0:
		return true
	var m := _prog()
	var cl: Dictionary = m.cleared
	if JS.truthy(cl.get("%d:%s" % [c, DIFFS[i - 1]])):
		return true
	if i == 1 and _ch_cleared(c):
		var any := false
		for x in DIFFS:
			if JS.truthy(cl.get("%d:%s" % [c, x])):
				any = true
		if not any:
			return true
	for k in range(i, DIFFS.size()):
		if JS.truthy(m.open.get("%d:%s" % [c, DIFFS[k]])):
			return true
	return false


func _open_ch() -> void:
	pick_c = int(S.get("ch", 1))
	pick_d = str(S.get("diff", "easy"))
	ch_why = ""
	phase = "chsel"


func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"S": S, "phase": phase, "R": R}))


func _load() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var v = GameDB.load_json(SAVE_PATH)
	if not (v is Dictionary) or not (v.get("S") is Dictionary) or not (v.S.get("units") is Array):
		return false
	S = v.S
	_fix_types()
	D = _data()
	phase = v.get("phase", "prep")
	R = v.get("R", {}) if v.get("R") is Dictionary else {}
	if phase == "battle":
		phase = "prep"   # 전투 중에 껐으면 그 전투는 다시
	if phase == "roul" and R.is_empty():
		phase = "prep"
	if EV_PHASE.values().has(phase) and not (S.get("event") is Dictionary):
		phase = "prep"
	_refresh_stage()
	return true


## JSON에서 읽으면 정수가 소수가 돼서 다시 정수로 맞춰요
func _fix_types() -> void:
	for k in ["gold", "stage", "xp", "life", "streak", "runSeed", "best", "bell", "bellPaid"]:
		S[k] = int(S.get(k, 0))
	S.ch = int(S.get("ch", 1))
	S.diff = str(S.get("diff", "easy"))
	if S.get("crystalCells") is Array:
		S.crystalCells = S.crystalCells.map(func(x): return int(x))
	if not (S.get("potions") is Array):
		S.potions = []
	if not (S.get("drunk") is Array):
		S.drunk = []
	for x in S.drunk:
		if x.get("uid") != null:
			x.uid = int(x.uid)
	for u in S.units:
		u.uid = int(u.uid)
		u.star = int(u.star)
		if u.get("eq") is Array:
			u.eq = _eq_list(u.eq)
	S.eqBag = _eq_list(S.get("eqBag", []))
	S.shopE = _eq_list(S.get("shopE", []))
	for s in S.skills:
		s.level = int(s.level)
	var c := {}
	for k in S.cells:
		c[str(k)] = int(S.cells[k])
	S.cells = c
	var pd := {}
	for k in S.get("pads", {}):
		pd[str(k)] = str(S.pads[k])
	S.pads = pd


func _new_run(c := 1, t := "easy") -> void:
	S = {"gold": 0, "stage": 0, "units": [], "cells": {}, "skills": [], "xp": 0, "streak": 0, "stood": false, "best": 0,
		"runSeed": 1 + randi() % 99999, "shop": {"stock": [], "sold": []}, "pads": {}, "eqBag": [], "shopE": [],
		"ch": c, "diff": t, "potions": [], "drunk": [], "meta": _prog().nodes.duplicate()}
	D = _data()
	var m := _prog()
	m.open["%d:%s" % [c, t]] = true
	m.diff = t
	_prog_save(m)
	# 수정 동굴: 시작 수정 1개와 붉은·푸른 수정 칸 2곳(이 판 동안 그대로)
	var cs = Rules.crystal_start(D, rf)
	var cc = Rules.crystal_cells(D, rf)
	if cs != null:
		S.crystals = cs
	if cc != null:
		S.crystalCells = cc
	S.life = int(D.life.max)
	S.gold = int(JS.num(D.campaign.get("startGold")))
	_restock()
	_restock_equip()
	var stars := []
	var ids := Rules.roll_campfire(D, rf, 1, 0, stars)
	S.event = {"kind": "campfire", "start": true, "ids": ids, "stars": stars}
	_refresh_stage()
	_open_camp()


func _refresh_stage() -> void:
	var ev = S.get("event")
	if S.stage >= Rules.stage_count(D):
		st = {}
	elif _ev_stage():
		st = {"n": S.stage, "boss": false, "skills": [], "team": [], "event": ev}
	elif ev is Dictionary and (ev.kind == "mimic" or ev.kind == "merc"):
		st = Rules.stage_team(D, S.stage, ev, _plv(), int(S.get("bell", 0)))
	else:
		st = Rules.stage_team(D, S.stage, null, _plv(), int(S.get("bell", 0)))


## 전투 없는 이벤트 스테이지인지(모닥불은 따로 열리고, 미믹은 전투예요)
func _ev_stage() -> bool:
	var ev = S.get("event")
	return ev is Dictionary and NPC.has(ev.kind) and Rules.is_event_stage(D, ev.kind)


func _ev_kind() -> String:
	var ev = S.get("event")
	return str(ev.kind) if ev is Dictionary else ""


func _plv() -> int:
	return int(Rules.player_level(D, S.xp).level)


func _perk() -> Dictionary:
	return Rules.perk(D, _plv())


func _unit(uid):
	for u in S.units:
		if int(u.uid) == int(uid):
			return u
	return null


func _cell_of(uid: int) -> int:
	for k in S.cells:
		if int(S.cells[k]) == uid:
			return int(k)
	return -1


func _bench() -> Array:
	var out := []
	for u in S.units:
		if _cell_of(int(u.uid)) < 0:
			out.append(u)
	return out


func _field_count() -> int:
	return S.cells.size()


func _say(t: String) -> void:
	msg = t
	msg_t = 3.0


# ───── 영웅 얻기 ─────
func _free_cell(id) -> int:
	if _field_count() >= int(_perk().field):
		return -1
	var h := Rules.hero(D, id)
	var front: bool = h.get("role") == "tank" or h.get("role") == "warrior"
	var order := [0, 1, 2, 3, 4, 5, 6, 7, 8] if front else [6, 7, 8, 3, 4, 5, 0, 1, 2]
	for c in order:
		if not S.cells.has(str(c)):
			return c
	return -1


## 반환: 받았으면 true
func _recruit(id, star: int) -> bool:
	var pair := false
	for x in S.units:
		if Rules.can_merge(D, {"uid": -1, "id": id, "star": star}, x):
			pair = true
	var cell := -1 if pair else _free_cell(id)
	if not pair and cell < 0 and _bench().size() >= int(_perk().bag):
		_say("백팩이 꽉 차서 받지 못했어요")
		return false
	var r := Rules.gain_unit(D, S.units, id, star)
	var u: Dictionary = r.unit
	# 합성으로 사라진 개체가 칸에 있었으면 남은 개체가 그 칸에 서요
	var live := {}
	for x in S.units:
		live[int(x.uid)] = true
	for k in S.cells.keys():
		if not live.has(int(S.cells[k])):
			if _cell_of(int(u.uid)) < 0:
				S.cells[k] = int(u.uid)
			else:
				S.cells.erase(k)
	if int(r.merged) == 0 and cell >= 0:
		S.cells[str(cell)] = int(u.uid)
	_auto_rank()
	sfx.play("merge" if int(r.merged) > 0 else "recruit")
	_say(("%s 합성! 티어 %d" % [_hname(id), Rules.hero_grade_at(D, id, u.star)]) if int(r.merged) > 0 else ("%s 영입!" % _hname(id)))
	return true


## 티어가 오를 때 쌓인 궁극기 칸 카드: 칸 수가 큰 쪽(원작 봇과 같은 규칙)
func _auto_rank() -> void:
	for u in S.units:
		while u.get("rkPend") is Array and not u.rkPend.is_empty():
			var p: Array = u.rkPend[0]
			Rules.rank_pick(D, u, 1 if p.size() > 1 and float(p[1].n) > float(p[0].n) else 0)


func _give_bonus(b) -> void:
	if not (b is Dictionary):
		return
	if b.type == "s" and Rules.can_take(D, S.skills, b.id, int(_perk().skillSlots)):
		Rules.take_skill(D, S.skills, b.id)
		_say("덤 유물: " + _sname(b.id))
	elif b.type == "g":
		S.gold += int(b.amt)


# ───── 상점 ─────
func _my_ids() -> Array:
	var out := []
	for u in S.units:
		out.append(u.id)
	return out


func _restock() -> void:
	S.shop = {"stock": Rules.roll_shop(D, rf, _plv(), S.skills, _my_ids(), S.stage), "sold": [], "rerolls": 0}


func _buy(i: int) -> void:
	var id = S.shop.stock[i]
	if S.shop.sold.has(i):
		return
	var p := Rules.skill_buy_price(D, id, S.stage, S.skills)
	if S.gold < int(p.gold):
		_say("골드가 모자라요")
		return
	if not Rules.can_take(D, S.skills, id, int(_perk().skillSlots)):
		_say("유물 칸이 꽉 찼어요")
		return
	S.gold -= int(p.gold)
	Rules.take_skill(D, S.skills, id)
	S.shop.sold.append(i)
	_say(_sname(id) + " 구매")
	_save()


func _sell_skill(i: int) -> void:
	var s: Dictionary = S.skills[i]
	S.gold += Rules.skill_sell_price(D, s, S.stage)
	S.skills.remove_at(i)
	_say(_sname(s.id) + " 판매")
	_save()


func _sell_unit(uid: int) -> void:
	if S.units.size() <= 1:
		_say("마지막 영웅은 팔 수 없어요")
		return
	var u = _unit(uid)
	S.gold += Rules.hero_sell_price(D, u.id, int(u.star))
	var c := _cell_of(uid)
	if c >= 0:
		S.cells.erase(str(c))
	var had: bool = u.get("eq") is Array and u.eq.any(func(x): return x != null)
	Rules.equip_back(u, S.eqBag)
	S.units.erase(u)
	_say(_hname(u.id) + " 판매" + (" (장비는 가방으로)" if had else ""))
	_save()


# ───── 전투 ─────
func _start_battle() -> void:
	if S.cells.is_empty():
		_say("전장에 영웅을 올려 주세요")
		return
	var ally := []
	for k in S.cells:
		var sp := Rules.battle_spec(D, _unit(S.cells[k]), int(k), _plv())
		var pv = S.pads.get(str(k))
		if pv != null:
			if str(pv).begins_with("r:"):
				sp.race2 = str(pv).substr(2)
			else:
				sp.el2 = str(pv)
		ally.append(sp)
	var pots := []
	for dk in S.drunk:
		var cl := _cell_of(int(dk.get("uid", 0))) if dk.get("uid") != null else -1
		pots.append({"id": dk.id, "slot": cl} if cl >= 0 else {"id": dk.id})
	var o := {"seed": 1 + randi() % 1000000000, "record": true, "skills": S.skills, "enemySkills": st.skills, "potions": pots}
	if JS.g(D.campaign, "crystal") is Dictionary and S.get("crystalCells") is Array:
		o.crystal = {"cells": S.crystalCells, "ids": S.get("crystals", []).filter(func(x): return x != null), "more": st.get("crystalMore", 0)}
	battle = Battle.new(D, ally, st.team.duplicate(true), o)
	log_i = 0
	_fx_reset()
	phase = "battle"
	acc = 0.0


func _end_battle() -> void:
	var r: Dictionary = battle.finish()
	last_result = r
	sfx.play("win" if r.win else "lose")
	S.drunk = []   # 물약은 마신 그 전투에서만
	S.bell = 0     # 종은 전투가 끝나면 다시 0 (받은 종 골드는 bellPaid로 기억)
	# 쌓인 공격력(러시)은 판이 끝나도 남아요
	for x in r.units:
		if x.side == "A" and x.keep != null:
			var u = _unit(x.tuid)
			if u:
				u.keep = x.keep
	for x in r.relics:
		if x.side == "A" and x.keep != null and x.src is Dictionary:
			x.src.keep = x.keep
	var kills := 0
	for x in r.units:
		if x.side == "E" and not x.alive and not JS.truthy(x.escaped):
			kills += 1
	var xpk: int = kills * int(JS.orv(D.player.get("xpPerKill"), 1))
	var lv0 := _plv()
	S.xp += xpk
	var n: int = S.stage
	if _ev_kind() == "mimic":
		var got := []
		for k in Rules.mob_loot(st, r.units):
			got.append(_grant_key(k, true))
		S.evLoot = {"title": "미믹을 모두 잡았어요!" if r.win else "미믹 사냥이 끝났어요", "items": got}
		_next_event(false)
		_restock()
		phase = "evloot"
		if _plv() > lv0:
			_say("레벨 %d! 전장 %d칸" % [_plv(), int(_perk().field)])
		_refresh_stage()
		_save()
		return
	if r.win:
		var rew := Rules.stage_reward(D, n, _plv())
		S.gold += rew
		S.streak = 0
		if st.boss and JS.truthy(D.life.get("recoverOnBoss")) and S.life < int(D.life.max):
			S.life = int(D.life.max)
			_say("보스를 깼어요! 체력이 모두 찼어요")
		if n >= Rules.stage_count(D) - 1:
			S.stage += 1
			phase = "clear"
			_pay_medals()
			_save()
			return
		if _ev_kind() == "merc":
			var ev: Dictionary = S.event
			S.evOffer = {"id": ev.id, "star": int(ev.star), "price": int(ev.price)}
		var keys := Rules.loot_pool(D, st, rf, _plv())
		var bonus := {}
		for u in st.team:
			if u.get("bonus") != null and not bonus.has(u.id):
				bonus[u.id] = u.bonus
		_open_roul(keys, Rules.loot_pick(D, keys, _plv(), rf, n), "loot", bonus, "승리! +%d G" % rew)
	else:
		var dmg := Rules.loss_damage(D, r.units)
		S.streak += 1
		var cons := Rules.loss_gold(D, n, kills, S.streak, Rules.dmg_frac(r.units))
		var xpadd := maxi(0, int(JS.num(D.player.get("xpLoseMin"))) - xpk)
		S.xp += xpadd
		S.life = maxi(0, S.life - dmg)
		if S.life <= 0 and JS.truthy(D.life.get("lastStand")) and not S.stood:
			S.life = 1
			S.stood = true
		S.gold += cons
		_say("패배: 체력 -%d, 위로금 +%d G" % [dmg, cons])
		if S.life <= 0:
			phase = "over"
			_pay_medals()
		elif JS.truthy(D.life.get("loseCampfire")):
			var stars := []
			var ids := Rules.roll_campfire(D, rf, _plv(), n, stars)
			var bn := []
			for id in ids:
				bn.append(Rules.hero_bonus(D, id, n, rf, _plv()))
			S.event = {"kind": "campfire", "lose": true, "ids": ids, "stars": stars, "bonus": bn}
			_open_camp()
		else:
			_next_event(false)
			phase = "prep"
	if _plv() > lv0:
		_say("레벨 %d! 전장 %d칸" % [_plv(), int(_perk().field)])
	_refresh_stage()
	_save()


# ───── 룰렛 ─────
func _open_camp() -> void:
	var ev: Dictionary = S.event
	var keys := []
	var bonus := {}
	for i in ev.ids.size():
		var sv := int(JS.orv(ev.stars[i] if i < ev.stars.size() else null, 1))
		keys.append("h:" + str(ev.ids[i]) + (":%d" % sv if sv > 1 else ""))
		if ev.get("got", []).has(ev.ids[i]):
			continue
		var b = ev.get("bonus", [])[i] if i < ev.get("bonus", []).size() else null
		if b != null and not bonus.has(ev.ids[i]):
			bonus[ev.ids[i]] = b
	_open_roul(keys, Rules.loot_pick(D, keys, _plv(), rf, S.stage), "camp", bonus, "모닥불: 동료 한 명이 합류해요" if ev.get("start") else "패배 뒤 모닥불: 한 명이 합류해요")


func _open_roul(keys: Array, target: int, mode: String, bonus: Dictionary, title: String) -> void:
	var start := randi() % keys.size()
	var steps := keys.size() * 2 + posmod(target - start, keys.size())
	R = {"keys": keys, "target": target, "mode": mode, "bonus": bonus, "title": title, "idx": start, "left": steps, "t": 0.0, "done": false}
	phase = "roul"
	_save()


func _roul_tick(delta: float) -> void:
	if R.done:
		return
	R.t += delta
	var wait := 0.05 + 0.25 / maxf(1.0, float(R.left))
	if R.left <= 3:
		wait = 0.25 + 0.1 * (3 - R.left)
	R.w = wait
	if R.t >= wait:
		R.t = 0.0
		R.idx = (int(R.idx) + 1) % R.keys.size()
		R.left = int(R.left) - 1
		sfx.play("roulette", -8.0, 1.0 + 0.15 / maxf(1.0, float(R.left)))
		if R.left <= 0:
			R.done = true


func _roul_decide(take: bool) -> void:
	var key: String = R.keys[int(R.target)]
	var p := Rules.loot_parse(key)
	if take:
		if p.type == "g":
			S.gold += int(p.amt)
			_say("%d G를 받았어요" % p.amt)
		elif p.type == "s":
			if Rules.can_take(D, S.skills, p.id, int(_perk().skillSlots)):
				Rules.take_skill(D, S.skills, p.id)
				_say(_sname(p.id) + " 획득")
			else:
				_say("유물 칸이 꽉 찼거나 최고 등급이에요")
		elif p.type == "p":
			S.pads[str(int(S.event.get("cell", 0)))] = str(p.id)
			_say("%s 양탄자를 깔았어요" % _pad_name(p.id))
		elif p.type == "h":
			if _recruit(p.id, int(p.get("star", 1))):
				_give_bonus(R.bonus.get(p.id))
				if R.mode == "camp" and S.event.get("start"):
					S.event.got = S.event.get("got", []) + [p.id]
				if R.mode == "camp" and S.event.get("start") and S.event.got.size() == 1:
					var sr = Rules.start_relic(D, p.id)
					if sr != null and Rules.can_take(D, S.skills, sr, int(_perk().skillSlots)):
						Rules.take_skill(D, S.skills, sr)
	var mode: String = R.mode
	R = {}
	match mode:
		"loot":
			S.stage += 1
			S.best = maxi(S.best, S.stage)
			_restock()
			_restock_equip()
			_next_event(true)
			if S.get("evOffer") is Dictionary:
				phase = "merc"
				_refresh_stage()
				_save()
			else:
				_enter_stage()
		"camp":
			# 영구 강화 '영웅 획득': 시작 모닥불에서 여러 명
			var ev: Dictionary = S.event
			if take and ev.get("start") and ev.get("got", []).size() < int(JS.orv(JS.g(D.events.get("campfire"), "startPicks"), 1)) and ev.ids.size() > ev.get("got", []).size():
				_open_camp()
				return
			_next_event(false)
			_enter_stage()
		"groll":
			phase = "groll"
			_save()
		_:
			_finish_event()


# ───── 이벤트 ─────
## 원작 nextEvent: fresh면 새 스테이지 굴림, 아니면 전투 이벤트(용병·미믹)만
func _next_event(fresh: bool) -> void:
	S.erase("event")
	S.bell = 0
	if fresh:
		S.bellPaid = 0   # 다음 스테이지로 가면 종 골드를 다시 받을 수 있어요
	if S.stage >= Rules.stage_count(D):
		return
	var opts := {"team": _my_ids()}
	if not fresh:
		opts.battleOnly = true
	var e = Rules.roll_event(D, S.stage, rf, _plv(), opts)
	if e is Dictionary:
		S.event = e


func _enter_stage() -> void:
	phase = "prep"
	_refresh_stage()
	if _ev_stage():
		_open_event()
	_save()


func _ev_line(kind: String, which: String) -> String:
	var L = JS.g(JS.g(D.events.get("lines"), kind), which)
	return str(L[randi() % L.size()]) if L is Array and L.size() > 0 else ""


func _ev_name(kind: String) -> String:
	return str(_d(JS.g(D.events.get("info"), kind)).get("name", kind))


func _open_event() -> void:
	var ev: Dictionary = S.event
	if not ev.has("line"):
		ev.line = _ev_line(ev.kind, "enter")
	match ev.kind:
		"fairy":
			var keys := []
			for id in ev.get("ids", []):
				keys.append("s:" + str(id))
			if keys.is_empty():
				_finish_event()
				return
			_open_roul(keys, Rules.loot_pick(D, keys, _plv(), rf, S.stage), "fairy", {}, "요정이 유물 하나를 골라 줘요")
		"dais":
			if not ev.has("cell"):
				ev.cell = Rules.roll_dais_cell(D, rf, S.pads)
			var keys := []
			for k in Rules.dais_kinds(D):
				keys.append("p:" + str(k))
			var tg := maxi(0, keys.find("p:" + str(ev.tag)))
			var c := str(int(ev.cell))
			var t := "양탄자를 %s 칸에 깔아요" % _cell_name(int(ev.cell))
			if S.pads.has(c):
				t += " (지금 %s 양탄자는 바뀌어요)" % _pad_name(S.pads[c])
			_open_roul(keys, tg, "dais", {}, t)
		"merchant":
			if not ev.has("stock"):
				ev.stock = Rules.roll_merchant(D, S.stage, rf, _plv(), S.skills)
				ev.sold = []
			phase = "merch"
		"groll":
			if not ev.has("pool"):
				ev.pool = Rules.roll_groll(D, S.stage, null, _plv(), S.skills)
				ev.left = Rules.groll_spins(D, _plv())
			phase = "groll"
		"swampShop", "crystalShop":
			if not ev.has("bought"):
				ev.bought = []
			phase = "pshop"
		"altar":
			if not ev.has("used"):
				ev.used = 0
				ev.a = 0
				ev.m = 0
			phase = "altar"
		_:
			_finish_event()
			return
	_save()


func _finish_event() -> void:
	var k := _ev_kind()
	var bye := _ev_line(k, "done") if k != "" else ""
	S.erase("evOffer")
	S.erase("evLoot")
	_next_event(false)
	_restock()
	R = {}
	_enter_stage()
	if bye != "":
		_say(bye)


## 전리품 키 하나를 받고 설명을 돌려줘요(미믹 보상)
func _grant_key(key: String, any_slot := false) -> String:
	var p := Rules.loot_parse(key)
	if p.type == "g":
		S.gold += int(p.amt)
		return "%d G" % int(p.amt)
	if p.type == "s":
		if Rules.can_take(D, S.skills, p.id, 999 if any_slot else int(_perk().skillSlots)):
			Rules.take_skill(D, S.skills, p.id)
			return "유물 " + _sname(p.id)
		return "유물 %s (받지 못함)" % _sname(p.id)
	if p.type == "p":
		var c := Rules.roll_dais_cell(D, rf, S.pads)
		S.pads[str(c)] = str(p.id)
		return "%s 양탄자" % _pad_name(p.id)
	return key


func _pad_name(v) -> String:
	var sv := str(v)
	if sv.begins_with("r:"):
		return str(_d(D.get("races")).get(sv.substr(2), sv.substr(2)))
	return str(_d(D.elements.get("names")).get(sv, sv))


func _pad_col(v) -> Color:
	var C := {"fire": Color("ff6a4a"), "water": Color("5fb8ff"), "forest": Color("6ad46a"), "light": Color("ffe27a"), "dark": Color("b07bff")}
	return C.get(str(v), Color("d9c49a"))


func _cell_name(c: int) -> String:
	return "%s줄 %d번" % [["앞", "가운데", "뒤"][int(D.battle.arena.lines[c])], c % 3 + 1]


func _merch_buy(i: int) -> void:
	var ev: Dictionary = S.event
	var it: Dictionary = ev.stock[i]
	if ev.sold.has(i):
		return
	var price := int(it.price)
	if it.get("cur") == "mana":
		_say("마나 상품은 아직 옮기지 않았어요")
		return
	if S.gold < price:
		_say("골드가 모자라요")
		return
	if it.type == "s":
		if not Rules.can_take(D, S.skills, it.id, int(_perk().skillSlots)):
			_say("유물 칸이 꽉 찼어요")
			return
		Rules.take_skill(D, S.skills, it.id)
		_say(_sname(it.id) + " 구매")
	elif not _recruit(it.id, int(it.star)):
		return
	S.gold -= price
	ev.sold.append(i)
	_save()


func _groll_spin() -> void:
	var ev: Dictionary = S.event
	var cost := Rules.groll_cost(D, S.stage, _plv())
	if int(ev.left) <= 0:
		_say("오늘은 더 돌릴 수 없어요")
		return
	if S.gold < cost:
		_say("골드가 모자라요")
		return
	S.gold -= cost
	ev.left = int(ev.left) - 1
	var pool: Array = ev.pool
	_open_roul(pool, Rules.loot_pick(D, pool, _plv(), rf, S.stage), "groll", {}, "돈고블린 룰렛 (-%d G)" % cost)


func _altar_info() -> Dictionary:
	var ev: Dictionary = S.event
	var a = _unit(ev.get("a", 0))
	var m = _unit(ev.get("m", 0))
	var per := int(JS.orv(JS.g(D.get("transcend"), "perAltar"), 1))
	if int(ev.get("used", 0)) >= per:
		return {"ok": false, "why": "이 제단에서는 이미 초월했어요"}
	if a == null or m == null:
		return {"ok": false, "why": "본체와 재료를 골라 주세요"}
	if Rules.can_merge(D, a, m):
		return {"ok": false, "why": "같은 영웅은 초월 대신 합성돼요"}
	var k = Rules.can_transcend(D, a, m)
	if k == null:
		return {"ok": false, "why": "이 조합은 초월할 수 없어요"}
	return {"ok": true, "kind": k}


func _altar_do() -> void:
	var ev: Dictionary = S.event
	var info := _altar_info()
	if not info.ok:
		_say(info.why)
		return
	var m_uid := int(ev.m)
	var mid = _unit(m_uid).id
	var c := _cell_of(m_uid)
	var res = Rules.transcend(D, S.units, int(ev.a), m_uid, S.eqBag)
	if res == null:
		_say("초월할 수 없어요")
		return
	if c >= 0:
		S.cells.erase(str(c))
	if sel_uid == m_uid:
		sel_uid = 0
	ev.used = int(ev.used) + 1
	ev.m = 0
	_say("%s 초월! %s의 스킬을 더 쓴다" % [_hname(res.unit.id), _hname(mid)])
	_save()


func _hire() -> void:
	var o: Dictionary = S.evOffer
	if S.gold < int(o.price):
		_say("골드가 모자라요")
		return
	if _recruit(o.id, int(o.star)):
		S.gold -= int(o.price)
		S.erase("evOffer")
		_enter_stage()


# ───── 매 프레임 ─────
func _layout() -> void:
	var full: bool = phase in ["slots", "chsel", "meta"] or D.is_empty()
	position = Vector2.ZERO if full or _p2() else GAME_POS
	var sz := Vector2i(720, 680) if full else (Vector2i(1280, 720) if _p2() else GAME_SIZE)
	if get_window().content_scale_size != sz:
		get_window().content_scale_size = sz


func _process(delta: float) -> void:
	_layout()
	if msg_t > 0:
		msg_t -= delta
	_sfx_watch()
	if phase == "battle" and battle:
		acc += delta * bspeed
		var dt := float(battle.B.dt)
		while acc >= dt and battle.result == null:
			acc -= dt
			battle.step()
		_battle_fx()
		_fx_tick(delta * bspeed)
		fx.update(delta * bspeed)
		if battle.result != null:
			_end_battle()
	elif phase == "roul":
		_roul_tick(delta)
	if phase != "battle":
		fx.update(delta)
	queue_redraw()


# ───── 입력 ─────
func _cell_pos(c: int) -> Vector2:
	var p: Array = D.battle.arena.pos[c]
	if _p2():
		return _arena(float(p[0]), float(p[1]))
	return Vector2(float(p[0]), float(p[1]) + OFF + FOOT + FY)


func _bench_rect(i: int) -> Rect2:
	if _p2():
		return Rect2(24, roundf(129 + i * 77.25), 67, 67)
	return Rect2(-67, FY + 26 + i * 56, 52, 52)


func _hit_unit(pos: Vector2) -> Dictionary:
	for k in S.cells:
		var fp := _cell_pos(int(k))
		if (Rect2(fp.x - 38, fp.y - 74, 76, 84) if _p2() else Rect2(fp.x - 24, fp.y - 50, 48, 56)).has_point(pos):
			return {"uid": int(S.cells[k]), "from": int(k)}
	var b := _bench()
	for i in b.size():
		if _bench_rect(i).has_point(pos):
			return {"uid": int(b[i].uid), "from": -1}
	return {}


func _drop(pos: Vector2) -> void:
	var uid: int = drag.uid
	for c in D.battle.arena.pos.size():
		if _cell_pos(c).distance_to(pos) < (46 if _p2() else 30):
			var from := _cell_of(uid)
			var other = S.cells.get(str(c))
			if from < 0 and other == null and _field_count() >= int(_perk().field):
				_say("전장 칸이 %d칸이에요. 레벨이 오르면 늘어요" % int(_perk().field))
				return
			if from >= 0:
				S.cells.erase(str(from))
				if other != null:
					S.cells[str(from)] = other
			S.cells[str(c)] = uid
			_save()
			return
	if pos.x < (118 if _p2() else 0) and _cell_of(uid) >= 0:
		if _bench().size() >= int(_perk().bag):
			_say("백팩이 꽉 찼어요")
			return
		S.cells.erase(str(_cell_of(uid)))
		_save()


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = make_input_local(ev).position
		if ev.pressed:
			for b in btns:
				if b.rect.has_point(pos):
					_press(b.id)
					return
			if phase == "prep" and not dex_open:
				if _detail_open() and (_detail_screen() if _p2() else _detail_rect(true)).has_point(pos):
					return
				var h := _hit_unit(pos)
				sel_uid = 0
				if not h.is_empty():
					drag = {"uid": h.uid, "pos": pos, "start": pos}
					sel_uid = h.uid
		elif drag != null:
			if drag.start.distance_to(pos) > 6:
				_drop(pos)
			drag = null
	elif ev is InputEventMouseMotion and drag != null:
		drag.pos = make_input_local(ev).position
	elif ev is InputEventKey and ev.pressed and not ev.echo and KEYS.has(ev.keycode):
		for b in btns:
			if b.id == KEYS[ev.keycode]:
				_press(b.id)
				return
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F9 and phase == "prep" and OS.is_debug_build():
		_cheat()


## 치트(개발 실행에서만): 저장 칸을 바로 구분해 볼 수 있게 스테이지 +1, 훈장 +10
func _cheat() -> void:
	S.stage = mini(int(S.stage) + 1, Rules.stage_count(D) - 1)
	S.erase("event")
	_refresh_stage()
	_save()
	var m := _prog()
	m.medals += 10
	_prog_save(m)
	_say("치트: 스테이지 +1, 훈장 +10")


func _press(id: String) -> void:
	sfx.play("click", -6.0)
	if id.begins_with("wsel"):
		win_sel = int(id.substr(4))
		eq_sel = -1
		return
	if id in ["shop", "equip", "evopen"]:
		win_sel = 0
	if id.begins_with("xd:"):
		dex_sel = id.substr(3)
		return
	match id:
		"dps":
			dps_on = not dps_on
			return
		"dex":
			sel_uid = 0
			dex_sel = ""
			dex_open = true
			return
		"dexclose":
			dex_open = false
			return
		"dextab0", "dextab1":
			dex_tab = int(id.right(1))
			dex_sel = ""
			return
		"dclose":
			sel_uid = 0
			dex_sel = ""
			return
		"sell":
			if phase == "prep" and _unit(sel_uid):
				_sell_unit(sel_uid)
				sel_uid = 0
			return
		"punch":
			# 원펀치(시험용): 적을 모두 쓰러뜨려 보통 승리와 같은 길로 끝내요
			if phase == "prep":
				_start_battle()
			if phase == "battle" and battle:
				for e in battle.E:
					e.hp = 0.0
					e.alive = false
			return
		"mute":
			sfx.mute = not sfx.mute
			AudioServer.set_bus_mute(0, sfx.mute)
			var cf := FileAccess.open(SET_PATH, FileAccess.WRITE)
			if cf:
				cf.store_string(JSON.stringify({"mute": sfx.mute}))
		"slots":
			_save()
			_to_slots()
		"sdelok": _slot_delete(slot_del)
		"sdelno": slot_del = 0
		"fight":
			sfx.play("fight")
			_start_battle()
		"bell": _ring_bell()
		"shop": phase = "shop"
		"equip":
			eq_sel = -1
			phase = "equip"
		"eqsell": _eq_sell()
		"close": phase = "prep"
		"speed": bspeed = 1.0 if bspeed >= 4.0 else bspeed * 2.0
		"skip":
			while battle.result == null:
				battle.step()
			log_i = battle.log.size()   # 건너뛴 전투는 연출 없이
			_fx_reset()
		"take": _roul_decide(true)
		"pass": _roul_decide(false)
		"new":
			_open_ch()
		"chgo":
			var m := _prog()
			m.diff = pick_d
			_prog_save(m)
			_new_run(pick_c, pick_d)
		"chx":
			phase = "prep"
		"meta":
			meta_back = phase
			phase = "meta"
		"mclose": phase = meta_back
		"pclose": phase = "prep"
		"evopen": _open_event()
		"leave": _finish_event()
		"spin": _groll_spin()
		"tr": _altar_do()
		"hire": _hire()
		"nohire":
			S.erase("evOffer")
			_enter_stage()
		"evok":
			S.erase("evLoot")
			_enter_stage()
		"shopre": _shop_reroll()
		"roulre": _roul_reroll()
		"merchre": _merch_reroll()
		_:
			if id.begins_with("slot"):
				_slot_open(int(id.substr(4)))
			elif id.begins_with("sdel"):
				slot_del = int(id.substr(4))
			elif id.begins_with("buy"):
				_buy(int(id.substr(3)))
			elif id.begins_with("sk"):
				_sell_skill(int(id.substr(2)))
			elif id.begins_with("eb"):
				_eq_buy(int(id.substr(2)))
			elif id.begins_with("eg"):
				var i := int(id.substr(2))
				eq_sel = -1 if eq_sel == i else i
			elif id.begins_with("es"):
				var pr: PackedStringArray = id.substr(2).split("_")
				_eq_slot(int(pr[0]), int(pr[1]))
			elif id.begins_with("chc"):
				var c := int(id.substr(3))
				ch_why = ""
				if _ch_ok(c):
					pick_c = c
					if not _diff_ok(pick_c, pick_d):
						pick_d = "easy"
				else:
					ch_why = {2: "챕터 1을 깨면 챕터 2가 열려요.", 3: "챕터 2를 깨면 챕터 3이 열려요."}.get(c, "이전 챕터를 깨면 열려요.")
			elif id.begins_with("chd"):
				var t := id.substr(3)
				ch_why = ""
				if _diff_ok(pick_c, t):
					pick_d = t
				else:
					ch_why = "이 챕터의 %s 열려요." % ("NORMAL을 깨면 HARD가" if t == "hard" else "EASY를 깨면 NORMAL이")
			elif id.begins_with("mt"):
				meta_tab = int(id.substr(2))
			elif id.begins_with("mu"):
				var m := _prog()
				var st0 := {"medals": m.medals, "nodes": m.nodes}
				var nid := id.substr(2)
				if Rules.meta_buy(D, st0, nid):
					m.medals = st0.medals
					m.nodes = st0.nodes
					_prog_save(m)
					_say("%s 강화! 다음 판부터 적용돼요" % Rules.meta_node(D, nid).name)
			elif id.begins_with("pb"):
				_pshop_buy(int(id.substr(2)))
			elif id.begins_with("cs"):
				_cry_sell(int(id.substr(2)))
			elif id.begins_with("dr"):
				_drink(int(id.substr(2)))
			elif id.begins_with("mb"):
				_merch_buy(int(id.substr(2)))
			elif id.begins_with("am"):
				S.event.a = int(id.substr(2))
				if int(S.event.get("m", 0)) == int(S.event.a):
					S.event.m = 0
			elif id.begins_with("at"):
				S.event.m = int(id.substr(2))


# ───── 그리기 ─────
func _hname(id) -> String:
	return str(Rules.hero(D, id).get("name", id))


func _sname(id) -> String:
	return str(_d(GameDB.skill_by_id(D, id)).get("name", id))


func _d(v) -> Dictionary:
	return v if v is Dictionary else {}


func _tex(path: String) -> Texture2D:
	if not tex.has(path):
		tex[path] = load(path) if ResourceLoader.exists(path) else null
	return tex[path]


func _txt(p: Vector2, s: String, size := 11, col := Color.WHITE, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string_outline(font, p, s, align, w, size, 3, Color(0, 0, 0, 0.75))
	draw_string(font, p, s, align, w, size, col)


var sb_cache := {}


## 9-slice 그림 (assets/ui/btn). 여백 값은 문서/화면/godot_버튼/README.md
func _sb(n: String, l := 6, t := 6, r := 6, b := 6) -> StyleBoxTexture:
	if not sb_cache.has(n):
		var s := StyleBoxTexture.new()
		s.texture = load("res://assets/ui/btn/%s.png" % n)
		s.texture_margin_left = l
		s.texture_margin_top = t
		s.texture_margin_right = r
		s.texture_margin_bottom = b
		sb_cache[n] = s
	return sb_cache[n]


## col: yellow · green · red · blue · gray, 또는 tab_on · tab_off. icon: assets/ui/ 아래 경로(.png 빼고)
func _button(r: Rect2, label: String, id: String, on := true, col := "blue", icon := "") -> void:
	var over := on and r.has_point(get_local_mouse_position())
	var down := over and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var tab := col.begins_with("tab_")
	var tc := Color.WHITE
	var ty := r.position.y + r.size.y / 2 - 2
	if tab:
		draw_style_box(_sb(col), r)
		tc = Color("fff8e6") if col == "tab_on" else Color("a3a8c6")
		ty += 2
	else:
		var state := "normal"
		if not on:
			state = "disabled"
		elif down:
			state = "pressed"
		elif over and not DisplayServer.is_touchscreen_available():
			state = "hover"
		var p := 1 if state == "pressed" else 0
		draw_style_box(_sb("btn_%s_%s" % [col, state], 30, 8 + p, 4, 8 - p), r)
		if col == "yellow":
			tc = Color("3a2208") if on else Color("191919")
		elif not on:
			tc = Color("b3b3b3")
	if down:
		ty += 1
	var tx := r.position.x
	var tw := r.size.x
	if icon != "":
		var t := _tex("res://assets/ui/%s.png" % icon)
		if t:
			var isz := t.get_size()
			var lw := ceilf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
			tx = roundf(r.position.x + (r.size.x - isz.x - 3 - lw) / 2)
			draw_texture(t, Vector2(tx, roundf(ty - isz.y / 2)))
			tx += isz.x + 3
			tw = lw
	var bp := Vector2(tx, roundf(ty + 5))
	var al := HORIZONTAL_ALIGNMENT_CENTER
	if col == "yellow":
		draw_string(font, bp + Vector2(0, 1), label, al, tw, 13, Color("ffe9a8") if on else Color("999999"))
	elif not tab:
		var oc := Color("17141d") if on else Color("101010")
		draw_string(font, bp + Vector2(0, 2), label, al, tw, 13, oc)
		draw_string_outline(font, bp, label, al, tw, 13, 2, oc)
	draw_string(font, bp, label, al, tw, 13, tc)
	if on:
		btns.append({"rect": r, "id": id})


func _hero_sprite(id, foot: Vector2, flip: bool, size := SZ) -> void:
	var t := _tex("res://assets/heroes/%s.png" % id)
	var r := Rect2(foot.x - size / 2.0, foot.y - size + size * 0.04, size, size)
	if t:
		if flip:
			r = Rect2(r.position.x + size, r.position.y, -size, size)
		draw_texture_rect(t, r, false)
	else:
		draw_circle(foot - Vector2(0, size / 2.0), size / 3.0, Color.RED if flip else Color.CORNFLOWER_BLUE)


func _tier_tag(p: Vector2, id, star) -> void:
	var g := Rules.hero_grade_at(D, id, star)
	draw_rect(Rect2(p, Vector2(14, 12)), GRADE_COL[g - 1])
	_txt(p + Vector2(4, 10), str(g), 10)


func _draw_bg() -> void:
	draw_rect(Rect2(-position, Vector2(GAME_SIZE)), Color("17141d"))
	draw_rect(Rect2(0, FY, W, 400), Color("b8a0a6"))
	if bg:
		var k := W / bg.get_width()
		var bh := bg.get_height() * k
		var y0 := FY + 401.0 - bh - BGUP
		draw_texture_rect(bg, Rect2(Vector2(0, y0), Vector2(W, bh)), false)
		var src := Rect2(0, bg.get_height() - BGUP / k, bg.get_width(), BGUP / k)
		var yb := y0 + bh
		draw_set_transform(Vector2(0, 2.0 * yb + BGUP), 0, Vector2(1, -1))
		draw_texture_rect_region(bg, Rect2(Vector2(0, yb), Vector2(W, BGUP)), src)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func _draw() -> void:
	_layout()
	btns = []
	if phase == "slots":
		_draw_slots()
		return
	if D.is_empty():
		return
	if _p2():
		_draw_prep2()
		return
	_draw_bg()
	if phase == "battle" and battle:
		_draw_battle()
	else:
		_draw_field()
	_draw_frame()
	_draw_bars()
	if phase == "battle" and battle and dps_on:
		_draw_dps()
	_draw_hud()
	_draw_panel()
	match phase:
		"chsel":
			btns = []   # 뒤에 깔린 버튼은 안 눌리게
			_draw_chsel()
		"meta":
			btns = []
			_draw_meta()
	if phase == "prep":
		if dex_open:
			_draw_dex()
		elif _detail_open():
			_draw_detail(_detail_rect(true), _unit(sel_uid), true)
	if drag != null and drag.start.distance_to(drag.pos) > 6:
		var u = _unit(drag.uid)
		if u:
			_hero_sprite(u.id, drag.pos + Vector2(0, 24), false)
	if msg_t > 0:
		_txt(Vector2(0, FY + 342), msg, 14, Color("ffe27a"), W, HORIZONTAL_ALIGNMENT_CENTER)


const HEX := [Vector2(0, -27), Vector2(38, -13), Vector2(38, 13), Vector2(0, 27), Vector2(-38, 13), Vector2(-38, -13)]
const HEX_LINE := [Color(1, 0.5, 0.19, 0.58), Color(1, 0.91, 0.55, 0.30), Color(0.27, 0.47, 1, 0.58)]


func _hex(p: Vector2, fill: Color, line: Color, lw := 1.0) -> void:
	var pts := PackedVector2Array()
	for q in HEX:
		pts.append(p + q)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, line, lw)


func _draw_field() -> void:
	var lines: Array = D.battle.arena.lines
	var foe_on := {}
	for e in st.get("team", []):
		foe_on[int(e.slot)] = true
	var dragging: bool = drag != null and drag.start.distance_to(drag.pos) > 6
	for side in 2:
		for c in D.battle.arena.pos.size():
			var fp := _cell_pos(c)
			if side == 1:
				fp.x = W - fp.x
			var fill: Color = HEX_LINE[int(lines[c])]
			var occ: bool = S.cells.has(str(c)) if side == 0 else foe_on.has(c)
			if not occ:
				_hex(fp, Color(0.06, 0.04, 0.02, 0.36), Color(1, 0.93, 0.75, 0.28))
				fill.a *= 0.65
			_hex(fp, fill, Color(1, 0.93, 0.75, 0.5 if side == 0 else 0.35))
			if side == 0:
				if S.pads.has(str(c)):
					var pc := _pad_col(S.pads[str(c)])
					_hex(fp, Color(pc, 0.4), pc, 2.0)
					_txt(fp + Vector2(-30, 20), _pad_name(S.pads[str(c)]), 9, pc.lightened(0.3), 60, HORIZONTAL_ALIGNMENT_CENTER)
				if dragging and fp.distance_to(drag.pos) < 30:
					_hex(fp, Color(1, 0.9, 0.4, 0.22), Color("ffe27a"), 2.0)
	_draw_marks()
	var list := []
	for k in S.cells:
		var u = _unit(S.cells[k])
		if u and not (drag != null and drag.uid == int(u.uid) and drag.start.distance_to(drag.pos) > 6):
			list.append({"id": u.id, "star": u.star, "foot": _cell_pos(int(k)), "flip": false, "eq": u.get("eq")})
	for e in st.get("team", []):
		var p: Array = D.battle.arena.pos[int(e.slot)]
		list.append({"id": _eid(e), "star": e.get("star", 1), "foot": Vector2(W - float(p[0]), float(p[1]) + OFF + FOOT + FY), "flip": true, "lv": e.level, "boss": e.get("boss", false), "mob": JS.truthy(e.get("mob")), "merc": JS.truthy(e.get("merc"))})
	list.sort_custom(func(a, b): return a.foot.y < b.foot.y)
	for x in list:
		_hero_sprite(x.id, x.foot, x.flip)
		if not x.get("mob", false):
			_tier_tag(x.foot + Vector2(-24, -SZ - 4), x.id, x.star)
		if x.flip:
			_txt(x.foot + Vector2(-10, 12), ("보스 " if x.boss else "") + "Lv%d" % int(x.lv), 9, Color("ffb0a0") if x.boss else Color.WHITE)
		if x.get("eq") is Array:
			var ex := 0
			for it in x.eq:
				if it != null:
					draw_rect(Rect2(x.foot + Vector2(-14 + ex * 10, 4), Vector2(8, 8)), _eq_col(it))
					ex += 1
		if x.get("merc", false):
			var mt := _tex("res://assets/events/ev_merc.png")
			if mt:
				draw_texture_rect(mt, Rect2(x.foot + Vector2(8, -SZ - 10), Vector2(18, 18)), false)
			_txt(x.foot + Vector2(-20, 24), "용병", 9, Color("ffd54a"), 40, HORIZONTAL_ALIGNMENT_CENTER)
	if _ev_stage():
		_draw_npc()
	fx.draw(self, font)


## 미믹 색깔별 그림
func _eid(e) -> String:
	if str(e.id) == "mimic" and JS.truthy(e.get("blue")):
		return "mimicBlue"
	return str(e.id)


## 이벤트 캐릭터: HTML판처럼 적 쪽 가운데 칸에 서고 머리 위에 말풍선
func _draw_npc() -> void:
	var ev: Dictionary = S.event
	var foot := _cell_pos(3)
	foot.x = 1280 - foot.x
	foot.y += 14
	var t := _tex("res://assets/events/%s.png" % NPC.get(ev.kind, ""))
	var sz := 77.0 if ev.kind in ["dais", "altar"] else 96.0
	var flip: bool = ev.kind in ["merchant", "swampShop", "crystalShop"]
	var dst := Rect2(foot.x - sz / 2, foot.y - sz, sz, sz)
	if flip:
		dst.size.x = -sz
	if t and str(NPC.get(ev.kind, "")).ends_with("_anim"):
		var h := float(t.get_height())
		var fr := int(Time.get_ticks_msec() / 250) % 8   # 8칸을 2초에 한 바퀴
		draw_texture_rect_region(t, dst, Rect2(fr * h, 0, h, h))
	elif t:
		draw_texture_rect(t, dst, false)
	var line := str(ev.get("line", ""))
	if line != "" and phase == "prep":
		var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 38
		var r := Rect2(roundf(minf(foot.x - w / 2, 1140 - w)), roundf(foot.y - sz - 58), w, 46)
		draw_rect(r, Color("17141d"))
		draw_rect(r.grow(-4), Color("fff8e6"))
		draw_colored_polygon(PackedVector2Array([Vector2(foot.x - 10, r.end.y - 1), Vector2(foot.x + 10, r.end.y - 1), Vector2(foot.x, r.end.y + 11)]), Color("17141d"))
		_t2(Vector2(r.position.x, r.position.y + 31), line, 19, Color("3a2410"), w, HORIZONTAL_ALIGNMENT_CENTER, false)


func _draw_battle() -> void:
	_draw_marks()
	_draw_ground()
	var units: Array = battle.A + battle.E
	units.sort_custom(func(a, b): return a.y < b.y)
	for u in units:
		if not u.alive:
			continue
		var foot := Vector2(u.x, u.y + OFF + FOOT + FY)
		var kb = knocks.get(u.uid)
		if kb != null and float(kb.t) > 0:
			var kk := maxf(0.0, float(kb.t)) / 0.15
			foot.x -= float(kb.dx) * kk * kk   # 처음엔 빠르게, 끝에 살짝 느리게
		var hs = hstop.get(u.uid)
		var stop: bool = hs != null and float(hs.t) > 0
		if stop and float(hs.flash) > 0:
			var shk := 2.0 if float(hs.flash) >= 0.8 else 1.0
			foot.x += shk if randf() < 0.5 else -shk
			foot.y += 1.0 if randf() < 0.3 else 0.0
		var sid: String = str(u.id)
		if u.side == "E":
			for e in st.get("team", []):
				if int(e.slot) == u.slot:
					sid = _eid(e)
		_hero_sprite(sid, foot, u.side == "E")
		if stop and float(hs.flash) > 0:
			_hero_white(sid, foot, u.side == "E", float(hs.flash) * minf(1.0, 1.6 * float(hs.t) / float(hs.max)))
		if (u.shield > 1 and u.alive) or float(brk.get(u.uid, 0.0)) > 0:
			_draw_bubble(u, foot)
		var w := 36.0
		var top := Vector2(foot.x - w / 2.0, foot.y - SZ - 6.0)
		draw_rect(Rect2(top, Vector2(w, 4)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(top, Vector2(w * clampf(u.hp / maxf(u.maxHp, 1.0), 0, 1), 4)), Color.LIME_GREEN if u.side == "A" else Color.ORANGE_RED)
		if u.shield > 0:
			draw_rect(Rect2(top + Vector2(0, -2), Vector2(w * clampf(u.shield / maxf(u.maxHp, 1.0), 0, 1), 2)), Color.WHITE)
		draw_rect(Rect2(top + Vector2(0, 5), Vector2(w * clampf(u.energy / maxf(u.enMax, 1.0), 0, 1), 2)), Color.GOLD)
	_draw_embers()
	fx.draw(self, font)


## 전장 밖을 가리고 테두리를 둘러요
func _draw_frame() -> void:
	var o := -position
	var bgc := Color("17141d")
	draw_rect(Rect2(o, Vector2(GAME_SIZE.x, FY - o.y)), bgc)
	draw_rect(Rect2(o.x, FY, -o.x, 400), bgc)
	draw_rect(Rect2(W, FY, GAME_SIZE.x + o.x - W, 400), bgc)
	draw_rect(Rect2(o.x, FY + 400, GAME_SIZE.x, GAME_SIZE.y + o.y - FY - 400), bgc)
	draw_rect(Rect2(-5, FY - 5, W + 10, 410), Color("0c0a10"), false, 2.0)
	draw_rect(Rect2(-2.5, FY - 2.5, W + 5, 405), Color("b9a67e"), false, 3.0)


func _draw_hud() -> void:
	draw_rect(Rect2(-position, Vector2(GAME_SIZE.x, 46)), Color("1d1724"))
	var icon := func(n: String, x: float) -> void:
		var t := _tex("res://assets/ui/%s.png" % n)
		if t:
			draw_texture_rect(t, Rect2(x, -1, 22, 22), false)
	var pl := Rules.player_level(D, S.xp)
	icon.call("hud_level", -72.0)
	_txt(Vector2(-46, 15), "Lv %d" % pl.level, 13)
	draw_rect(Rect2(2, 6, 70, 9), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(2, 6, 70.0 * (1.0 if pl.max else float(pl.cur) / maxf(1, pl.need)), 9), Color("7ec8ff"))
	icon.call("hud_gold", 88.0)
	_txt(Vector2(114, 16), str(S.gold), 14, Color("ffd54a"))
	icon.call("ui_heart", 176.0)
	_txt(Vector2(202, 16), "%d/%d" % [S.life, int(D.life.max)], 14)
	icon.call("hud_team", 266.0)
	_txt(Vector2(292, 16), "%d/%d" % [_field_count(), int(_perk().field)], 14)
	var sn := Rules.stage_name(D, mini(S.stage, Rules.stage_count(D) - 1))
	var boss: bool = st.get("boss", false)
	var evn := ""
	if _ev_kind() != "" and _ev_kind() != "campfire":
		evn = "  " + _ev_name(_ev_kind())
	_txt(Vector2(340, 4), "%d장 %s" % [S.ch, str(S.diff).to_upper()], 10, Color("c9b8ff"), 206, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(340, 23), "스테이지 %s%s%s" % [sn, "  보스" if boss else "", evn], 13, Color("ffb0a0") if boss else (Color("ffe27a") if evn != "" else Color.WHITE), 206, HORIZONTAL_ALIGNMENT_CENTER)
	_button(Rect2(550, -6, 72, 32), "x%d" % int(bspeed), "speed")
	_button(Rect2(626, -6, 76, 32), "스킵", "skip", phase == "battle")
	var can: bool = phase == "battle" or (phase == "prep" and not dex_open and not S.cells.is_empty() and not _ev_stage())
	_button(Rect2(706, -6, 90, 32), "원펀치", "punch", can, "gray")


## 왼쪽 백팩 기둥, 오른쪽 버튼 줄, 전장 안 유물 줄과 주 버튼
func _draw_panel() -> void:
	var bag := _tex("res://assets/ui/hud_bag.png")
	if bag:
		draw_texture_rect(bag, Rect2(-68, FY + 2, 18, 18), false)
	var b := _bench()
	_txt(Vector2(-47, FY + 16), "%d/%d" % [b.size(), int(_perk().bag)], 11)
	for i in maxi(int(_perk().bag), b.size()):
		var r := _bench_rect(i)
		var has: bool = i < b.size() and not (drag != null and drag.uid == int(b[i].uid) and drag.start.distance_to(drag.pos) > 6)
		draw_rect(r, Color("0f0c13"))
		if has:
			_face(b[i].id, r.grow(-2))
			draw_rect(r, GRADE_COL[Rules.hero_grade_at(D, b[i].id, b[i].star) - 1], false, 2.0)
		else:
			draw_rect(r, Color(1, 1, 1, 0.16), false, 1.0)
			_txt(r.position + Vector2(0, 34), "+", 22, Color(1, 1, 1, 0.18), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var idle: bool = phase == "prep" and not dex_open
	var x := W + 8
	_button(Rect2(x, FY, 70, 36), "상점", "shop", idle)
	_button(Rect2(x, FY + 42, 70, 36), "장비", "equip", idle)
	_button(Rect2(x, FY + 84, 70, 36), "DPS", "dps", true, "blue" if dps_on else "gray")
	_button(Rect2(x, FY + 126, 70, 36), "도감", "dex", idle)
	_button(Rect2(x, FY + 280, 70, 34), "새로 시작", "new", idle, "gray")
	_button(Rect2(x, FY + 320, 70, 34), "저장 칸", "slots", idle, "gray")
	_mute_btn(Rect2(x, FY + 360, 70, 34))
	_draw_relics()
	_draw_cry_pot()
	if idle and _ev_stage():
		_button(Rect2(W / 2 - 104, FY + 352, 160, 42), "이벤트", "evopen", true, "yellow")
		_button(Rect2(W / 2 + 62, FY + 352, 42, 42), "", "leave", true, "red", "icon/ui_exit")
	elif idle:
		_draw_bell()
		_button(Rect2(W / 2 - 100, FY + 352, 200, 42), "미믹 잡기" if _ev_kind() == "mimic" else "전투 시작", "fight", not S.cells.is_empty(), "yellow")


func _relic_icon(id, r: Rect2, g: int) -> void:
	draw_rect(r, Color("17141d"))
	draw_rect(r, Color(1, 1, 1, 0.2), false, 1.0)
	var c := r.get_center()
	draw_circle(c, r.size.x * 0.46, Color("241d30"))
	var t := _tex("res://assets/ui/relic/skill_%s.png" % id)
	if t:
		draw_texture_rect(t, r.grow(-r.size.x * 0.17), false)
	else:
		_txt(Vector2(r.position.x, c.y + 4), _sname(id).left(2), 10, Color.WHITE, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	draw_arc(c, r.size.x * 0.46, 0, TAU, 32, GRADE_COL[g - 1], 2.0)


func _skill_desc(id) -> String:
	var sd := _d(GameDB.skill_by_id(D, id))
	return str(sd.get("desc", "")).replace("{a}", _num(JS.num(sd.get("amount")) * 100)).replace("{d}", _num(sd.get("dur", ""))).replace("{m}", _num(sd.get("max", "")))


func _num(v) -> String:
	if v is float or v is int:
		var x := snappedf(float(v), 0.01)
		return str(int(x)) if is_equal_approx(x, roundf(x)) else str(x)
	return str(v)


func _draw_relics() -> void:
	var mouse := get_local_mouse_position()
	var tip := -1
	for i in maxi(int(_perk().skillSlots), S.skills.size()):
		var r := Rect2(8 + i * 42, FY + 28, 38, 38)
		if i < S.skills.size():
			_relic_icon(S.skills[i].id, r, Rules.skill_grade_now(D, S.skills[i]))
			if r.has_point(mouse):
				tip = i
		else:
			draw_rect(r, Color(0.06, 0.05, 0.08, 0.6))
			draw_rect(r, Color(1, 1, 1, 0.16), false, 1.0)
			_txt(r.position + Vector2(0, 27), "+", 18, Color(1, 1, 1, 0.18), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if tip >= 0 and drag == null and not _detail_open():
		var s: Dictionary = S.skills[tip]
		var box := Rect2(8, FY + 72, 250, 84)
		draw_rect(box, Color(0.1, 0.08, 0.14, 0.96))
		draw_rect(box, GRADE_COL[Rules.skill_grade_now(D, s) - 1], false, 1.0)
		_txt(box.position + Vector2(8, 18), "%s  티어 %d" % [_sname(s.id), Rules.skill_grade_now(D, s)], 12)
		draw_multiline_string(font, box.position + Vector2(8, 38), _skill_desc(s.id), HORIZONTAL_ALIGNMENT_LEFT, 234, 10, 4, Color(0.85, 0.85, 0.85))


## 얼굴 아이콘: 그림의 머리 꼭대기를 찾아 위 3%에 두고 2.05배로 (화면규칙 공7)
func _face(id, r: Rect2) -> void:
	var t := _tex("res://assets/heroes/%s.png" % id)
	if t == null:
		return
	if not face_cache.has(id):
		var im := t.get_image()
		if im.is_compressed():
			im.decompress()
		var w := im.get_width()
		var top := 0
		var found := false
		for y in im.get_height():
			for px in range(int(w * 0.3), int(w * 0.7)):
				if im.get_pixel(px, y).a > 0.5:
					top = y
					found = true
					break
			if found:
				break
		var sz := w / 2.05
		face_cache[id] = Rect2((w - sz) / 2.0, top - sz * 0.03, sz, sz)
	draw_texture_rect_region(t, r, face_cache[id])


## 편성 그대로 전투를 하나 만들어 유닛 능력치를 읽어요 (바뀐 때만)
func _preview() -> Array:
	var key := str([S.cells, S.units, S.stage, S.skills, S.get("bell"), S.get("event"), S.pads, S.xp, S.ch, S.diff]).hash()
	if key == pv_key and not pv_units.is_empty():
		return pv_units
	pv_key = key
	var ally := []
	for k in S.cells:
		if _unit(S.cells[k]):
			ally.append(Rules.battle_spec(D, _unit(S.cells[k]), int(k), _plv()))
	var b := Battle.new(D, ally, st.get("team", []).duplicate(true), {"seed": 1, "skills": S.skills.duplicate(true), "enemySkills": st.get("skills", [])})
	pv_units = [b.A, b.E]
	return pv_units


## 전장 맨 위: 전투력 · 우리 체력 합 · 시간 · 적 체력 합 · 적 전투력
func _draw_bars() -> void:
	if not phase in ["prep", "battle", "roul", "shop", "equip"]:
		return
	var sides: Array = [battle.A, battle.E] if phase == "battle" and battle else _preview()
	draw_rect(Rect2(0, FY, W, 22), Color(0.07, 0.05, 0.1, 0.82))
	for i in 2:
		if sides[i].is_empty() and i == 1:
			continue
		var hp := 0.0
		var mx := 0.0
		var pw := 0.0
		for u in sides[i]:
			hp += maxf(0.0, u.hp) if u.alive else 0.0
			mx += u.maxHp
			if u.atk > 0:
				pw += sqrt(u.maxHp * u.atk / maxf(u.interval, 0.01))
		var bx := 68.0 if i == 0 else 394.0
		var r := Rect2(bx, FY + 4, 258, 14)
		var col := Color("4fbf58") if i == 0 else Color("d84b4b")
		draw_rect(r, Color(0, 0, 0, 0.6))
		var fw := r.size.x * clampf(hp / maxf(mx, 1.0), 0, 1)
		draw_rect(Rect2(r.position.x + (0.0 if i == 0 else r.size.x - fw), r.position.y, fw, r.size.y), col)
		draw_rect(r, Color(0, 0, 0, 0.8), false, 1.0)
		_txt(Vector2(bx, FY + 16), "%d" % int(hp), 10, Color.WHITE, 258, HORIZONTAL_ALIGNMENT_CENTER)
		_txt(Vector2(6 if i == 0 else W - 64, FY + 16), "%d" % int(pw), 11, Color("ffd54a") if i == 0 else Color("ff8a8a"), 58, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
	var t := int(battle.t) if phase == "battle" and battle else 0
	_txt(Vector2(326, FY + 16), "%02d:%02d" % [t / 60, t % 60], 12, Color.WHITE, 68, HORIZONTAL_ALIGNMENT_CENTER)


## 전투 중 영웅별 피해량
func _draw_dps() -> void:
	for i in 2:
		var units: Array = (battle.A if i == 0 else battle.E).duplicate()
		units.sort_custom(func(a, b): return float(a.stats.dealt) > float(b.stats.dealt))
		units = units.slice(0, 5)
		var top := 1.0
		for u in units:
			top = maxf(top, float(u.stats.dealt))
		var p := Vector2(8 if i == 0 else W - 198, FY + 72)
		var box := Rect2(p, Vector2(190, 22 + units.size() * 28))
		draw_rect(box, Color(0.08, 0.06, 0.11, 0.78))
		draw_rect(box, Color("5d5470"), false, 1.0)
		_txt(p + Vector2(6, 15), "우리 DPS" if i == 0 else "상대 DPS", 11, Color("c9b8ff"))
		for k in units.size():
			var u = units[k]
			var rp := p + Vector2(6, 22 + k * 28)
			var fr := Rect2(rp, Vector2(24, 24))
			draw_rect(fr, Color("17141d"))
			_face(str(u.id), fr)
			draw_rect(fr, GRADE_COL[clampi(u.grade, 1, 4) - 1] if i == 0 else Color("d84b4b"), false, 1.0)
			_txt(rp + Vector2(30, 11), "%d" % int(u.stats.dealt), 11)
			_txt(rp + Vector2(96, 11), "받음 %d" % int(u.stats.taken), 9, Color(0.75, 0.75, 0.75), 82, HORIZONTAL_ALIGNMENT_RIGHT)
			draw_rect(Rect2(rp + Vector2(30, 15), Vector2(148, 6)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(rp + Vector2(30, 15), Vector2(148.0 * float(u.stats.dealt) / top, 6)), Color("ffc23d") if i == 0 else Color("e05a5a"))


func _detail_open() -> bool:
	return phase == "prep" and sel_uid > 0 and _unit(sel_uid) != null and not (drag != null and drag.start.distance_to(drag.pos) > 6)


func _detail_rect(owned: bool) -> Rect2:
	return Rect2(W - 238, FY + 28, 230, 362 if owned else 318)


func _close_box(p: Vector2, id: String) -> void:
	var r := Rect2(p, Vector2(28, 28))
	draw_rect(r, Color("c8384a"))
	draw_rect(Rect2(p + Vector2(0, 24), Vector2(28, 4)), Color("8a1f2e"))
	draw_rect(r, Color("17141d"), false, 2.0)
	draw_line(p + Vector2(9, 8), p + Vector2(19, 18), Color.WHITE, 3.0)
	draw_line(p + Vector2(19, 8), p + Vector2(9, 18), Color.WHITE, 3.0)
	btns.append({"rect": r, "id": id})


func _chip(p: Vector2, label: String, col: Color) -> float:
	var w := ceilf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x) + 10
	draw_rect(Rect2(p, Vector2(w, 17)), Color("17141d"))
	draw_rect(Rect2(p, Vector2(w, 17)), col, false, 1.0)
	draw_string(font, p + Vector2(5, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col.lightened(0.35))
	return w + 3


func _box(r: Rect2) -> void:
	draw_rect(r, Color("241d30"))
	draw_rect(r, Color("3a3148"), false, 1.0)


## 영웅 상세 창 (화면규칙 전5). owned면 장비와 판매 버튼이 붙어요
func _draw_detail(rc: Rect2, u: Dictionary, owned: bool) -> void:
	var h := Rules.hero(D, u.id)
	var bu = null
	if owned and _cell_of(int(u.uid)) >= 0:
		for x in _preview()[0]:
			if int(x.slot) == _cell_of(int(u.uid)):
				bu = x
	if bu == null:
		bu = Battle.new(D, [Rules.battle_spec(D, u, 4, _plv())], [], {"seed": 1}).A[0]
	var g := Rules.hero_grade_at(D, u.id, u.star)
	draw_rect(rc, Color(0.11, 0.09, 0.14, 0.97))
	draw_rect(rc, Color("5d5470"), false, 2.0)
	btns.append({"rect": Rect2(rc.position, Vector2.ZERO), "id": ""})
	var p := rc.position
	var w := rc.size.x
	var fr := Rect2(p + Vector2(10, 10), Vector2(52, 52))
	draw_rect(fr, Color("17141d"))
	_face(u.id, fr.grow(-2))
	draw_rect(fr, GRADE_COL[g - 1], false, 2.0)
	var nm := _hname(u.id)
	_txt(p + Vector2(70, 26), nm, 15, Color("ffb05a"))
	var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	_txt(p + Vector2(76 + nw, 26), str(h.get("alias", "")), 10, Color(0.7, 0.7, 0.75))
	_txt(p + Vector2(w - 60, 58), "Lv %d" % int(bu.level), 11, Color("ffd54a"), 50, HORIZONTAL_ALIGNMENT_RIGHT)
	var cx := 70.0
	cx += _chip(p + Vector2(cx, 35), "티어%d" % g, GRADE_COL[g - 1])
	cx += _chip(p + Vector2(cx, 35), str(D.races.get(h.get("race"), h.get("race", ""))), Color("5fcf6a"))
	cx += _chip(p + Vector2(cx, 35), str(D.jobs.get(h.get("job"), h.get("job", ""))), Color("5fb0ff"))
	var sb := Rect2(p + Vector2(10, 70), Vector2(w - 20, 72))
	_box(sb)
	var stats := [["체력", "%d" % int(bu.maxHp)], ["공격", "%d" % int(bu.atk)], ["방어", "%d" % int(bu.def)], ["공속", "%.2f" % (1.0 / maxf(bu.interval, 0.01))], ["치명타", "%d%%" % int(round(bu.crit * 100))], ["사거리", str(D.ranges.get(h.get("range"), h.get("range", "")))]]
	for i in stats.size():
		var q := sb.position + Vector2(8 + (i % 2) * 104, 19 + (i / 2) * 21)
		_txt(q, stats[i][0], 10, Color(0.62, 0.6, 0.68))
		_txt(q + Vector2(36, 0), stats[i][1], 11, Color.WHITE, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 150.0
	if owned:
		var eb := Rect2(p + Vector2(10, y), Vector2(w - 20, 42))
		_box(eb)
		_txt(eb.position + Vector2(8, 26), "장비", 11)
		for sl in _eq_slots():
			var it = u.eq[sl] if u.get("eq") is Array and sl < u.eq.size() else null
			var keep := btns.size()
			_eq_box(Rect2(eb.position + Vector2(48 + sl * 39, 6), Vector2(36, 30)), it)
			btns.resize(keep)
		y += 50
	var kb := Rect2(p + Vector2(10, y), Vector2(w - 20, rc.size.y - y - (52 if owned else 10)))
	_box(kb)
	_txt(kb.position + Vector2(8, 20), str(h.get("ultName", "스킬")), 12, Color("ffb05a"))
	_txt(kb.position + Vector2(8, 20), str(D.elements.names.get(h.get("el"), "")), 10, Color("c9b8ff"), kb.size.x - 16, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_multiline_string(font, kb.position + Vector2(8, 42), str(_d(h.get("ult")).get("desc", "")), HORIZONTAL_ALIGNMENT_LEFT, kb.size.x - 16, 11, int((kb.size.y - 40) / 15) + 1, Color(0.86, 0.86, 0.88))
	if owned:
		_button(Rect2(p.x + 10, p.y + rc.size.y - 44, w - 20, 34), "판매 %d G" % Rules.hero_sell_price(D, u.id, int(u.star)), "sell", true, "red")
	_close_box(p + Vector2(-32, 0), "dclose")


## 도감: 영웅과 유물 전체
func _draw_dex() -> void:
	btns = []
	var rc := Rect2(8, FY + 6, W - 16, 388)
	draw_rect(rc, Color(0.09, 0.07, 0.12, 0.97))
	draw_rect(rc, Color("5d5470"), false, 2.0)
	_close_box(Vector2(W - 44, FY + 14), "dexclose")
	if dex_sel == "":
		_button(Rect2(20, FY + 14, 90, 30), "영웅", "dextab0", true, "tab_on" if dex_tab == 0 else "tab_off")
		_button(Rect2(116, FY + 14, 90, 30), "유물", "dextab1", true, "tab_on" if dex_tab == 1 else "tab_off")
	if dex_tab == 0:
		var ids: Array = D.recruit.pool
		for i in ids.size():
			var id = ids[i]
			var r := Rect2(24 + (i % 7) * 96, FY + 58 + (i / 7) * 128, 90, 118)
			_box(r)
			_hero_sprite(id, r.position + Vector2(45, 94), false, 96)
			draw_rect(r, GRADE_COL[Rules.hero_grade_at(D, id, 1) - 1], false, 1.0)
			_txt(r.position + Vector2(0, 110), _hname(id), 10, Color.WHITE, 90, HORIZONTAL_ALIGNMENT_CENTER)
			if dex_sel == "":
				btns.append({"rect": r, "id": "xd:" + str(id)})
		if dex_sel != "":
			btns = []
			draw_rect(rc, Color(0, 0, 0, 0.6))
			_draw_detail(Rect2(W / 2 - 115, FY + 36, 230, 318), {"uid": 0, "id": dex_sel, "star": 1}, false)
	else:
		var list: Array = Rules.skill_pool(D)
		for i in list.size():
			var sk = list[i]
			var id = sk.id if sk is Dictionary else sk
			var r := Rect2(24 + (i % 12) * 56, FY + 58 + (i / 12) * 62, 48, 48)
			_relic_icon(id, r, Rules.skill_grade(D, id))
			if str(id) == dex_sel:
				draw_rect(r.grow(2), Color("ffe27a"), false, 2.0)
			btns.append({"rect": r, "id": "xd:" + str(id)})
		if dex_sel != "":
			var box := Rect2(24, FY + 300, W - 48, 84)
			_box(box)
			_txt(box.position + Vector2(12, 24), "%s  티어 %d" % [_sname(dex_sel), Rules.skill_grade(D, dex_sel)], 13, Color("ffb05a"))
			draw_multiline_string(font, box.position + Vector2(12, 48), _skill_desc(dex_sel), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 24, 11, 3, Color(0.86, 0.86, 0.88))


func _mute_btn(r: Rect2) -> void:
	_button(r, "소리", "mute", true, "gray", "btn/toggle_sound_off" if sfx.mute else "btn/toggle_sound_on")


func _key_label(key: String) -> Dictionary:
	var p := Rules.loot_parse(key)
	if p.type == "h":
		return {"name": _hname(p.id), "grade": Rules.hero_grade_at(D, p.id, p.get("star", 1)), "id": p.id}
	if p.type == "s":
		return {"name": _sname(p.id), "grade": Rules.skill_grade(D, p.id)}
	if p.type == "p":
		return {"name": _pad_name(p.id), "grade": 0, "pad": p.id}
	return {"name": "%d G" % p.amt, "grade": 0}


## 룰렛 칸 하나의 그림 (큰 칸·얼굴 띠 공용). foot = 그림 아래 가운데
func _roul_icon(key: String, foot: Vector2, size: float) -> void:
	var lb := _key_label(key)
	if lb.has("id"):
		_hero_sprite(lb.id, foot, false, size)
	elif lb.has("pad"):
		_hex(foot - Vector2(0, size * 0.4), Color(_pad_col(lb.pad), 0.7), _pad_col(lb.pad).lightened(0.3))
	elif key.begins_with("g:"):
		var gt := _tex("res://assets/ui/hud_gold.png")
		if gt:
			draw_texture_rect(gt, Rect2(foot.x - size * 0.3, foot.y - size * 0.72, size * 0.6, size * 0.6), false)
	else:
		var id = Rules.loot_parse(key).id
		_relic_icon(id, Rect2(foot.x - size * 0.4, foot.y - size * 0.86, size * 0.8, size * 0.8), Rules.skill_grade(D, id))


## 작은 도트 폭죽 (화면규칙 전12): 멈춘 순간 3발, 그 뒤 2.5초에 한 발
func _fireworks(c: Vector2, age: float) -> void:
	var shots := [0.0, 0.25, 0.5]
	if age > 2.5:
		shots.append(floorf(age / 2.5) * 2.5)
	for k in shots.size():
		var a: float = age - float(shots[k])
		if a < 0 or a > 1.1:
			continue
		var at := c + Vector2([-72, 76, 4][k % 3], [-6, -18, -44][k % 3])
		if a < 0.3:
			var q := at + Vector2(0, 70.0 * (1.0 - a / 0.3))
			draw_rect(Rect2(q.round(), Vector2(3, 6)), Color("ffe14d"))
			continue
		var p := (a - 0.3) / 0.8
		var rad := 8.0 + 38.0 * (1.0 - (1.0 - p) * (1.0 - p))
		for n in 12:
			var v := Vector2.from_angle(n * TAU / 12) * rad + Vector2(0, 18 * p * p)
			var col := Color.WHITE if n % 2 else Color("ffe14d")
			col.a = 1.0 - p
			draw_rect(Rect2((at + v).round(), Vector2(3, 3)), col)


# ───── 장비 ─────
func _eq_list(a) -> Array:
	var out := []
	for it in (a if a is Array else []):
		if it is Dictionary:
			var x := {"id": str(it.id), "grade": int(it.grade)}
			if it.has("price"):
				x.price = int(it.price)
			out.append(x)
		else:
			out.append(null)
	return out


func _restock_equip() -> void:
	S.shopE = Rules.roll_shop_equip(D, rf, _plv(), S.stage)


func _eq_bag_max() -> int:
	return int(JS.orv(JS.g(D.get("equip"), "bag"), 6))


func _eq_slots() -> int:
	return int(JS.orv(JS.g(D.get("equip"), "slots"), 3))


func _eq_name(it) -> String:
	return str(_d(GameDB.equip_def(D, it.id)).get("name", it.id))


func _eq_desc(it) -> String:
	var df := _d(GameDB.equip_def(D, it.id))
	return "%s +%d%%" % [EQ_STAT.get(df.get("stat"), str(df.get("stat"))), int(round(GameDB.equip_value(D, it) * 100))]


func _eq_col(it) -> Color:
	return GRADE_COL[clampi(int(it.grade), 1, 4) - 1]


func _eq_buy(i: int) -> void:
	var it: Dictionary = S.shopE[i]
	if S.gold < int(it.price):
		_say("골드가 모자라요")
		return
	if S.eqBag.size() >= _eq_bag_max():
		_say("장비 가방이 꽉 찼어요")
		return
	S.gold -= int(it.price)
	S.eqBag.append({"id": it.id, "grade": int(it.grade)})
	S.shopE.remove_at(i)
	_say("%s 구매" % _eq_name(it))
	_save()


func _eq_sell() -> void:
	if eq_sel < 0 or eq_sel >= S.eqBag.size():
		return
	var it: Dictionary = S.eqBag[eq_sel]
	S.gold += Rules.equip_sell_price(D, it)
	S.eqBag.remove_at(eq_sel)
	eq_sel = -1
	_say("%s 판매" % _eq_name(it))
	_save()


## 영웅 칸을 누름: 고른 장비를 끼우고, 고른 게 없으면 빼서 가방으로
func _eq_slot(uid: int, slot: int) -> void:
	var u = _unit(uid)
	if u == null:
		return
	var cur = u.eq[slot] if u.get("eq") is Array and slot < u.eq.size() else null
	if eq_sel >= 0 and eq_sel < S.eqBag.size():
		var it = S.eqBag[eq_sel]
		S.eqBag.remove_at(eq_sel)
		var old = Rules.equip_put(D, u, slot, it)
		if old != null:
			S.eqBag.append(old)
		eq_sel = -1
		_say("%s에게 %s" % [_hname(u.id), _eq_name(it)])
	elif cur != null:
		if S.eqBag.size() >= _eq_bag_max():
			_say("장비 가방이 꽉 찼어요")
			return
		Rules.equip_put(D, u, slot, null)
		S.eqBag.append(cur)
		_say("%s 뺐어요" % _eq_name(cur))
	else:
		_say("먼저 가방에서 장비를 골라 주세요")
		return
	_save()


func _eq_box(r: Rect2, it, on := false) -> void:
	if on:
		draw_style_box(_sb("slot_selected"), r.grow(2))
	else:
		draw_style_box(_sb("slot_empty" if it == null else "slot_filled"), r)
	if it == null:
		return
	draw_rect(r, _eq_col(it), false, 2.0)
	_txt(Vector2(r.position.x, r.position.y + r.size.y / 2 + 5), _eq_name(it), 12 if r.size.x >= 40 else 10, Color.WHITE, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _wrap(s: String, n: int) -> Array:
	var out := []
	while s.length() > n:
		out.append(s.substr(0, n))
		s = s.substr(n)
	if s != "":
		out.append(s)
	return out


# ───── 챕터 특징: 수정 칸·늪 칸·물약 ─────
## 수정 칸(우리 쪽 붉은·푸른)과 늪 칸(적 쪽)을 바닥에 그려요
func _draw_marks() -> void:
	var cc = S.get("crystalCells")
	if cc is Array and cc.size() >= 2 and JS.g(D.campaign, "crystal") is Dictionary:
		for i in 2:
			var fp := _cell_pos(int(cc[i]))
			var col := Color("ff4a4a") if i == 0 else Color("4aa8ff")
			draw_set_transform(fp, 0, Vector2(1, 0.45))
			draw_circle(Vector2.ZERO, 30, Color(col, 0.35))
			draw_arc(Vector2.ZERO, 30, 0, TAU, 32, col, 3.0)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			if phase != "battle":
				_txt(fp + Vector2(-30, -2), "붉은 수정" if i == 0 else "푸른 수정", 9, col.lightened(0.4), 60, HORIZONTAL_ALIGNMENT_CENTER)
	var sw = st.get("swamp", [])
	if sw is Array and sw.size() > 0:
		var t := _tex("res://assets/chapter/swamp_cell.png")
		for sl in sw:
			var fp := _cell_pos(int(sl))
			fp.x = (1280.0 if _p2() else W) - fp.x
			if t:
				draw_texture_rect(t, Rect2(fp.x - 34, fp.y - 16, 68, 32), false, Color(1, 1, 1, 0.9))
			else:
				draw_set_transform(fp, 0, Vector2(1, 0.45))
				draw_circle(Vector2.ZERO, 30, Color(0.2, 0.45, 0.25, 0.6))
				draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func _cry_name(id) -> String:
	return str(_d(GameDB.crystal_by_id(D, id)).get("name", id))


## 원작 crystalText: 붉은 수정 칸은 줄고 푸른 수정 칸은 늘어요
func _cry_text(id) -> Array:
	var c := _d(GameDB.crystal_by_id(D, id))
	if c.is_empty():
		return []
	var u: bool = c.get("unit") == "칸"
	var f := func(v: float) -> String: return ("%d칸" % int(round(v))) if u else ("%d%%" % int(round(v * 100)))
	return ["붉은 수정 칸: %s %s 감소" % [c.desc, f.call(absf(float(c.minus)))], "푸른 수정 칸: %s %s 증가" % [c.desc, f.call(float(c.plus))]]


func _pot_name(id) -> String:
	return str(_d(GameDB.potion_by_id(D, id)).get("name", id))


func _pot_desc(id) -> String:
	var P := _d(GameDB.potion_by_id(D, id))
	var a := float(JS.num(P.get("amount")))
	return str(P.get("desc", "")).replace("{a}", str(int(round(a * 100))) if a < 1 else str(int(a)))


## 아래 판: 수정 슬롯과 물약(마시면 다음 전투에서만)
func _draw_cry_pot() -> void:
	var x := 0.0
	var y := FY + 408.0
	if S.get("crystals") is Array:
		var names := []
		for c in S.crystals:
			names.append(_cry_name(c) if c != null else "빈 칸")
		_txt(Vector2(x, y + 14), "수정: " + ", ".join(names), 11, Color("9fd0ff"))
	elif JS.g(D.campaign, "swamp") is Dictionary or not S.potions.is_empty() or not S.drunk.is_empty():
		_txt(Vector2(x, y + 14), "물약 %d/%d" % [S.potions.size(), int(_perk().get("potion", 2))], 11, Color("a8e08a"))
		var bx := x + 64
		for i in S.potions.size():
			_button(Rect2(bx, y, 76, 22), _pot_name(S.potions[i]).replace(" 물약", "") + " 마시기", "dr%d" % i, phase == "prep", "green")
			bx += 80
		if not S.drunk.is_empty():
			var dn := []
			for dk in S.drunk:
				dn.append(_pot_name(dk.id).replace(" 물약", ""))
			_txt(Vector2(x, y + 30), "마심(다음 전투): " + ", ".join(dn), 10, Color("ffe27a"))


func _drink(i: int) -> void:
	if i < 0 or i >= S.potions.size():
		return
	var id = S.potions[i]
	var P := _d(GameDB.potion_by_id(D, id))
	S.potions.remove_at(i)
	var dk := {"id": id}
	if P.get("target") == "rand" and not S.cells.is_empty():
		var ks: Array = S.cells.keys()
		dk.uid = int(S.cells[ks[randi() % ks.size()]])
	S.drunk.append(dk)
	_say(_pot_name(id) + "을 마셨어요. 다음 전투에서만 효과가 있어요")
	_save()


func _pshop_item(ev: Dictionary, i: int) -> Dictionary:
	var id = ev.ids[i]
	if ev.kind == "crystalShop":
		var c := _d(GameDB.crystal_by_id(D, id))
		return {"id": id, "name": c.get("name", id), "price": int(JS.num(c.get("price"))), "lines": _cry_text(id)}
	var P := _d(GameDB.potion_by_id(D, id))
	return {"id": id, "name": P.get("name", id), "price": int(JS.num(P.get("price"))), "lines": _wrap(_pot_desc(id), 15)}


func _pshop_buy(i: int) -> void:
	var ev: Dictionary = S.event
	if ev.bought.has(i):
		return
	var it := _pshop_item(ev, i)
	if S.gold < it.price:
		return
	if ev.kind == "crystalShop":
		var slot: int = S.crystals.find(null)
		if slot < 0:
			_say("수정 슬롯이 꽉 찼어요. 끼운 수정을 팔고 사요")
			return
		S.crystals[slot] = it.id
	else:
		if S.potions.size() >= int(_perk().get("potion", 2)):
			_say("물약을 더 들 수 없어요")
			return
		S.potions.append(it.id)
	S.gold -= it.price
	ev.bought.append(i)
	_say(str(it.name) + " 구입")
	_save()


func _cry_sell(slot: int) -> void:
	if not (S.get("crystals") is Array) or slot >= S.crystals.size() or S.crystals[slot] == null:
		return
	var p := Rules.crystal_sell_price(D, S.crystals[slot])
	_say("%s 판매 +%d G" % [_cry_name(S.crystals[slot]), p])
	S.crystals[slot] = null
	S.gold += p
	_save()


# ───── 챕터·난이도 선택 화면 (원작 chRender) ─────
func _draw_chsel() -> void:
	draw_rect(Rect2(0, 0, W, 680), Color(0.06, 0.05, 0.09, 0.97))
	_txt(Vector2(0, 34), "챕터 선택", 20, Color("ffe27a"), W, HORIZONTAL_ALIGNMENT_CENTER)
	var chs: Array = CHI.get("chapters", [])
	var m := _prog()
	_txt(Vector2(W - 200, 34), "훈장 %d" % m.medals, 14, Color("ffd54a"))
	_button(Rect2(W - 112, 14, 96, 28), "영구 강화", "meta", true, "blue")
	for i in chs.size() + 1:
		var r := Rect2(20 + i * 172, 52, 164, 92)
		if i >= chs.size():
			draw_rect(r, Color(1, 1, 1, 0.06))
			_txt(Vector2(r.position.x, r.position.y + 52), "???", 18, Color(1, 1, 1, 0.4), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var c: Dictionary = chs[i]
		var no := int(c.no)
		var t := _tex("res://assets/bg/%s" % str(c.bg).get_file())
		var ok := _ch_ok(no)
		if t:
			draw_texture_rect_region(t, r, Rect2(0, t.get_height() * 0.25, t.get_width(), t.get_width() * r.size.y / r.size.x), Color.WHITE if ok else Color(0.35, 0.35, 0.35))
		draw_rect(r, Color("ffe27a") if no == pick_c else Color(1, 1, 1, 0.3), false, 3.0 if no == pick_c else 1.0)
		draw_rect(Rect2(r.position + Vector2(0, 64), Vector2(r.size.x, 28)), Color(0, 0, 0, 0.55))
		_txt(r.position + Vector2(8, 84), ("%d  %s" % [no, c.name]) if ok else "%d  잠김" % no, 12)
		var mx := 0
		for d in DIFFS:
			if JS.truthy(m.cleared.get("%d:%s" % [no, d])):
				var mt := _tex("res://assets/chapter/ch_medal_%s.png" % d)
				if mt:
					draw_texture_rect(mt, Rect2(r.position + Vector2(4 + mx * 22, 4), Vector2(20, 20)), false)
				mx += 1
		btns.append({"rect": r, "id": "chc%d" % no})
	var tiers: Array = CHI.get("tiers", [])
	for i in tiers.size():
		var tr: Dictionary = tiers[i]
		var r := Rect2(20 + i * 140, 158, 132, 40)
		var ok := _diff_ok(pick_c, tr.id)
		var on: bool = tr.id == pick_d
		draw_rect(r, (Color("c4442f") if on else Color("3d6bd1")) if ok else Color(0.3, 0.3, 0.3))
		draw_rect(r, Color(1, 1, 1, 0.9 if on else 0.4), false, 2.0 if on else 1.0)
		_txt(Vector2(r.position.x, r.position.y + 26), "%s %s" % [str(tr.id).to_upper(), tr.name], 13, Color.WHITE if ok else Color(0.7, 0.7, 0.7), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		btns.append({"rect": r, "id": "chd" + str(tr.id)})
	var C := _chap(pick_c)
	var I: Dictionary = C.get("info", {})
	var y := 228.0
	_txt(Vector2(24, y), "챕터 %d %s" % [pick_c, C.get("name", "")], 16, Color("ffe27a"))
	y += 22
	if ch_why != "":
		_txt(Vector2(24, y), "잠김: " + ch_why, 13, Color("ff9a8a"))
		y += 22
	else:
		for tr in tiers:
			if tr.id == pick_d:
				_txt(Vector2(24, y), "%s: %s" % [tr.name, " · ".join(tr.get("lines", [tr.get("desc", "")]))], 12, Color(0.9, 0.9, 0.9))
				y += 20
	var story := str(I.get("story", ""))
	if story != "":
		for l in _wrap(story, 44):
			_txt(Vector2(24, y), l, 11, Color(0.75, 0.75, 0.8))
			y += 16
	y += 10
	_txt(Vector2(24, y), "특징", 14, Color("9fd0ff"))
	y += 20
	var items := []
	for f in I.get("feats", []):
		items.append({"icon": "res://assets/chapter/%s" % ("ui_swampcell.png" if f.name == "늪지대" else "ui_crycell.png"), "name": f.name, "desc": f.desc})
	for v in I.get("events", []):
		items.append({"icon": "res://assets/chapter/%s" % str(v.icon).get_file(), "name": v.name, "desc": str(v.desc) + " " + str(v.get("note", ""))})
	if items.is_empty():
		_txt(Vector2(24, y), "기본 챕터예요. 특별한 칸이나 상인이 없어요.", 12, Color(0.8, 0.8, 0.8))
		y += 18
	for x in items:
		var t := _tex(x.icon)
		if t:
			draw_texture_rect(t, Rect2(24, y - 14, 20, 20), false)
		_txt(Vector2(50, y), str(x.name), 13, Color.WHITE)
		y += 18
		for l in _wrap(str(x.desc), 44):
			_txt(Vector2(50, y), l, 11, Color(0.8, 0.8, 0.85))
			y += 15
		y += 6
	var BL: Array = I.get("bell", [])
	if not BL.is_empty():
		_txt(Vector2(24, y + 4), "분노 단계", 14, Color("ff9a8a"))
		y += 24
		for b in BL:
			var bt := _tex("res://assets/chapter/%s" % str(b.get("tierIcon", "")).get_file())
			if bt:
				draw_texture_rect(bt, Rect2(24, y - 14, 20, 20), false)
			_txt(Vector2(50, y), "%d단계 %s  %s" % [int(b.tier), str(b.name), str(b.desc)], 11, Color(0.85, 0.85, 0.9))
			y += 20
	_button(Rect2(W - 220, 610, 200, 50), "입장", "chgo", _ch_ok(pick_c) and _diff_ok(pick_c, pick_d), "yellow")
	if not S.get("units", []).is_empty() and S.stage < Rules.stage_count(D) and S.life > 0:
		_button(Rect2(20, 616, 120, 40), "닫기", "chx", true, "gray")
	_txt(Vector2(160, 642), "입장하면 지금 판은 새 판으로 바뀌어요.", 11, Color(0.7, 0.7, 0.7))


# ───── 영구 강화 · 훈장 (원작 upRender · payMedals) ─────
## 판이 끝날 때(목숨 0 또는 챕터 클리어) 한 번만 훈장을 줘요
func _pay_medals() -> void:
	if S.get("medalPaid") != null:
		return
	var m := _prog()
	var cnt := Rules.stage_count(D)
	var won: bool = S.stage >= cnt
	var n := Rules.meta_medals(D, mini(S.stage, cnt), won and not JS.truthy(m.cleared.get(str(S.ch))))
	m.medals += n
	if won:
		m.cleared[str(S.ch)] = true
		m.cleared["%d:%s" % [S.ch, S.diff]] = true
	_prog_save(m)
	S.medalPaid = n
	_save()


const META_TABS := [["기본", ["start", "bag"]], ["상점", ["shop"]], ["이벤트", ["event"]], ["영웅", ["h_"]]]
const META_COL := {"start": "9a5a24", "bag": "7a5230", "shop": "1f6e6a", "event": "8a3f58", "h_guardian": "46657f", "h_warrior": "8c3b30",
	"h_assassin": "5b3a5e", "h_archer": "5e6b2a", "h_mage": "35417f", "h_bard": "8a6a1e", "h_all": "6b5f78"}
## 고도판에 아직 없는 기능(다시 돌리기)에 쓰는 강화
const META_NOT_YET := []   # 모든 노드가 효과가 있어요(리셋은 9단계에서 옮김)


func _meta_desc(N: Dictionary, n: int) -> String:
	var u := str(N.get("unit", ""))
	var add := float(N.add)
	var fmt := func(v: float) -> String:
		return str(int(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.01))
	if N.get("hero") != null:
		return "능력 +%s%%" % fmt.call(add * n * 100) + ("" if n >= N.cost.size() else " (다음 +%s%%)" % fmt.call(add * 100))
	if N.get("gradeUp") != null:
		return "+%s%%p" % fmt.call(add * n) + ("" if n >= N.cost.size() else " (다음 +%s%%p)" % fmt.call(add))
	var base = Rules.meta_base(D, N)
	var t := "+%s%s" % [fmt.call(add * n), u] if n > 0 else ""
	if n < N.cost.size():
		t += " (다음 +%s%s)" % [fmt.call(add), u]
	if base != null:
		t += " 기존 %s%s" % [fmt.call(JS.num(base)), u]
	return t.strip_edges()


func _draw_meta() -> void:
	draw_rect(Rect2(0, 0, W, 680), Color(0.07, 0.05, 0.1, 0.98))
	var m := _prog()
	_txt(Vector2(20, 32), "영구 강화", 20, Color("ffe27a"))
	_txt(Vector2(150, 32), "훈장 %d" % m.medals, 15, Color("ffd54a"))
	_txt(Vector2(250, 32), "찍은 강화는 다음 판부터 적용돼요", 11, Color(0.75, 0.75, 0.8))
	_button(Rect2(W - 110, 12, 90, 28), "닫기", "mclose", true, "gray")
	for i in META_TABS.size():
		_button(Rect2(20 + i * 120, 50, 112, 32), META_TABS[i][0], "mt%d" % i, true, "tab_on" if i == meta_tab else "tab_off")
	var rows := []
	for L in D.meta.lines:
		var ok := false
		for pre in META_TABS[meta_tab][1]:
			if str(L.id) == pre or (pre == "h_" and str(L.id).begins_with("h_")):
				ok = true
		if ok:
			for N in L.nodes:
				rows.append({"N": N, "L": L})
	var per := 16
	for i in rows.size():
		var N: Dictionary = rows[i].N
		var L: Dictionary = rows[i].L
		var r := Rect2(20 + (i / per) * 345, 92 + (i % per) * 36, 337, 33)
		var n := mini(int(m.nodes.get(N.id, 0)), N.cost.size())
		var stt = Rules.meta_status(D, m.nodes, N.id)
		var col := Color(META_COL.get(str(L.id), "555060"))
		draw_rect(r, Color(1, 1, 1, 0.05))
		draw_rect(Rect2(r.position, Vector2(5, r.size.y)), col if stt != "locked" else Color(0.3, 0.3, 0.3))
		var nm := str(N.name)
		if str(L.id).begins_with("h_") and str(L.id) != "h_all":
			nm = nm
		var lock: bool = stt == "locked"
		_txt(r.position + Vector2(10, 14), nm + ("  %d/%d" % [n, N.cost.size()]), 11, Color(0.55, 0.55, 0.6) if lock else Color.WHITE)
		var sub := ""
		if lock:
			var need := []
			for q in N.get("req", []):
				var qn = Rules.meta_node(D, q)
				need.append(str(qn.name) if qn != null else str(q))
			sub = "먼저: " + " 또는 ".join(need)
		else:
			sub = _meta_desc(N, n)
		if META_NOT_YET.has(N.id):
			sub = "고도판에 아직 없는 기능 · " + sub
		_txt(r.position + Vector2(10, 28), sub, 9, Color(0.75, 0.75, 0.8))
		var br := Rect2(r.position.x + r.size.x - 64, r.position.y + 4, 60, 25)
		if stt == "max":
			draw_style_box(_sb("btn_gray_normal", 30, 8, 4, 8), br)
			_txt(Vector2(br.position.x, br.position.y + 15), "MAX", 12, Color("ffd34d"), br.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		elif not lock:
			var cost := int(N.cost[n])
			_button(br, "%d 훈장" % cost, "mu" + str(N.id), m.medals >= cost, "green")


# ───── 분노(종) ─────
## 종을 울릴 수 있는 판인지(이벤트 판·미믹은 없음)
func _bell_ok() -> bool:
	if not (D.get("bell") is Dictionary) or st.is_empty() or _ev_stage():
		return false
	var k := _ev_kind()
	return not (k == "mimic" or k == "mobs" or k == "oddeven" or k == "chest")


func _bell_fx_info(id: String) -> Dictionary:
	return _d(JS.g(D.bell, "fx")).get(id, {"name": id, "desc": ""})


func _ring_bell() -> void:
	if not _bell_ok():
		return
	var mx := Rules.bell_max(D, S.stage, S.get("event"))
	var n := int(S.get("bell", 0))
	sfx.play("bell" if n < mx else "deny", -2.0)
	if n >= mx:
		_say("더 울릴 수 없어요")
		return
	var paid := maxi(n, int(S.get("bellPaid", 0)))
	var gain := Rules.bell_gold(D, S.stage, paid, n + 1, _plv()) if n + 1 > paid else 0
	if gain > 0:
		S.gold += gain
		S.bellPaid = n + 1
	var old := {}
	for e in st.get("team", []):
		old[int(e.slot)] = e.id
	S.bell = n + 1
	_refresh_stage()
	if gain > 0:
		fx.play("coin", Vector2(W / 2, FY + 70), 1.0)
	for e in st.get("team", []):
		var p: Array = D.battle.arena.pos[int(e.slot)]
		var foot := Vector2(W - float(p[0]), float(p[1]) + OFF + FOOT + FY)
		if not old.has(int(e.slot)) or old[int(e.slot)] != e.id:
			fx.play("poof", foot, 1.3)
		elif int(e.get("star", 1)) > 1 and n == 2:
			fx.play("levelup", foot, 0.6)
	var fx: Array = st.get("bellFx", [])
	var nm := str(_bell_fx_info(str(fx[n])).name) if fx.size() > n else ""
	_say("분노 %d단계: %s%s" % [n + 1, nm, ("  +%d G" % gain) if gain > 0 else ""] if n > 0 else "종을 울렸어요! 이번 판은 되돌릴 수 없어요  %s%s" % [nm, ("  +%d G" % gain) if gain > 0 else ""])
	_save()


func _draw_bell() -> void:
	if not _bell_ok():
		return
	var mx := Rules.bell_max(D, S.stage, S.get("event"))
	var n := mini(int(S.get("bell", 0)), mx)
	var cols := [Color("8a7652"), Color("ffd34d"), Color("ff9a3c"), Color("ff4a4a")]
	var r := Rect2(W / 2 - 36, FY + 28, 72, 82)
	draw_rect(r, Color("3a1f28") if n >= 3 else Color(0.09, 0.08, 0.11, 0.75))
	draw_rect(r, cols[n], false, 3.0)
	var ic := str(JS.g(_chap(S.ch).info, "foeIcon")).get_file().get_basename()   # ui_foe1 → ui_foe
	ic = ic.substr(0, ic.length() - 1) + str(maxi(1, n))
	var t := _tex("res://assets/chapter/%s.png" % ic)
	if t:
		draw_texture_rect(t, Rect2(r.position.x + 16, r.position.y + 6, 40, 40), false, Color(1, 1, 1, 1.0 if n > 0 else 0.5))
	for i in mx:
		var dr := Rect2(r.position.x + 12 + i * 18, r.position.y + 52, 12, 12)
		draw_rect(dr, cols[n] if i < n else Color("17141d"))
		draw_rect(dr, Color("5d5470"), false, 1.0)
	_txt(Vector2(r.position.x, r.position.y + 78), "분노 %d단계" % n, 10, Color("f3e6c4"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	btns.append({"rect": r, "id": "bell"})
	# 받은 효과 아이콘 줄과 다음 단계 안내
	var got: Array = st.get("bellFx", [])
	var y := r.position.y + r.size.y + 4
	for i in got.size():
		var f := _bell_fx_info(str(got[i]))
		_txt(Vector2(W / 2 - 110, y + 12 + i * 14), "%d %s" % [i + 1, str(f.name)], 10, cols[i + 1], 220, HORIZONTAL_ALIGNMENT_CENTER)
	var T: Array = JS.g(D.bell, "tiers") if JS.g(D.bell, "tiers") is Array else []
	if n < mx and n < T.size():
		var nf := _bell_fx_info(str(T[n][0])) if T[n].size() == 1 else {"name": "무작위", "desc": ""}
		var paid := int(S.get("bellPaid", 0))
		var g := Rules.bell_gold(D, S.stage, n, n + 1, _plv()) if n + 1 > paid else 0
		_txt(Vector2(W / 2 - 130, y + 12 + got.size() * 14), "다음: %s%s" % [str(nf.name), ("  +%d G" % g) if g > 0 else ""], 10, Color("ffd34d"), 260, HORIZONTAL_ALIGNMENT_CENTER)


# ───── 전투 연출: 전투 기록(log)을 읽어 이펙트·숫자를 띄워요 (원작 index.html의 로그 연출) ─────
const ELC := {"fire": Color("ff7a45"), "water": Color("4fa3ff"), "forest": Color("5fcf6a"), "light": Color("ffe066"), "dark": Color("b07cff")}
const ULTMAP := {"shieldOne": ["shield", "self", 1.0], "selfShield": ["shield", "self", 1.1], "revive1": ["heal", "ally", 0.8], "reviveAll": ["heal", "ally", 1.0],
	"stone": ["poof", "foe", 1.0], "buff": ["levelup", "ally", 0.9], "selfHaste": ["levelup", "self", 0.9], "chillAll": ["frost", "foe", 1.0], "nova": ["hit", "self", 2.0],
	"healPctAll": ["heal", "ally", 0.9], "selfHeal": ["heal", "self", 1.0], "zigzag": ["slash", "self", 1.3], "bombard": ["hit", "foe", 1.3], "pierce": ["slash", "self", 1.5], "blink": ["slash", "self", 1.3]}


func _bu(uid) -> BattleUnit:
	if uid == null:
		return null
	for u in battle.A + battle.E:
		if u.uid == int(uid):
			return u
	return null


func _bfoot(u: BattleUnit) -> Vector2:
	return Vector2(u.x, u.y + OFF + FOOT + FY)


func _fx_team(name: String, side: String, sc: float) -> void:
	for u in (battle.E if side == "E" else battle.A):
		if u.alive:
			fx.play(name, _bfoot(u), sc)


func _battle_fx() -> void:
	var L: Array = battle.log
	while log_i < L.size():
		var ev: Dictionary = L[log_i]
		log_i += 1
		match str(ev.get("kind", "")):
			"hit":
				var a := _bu(ev.get("from"))
				var b := _bu(ev.get("to"))
				if a == null or b == null:
					continue
				var amt := int(JS.num(ev.get("amt")))
				var crit := JS.truthy(ev.get("crit"))
				var mag := JS.truthy(ev.get("mag"))
				var bp := _bfoot(b)
				if JS.truthy(ev.get("burn")):
					fx.pop(bp + Vector2(0, -48), str(amt), Color("ffd04a"), 13)
					continue
				var zsrc := pzones.filter(func(z): return int(z.src) == a.uid)
				if not zsrc.is_empty():   # 바닥 효과 피해: 화살·베기 없이 숫자만
					fx.pop(bp + Vector2(0, -56), str(amt), Color("ff9a3a") if zsrc[0].k == "ember" else Color("8ee06a"), 16, 0.85)
					_hit_stop(b.uid, 0.09, 0.6)
					continue
				var ck := "%d>%d" % [a.uid, b.uid]
				var cg = combos.get(ck)
				var et := float(ev.t)
				if cg == null or et - float(cg.t) > 0.01 or et < float(cg.t):
					cg = {"n": 0, "sum": 0, "t": et, "pops": [], "base": Vector2.ZERO, "tok": 0}
					combos[ck] = cg
				cg.t = et
				cg.n += 1
				var cn: int = cg.n
				var col: Color = Color("ffd02e") if crit else (ELC.get(str(a.el), Color("c99bff")) if mag else (Color.WHITE if a.side == "A" else Color("ffb3a8")))
				var txt := (str(amt) + "!") if crit else str(amt)
				var size := 22 if crit else (18 if mag else 14)
				var melee: bool = a.range == "melee"
				var auid := a.uid
				var buid := b.uid
				var land := func():
					sfx.play("crit" if crit else ("magic" if mag else "hit"), 0.0 if crit else -4.0)
					fx.play("hit", bp, 1.0 if crit else 0.7)
					_hit_stop(buid, 0.18 if crit else 0.13, 1.0)   # 맞은 쪽 멈칫+번쩍
					if melee:
						_hit_stop(auid, 0.07, 0.0)                  # 근접 공격자도 짧게 멈칫
					_combo_pop(cg, cn, amt, bp + Vector2(0, -56), txt, col, size, crit)
				if a.range == "melee":
					sfx.play("slash", -6.0)
					fx.play("slash", bp, 1.0, a.x > b.x, 1.4)
					land.call()
				else:
					sfx.play("shoot", -8.0)
					fx.shoot(_bfoot(a), bp, ELC.get(str(a.el), Color("ffd34d")), land)
			"heal":
				var hu := _bu(ev.get("to"))
				if hu and int(JS.num(ev.get("amt"))) > 0:
					sfx.play("heal", -8.0)
					fx.pop(_bfoot(hu) + Vector2(0, -60), "+%d" % int(JS.num(ev.amt)), Color("7fe08a"), 14)
			"shield":
				var su := _bu(ev.get("to"))
				if su and not ts_ult.is_empty() and ev.get("from") == ts_ult.uid and is_equal_approx(float(ev.t), float(ts_ult.t)):
					fx.play("shield", _bfoot(su), 1.2)
					sfx.play("shield", -4.0)
			"knock":
				var ku := _bu(ev.get("uid"))
				if ku:
					var kdx := float(JS.num(ev.get("dx")))
					knocks[ku.uid] = {"dx": kdx, "t": 0.15}
					sfx.play("knock", -4.0)
					var kp := _bfoot(ku) + Vector2(0, -26)
					var sx0 := kp.x - kdx
					var sg := 1.0 if kdx > 0 else -1.0
					for q in 8:
						fx.dot(Vector2(sx0, kp.y + 22), Vector2(-sg * (40 + randf() * 70), -10 - randf() * 30), 0.35, Color("b59c7a") if q % 2 else Color("d8cdb8"))
					for ln in 4:
						for q in 6:
							fx.dot(Vector2(sx0 - sg * q * 7, kp.y - 26 + ln * 13), Vector2(sg * 300, 0), 0.25 - q * 0.02, Color.WHITE if q < 2 else Color("cfe8ff"))
			"skillHit":
				var shu := _bu(ev.get("to"))
				if shu and not JS.truthy(ev.get("link")):
					var th := JS.truthy(ev.get("thorns"))
					_hit_stop(shu.uid, 0.06 if th else 0.09, 0.4 if th else 0.55)
			"emberDrop":
				sfx.play("ember", -6.0)
				pzones.append({"k": "ember", "src": int(ev.uid), "x": float(ev.ex), "y": float(ev.ey), "r": float(ev.r), "t0": float(ev.t), "dur": float(JS.num(JS.orv(ev.get("delay"), 2)))})
			"jobBlink":
				var ju := _bu(ev.get("uid"))
				if ju and ev.get("ex") != null and ju.h.get("ult") is Dictionary and str(ju.h.ult.get("kind", "")) == "ember":
					pzones.append({"k": "ember", "src": ju.uid, "x": float(ev.ex), "y": float(ev.ey), "r": float(JS.num(JS.orv(ju.h.ult.get("r"), 80))), "t0": float(ev.t), "dur": float(JS.num(JS.orv(ju.h.ult.get("delay"), 2)))})
				if ju:
					fx.play("poof", _bfoot(ju), 0.9)
			"thornZone":
				pzones.append({"k": "thorn", "src": int(ev.uid), "x": float(ev.x), "y": float(ev.y), "r": float(ev.r), "t0": float(ev.t), "dur": float(ev.dur)})
			"emberBlast":
				var bt := float(ev.t)
				pzones = pzones.filter(func(z): return not (z.k == "ember" and int(z.src) == int(ev.uid) and float(z.t0) + float(z.dur) <= bt + 0.2))
				fx.play("poof", Vector2(float(ev.x), float(ev.y) + OFF + FOOT + FY), maxf(1.0, float(ev.r) / 40.0))
				sfx.play("boom", -2.0)
			"die":
				var du := _bu(ev.get("uid"))
				if du:
					sfx.play("die", -3.0)
					fx.play("poof", _bfoot(du), 0.9)
			"dash":
				var eu := _bu(ev.get("uid"))
				if eu:
					fx.play("poof", _bfoot(eu), 1.4)
					fx.pop(_bfoot(eu) + Vector2(0, -66), "펑!", Color("d8d2c4"), 15)
			"crystalOff":
				var cu := _bu(ev.get("uid"))
				if cu:
					fx.play("poof", _bfoot(cu), 0.9)
					fx.pop(_bfoot(cu) + Vector2(0, -72), "수정 꺼짐", Color("b9b4c6"), 14, 1.1)
			"ult":
				var u := _bu(ev.get("uid"))
				if u == null:
					continue
				var uk := str(ev.get("ult", ""))
				_hit_stop(u.uid, 0.11, 0.3)
				sfx.play("ult", -3.0)
				fx.pop(_bfoot(u) + Vector2(0, -80), str(JS.g(u.h, "ult", {}).get("name", "")) if u.h.get("ult") is Dictionary else "", Color("ffe27a"), 13, 1.0)
				if uk == "teamShield":
					ts_ult = {"uid": u.uid, "t": ev.t}
				elif uk == "healAll":
					_fx_team("heal", u.side, 0.9)
				elif uk == "chain":
					fx.play("chain", _bfoot(u), 1.2, u.side == "E")
				elif ULTMAP.has(uk):
					var M: Array = ULTMAP[uk]
					if M[1] == "self":
						fx.play(M[0], _bfoot(u), M[2], u.side == "E")
					else:
						_fx_team(M[0], u.side if M[1] == "ally" else ("E" if u.side == "A" else "A"), M[2])


## 골드·레벨이 바뀌면 소리 (사고팔기·보상·레벨업 어디서 바뀌어도)
func _sfx_watch() -> void:
	if S.is_empty() or D.is_empty():
		return
	var g := int(S.get("gold", 0))
	if last_gold >= 0 and g != last_gold and phase != "battle":
		sfx.play("coin" if g > last_gold else "buy", -4.0)
	last_gold = g
	var lv := int(Rules.player_level(D, int(S.get("xp", 0))).level)
	if last_lv >= 0 and lv > last_lv:
		sfx.play("levelup")
	last_lv = lv


# ───── 전투 연출 도우미 (원작 hitStopOn·comboPop·drawBubble·drawGround) ─────
func _fx_reset() -> void:
	fx.clear()
	hstop = {}
	knocks = {}
	brk = {}
	had_sh = {}
	pzones = []
	combos = {}


func _fx_tick(el: float) -> void:
	for k in hstop:
		hstop[k].t = float(hstop[k].t) - el
	for k in knocks:
		knocks[k].t = float(knocks[k].t) - el
	for k in brk.keys():
		brk[k] = float(brk[k]) - el
	for u in battle.A + battle.E:
		var has: bool = u.shield > 1 and u.alive
		if had_sh.get(u.uid, false) and not has and u.alive:
			brk[u.uid] = 0.24   # 보호막이 깨지는 4장
			sfx.play("shield_break", -6.0)
		had_sh[u.uid] = has
		if not u.alive:
			brk[u.uid] = 0.0
	var now := float(battle.t)
	pzones = pzones.filter(func(z): return now < float(z.t0) + float(z.dur) + 0.6)


## 맞은 유닛은 dur초 동안 살짝 흔들리며 흰 실루엣으로 번쩍여요 (flash 0~1 = 세기)
func _hit_stop(uid: int, dur: float, flash: float) -> void:
	var h = hstop.get(uid)
	if h != null and float(h.t) > 0:
		h.t = maxf(float(h.t), dur)
		h.max = maxf(float(h.max), float(h.t))
		h.flash = maxf(float(h.flash), flash)
		return
	hstop[uid] = {"t": dur, "max": dur, "flash": flash}


## 연타: 두 번째부터 숫자가 아래에 생기며 앞 숫자를 위로 밀고, 끝나면 합계
func _combo_pop(cg: Dictionary, n: int, amt: int, pos: Vector2, txt: String, col: Color, size: int, crit: bool) -> void:
	cg.sum = int(cg.sum) + amt
	if n == 1:
		cg.base = pos
		cg.pops = [fx.pop(pos, txt, col, size)]
		return
	var pink := Color("ffc4ee")
	for q in cg.pops:
		q.pos.y -= size * 0.95
		if not q.get("crit", false) and q.get("combo") == null:
			q.crit = q.col == Color("ffd02e")
		q.combo = true
		if not q.crit:
			q.col = pink
		q.life = maxf(float(q.life), 0.8)
		q.max = maxf(float(q.max), float(q.life))
	var o := fx.pop(cg.base, txt, col if crit else pink, size, 1.0)
	o.combo = true
	o.crit = crit
	cg.pops.append(o)
	cg.tok = int(cg.tok) + 1
	var tok: int = cg.tok
	fx.after(0.42, func():
		if cg.tok != tok or battle == null:
			return
		var top: Vector2 = cg.pops[0].pos
		fx.pop(Vector2(cg.base.x, minf(top.y, cg.base.y) - 20), "=%d" % int(cg.sum), Color("ffd34d"), 17))


func _hero_white(id: String, foot: Vector2, flip: bool, alpha: float) -> void:
	var path := "res://assets/heroes/%s.png" % id
	if not wsil.has(path):
		var t := _tex(path)
		var wt: Texture2D = null
		if t:
			var img := t.get_image()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			for yy in img.get_height():
				for xx in img.get_width():
					var c := img.get_pixel(xx, yy)
					img.set_pixel(xx, yy, Color(1, 1, 1, c.a))
			wt = ImageTexture.create_from_image(img)
		wsil[path] = wt
	var w: Texture2D = wsil[path]
	if w == null or alpha <= 0:
		return
	var r := Rect2(foot.x - SZ / 2.0, foot.y - SZ + SZ * 0.04, SZ, SZ)
	if flip:
		r = Rect2(r.position.x + SZ, r.position.y, -SZ, SZ)
	draw_texture_rect(w, r, false, Color(1, 1, 1, alpha))


## 보호막 방울: 72x72 8장(4열x2행), 0~3 유지(왔다 갔다 150ms), 4~7 깨짐(60ms, 한 번)
func _draw_bubble(u: BattleUnit, foot: Vector2) -> void:
	var t := _tex("res://assets/fx/fx_bubble.png")
	if t == null:
		return
	var k := 1.1 * SZ / 64.0
	var b := float(brk.get(u.uid, 0.0))
	var f: int
	if b > 0:
		f = 4 + mini(3, int(floor((0.24 - b) / 0.06)))
	else:
		f = [0, 1, 2, 3, 2, 1][int(Time.get_ticks_msec() / 150) % 6]
	draw_texture_rect_region(t, Rect2(roundf(foot.x - 36 * k), roundf(foot.y + 3 - 63 * k), roundf(72 * k), roundf(72 * k)), Rect2((f % 4) * 72, (f / 4) * 72, 72, 72))


func _zone_pos(z: Dictionary) -> Vector2:
	return Vector2(float(z.x), float(z.y) + OFF + FOOT + FY)


## 바닥 효과: 가시덤불(늪)은 풀 가시, 불씨는 깜빡이는 원
func _draw_ground() -> void:
	var now := float(battle.t)
	for z in pzones:
		var age := now - float(z.t0)
		var left := float(z.dur) - age
		if left < 0:
			continue
		var c := _zone_pos(z)
		var r := float(z.r)
		if z.k == "thorn":
			var g := clampf(minf(age * 4.0, left * 3.0), 0, 1)
			for i in 18:
				var a := i * 2.399
				var d := sqrt((i + 0.5) / 18.0) * r
				var x := c.x + cos(a) * d
				var y := c.y + sin(a) * d * 0.45
				var h := (20.0 + (i % 3) * 7) * g
				var w := 7.0 if i % 2 else -7.0
				if h < 3:
					continue
				draw_rect(Rect2(x - 12, y - 4, 24, 5), Color("2f6a34"))
				draw_colored_polygon(PackedVector2Array([Vector2(x - 5, y), Vector2(x + w, y - h), Vector2(x + 5, y)]), Color("3f8a4a") if i % 3 else Color("5aaa4a"))
				draw_colored_polygon(PackedVector2Array([Vector2(x, y - h * 0.35), Vector2(x - w * 1.5, y - h * 0.6), Vector2(x, y - h * 0.55)]), Color("8ee06a"))
				if i % 5 == 0:
					draw_circle(Vector2(x + w, y - h), 4, Color("e85a6a"))
		else:
			var p := age / float(z.dur)
			var beat := int(floor(age * (4 + p * 10))) % 2
			for i in 20:
				if (i + beat) % 2:
					continue
				var a := i * 0.314
				draw_circle(Vector2(c.x + cos(a) * r, c.y + sin(a) * r * 0.45), 3.5, Color("ff8a24"))


## 불씨: 터지기 전까지 커지며 깜빡이는 불꽃
func _draw_embers() -> void:
	var now := float(battle.t)
	for z in pzones:
		if z.k != "ember" or now > float(z.t0) + float(z.dur):
			continue
		var age := now - float(z.t0)
		var p := age / float(z.dur)
		var beat := int(floor(age * (4 + p * 10))) % 2
		var s2 := 11.0 + p * 8 + beat * 3
		var c := _zone_pos(z) + Vector2(0, 14)
		draw_circle(Vector2(c.x, c.y - 4), s2, Color("d8421c"))
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - s2 * 0.8, c.y - 6), Vector2(c.x + (3 if beat else -3), c.y - s2 * 2.4), Vector2(c.x + s2 * 0.8, c.y - 6)]), Color("ff8a24"))
		draw_circle(Vector2(c.x, c.y - 4), s2 * 0.5, Color("fff4c0") if beat else Color("ffcb3c"))


# ───── 리셋(다시 돌리기) ─────
func _shop_reroll() -> void:
	var rn := int(S.shop.get("rerolls", 0))
	var rp := Rules.refresh_price(D, rn)
	if rn >= Rules.refresh_max(D) or S.gold < rp:
		return
	S.gold -= rp
	S.shop = {"stock": Rules.roll_shop(D, rf, _plv(), S.skills, _my_ids(), S.stage), "sold": [], "rerolls": rn + 1}
	_save()


## 룰렛 리셋: 몇 번 남았는지 {mx, n} (원작 rerollLeft)
func _roul_left() -> Dictionary:
	var mx := 0
	match str(R.mode):
		"dais":
			mx = Rules.dais_rerolls(D, _plv())
			return {"mx": mx, "n": maxi(0, mx - int(S.event.get("dsRr", 0)))}
		"camp":
			mx = Rules.event_rerolls(D, _plv()) if JS.truthy(D.recruit.reroll.get("campfire")) else 0
		"fairy":
			mx = Rules.event_rerolls(D, _plv(), "fairy") if JS.truthy(D.recruit.reroll.get("fairy")) else 0
		"loot":
			mx = Rules.reroll_max(D, _plv())
	return {"mx": mx, "n": maxi(0, mx - int(R.get("rr", 0)))}


func _roul_price() -> int:
	var k := int(S.event.get("dsRr", 0)) if R.mode == "dais" else int(R.get("rr", 0))
	return Rules.loot_reroll_price(D, k, S.stage)


## 아직 안 나온 후보 (원작 leftPool)
func _roul_pool() -> Array:
	var cur: String = R.keys[int(R.target)]
	var out := []
	for k in R.keys:
		if not out.has(k) and k != cur and not R.get("gone", []).has(k):
			out.append(k)
	return out


func _roul_reroll() -> void:
	if not R.get("done", false):
		return
	var L := _roul_left()
	var p := _roul_price()
	var left := _roul_pool()
	if int(L.n) <= 0 or S.gold < p or (left.is_empty() and R.mode != "dais"):
		return
	S.gold -= p
	var tgt := 0
	if R.mode == "dais":
		S.event.tag = Rules.roll_dais(D, rf, S.event.tag)
		S.event.dsRr = int(S.event.get("dsRr", 0)) + 1
		tgt = maxi(0, R.keys.find("p:" + str(S.event.tag)))
	else:
		R.rr = int(R.get("rr", 0)) + 1
		R.gone = R.get("gone", []) + [R.keys[int(R.target)]]
		tgt = R.keys.find(left[Rules.loot_pick(D, left, _plv(), rf, S.stage)])
	var keep := {"rr": R.get("rr", 0), "gone": R.get("gone", [])}
	_open_roul(R.keys, tgt, R.mode, R.bonus, R.title)
	R.merge(keep, true)


func _merch_reroll() -> void:
	var ev: Dictionary = S.event
	var kind := str(ev.kind)
	var mx := Rules.merch_rerolls(D, kind, _plv())
	var cost := Rules.merch_reroll_cost(D, kind)
	if int(ev.get("rerolls", 0)) >= mx or S.gold < cost:
		return
	S.gold -= cost
	ev.rerolls = int(ev.get("rerolls", 0)) + 1
	if kind == "swampShop":
		ev.ids = Rules.roll_potions(D, rf, _plv())
		ev.bought = []
	elif kind == "crystalShop":
		ev.ids = Rules.roll_crystals(D, rf, _plv())
		ev.bought = []
	else:
		ev.stock = Rules.roll_merchant(D, S.stage, rf, _plv(), S.skills)
		ev.sold = []
	_save()


# ───── 준비 화면: HTML판(1280x720) 그대로. 틀·버튼·배경은 HTML판에서 뽑은 그림(assets/ui/html) ─────
const KEYS := {KEY_SPACE: "fight", KEY_Q: "speed", KEY_W: "skip", KEY_E: "punch"}
const AK := Vector2(1020.0 / 720.0, 567.0 / 400.0)   # 전장 좌표 → 화면
const INK := Color("f3e6c4")
const BT := Vector2(28, -58.8)   # 예전 전장 좌표 → 화면: BT + p * BK
const BK := 1.7
var font_b: Font
var aim_key := -1
var aims: Array = []   # [{side, slot, from, foe}] 첫 공격 대상 머리 위 얼굴


func _p2() -> bool:
	return not D.is_empty() and not phase in ["slots", "chsel", "meta"]


func _arena(x: float, y: float) -> Vector2:
	return Vector2(130 + (360 + (x - 360) * 1.2) * AK.x, 109 + (184 + (y - 184) * 1.2 - 10 + OFF + FOOT) * AK.y)


func _h(n: String) -> Texture2D:
	return _tex("res://assets/ui/html/%s.png" % n)


func _t2(p: Vector2, txt: String, size: int, col := INK, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, shadow := true) -> void:
	if font_b == null:
		var ff: FontFile = load("res://fonts/Galmuri11-Bold.woff2").duplicate()
		ff.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		font_b = ff
	if shadow:
		draw_string_outline(font_b, p, txt, align, w, size, 3, Color("17141d"))
		draw_string(font_b, p + Vector2(0, 2), txt, align, w, size, Color("17141d"))
	draw_string(font_b, p, txt, align, w, size, col)


## 그림 버튼 (공6: 올리면 밝게, 누르면 아래로)
func _ib(n: String, p: Vector2, id: String, on := true) -> void:
	var t := _h(n)
	var r := Rect2(p, t.get_size())
	var over := on and r.has_point(get_local_mouse_position())
	var down := over and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var m := Color(1.12, 1.12, 1.12) if over and not down else Color.WHITE
	draw_texture(t, p + Vector2(0, 2 if down else 0), m)
	if on:
		btns.append({"rect": r, "id": id})


func _comma(v: int) -> String:
	var out := str(absi(v))
	var i := out.length() - 3
	while i > 0:
		out = out.insert(i, ",")
		i -= 3
	return out


func _hex2(p: Vector2, fill: Color, line: Color, lw := 1.0) -> void:
	var pts := PackedVector2Array()
	for q in HEX:
		pts.append(p + q * 1.2 * AK)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, line, lw)


## HTML판 drawBars: 발밑 체력 4칸 + 기력 줄
func _feet_bar(foot: Vector2, ally: bool, hp := 1.0, en := 0.0, sh := 0.0) -> void:
	var o := Vector2(roundf(foot.x - 31), roundf(foot.y + 6))
	draw_rect(Rect2(o - Vector2(3, 3), Vector2(68, 17)), Color("17141d"))
	draw_rect(Rect2(o, Vector2(62, 6)), Color("3a2c34"))
	var w := roundf(62 * clampf(hp, 0, 1))
	var low := ally and hp < 0.3
	draw_rect(Rect2(o, Vector2(w, 6)), Color("e8a23a") if low else (Color("5fc85a") if ally else Color("d8443e")))
	draw_rect(Rect2(o, Vector2(w, 3)), Color("ffd27a") if low else (Color("b6f59a") if ally else Color("ff8f7a")))
	if sh > 0:
		draw_rect(Rect2(o, Vector2(roundf(62 * clampf(sh, 0, 1)), 2)), Color.WHITE)
	for k in range(1, 4):
		draw_rect(Rect2(o + Vector2(roundf(k * 15.5) - 1, 0), Vector2(3, 6)), Color("17141d"))
	draw_rect(Rect2(o + Vector2(0, 8), Vector2(62, 3)), Color("2a2533"))
	if en > 0:
		draw_rect(Rect2(o + Vector2(0, 8), Vector2(roundf(62 * clampf(en, 0, 1)), 3)), Color("ffe08a") if en >= 0.999 else Color("f2b53a"))


func _spr2(id, foot: Vector2, flip: bool, grade: int, sz := 77.0) -> void:
	var r := Rect2(foot.x - sz / 2, foot.y - sz + 3, sz, sz)
	if flip:
		r.size.x = -sz   # Godot 4: 음수 너비 = 같은 자리에서 좌우 뒤집기
	_hero_white(str(id), Vector2.ZERO, false, 0.0)   # 흰 실루엣 그림을 만들어 둠
	var w: Texture2D = wsil.get("res://assets/heroes/%s.png" % id)
	if w and grade > 0:
		for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			draw_texture_rect(w, Rect2(r.position + d, r.size), false, Color(GRADE_COL[grade - 1], 0.75))
	_hero_sprite_in(id, r)


func _hero_sprite_in(id, r: Rect2) -> void:
	var t := _tex("res://assets/heroes/%s.png" % id)
	if t:
		draw_texture_rect(t, r, false)


func _aims() -> Array:
	_preview()
	if aim_key == pv_key:
		return aims
	aim_key = pv_key
	aims = []
	var ally := []
	for k in S.cells:
		if _unit(S.cells[k]):
			ally.append(Rules.battle_spec(D, _unit(S.cells[k]), int(k), _plv()))
	if ally.is_empty() or st.get("team", []).is_empty():
		return aims
	var b := Battle.new(D, ally, st.team.duplicate(true), {"seed": 1, "skills": S.skills.duplicate(true), "enemySkills": st.get("skills", [])})
	b.step()
	for u in b.A + b.E:
		if u.tgt != null and u.tgt.side != u.side:
			var fid := str(u.id)
			if u.side == "E":
				for e in st.team:
					if int(e.slot) == u.slot:
						fid = _eid(e)
			aims.append({"side": u.tgt.side, "slot": u.tgt.slot, "from": fid, "foe": u.side == "E"})
	return aims


func _detail_screen() -> Rect2:
	var k := 1280.0 / GAME_SIZE.x
	var r := _detail_rect(true)
	return Rect2((r.position + GAME_POS) * k, r.size * k)


## 판 화면 하나: 틀 → 전장 → 유닛 → 위 막대·유물·HUD·옆 버튼 → 창·팝업
func _draw_prep2() -> void:
	var prep: bool = phase == "prep" and not dex_open
	var fighting: bool = phase == "battle" and battle != null
	draw_texture(_h("chrome"), Vector2.ZERO)
	draw_texture(_h("field%d" % clampi(int(S.ch), 1, 3)), Vector2(130, 109))
	var dragging: bool = drag != null and drag.start.distance_to(drag.pos) > 6
	if fighting:
		_p2_battle()
	else:
		_p2_board(dragging)
	_p2_bars()
	if fighting and dps_on:
		_p2_dps()
	_p2_relics()
	_p2_hud()
	_p2_side()
	_p2_cry_pot()
	if prep:
		var full_ok: bool = not S.cells.is_empty()
		if _ev_stage():
			_ib("talk", Vector2(533, 614), "evopen")
			_ib("leave", Vector2(757, 614), "leave")
		elif _ev_kind() == "mimic":
			_ib("fight_blank" if full_ok else "fight_off", Vector2(552, 613), "fight", full_ok)
			if full_ok:
				_t2(Vector2(552, 652), "미믹 잡기", 25, Color("3a2208"), 176, HORIZONTAL_ALIGNMENT_CENTER, false)
		else:
			_ib("fight_on" if full_ok else "fight_off", Vector2(552, 613), "fight", full_ok)
		if _detail_open():
			var n0 := btns.size()
			_old(func(): _draw_detail(_detail_rect(true), _unit(sel_uid), true))
			var mine := btns.slice(n0)
			btns.resize(n0)
			btns = mine + btns
		if dragging and _unit(drag.uid):
			_spr2(_unit(drag.uid).id, drag.pos + Vector2(0, 36), false, 0)
	else:
		_p2_popup()
	if msg_t > 0:
		_t2(Vector2(130, 596), msg, 20, Color("ffe27a"), 1020, HORIZONTAL_ALIGNMENT_CENTER)


## 아직 예전 좌표(880x496)로 그리는 창: 키워서 그리고 버튼 자리도 같이 옮겨요
func _old(fn: Callable) -> void:
	var k := 1280.0 / GAME_SIZE.x
	var n0 := btns.size()
	draw_set_transform(GAME_POS * k, 0, Vector2(k, k))
	fn.call()
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for i in range(n0, btns.size()):
		btns[i].rect = Rect2((btns[i].rect.position + GAME_POS) * k, btns[i].rect.size * k)


func _p2_popup() -> void:
	match phase:
		"roul": _p2_roul()
		"shop": _p2_shop()
		"equip": _p2_equip()
		"merch": _p2_merch()
		"groll": _p2_groll()
		"altar": _p2_altar()
		"evloot": _p2_evloot()
		"merc": _p2_merc()
		"pshop": _p2_pshop()
		"over": _p2_end("패배", "스테이지 %s" % Rules.stage_name(D, S.stage))
		"clear": _p2_end("완료!", "%d장 %s %s" % [S.ch, _chap(S.ch).get("name", ""), str(S.diff).to_upper()])
		"prep":
			if dex_open:
				btns = []
				_old(_draw_dex)


func _p2_cry_pot() -> void:
	var from_btn := btns.size()
	var sh := Vector2(140, 638 - (FY + 408))
	draw_set_transform(sh, 0, Vector2.ONE)
	_draw_cry_pot()
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for i in range(from_btn, btns.size()):
		btns[i].rect.position += sh


func _p2_board(dragging: bool) -> void:
	var lines: Array = D.battle.arena.lines
	var team: Array = st.get("team", [])
	var foe_on := {}
	for e in team:
		foe_on[int(e.slot)] = true
	for side in 2:
		for c in D.battle.arena.pos.size():
			var fp := _cell_pos(c)
			if side == 1:
				fp.x = 1280 - fp.x
			var fill: Color = HEX_LINE[int(lines[c])]
			var occ: bool = S.cells.has(str(c)) if side == 0 else foe_on.has(c)
			if not occ:
				_hex2(fp, Color(0.06, 0.04, 0.02, 0.36), Color(1, 0.93, 0.75, 0.28))
				fill.a *= 0.65
			_hex2(fp, fill, Color(1, 0.93, 0.75, 0.5 if side == 0 else 0.35))
			if side == 0:
				if S.pads.has(str(c)):
					var pc := _pad_col(S.pads[str(c)])
					_hex2(fp, Color(pc, 0.4), pc, 2.0)
					_t2(fp + Vector2(-50, 34), _pad_name(S.pads[str(c)]), 13, pc.lightened(0.3), 100, HORIZONTAL_ALIGNMENT_CENTER)
				if dragging and fp.distance_to(drag.pos) < 46:
					_hex2(fp, Color(1, 0.9, 0.4, 0.22), Color("ffe27a"), 2.0)
	_draw_marks()
	var list := []
	for k in S.cells:
		var u = _unit(S.cells[k])
		if u and not (dragging and drag.uid == int(u.uid)):
			list.append({"id": u.id, "g": Rules.hero_grade_at(D, u.id, u.star), "foot": _cell_pos(int(k)), "flip": false, "sz": 77.0})
	for e in team:
		var fp := _cell_pos(int(e.slot))
		fp.x = 1280 - fp.x
		list.append({"id": _eid(e), "g": 0 if JS.truthy(e.get("mob")) else Rules.hero_grade_at(D, _eid(e), e.get("star", 1)), "foot": fp, "flip": true, "sz": 115.0 if JS.truthy(e.get("boss")) else 77.0})
	list.sort_custom(func(a, b): return a.foot.y < b.foot.y)
	for x in list:
		_spr2(x.id, x.foot, x.flip, x.g, x.sz)
	if _ev_stage():
		_draw_npc()
	fx.draw(self, font, BT, BK)
	_p2_front()
	for x in list:
		_feet_bar(x.foot, not x.flip)
	if not dragging and phase == "prep" and not dex_open:
		var seen := {}
		for a in _aims():
			var key := "%s%d" % [a.side, a.slot]
			var n: int = seen.get(key, 0)
			seen[key] = n + 1
			var fp := _cell_pos(int(a.slot))
			if a.side == "E":
				fp.x = 1280 - fp.x
			var r := Rect2(roundf(fp.x - 18 + n * 39), roundf(fp.y - 156), 37, 37)
			draw_rect(r, Color("17141d"))
			_face(a.from, r.grow(-3))
			draw_rect(r.grow(-1), Color("e0483e") if a.foe else Color("4fbf58"), false, 2.0)


func _p2_front() -> void:
	draw_texture_rect(_h("fg%d" % clampi(int(S.ch), 1, 3)), Rect2(130, 563, 1020, 113), false)


func _p2_battle() -> void:
	draw_set_transform(BT, 0, Vector2(BK, BK))
	_draw_ground()
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	_draw_marks()
	var units: Array = battle.A + battle.E
	units.sort_custom(func(a, b): return a.y < b.y)
	var bars := []
	for u in units:
		if not u.alive:
			continue
		var of := _bfoot(u)
		var kb = knocks.get(u.uid)
		if kb != null and float(kb.t) > 0:
			var kk := maxf(0.0, float(kb.t)) / 0.15
			of.x -= float(kb.dx) * kk * kk   # 처음엔 빠르게, 끝에 살짝 느리게
		var hs = hstop.get(u.uid)
		var stop: bool = hs != null and float(hs.t) > 0
		if stop and float(hs.flash) > 0:
			var shk := 1.2 if float(hs.flash) >= 0.8 else 0.6
			of.x += shk if randf() < 0.5 else -shk
		var foot := (BT + of * BK).round()
		var sid: String = str(u.id)
		var flip: bool = u.side == "E"
		var mob := false
		if flip:
			for e in st.get("team", []):
				if int(e.slot) == u.slot:
					sid = _eid(e)
					mob = JS.truthy(e.get("mob"))
		var sz := 115.0 if u.boss else 77.0
		draw_set_transform(foot, 0, Vector2(1, 0.24))
		draw_circle(Vector2.ZERO, sz * 0.34, Color(0, 0, 0, 0.4))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		_spr2(sid, foot, flip, 0 if mob else clampi(u.grade, 1, 4), sz)
		if stop and float(hs.flash) > 0:
			var w: Texture2D = wsil.get("res://assets/heroes/%s.png" % sid)
			if w:
				var r := Rect2(foot.x - sz / 2, foot.y - sz + 3, sz, sz)
				if flip:
					r.size.x = -sz
				draw_texture_rect(w, r, false, Color(1, 1, 1, float(hs.flash) * minf(1.0, 1.6 * float(hs.t) / float(hs.max))))
		if (u.shield > 1 and u.alive) or float(brk.get(u.uid, 0.0)) > 0:
			draw_set_transform(BT, 0, Vector2(BK, BK))
			_draw_bubble(u, of)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		bars.append([foot, u])
	_p2_front()
	for b in bars:
		var u: BattleUnit = b[1]
		var m := maxf(u.maxHp, 1.0)
		_feet_bar(b[0], u.side == "A", u.hp / m, u.energy / maxf(u.enMax, 1.0), u.shield / m if u.shield > 1 else 0.0)
	draw_set_transform(BT, 0, Vector2(BK, BK))
	_draw_embers()
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	fx.draw(self, font, BT, BK)


## 전투 중 영웅별 피해량 (HTML판 DPS 창)
func _p2_dps() -> void:
	for i in 2:
		var units: Array = (battle.A if i == 0 else battle.E).duplicate()
		units.sort_custom(func(a, b): return float(a.stats.dealt) > float(b.stats.dealt))
		units = units.slice(0, 5)
		var top := 1.0
		for u in units:
			top = maxf(top, float(u.stats.dealt))
		var x0 := 123.0 if i == 0 else 807.0
		var box := Rect2(x0, 246, 349, 63 + units.size() * 60)
		draw_rect(box, Color("17141d"))
		draw_rect(box.grow(-3), Color("3b3447"))
		var body := Rect2(x0 + 5, 289, 339, units.size() * 60 + 15)
		draw_rect(body, Color("17141d"))
		draw_rect(body.grow(-3), Color("262030"))
		if i == 0:
			_t2(Vector2(x0 + 14, 275), "우리 DPS", 19, Color.WHITE)
		else:
			_t2(Vector2(x0, 275), "상대 DPS", 19, Color.WHITE, 336, HORIZONTAL_ALIGNMENT_RIGHT)
		for k in units.size():
			var u: BattleUnit = units[k]
			var y := 295.0 + k * 60
			var fr := Rect2(x0 + (14 if i == 0 else 288), y + 6, 48, 48)
			draw_rect(fr, Color("17141d"))
			_face(str(u.id), fr.grow(-2))
			draw_rect(fr.grow(-1), GRADE_COL[clampi(u.grade, 1, 4) - 1], false, 2.0)
			var f := float(u.stats.dealt) / top
			var num := str(int(u.stats.dealt))
			var sub := str(int(u.stats.taken))
			var heart := _tex("res://assets/ui/ui_heart.png")
			if i == 0:
				_t2(Vector2(x0 + 72, y + 28), num, 20, Color.WHITE)
				draw_rect(Rect2(x0 + 142, y + 12, 195, 11), Color("17141d"))
				draw_rect(Rect2(x0 + 144, y + 14, 191 * f, 7), Color("f2b53a"))
				_t2(Vector2(x0 + 74, y + 50), "궁 %d" % int(u.stats.ults), 15, Color("ffd34d"))
				if heart:
					draw_texture_rect(heart, Rect2(x0 + 122, y + 35, 18, 18), false)
				_t2(Vector2(x0 + 144, y + 50), sub, 15)
			else:
				_t2(Vector2(x0, y + 28), num, 20, Color.WHITE, 283, HORIZONTAL_ALIGNMENT_RIGHT)
				draw_rect(Rect2(x0 + 14, y + 12, 195, 11), Color("17141d"))
				draw_rect(Rect2(x0 + 16 + 191 * (1 - f), y + 14, 191 * f, 7), Color("d8443e"))
				_t2(Vector2(x0, y + 50), "궁 %d" % int(u.stats.ults), 15, Color("ffd34d"), 278, HORIZONTAL_ALIGNMENT_RIGHT)
				if heart:
					draw_texture_rect(heart, Rect2(x0 + 150, y + 35, 18, 18), false)
				_t2(Vector2(x0 + 172, y + 50), sub, 15)


func _p2_bars() -> void:
	draw_rect(Rect2(130, 109, 1020, 567), Color("17141d"), false, 8.0)
	draw_texture(_h("vsbar"), Vector2(126, 105))
	var fighting: bool = phase == "battle" and battle != null
	var sides: Array = [battle.A, battle.E] if fighting else _preview()
	var live := [{}, {}]
	if fighting:
		for i in 2:
			for u in sides[i]:
				if u.alive:
					live[i][u.slot] = true
	var BOT = load("res://scripts/core/bot.gd")
	var pws := [0.0, 0.0]
	for k in S.cells:
		var au = _unit(S.cells[k])
		if au and (not fighting or live[0].has(int(k))):
			pws[0] += BOT.unit_power(D, au, Rules.hero_level(D, _plv()))
	for e in st.get("team", []):
		if not JS.truthy(e.get("mob")) and (not fighting or live[1].has(int(e.slot))):
			var m: Dictionary = _d(e.get("mul"))
			pws[1] += BOT.unit_power(D, {"id": e.id, "star": e.get("star", 1)}, e.level) * sqrt(float(m.get("hp", 1)) * float(m.get("atk", 1)))
	pws[0] *= BOT.relic_power_mul(D, S.skills)
	pws[1] *= BOT.relic_power_mul(D, st.get("skills", []))
	for i in 2:
		var hp := 0.0
		var mx := 0.0
		var pw: float = roundf(pws[i])
		for u in sides[i]:
			mx += u.maxHp
			hp += u.maxHp if not fighting else (maxf(0.0, u.hp) if u.alive else 0.0)
		var x := 214.0 if i == 0 else 688.0
		if hp > 0:
			var fw := roundf(372 * clampf(hp / maxf(mx, 1.0), 0, 1))
			var fx0 := x + 3 + (0.0 if i == 0 else 372 - fw)
			draw_rect(Rect2(fx0, 113, fw, 15), Color("5fc85a") if i == 0 else Color("d8443e"))
			draw_rect(Rect2(fx0, 113, fw, 5), Color("8fe57f") if i == 0 else Color("f07065"))
		_t2(Vector2(x, 128), _comma(int(hp)) if mx > 0 else "???", 17, Color.WHITE, 378, HORIZONTAL_ALIGNMENT_CENTER)
		var c := Color("ffd34d") if i == 0 else Color("ff8a8a")
		var sx := 146.0 if i == 0 else 1088.0
		draw_line(Vector2(sx, 115), Vector2(sx + 11, 127), c, 2.0)
		draw_line(Vector2(sx + 11, 115), Vector2(sx, 127), c, 2.0)
		_t2(Vector2(sx + 14, 128), str(int(pw)), 19, c)
	var t := int(battle.t) if fighting else 0
	_t2(Vector2(600, 128), "%02d:%02d" % [t / 60, t % 60], 19, INK, 80, HORIZONTAL_ALIGNMENT_CENTER)


func _p2_relics() -> void:
	var mouse := get_local_mouse_position()
	var tip := -1
	for i in maxi(int(_perk().skillSlots), S.skills.size()):
		var r := Rect2(roundf(145 + i * 58.6), 150, 53, 53)
		if i < S.skills.size():
			_relic_icon(S.skills[i].id, r, Rules.skill_grade_now(D, S.skills[i]))
			if r.has_point(mouse):
				tip = i
		else:
			draw_texture(_h("relic_empty"), r.position)
	if tip >= 0 and drag == null and not _detail_open() and phase in ["prep", "battle"] and not dex_open:
		var sk: Dictionary = S.skills[tip]
		var box := Rect2(145, 212, 360, 122)
		draw_rect(box, Color(0.1, 0.08, 0.14, 0.96))
		draw_rect(box, GRADE_COL[Rules.skill_grade_now(D, sk) - 1], false, 2.0)
		_t2(box.position + Vector2(12, 28), "%s  티어 %d" % [_sname(sk.id), Rules.skill_grade_now(D, sk)], 17)
		draw_multiline_string(font, box.position + Vector2(12, 56), _skill_desc(sk.id), HORIZONTAL_ALIGNMENT_LEFT, 336, 15, 4, Color(0.86, 0.86, 0.88))
	if not _ev_stage() and _bell_ok() and phase == "prep" and not dex_open:
		var mx := Rules.bell_max(D, S.stage, S.get("event"))
		var n := mini(int(S.get("bell", 0)), mx)
		var at := Vector2(645, 150)
		_ib("bell", at, "bell")
		var ic := str(JS.g(_chap(S.ch).info, "foeIcon")).get_file().get_basename()
		ic = ic.substr(0, ic.length() - 1) + str(maxi(1, n))
		var t := _tex("res://assets/chapter/%s.png" % ic)
		if t:
			draw_texture_rect(t, Rect2(663, 153, 48, 48), false, Color.WHITE if n > 0 else Color(0.35, 0.35, 0.4))
		if n > 0:
			draw_rect(Rect2(660, 150, 53, 53), [Color.WHITE, Color("ffd34d"), Color("ff9a3c"), Color("ff4a4a")][n], false, 3.0)
		if Rect2(at, Vector2(83, 53)).has_point(mouse):
			var rows: Array = []
			var got: Array = st.get("bellFx", [])
			for i in got.size():
				rows.append("%d단계 %s" % [i + 1, str(_bell_fx_info(str(got[i])).name)])
			var T: Array = JS.g(D.bell, "tiers") if JS.g(D.bell, "tiers") is Array else []
			if n < mx and n < T.size():
				var nf := _bell_fx_info(str(T[n][0])) if T[n].size() == 1 else {"name": "무작위"}
				var g := Rules.bell_gold(D, S.stage, n, n + 1, _plv()) if n + 1 > int(S.get("bellPaid", 0)) else 0
				rows.append("다음: %s%s" % [str(nf.name), ("  +%d G" % g) if g > 0 else ""])
			var box := Rect2(556, 210, 260, 16 + rows.size() * 24)
			draw_rect(box, Color(0.1, 0.08, 0.14, 0.96))
			draw_rect(box, Color("5d5470"), false, 2.0)
			for i in rows.size():
				_t2(box.position + Vector2(0, 28 + i * 24), rows[i], 15, Color("ffd34d"), 260, HORIZONTAL_ALIGNMENT_CENTER)


func _p2_hud() -> void:
	var pl := Rules.player_level(D, S.xp)
	draw_texture(_h("lvstar"), Vector2(40, 34))
	_t2(Vector2(40, 71), str(pl.level), 21, INK, 53, HORIZONTAL_ALIGNMENT_CENTER)
	draw_texture(_h("hxp"), Vector2(104, 54))
	var k: float = 1.0 if pl.max else float(pl.cur) / maxf(1, pl.need)
	if k > 0:
		draw_rect(Rect2(107, 57, roundf(122 * k), 7), Color("7fd8ff"))
	_t2(Vector2(321, 70), str(S.gold), 24)
	_t2(Vector2(458, 70), str(S.life), 24)
	_t2(Vector2(578, 70), "%d/%d" % [_field_count(), int(_perk().field)], 24)
	_ib("h_speed", Vector2(708, 41), "speed")
	_t2(Vector2(744, 69), "X%d" % int(bspeed), 20, INK, 58, HORIZONTAL_ALIGNMENT_CENTER)
	var fighting: bool = phase == "battle"
	_ib("h_skip" if fighting else "h_skip_dis", Vector2(809, 41), "skip", fighting)
	var can: bool = fighting or (phase == "prep" and not dex_open and not S.cells.is_empty() and not _ev_stage())
	_ib("h_punch" if can else "h_punch_dis", Vector2(878, 41), "punch", can)
	var n: int = mini(S.stage, Rules.stage_count(D) - 1)
	var first := n / 5 * 5
	for i in 5:
		var idx := first + i
		var cur: bool = idx == n
		var p := Vector2(roundf(1083 + i * 34.5), 43 if cur else 47)
		draw_texture(_h("stg_cur" if cur else "stg_off"), p)
		if Rules.is_boss(D, idx):
			draw_texture_rect(_h("ui_boss"), Rect2(p + Vector2(4, 7 if cur else 3), Vector2(21, 21)), false)
		else:
			_t2(p + Vector2(0, 26 if cur else 20), str(i + 1), 21 if cur else 16, Color("3a2208") if cur else (Color(INK, 0.55) if idx < n else INK), 29, HORIZONTAL_ALIGNMENT_CENTER, not cur)


func _p2_side() -> void:
	var b := _bench()
	for i in maxi(int(_perk().bag), b.size()):
		var r := _bench_rect(i)
		if i >= 5:
			draw_rect(r, Color("0f0c13"))
			draw_rect(r, Color(1, 1, 1, 0.16), false, 1.0)
		if i < b.size() and not (drag != null and drag.uid == int(b[i].uid) and drag.start.distance_to(drag.pos) > 6):
			draw_rect(r, Color("17141d"))
			_face(b[i].id, r.grow(-4))
			draw_rect(r.grow(-1.5), GRADE_COL[Rules.hero_grade_at(D, b[i].id, b[i].star) - 1], false, 3.0)
	_ib("b_dps" if dps_on else "b_dps_off", Vector2(1181 if dps_on else 1187, 105), "dps")
	var idle: bool = phase == "prep" and not dex_open
	var y := 191.0
	for e in [["dex", "dex"], ["shop", "shop"], ["equip", "equip"], ["upgrade", "meta"], ["chapter", "new"], ["save", "slots"], ["mute_off" if sfx.mute else "mute_on", "mute"]]:
		var on: bool = idle or e[1] == "mute"
		_ib("b_" + str(e[0]) + ("" if on else "_dis"), Vector2(1187, y), e[1], on)
		y += 60


# ───── 창·팝업 공통 (HTML판 1280x720 자리) ─────
## 도트 9-slice 버튼을 2배로, 글자는 굵은 글꼴
func _btn2(r: Rect2, label: String, id: String, on := true, col := "yellow", size := 21) -> void:
	var over := on and r.has_point(get_local_mouse_position())
	var down := over and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var state := "disabled" if not on else ("pressed" if down else ("hover" if over else "normal"))
	var p := 1 if state == "pressed" else 0
	draw_set_transform(Vector2.ZERO, 0, Vector2(2, 2))
	draw_style_box(_sb("btn_%s_%s" % [col, state], 30, 8 + p, 4, 8 - p), Rect2(r.position / 2, r.size / 2))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var bp := Vector2(r.position.x, roundf(r.position.y + r.size.y / 2 + size * 0.36 - 2 + p * 2))
	if col == "yellow":
		_t2(bp, label, size, Color("3a2208") if on else Color("191919"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER, false)
	else:
		_t2(bp, label, size, Color.WHITE if on else Color("b3b3b3"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if on:
		btns.append({"rect": r, "id": id})


## 창 왼쪽 위에 붙는 빨간 X
func _x2(p: Vector2, id: String) -> void:
	var r := Rect2(p, Vector2(48, 48))
	var over := r.has_point(get_local_mouse_position())
	draw_rect(r, Color("17141d"))
	draw_rect(r.grow(-3), Color("d9535f") if over else Color("c2414a"))
	draw_rect(Rect2(p + Vector2(3, 38), Vector2(42, 7)), Color("8a1f2e"))
	draw_rect(Rect2(p + Vector2(10, 6), Vector2(10, 3)), Color(1, 1, 1, 0.7))
	draw_line(p + Vector2(15, 13), p + Vector2(33, 31), Color.WHITE, 6.0)
	draw_line(p + Vector2(33, 13), p + Vector2(15, 31), Color.WHITE, 6.0)
	btns.append({"rect": r, "id": id})


func _panel2(r: Rect2, fill := Color("2a2533"), line := Color("4a4259")) -> void:
	draw_rect(r, Color("17141d"))
	draw_rect(r.grow(-3), line)
	draw_rect(r.grow(-6), Color("17141d"))
	draw_rect(r.grow(-7), fill)


func _chip2(right: float, y: float, label: String, col: Color) -> float:
	var w := ceilf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 18
	var r := Rect2(right - w, y, w, 24)
	draw_rect(r, Color("17141d"))
	draw_rect(r.grow(-1), col, false, 2.0)
	_t2(Vector2(r.position.x, y + 18), label, 16, col.lightened(0.25), w, HORIZONTAL_ALIGNMENT_CENTER, false)
	return r.position.x - 7


## 룰렛 칸 하나의 그림 (큰 칸·아래 띠 공용)
func _key_pic(key: String, r: Rect2) -> void:
	var lb := _key_label(key)
	if lb.has("id"):
		var t := _tex("res://assets/heroes/%s.png" % lb.id)
		if t:
			draw_texture_rect(t, r, false)
	elif lb.has("pad"):
		var pts := PackedVector2Array()
		for q in HEX:
			pts.append(r.get_center() + q * r.size.x / 88.0)
		draw_colored_polygon(pts, Color(_pad_col(lb.pad), 0.7))
		pts.append(pts[0])
		draw_polyline(pts, _pad_col(lb.pad).lightened(0.3), 2.0)
	elif key.begins_with("g:"):
		var gt := _tex("res://assets/ui/hud_gold.png")
		if gt:
			draw_texture_rect(gt, r.grow(-r.size.x * 0.12), false)
	else:
		var id = Rules.loot_parse(key).id
		_relic_icon(id, r, Rules.skill_grade(D, id))


## 룰렛형 틀(화면규칙 전10): 큰 칸 + 받침 + 이름 딱지 + 후보 띠. keys[at]가 가운데
func _p2_rbox(title: String, keys: Array, at: int, f: float, gone: Array, extra: String) -> void:
	draw_rect(Rect2(112, 97, 1056, 591), Color(0.04, 0.03, 0.055, 0.45))
	var box := Rect2(373, 161, 533, 463)
	_panel2(box, Color(0.165, 0.145, 0.2, 0.92))
	if title != "":
		var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 36
		var tr := Rect2(roundf(640 - tw / 2), 627, tw, 30)
		draw_rect(tr, Color(0.09, 0.08, 0.114, 0.88))
		_t2(Vector2(tr.position.x, 648), title, 17, Color("ffe27a"), tw, HORIZONTAL_ALIGNMENT_CENTER)
	var cur: String = keys[at]
	var lb := _key_label(cur)
	var gc: Color = GRADE_COL[int(lb.grade) - 1] if int(lb.grade) > 0 else Color("ffd54a")
	var stg := Rect2(403, 185, 475, 267)
	draw_rect(stg.grow(3), Color("17141d"))
	draw_rect(stg, Color(0.2, 0.15, 0.06))
	for k in 9:
		var gr := stg.grow_individual(-24 - k * 22, -12 - k * 13, -24 - k * 22, -12 - k * 13)
		draw_rect(gr, Color(0.62, 0.5, 0.2, 0.075))
	var ped := _tex("res://assets/ui/pedestal.png")
	if ped:
		draw_texture_rect(ped, Rect2(544, 335, 192, 66), false)
	if lb.has("id"):
		_key_pic(cur, Rect2(576, 232, 128, 128))
		var h := Rules.hero(D, lb.id)
		var rx := _chip2(867, 196, str(D.elements.names.get(h.get("el"), "")), Color("ff9a5a"))
		rx = _chip2(rx, 196, str(D.jobs.get(h.get("job"), "")), Color("5fb0ff"))
		_chip2(rx, 196, str(D.races.get(h.get("race"), "")), Color("5fcf6a"))
	else:
		_key_pic(cur, Rect2(592, 261, 96, 96))
		if int(lb.grade) > 0:
			_chip2(867, 196, "티어%d" % int(lb.grade), gc)
	draw_rect(stg.grow(-2), gc, false, 4.0)
	if extra != "":
		_t2(Vector2(418, 222), extra, 22, Color("7effa0"))
	var nm := str(lb.name)
	var nw := maxf(108, font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 40)
	var tag := Rect2(roundf(640 - nw / 2), 407, nw, 36)
	draw_rect(tag, Color(0.09, 0.08, 0.114, 0.88))
	_t2(Vector2(tag.position.x, 434), nm, 24, INK, nw, HORIZONTAL_ALIGNMENT_CENTER)
	var n := keys.size()
	for j in range(-3, 5):
		var i := posmod(at + j, n)
		var x := roundf(612 + (j - f) * 64.0)
		if x < 418 or x + 56 > 862:
			continue
		var r := Rect2(x, 467, 56, 56)
		draw_rect(r, Color("1b1d30"))
		_key_pic(keys[i], r.grow(-4))
		if j != 0 or gone.has(keys[i]):
			draw_rect(r, Color(0, 0, 0, 0.75 if gone.has(keys[i]) else 0.38))
		var kl := _key_label(keys[i])
		draw_rect(r.grow(-1), GRADE_COL[int(kl.grade) - 1] if int(kl.grade) > 0 else Color("9a94a6"), false, 2.0)
	draw_rect(Rect2(611, 466, 58, 58), Color("ffd34d"), false, 3.0)


func _p2_roul() -> void:
	var keys: Array = R.keys
	var f := 0.0
	var at := int(R.target)
	if not R.done:
		f = clampf(float(R.t) / maxf(0.01, float(R.get("w", 0.1))), 0, 1)
		at = int(R.idx)
	var lb := _key_label(keys[at])
	_p2_rbox(str(R.title), keys, at, f, R.get("gone", []), "덤" if lb.has("id") and R.bonus.has(lb.id) else "")
	if R.done:
		if not R.has("fw0"):
			R.fw0 = Time.get_ticks_msec()
		draw_set_transform(Vector2(640, 280) * (1.0 - 1.7), 0, Vector2(1.7, 1.7))
		_fireworks(Vector2(640, 280), (Time.get_ticks_msec() - int(R.fw0)) / 1000.0)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	else:
		R.erase("fw0")
	if not R.done:
		_btn2(Rect2(553, 547, 175, 52), "두구두구…", "", false, "gray", 19)
		return
	var L := _roul_left()
	if int(L.mx) <= 0:
		_btn2(Rect2(563, 547, 155, 52), "받기", "take")
	else:
		var p := _roul_price()
		var ok: bool = int(L.n) > 0 and S.gold >= p and (R.mode == "dais" or not _roul_pool().is_empty())
		_btn2(Rect2(471, 547, 165, 52), "받기", "take")
		_btn2(Rect2(644, 547, 165, 52), "리셋 %dG" % p, "roulre", ok, "blue", 19)
		_t2(Vector2(812, 580), "%d/%d" % [int(L.n), int(L.mx)], 16, Color("ffd34d"), 60, HORIZONTAL_ALIGNMENT_CENTER)
	if R.mode != "camp":
		_x2(Vector2(325, 161), "pass")


func _p2_groll() -> void:
	var ev: Dictionary = S.event
	var pool: Array = ev.pool
	var at := int(Time.get_ticks_msec() / 900) % maxi(1, pool.size())
	_p2_rbox("골드 칸은 낸 골드의 2배", pool, at, 0.0, [], "")
	var cost := Rules.groll_cost(D, S.stage, _plv())
	var left := int(ev.left)
	_btn2(Rect2(543, 549, 193, 48), "돌리기 %dG" % cost, "spin", left > 0 and S.gold >= cost)
	_t2(Vector2(770, 579), "횟수 %d/%d" % [left, maxi(left, Rules.groll_spins(D, _plv()))], 16, Color("ffd34d"), 108, HORIZONTAL_ALIGNMENT_RIGHT)
	_x2(Vector2(325, 163), "close")
	_ib("leave", Vector2(757, 627), "leave")


func _p2_end(title: String, sub: String) -> void:
	draw_rect(Rect2(112, 97, 1056, 591), Color(0.04, 0.03, 0.055, 0.62))
	draw_texture_rect(_h("defeat_banner"), Rect2(479, 317, 323, 363), false)
	draw_texture_rect(_h("defeat_sign"), Rect2(408, 200, 464, 144), false)
	draw_texture_rect(_h("defeat_star"), Rect2(505, 104, 269, 125), false)
	_t2(Vector2(408, 288), "패  배" if title == "패배" else title, 58, Color("f4efe2"), 464, HORIZONTAL_ALIGNMENT_CENTER)
	_t2(Vector2(500, 396), sub, 19, Color("f4efe2"), 281, HORIZONTAL_ALIGNMENT_CENTER)
	_btn2(Rect2(567, 435, 146, 51), "챕터로", "new")
	if S.get("medalPaid") != null:
		_t2(Vector2(500, 530), "훈장 +%d" % int(S.medalPaid), 19, Color("ffd34d"), 281, HORIZONTAL_ALIGNMENT_CENTER)
		_t2(Vector2(500, 558), "가진 훈장 %d" % _prog().medals, 16, Color("e8d9b0"), 281, HORIZONTAL_ALIGNMENT_CENTER)


# ───── 상점 창 (HTML판 방랑상점 모양): 왼쪽 설명, 오른쪽 물건 칸 + 아래 구매 버튼 ─────
var win_sel := 0


func _p2_win(title: String, close_id: String) -> void:
	draw_rect(Rect2(112, 97, 1056, 591), Color(0.04, 0.03, 0.055, 0.5))
	_panel2(Rect2(281, 200, 851, 415))
	_t2(Vector2(281, 234), title, 24, INK, 851, HORIZONTAL_ALIGNMENT_CENTER)
	_panel2(Rect2(293, 253, 419, 355), Color("2a2533"), Color("3b3447"))
	_panel2(Rect2(714, 253, 406, 355), Color("2a2533"), Color("3b3447"))
	_x2(Vector2(233, 200), close_id)


func _p2_info(name: String, badge: String, body: String) -> void:
	_t2(Vector2(310, 287), name, 21, Color("ff9a3a"))
	if badge != "":
		var w := ceilf(font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 16
		var r := Rect2(698 - w, 266, w, 24)
		draw_rect(r, Color("17141d"))
		draw_rect(r.grow(-1), Color("5d5470"), false, 2.0)
		_t2(Vector2(r.position.x, 284), badge, 16, INK, w, HORIZONTAL_ALIGNMENT_CENTER, false)
	draw_rect(Rect2(304, 297, 397, 2), Color("3b3447"))
	draw_multiline_string(font_b, Vector2(310, 328), body, HORIZONTAL_ALIGNMENT_LEFT, 386, 19, 11, INK)


func _p2_coin(p: Vector2, amt: int, col: Color, w: float) -> void:
	var tw := font_b.get_string_size(str(amt), HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 24
	var x := roundf(p.x + (w - tw) / 2)
	var t := _tex("res://assets/ui/hud_gold.png")
	if t:
		draw_texture_rect(t, Rect2(x, p.y + 3, 21, 21), false)
	_t2(Vector2(x + 24, p.y + 21), str(amt), 19, col)


## 물건 칸 하나. pic: 아이콘 자리(Rect2)를 받아 그리는 함수
func _p2_cell(i: int, sel: bool, price: int, sold: bool, border: Color, pic: Callable) -> void:
	var r := Rect2(747 + (i % 3) * 117, 267 + (i / 3) * 137, 106, 128)
	draw_rect(r, Color("17141d"))
	draw_rect(r.grow(-1), INK if sel else Color("4a4259"), false, 3.0 if sel else 2.0)
	var ir := Rect2(r.position + Vector2(16, 11), Vector2(74, 74))
	pic.call(ir)
	draw_rect(ir, border, false, 3.0)
	draw_rect(Rect2(r.position + Vector2(10, 89), Vector2(86, 28)), Color("221e2b"))
	if sold:
		_t2(r.position + Vector2(10, 111), "완료", 17, Color("8d869c"), 86, HORIZONTAL_ALIGNMENT_CENTER)
		draw_rect(r, Color(0, 0, 0, 0.5))
	else:
		_p2_coin(r.position + Vector2(10, 89), price, Color("7effa0") if S.gold >= price else Color("ff6b6b"), 86)
	btns.append({"rect": r, "id": "wsel%d" % i})


## 가진 것 줄의 작은 칸 (고르면 아래 버튼이 판매가 돼요)
func _p2_own(k: int, idx: int, border: Color, pic: Callable) -> void:
	var r := Rect2(727 + k * 64, 433, 58, 58)
	draw_rect(r, Color("17141d"))
	pic.call(r.grow(-4))
	draw_rect(r.grow(-1), border, false, 2.0)
	if idx == win_sel and eq_sel < 0:
		draw_rect(r.grow(1), INK, false, 3.0)
	btns.append({"rect": r, "id": "wsel%d" % idx})


func _pic_text(label: String, col: Color) -> Callable:
	return func(r: Rect2) -> void:
		draw_rect(r, Color(col.darkened(0.72)))
		draw_multiline_string(font_b, r.position + Vector2(3, r.size.y * 0.4), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 6, 15 if r.size.x > 60 else 13, 3, col.lightened(0.35))


func _pic_hero(id) -> Callable:
	return func(r: Rect2) -> void:
		draw_rect(r, Color("17141d"))
		_face(id, r)


func _pic_relic(id, g: int) -> Callable:
	return func(r: Rect2) -> void:
		_relic_icon(id, r, g)


func _p2_reroll(id: String, label: String, on: bool) -> void:
	_btn2(Rect2(726, 501, 382, 42), label, id, on, "blue", 17)


func _p2_buy(id: String, price: int, on: bool, off := 0) -> void:
	var r := Rect2(726, 548, 382, 49)
	_btn2(r, "구매", id, on)
	draw_rect(Rect2(992, 558, 108, 28), Color(0.09, 0.08, 0.114, 0.92))
	_p2_coin(Vector2(992, 558), price, Color("7effa0") if S.gold >= price else Color("ff6b6b"), 108)
	if off > 0:
		draw_rect(Rect2(723, 535, 64, 27), Color("17141d"))
		draw_rect(Rect2(726, 538, 58, 21), Color("2f8f3e"))
		_t2(Vector2(723, 557), "%d%%" % off, 19, Color.WHITE, 64, HORIZONTAL_ALIGNMENT_CENTER)


func _p2_sell(id: String, price: int) -> void:
	_btn2(Rect2(726, 548, 382, 49), "판매 %dG" % price, id, true, "red")


func _p2_shop() -> void:
	_p2_win("상점", "close")
	var stock: Array = S.shop.stock
	var n := stock.size()
	win_sel = clampi(win_sel, 0, maxi(0, n + S.skills.size() - 1))
	for i in n:
		var id = stock[i]
		var g := Rules.skill_grade(D, id)
		var own = Rules._owned(S.skills, id)
		if own != null:
			g = mini(4, Rules.skill_grade_now(D, own) + 1)
		_p2_cell(i, i == win_sel, int(Rules.skill_buy_price(D, id, S.stage, S.skills).gold), S.shop.sold.has(i), GRADE_COL[g - 1], _pic_relic(id, g))
	_t2(Vector2(727, 426), "가진 유물", 16, Color("a99f90"))
	for k in S.skills.size():
		var g := Rules.skill_grade_now(D, S.skills[k])
		_p2_own(k, n + k, GRADE_COL[g - 1], _pic_relic(S.skills[k].id, g))
	if win_sel < n:
		var id = stock[win_sel]
		var own = Rules._owned(S.skills, id)
		var g := Rules.skill_grade(D, id)
		var badge := "티어%d" % g
		if own != null:
			badge = "등급업 → 티어%d" % mini(4, Rules.skill_grade_now(D, own) + 1)
		_p2_info(_sname(id), badge, _skill_desc(id))
		var price := int(Rules.skill_buy_price(D, id, S.stage, S.skills).gold)
		_p2_buy("buy%d" % win_sel, price, not S.shop.sold.has(win_sel) and S.gold >= price)
	elif win_sel - n < S.skills.size():
		var sk: Dictionary = S.skills[win_sel - n]
		_p2_info(_sname(sk.id), "티어%d" % Rules.skill_grade_now(D, sk), _skill_desc(sk.id))
		_p2_sell("sk%d" % (win_sel - n), Rules.skill_sell_price(D, sk, S.stage))
	var smx := Rules.refresh_max(D)
	if smx > 0:
		var rn := int(S.shop.get("rerolls", 0))
		var rp := Rules.refresh_price(D, rn)
		_p2_reroll("shopre", "리셋 %dG  (%d/%d)" % [rp, maxi(0, smx - rn), smx], rn < smx and S.gold >= rp)


func _p2_merch_re(kind: String) -> void:
	var mx := Rules.merch_rerolls(D, kind, _plv())
	if mx <= 0:
		return
	var n := int(S.event.get("rerolls", 0))
	var cost := Rules.merch_reroll_cost(D, kind)
	_p2_reroll("merchre", "리셋 %dG  (%d/%d)" % [cost, maxi(0, mx - n), mx], n < mx and S.gold >= cost)


func _p2_merch() -> void:
	var ev: Dictionary = S.event
	_p2_win("방랑상점", "close")
	var stock: Array = ev.stock
	win_sel = clampi(win_sel, 0, maxi(0, stock.size() - 1))
	for i in stock.size():
		var it: Dictionary = stock[i]
		var hero: bool = it.type == "h"
		var g := Rules.hero_grade_at(D, it.id, it.get("star", 1)) if hero else Rules.skill_grade(D, it.id)
		_p2_cell(i, i == win_sel, int(it.price), ev.sold.has(i), GRADE_COL[g - 1], _pic_hero(it.id) if hero else _pic_relic(it.id, g))
	if not stock.is_empty():
		var it: Dictionary = stock[win_sel]
		if it.type == "h":
			var h := Rules.hero(D, it.id)
			var body := "%s · %s · %s\n\n%s\n%s" % [str(D.races.get(h.get("race"), "")), str(D.jobs.get(h.get("job"), "")), str(D.elements.names.get(h.get("el"), "")), str(h.get("ultName", "")), str(_d(h.get("ult")).get("desc", ""))]
			_p2_info(_hname(it.id), "티어%d" % Rules.hero_grade_at(D, it.id, it.get("star", 1)), body)
		else:
			_p2_info(_sname(it.id), "티어%d" % Rules.skill_grade(D, it.id), _skill_desc(it.id))
		_p2_buy("mb%d" % win_sel, int(it.price), not ev.sold.has(win_sel) and S.gold >= int(it.price), int(it.off))
	_p2_merch_re("merchant")
	_ib("leave", Vector2(757, 622), "leave")


func _p2_pshop() -> void:
	var ev: Dictionary = S.event
	var cry: bool = ev.kind == "crystalShop"
	_p2_win(_ev_name(ev.kind), "pclose")
	var ids: Array = ev.get("ids", [])
	var n := ids.size()
	var col := Color("4aa8ff") if cry else Color("6cc45a")
	var slots: Array = S.crystals if cry and S.get("crystals") is Array else []
	win_sel = clampi(win_sel, 0, maxi(0, n + slots.size() - 1))
	for i in n:
		var it := _pshop_item(ev, i)
		_p2_cell(i, i == win_sel, int(it.price), ev.bought.has(i), col, _pic_text(str(it.name), col))
	if cry:
		_t2(Vector2(727, 426), "수정 슬롯", 16, Color("9fd0ff"))
		for k in slots.size():
			var c = slots[k]
			_p2_own(k, n + k, col if c != null else Color("4a4259"), _pic_text(_cry_name(c) if c != null else "빈 칸", col if c != null else Color("6f6a80")))
	else:
		_t2(Vector2(727, 426), "물약 %d/%d" % [S.potions.size(), int(_perk().get("potion", 2))], 16, Color("a8e08a"))
	if win_sel < n:
		var it := _pshop_item(ev, win_sel)
		var body := "\n".join(it.lines) if cry else _pot_desc(it.id) + "\n\n산 물약은 준비 화면 아래에서 마셔요. 마신 그 전투에서만 힘이 돼요."
		_p2_info(str(it.name), "", body)
		_p2_buy("pb%d" % win_sel, int(it.price), not ev.bought.has(win_sel) and S.gold >= int(it.price))
	elif win_sel - n < slots.size():
		var c = slots[win_sel - n]
		if c == null:
			_p2_info("빈 칸", "", "수정을 사면 여기에 끼워져요.")
		else:
			_p2_info(_cry_name(c), "", "\n".join(_cry_text(c)))
			_p2_sell("cs%d" % (win_sel - n), Rules.crystal_sell_price(D, c))
	_p2_merch_re(str(ev.kind))
	_ib("leave", Vector2(757, 622), "leave")


func _p2_equip() -> void:
	_p2_win("장비", "close")
	var shopE: Array = S.shopE
	win_sel = clampi(win_sel, 0, maxi(0, shopE.size() - 1))
	for i in shopE.size():
		var it: Dictionary = shopE[i]
		_p2_cell(i, i == win_sel and eq_sel < 0, int(it.price), false, _eq_col(it), _pic_text(_eq_name(it), _eq_col(it)))
	if shopE.is_empty():
		_t2(Vector2(717, 330), "다 팔렸어요", 19, Color("8d869c"), 400, HORIZONTAL_ALIGNMENT_CENTER)
	_t2(Vector2(727, 426), "장비 가방 %d/%d" % [S.eqBag.size(), _eq_bag_max()], 16, Color("a99f90"))
	for k in maxi(_eq_bag_max(), S.eqBag.size()):
		var r := Rect2(727 + k * 64, 433, 58, 58)
		draw_rect(r, Color("120f18"))
		draw_rect(r.grow(-1), Color("3b3447"), false, 2.0)
		if k < S.eqBag.size():
			var it: Dictionary = S.eqBag[k]
			_pic_text(_eq_name(it), _eq_col(it)).call(r.grow(-3))
			draw_rect(r.grow(-1), _eq_col(it), false, 2.0)
			if k == eq_sel:
				draw_rect(r.grow(1), INK, false, 3.0)
			btns.append({"rect": r, "id": "eg%d" % k})
	if eq_sel >= 0 and eq_sel < S.eqBag.size():
		var it: Dictionary = S.eqBag[eq_sel]
		_t2(Vector2(717, 527), "%s  %s" % [_eq_name(it), _eq_desc(it)], 17, Color("7effa0"), 400, HORIZONTAL_ALIGNMENT_CENTER)
		_p2_sell("eqsell", Rules.equip_sell_price(D, it))
	elif not shopE.is_empty():
		var it: Dictionary = shopE[win_sel]
		_t2(Vector2(717, 527), "%s  티어%d  %s" % [_eq_name(it), int(it.grade), _eq_desc(it)], 17, Color("7effa0"), 400, HORIZONTAL_ALIGNMENT_CENTER)
		_p2_buy("eb%d" % win_sel, int(it.price), S.gold >= int(it.price) and S.eqBag.size() < _eq_bag_max())
	# 왼쪽: 영웅별 장비 칸 (전장 먼저, 그다음 백팩)
	_t2(Vector2(310, 284), "가방에서 고르고 영웅의 빈 칸을 눌러요", 16, Color("a99f90"))
	var list := []
	var keys: Array = S.cells.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	for k in keys:
		list.append(_unit(S.cells[k]))
	list.append_array(_bench())
	var ns := _eq_slots()
	for i in mini(6, list.size()):
		var u: Dictionary = list[i]
		var y := 296.0 + i * 51
		var fr := Rect2(310, y, 46, 46)
		draw_rect(fr, Color("17141d"))
		_face(u.id, fr.grow(-2))
		draw_rect(fr.grow(-1), GRADE_COL[Rules.hero_grade_at(D, u.id, u.star) - 1], false, 2.0)
		var on_field := _cell_of(int(u.uid)) >= 0
		_t2(Vector2(365, y + 22), _hname(u.id), 17, INK if on_field else Color("a99f90"))
		if not on_field:
			_t2(Vector2(365, y + 41), "백팩", 14, Color("8d869c"))
		for sl in ns:
			var sr := Rect2(470 + sl * 77, y, 72, 46)
			var it = u.eq[sl] if u.get("eq") is Array and sl < u.eq.size() else null
			draw_rect(sr, Color("120f18"))
			if it == null:
				draw_rect(sr.grow(-1), Color("3b3447"), false, 2.0)
				_t2(Vector2(sr.position.x, y + 31), "+", 19, Color("4a4258"), 72, HORIZONTAL_ALIGNMENT_CENTER, false)
			else:
				draw_rect(sr.grow(-1), _eq_col(it), false, 2.0)
				_t2(Vector2(sr.position.x, y + 29), _eq_name(it), 14, _eq_col(it).lightened(0.3), 72, HORIZONTAL_ALIGNMENT_CENTER)
			btns.append({"rect": sr, "id": "es%d_%d" % [int(u.uid), sl]})
	if list.size() > 6:
		_t2(Vector2(310, 604), "앞 6명만 보여요", 13, Color("8d869c"))


# ───── 초월: 단상 두 개 (본체 · 재료) ─────
func _altar_row2(y: float, units: Array, pick: int, prefix: String, skip: int) -> void:
	for i in units.size():
		var u: Dictionary = units[i]
		var r := Rect2(400 + i * 64, y, 58, 58)
		if r.end.x > 975:
			break
		draw_rect(r, Color("17141d"))
		_face(u.id, r.grow(-3))
		draw_rect(r.grow(-1), GRADE_COL[Rules.hero_grade_at(D, u.id, u.star) - 1], false, 2.0)
		if int(u.uid) == pick:
			draw_rect(r.grow(1), Color("ffd34d"), false, 3.0)
		if int(u.uid) == skip:
			draw_rect(r, Color(0, 0, 0, 0.6))
		else:
			btns.append({"rect": r, "id": prefix + str(int(u.uid))})


func _p2_altar() -> void:
	var ev: Dictionary = S.event
	draw_rect(Rect2(112, 97, 1056, 591), Color(0.04, 0.03, 0.055, 0.5))
	_panel2(Rect2(281, 122, 718, 493))
	_t2(Vector2(281, 156), "초월 제단", 24, INK, 718, HORIZONTAL_ALIGNMENT_CENTER)
	var ped := _tex("res://assets/ui/pedestal.png")
	for k in 2:
		var b := Rect2(306 + k * 340, 174, 328, 212)
		var u = _unit(ev.get("a" if k == 0 else "m", 0))
		draw_rect(b.grow(3), Color("17141d"))
		draw_rect(b, Color(0.17, 0.11, 0.25))
		for j in 6:
			draw_rect(b.grow_individual(-20 - j * 22, -10 - j * 15, -20 - j * 22, -10 - j * 15), Color(0.5, 0.33, 0.75, 0.07))
		draw_rect(b.grow(-2), GRADE_COL[Rules.hero_grade_at(D, u.id, u.star) - 1] if u else Color("5d5470"), false, 4.0)
		if ped:
			draw_texture_rect(ped, Rect2(b.get_center().x - 96, b.position.y + 112, 192, 66), false)
		if u:
			var t := _tex("res://assets/heroes/%s.png" % u.id)
			if t:
				draw_texture_rect(t, Rect2(b.get_center().x - 64, b.position.y + 14, 128, 128), false)
		_t2(Vector2(b.position.x, b.end.y - 12), ("본체" if k == 0 else "재료") + ("  " + _hname(u.id) if u else ""), 19, INK, b.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var field := []
	for c in S.cells:
		field.append(_unit(S.cells[c]))
	_t2(Vector2(306, 430), "본체", 19, Color("a99f90"))
	_altar_row2(394, field, int(ev.get("a", 0)), "am", -1)
	_t2(Vector2(306, 494), "재료", 19, Color("a99f90"))
	_altar_row2(460, _bench(), int(ev.get("m", 0)), "at", int(ev.get("a", 0)))
	var info := _altar_info()
	var t := ""
	if info.ok:
		t = "%s에게 %s의 스킬을 %s" % [_hname(_unit(ev.a).id), _hname(_unit(ev.m).id), "한 번 더 줘요" if info.kind == "up" else "더해요"]
	else:
		t = info.why
	_t2(Vector2(281, 540), t, 17, INK if info.ok else Color("a99f90"), 718, HORIZONTAL_ALIGNMENT_CENTER)
	_btn2(Rect2(552, 550, 176, 52), "초월하기", "tr", info.ok)
	_x2(Vector2(233, 122), "close")
	_ib("leave", Vector2(757, 622), "leave")


func _p2_evloot() -> void:
	var L: Dictionary = _d(S.get("evLoot"))
	var items: Array = L.get("items", [])
	draw_rect(Rect2(112, 97, 1056, 591), Color(0.04, 0.03, 0.055, 0.5))
	var h := 180.0 + maxi(1, items.size()) * 32
	var r := Rect2(390, roundf(392 - h / 2), 500, h)
	_panel2(r)
	_t2(Vector2(r.position.x, r.position.y + 48), str(L.get("title", "")), 24, Color("ffe27a"), 500, HORIZONTAL_ALIGNMENT_CENTER)
	if items.is_empty():
		_t2(Vector2(r.position.x, r.position.y + 110), "얻은 것이 없어요", 19, INK, 500, HORIZONTAL_ALIGNMENT_CENTER)
	for i in items.size():
		_t2(Vector2(r.position.x, r.position.y + 106 + i * 32), str(items[i]), 19, Color("ffd34d"), 500, HORIZONTAL_ALIGNMENT_CENTER)
	_btn2(Rect2(563, r.end.y - 76, 155, 52), "확인", "evok")


func _p2_merc() -> void:
	var o: Dictionary = S.evOffer
	var star := int(o.get("star", 1))
	_p2_rbox("떠돌이 용병이 함께 가고 싶어해요", ["h:" + str(o.id) + (":%d" % star if star > 1 else "")], 0, 0.0, [], "")
	draw_rect(Rect2(415, 458, 452, 72), Color(0.165, 0.145, 0.2, 1))
	_btn2(Rect2(471, 547, 165, 52), "영입 %dG" % int(o.price), "hire", S.gold >= int(o.price), "yellow", 19)
	_btn2(Rect2(644, 547, 165, 52), "거절", "nohire", true, "gray")
