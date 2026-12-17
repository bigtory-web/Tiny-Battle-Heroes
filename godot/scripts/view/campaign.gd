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
const GRADE_COL := [Color("d9dde8"), Color("5fcf6a"), Color("4fa3ff"), Color("ffb02e")]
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
var motion := {}           # 동작 uid -> {atk, lunge, cast, lean, dust, dt, grave}
var ult_pops := []         # 머리 위 궁극기 아이콘 {uid, id, el, t, off}
var ult_cuts := {"A": [], "E": []}   # 궁극기 컷인, 앞이 가장 새것 {id, side, grade, el, name, ult, t}
var dps_rel := [false, false]        # DPS 창이 유물 쪽을 보는지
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
var rel_sel := -1       # 상세 창을 연 내 유물 칸
var walk_t := -1.0      # 다음 판으로 걸어가는 연출이 시작되고 지난 시간 (-1 = 없음)
var walk_stage := -1
var test_menu := ""     # 열려 있는 시험 버튼 목록: jump, event, tool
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
var meta_back := "chsel"
const GAME_SIZE := Vector2i(880, 496)   # 판 화면: 왼쪽 백팩 + 전장 720 + 오른쪽 버튼 줄
const GAME_POS := Vector2(80, 14)       # 전장 좌표계(0, FY)가 놓이는 자리
var dps_on := true
var dex_open := false
var dex_tab := 0
var dex_sel := ""
var amb = preload("res://scripts/view/amb.gd").new()
var leave_arm := ""   # 떠나기를 한 번 누른 이벤트 판 ("스테이지:종류"). 다른 곳을 누르면 풀림
var eq_pick := {}   # 상세 창에서 고른 장비 칸 {uid, i}
var det_clip: Control   # 상세 창의 스킬 줄: 넘치면 그 안에서 밀어 본다
var det_args := {}
var det_scroll := 0.0
var det_drag := -1.0
var mm_t0 := -1   # 미믹 결과 창이 뜬 시각(ms)
var tr_done := {}   # 초월 결과 창 {uid, mid, t0}
var dex_f := {}   # 도감 필터 {g, job, race, el}
var face_cache := {}
var pv_key := 0
var pv_units: Array = []   # 편성 그대로 만든 전투의 [아군, 적] 유닛 (위 막대·상세 창용)


func _ready() -> void:
	add_child(sfx)
	det_clip = Control.new()
	det_clip.clip_contents = true
	det_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	det_clip.visible = false
	det_clip.draw.connect(_det_draw)
	add_child(det_clip)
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
	up_pan = Vector2.ZERO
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
	phase = "prep"
	R = {}
	_refresh_stage()
	_save()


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
	return ev is Dictionary and (NPC.has(ev.kind) or (ev.kind == "campfire" and ev.has("ids"))) and Rules.is_event_stage(D, ev.kind)


func _leave_key() -> String:
	return "%d:%s" % [int(S.stage), _ev_kind()]


## 이 이벤트에서 뭔가 했는지 (HTML판 evActed)
func _ev_acted() -> bool:
	var ev: Dictionary = _d(S.get("event"))
	match _ev_kind():
		"altar": return int(ev.get("used", 0)) > 0
		"groll": return ev.has("left") and int(ev.left) < Rules.groll_spins(D, _plv())
		"merchant": return not ev.get("sold", []).is_empty() or int(ev.get("rerolls", 0)) > 0
		"swampShop", "crystalShop": return not ev.get("bought", []).is_empty() or int(ev.get("rerolls", 0)) > 0
		"campfire": return not ev.get("got", []).is_empty()
		"dais": return JS.truthy(ev.get("dsDone"))
	return false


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
		var died := []
		for e in battle.log:
			if e.kind == "die":
				died.append(e.uid)
		var order: Array = battle.E.duplicate()
		order.sort_custom(func(a, b): return died.find(a.uid) < died.find(b.uid))
		var caught := []
		var miss := []
		for x in order:
			var id := "mimic:g2" if x.id == "mimic" and int(x.slot) % 2 else str(x.id)
			(miss if x.alive or JS.truthy(x.get("escaped")) else caught).append(id)
		S.evLoot = {"m": caught, "miss": miss, "loot": Rules.mob_loot(st, r.units)}
		mm_t0 = -1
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
			phase = "prep"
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
			_camp_done()
		"dais":
			if take:   # 깐 뒤에도 판에 남아 인사하고, 떠나기로 나간다
				S.event.dsDone = true
				phase = "prep"
				_save()
			else:
				_finish_event()
		"groll":
			phase = "groll"
			_save()
		_:
			_finish_event()


## 모닥불 끝. 새 판 시작 모닥불이면 덤 영웅을 전장 빈 칸(없으면 백팩)에 (원작 finishCamp)
func _camp_done() -> void:
	var ev: Dictionary = S.event
	if ev.get("start"):
		var stars := []
		var ex: Array = load("res://scripts/core/bot.gd").start_extras(D, rf, ev.get("got", []), stars)
		for i in ex.size():
			_recruit(ex[i], int(JS.orv(stars[i], 1)))
	_next_event(false)
	_enter_stage()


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
	_save()


func _ev_line(kind: String, which: String) -> String:
	var L = JS.g(JS.g(D.events.get("lines"), kind), which)
	return str(L[randi() % L.size()]) if L is Array and L.size() > 0 else ""


func _ev_name(kind: String) -> String:
	return str(_d(JS.g(D.events.get("info"), kind)).get("name", kind))


func _open_event() -> void:
	var ev: Dictionary = S.event
	match ev.kind:
		"campfire":
			_open_camp()
			return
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
	S.erase("evOffer")
	S.erase("evLoot")
	_next_event(false)
	_restock()
	R = {}
	_enter_stage()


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
	tr_done = {"uid": int(res.unit.uid), "mid": str(mid), "t0": Time.get_ticks_msec()}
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
	var sz := Vector2i(1280, 720)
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
	if phase == "prep" or phase == "slots" or phase == "chsel":
		var now_stage: int = int(S.stage) if phase == "prep" else -1
		if walk_stage >= 0 and now_stage == walk_stage + 1:
			walk_t = 0.0
		walk_stage = now_stage
	if walk_t >= 0:
		walk_t += delta
		if walk_t > 1.6 + 0.1 * st.get("team", []).size():
			walk_t = -1.0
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
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.ctrl_pressed and (ev.keycode == KEY_C or ev.physical_keycode == KEY_C) and OS.is_debug_build():
		_screenshot()
		return
	if phase == "meta" and _up_input(ev):
		return
	if _det_input(ev):
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = make_input_local(ev).position
		if ev.pressed:
			for b in btns:
				if b.rect.has_point(pos):
					_press(b.id)
					return
			leave_arm = ""
			if test_menu != "":
				test_menu = ""
				return
			if phase == "prep" and not dex_open:
				if _detail_open() and Rect2(783, 174, 368, 505).has_point(pos):
					return
				if _rel_open() and _rel_rect().has_point(pos):
					return
				rel_sel = -1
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


## 개발 실행에서만: Ctrl+C = 지금 화면을 프로젝트의 스크린샷/ 폴더에 PNG로 저장하고 클립보드에도 넣는다
func _screenshot() -> void:
	var img := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://").path_join("../스크린샷").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	var t := Time.get_datetime_dict_from_system()
	var path := "%s/%04d-%02d-%02d_%02d%02d%02d_%03d.png" % [dir, t.year, t.month, t.day, t.hour, t.minute, t.second, Time.get_ticks_msec() % 1000]
	var ok := img.save_png(path) == OK
	if ok and OS.get_name() == "Windows":
		# Godot에는 그림 클립보드 쓰기가 없어 윈도우에 맡긴다(기다리지 않음)
		OS.create_process("powershell", ["-NoProfile", "-STA", "-WindowStyle", "Hidden", "-Command", "Add-Type -AssemblyName System.Windows.Forms,System.Drawing; [Windows.Forms.Clipboard]::SetImage([Drawing.Image]::FromFile('%s'))" % path.replace("'", "''")])
	# 따로 띄우는 글: 어느 화면에서든 보이고 다음 캡처 전에 사라진다
	var lay := CanvasLayer.new()
	lay.layer = 128
	var l := Label.new()
	l.text = " 찰칵! 스크린샷/%s " % path.get_file() if ok else " 화면 저장 실패 "
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", 12)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.8)
	l.add_theme_stylebox_override("normal", box)
	l.position = Vector2(6, 6)
	lay.add_child(l)
	add_child(lay)
	var tw := lay.create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(lay.queue_free)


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
	if id != "leave":
		leave_arm = ""
	if id.begins_with("dq"):
		sfx.play("click", -6.0)
		_eq_detail_press(id)
		return
	if id.begins_with("dxf:"):
		sfx.play("click", -6.0)
		var fp := id.split(":")
		if str(dex_f.get(fp[1], "")) == fp[2]:
			dex_f.erase(fp[1])
		else:
			dex_f[fp[1]] = fp[2]
		return
	if id.begins_with("dpt"):
		sfx.play("click", -6.0)
		dps_rel[int(id[3])] = id[4] == "1"
		return
	if id.begins_with("z"):
		sfx.play("click", -6.0)
		_test_press(id)
		return
	test_menu = ""
	if walk_t >= 0 and walk_t < 0.7 and id in ["fight", "evopen", "leave"]:
		return
	sfx.play("click", -6.0)
	if id.begins_with("rx"):
		if id == "rxsell" and _rel_open():
			_sell_skill(rel_sel)
			rel_sel = -1
		else:
			rel_sel = int(id.substr(2)) if id != "rxclose" else -1
			sel_uid = 0
		return
	if id != "":
		rel_sel = -1
	if id.begins_with("chf"):
		ch_feat = int(id.substr(3))
		return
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
		"dextab0", "dextab1", "dextab2", "dextab3", "dextab4":
			dex_tab = int(id.right(1))
			dex_sel = ""
			dex_f = {}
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
			up_pan = Vector2.ZERO
			up_list = false
			up_scroll = 0.0
		"upmenu": up_list = not up_list
		"mclose": phase = meta_back
		"pclose": phase = "prep"
		"evopen": _open_event()
		"leave":
			if not _ev_acted() and leave_arm != _leave_key():
				leave_arm = _leave_key()
				return
			leave_arm = ""
			if _ev_kind() == "campfire":   # 상점은 다시 채우지 않는다(룰렛에서 안 받은 것과 같게)
				_camp_done()
			else:
				_finish_event()
		"spin": _groll_spin()
		"tr": _altar_do()
		"hire": _hire()
		"nohire":
			S.erase("evOffer")
			_enter_stage()
		"evok":
			for k in _d(S.get("evLoot")).get("loot", []):
				_grant_key(k, true)
			S.erase("evLoot")
			_enter_stage()
		"trok":
			tr_done = {}
			phase = "prep"
			_save()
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
			elif id.begins_with("mu"):
				var m := _prog()
				var st0 := {"medals": m.medals, "nodes": m.nodes}
				var nid := id.substr(2)
				var bought := Rules.meta_buy(D, st0, nid)
				if bought or Rules.meta_status(D, m.nodes, nid) != "max":
					up_fx = {"id": nid, "t": Time.get_ticks_msec(), "ok": bought}
				if bought:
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


func _draw() -> void:
	_layout()
	btns = []
	det_clip.visible = false
	match phase:
		"slots": _p2_slots()
		"chsel":
			if not D.is_empty():
				_p2_chsel()
		"meta":
			if not D.is_empty():
				_p2_meta()
		_:
			if not D.is_empty():
				_draw_prep2()


const HEX := [Vector2(0, -27), Vector2(38, -13), Vector2(38, 13), Vector2(0, 27), Vector2(-38, 13), Vector2(-38, -13)]
const HEX_LINE := [Color(1, 0.5, 0.19, 0.58), Color(1, 0.91, 0.55, 0.30), Color(0.27, 0.47, 1, 0.58)]


func _hex(p: Vector2, fill: Color, line: Color, lw := 1.0) -> void:
	var pts := PackedVector2Array()
	for q in HEX:
		pts.append(p + q)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, line, lw)


## 미믹 색깔별 그림
func _eid(e) -> String:
	if str(e.id) == "mimic" and JS.truthy(e.get("blue")):
		return "mimicBlue"
	return str(e.id)


## 이벤트 캐릭터: HTML판처럼 적 쪽 가운데 칸에 서고 머리 위에 말풍선
func _draw_npc() -> void:
	var ev: Dictionary = S.event
	var foot := Vector2(888.5, 523)
	var t := _tex("res://assets/events/%s.png" % NPC.get(ev.kind, ""))
	var sz := 51.0 if ev.kind == "dais" else 77.0
	var bob := roundf(3.0 * (1.0 - cos(Time.get_ticks_msec() / 1600.0 * TAU))) if ev.kind == "fairy" else 0.0
	# HTML판은 모두 좌우를 뒤집어 내 쪽(왼쪽)을 봐요
	var dst := Rect2(foot.x - sz / 2, foot.y - sz - bob, -sz, sz)
	if t and str(NPC.get(ev.kind, "")).ends_with("_anim"):
		var h := float(t.get_height())
		var fr := int(Time.get_ticks_msec() / 250) % 8   # 8칸을 2초에 한 바퀴
		draw_texture_rect_region(t, dst, Rect2(fr * h, 0, h, h))
	elif t:
		draw_texture_rect(t, dst, false)
	_ev_bubble(foot, sz)


## 둘러앉는 자리: 왼쪽·오른위·오른아래 먼저, 그다음 왼위·오른쪽·왼아래 (HTML판 CF_POS)
const CF_FEET := [Vector2(758, 523), Vector2(952, 455), Vector2(952, 591), Vector2(824, 455), Vector2(1016, 523), Vector2(824, 591)]


func _draw_camp() -> void:
	var ev: Dictionary = S.event
	var list := [{"foot": Vector2(888.5, 523), "id": ""}]
	for i in mini(ev.ids.size(), CF_FEET.size()):
		if not ev.get("got", []).has(ev.ids[i]):
			var sv := int(JS.orv(ev.stars[i] if i < ev.get("stars", []).size() else null, 1))
			list.append({"foot": CF_FEET[i], "id": str(ev.ids[i]), "flip": i in [1, 2, 4], "g": Rules.hero_grade_at(D, ev.ids[i], sv)})
	list.sort_custom(func(a, b): return a.foot.y < b.foot.y)
	for x in list:
		if x.id == "":
			var t := _tex("res://assets/events/ev_campfire.png")
			if t:
				var h := float(t.get_height())
				draw_texture_rect_region(t, Rect2(x.foot.x - 43, x.foot.y - 77, 87, 87), Rect2(int(Time.get_ticks_msec() / 180) % 3 * h, 0, h, h))
		else:
			_spr2(x.id, x.foot, x.flip, x.g)
	_ev_bubble(CF_FEET[1], 77.0)


## 이벤트 대사: 나타나고 잠깐 뒤 한 번(enter), 뭔가 하고 창을 닫은 뒤 한 번(done). 한 글자씩 (원작 spkSay)
var spk_key := ""
var spk_at := 0   # 말할 때를 기다리기 시작한 시각(ms)
var spk_t0 := -1   # 타이핑 시작 시각(ms), 불러온 말이면 -1


func _ev_bubble(foot: Vector2, sz: float) -> void:
	var ev: Dictionary = S.event
	var now := Time.get_ticks_msec()
	var key := _leave_key()
	if key != spk_key:
		spk_key = key
		spk_at = now
		spk_t0 = -1
	if phase != "prep":
		spk_at = now
		return
	var said: Dictionary = _d(ev.get("said"))
	var when := "enter" if not said.has("enter") else ("done" if not said.has("done") and _ev_acted() else "")
	if when == "":
		spk_at = now
	elif now - spk_at >= 900:
		said[when] = 1
		ev.said = said
		ev.line = _ev_line(ev.kind, when)
		spk_t0 = now
		_save()
	var line := str(ev.get("line", "")) if said.has("enter") else ""
	if line == "":
		return
	var shown := line
	if spk_t0 >= 0:
		var ms := 220 if line.replace(".", "").strip_edges() == "" else 70
		shown = line.substr(0, (now - spk_t0) / ms)
	var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 38
	var r := Rect2(roundf(minf(foot.x - w / 2, 1140 - w)), roundf(foot.y - sz - 58), w, 46)
	draw_rect(r, Color("17141d"))
	draw_rect(r.grow(-4), Color("fff8e6"))
	draw_colored_polygon(PackedVector2Array([Vector2(foot.x - 10, r.end.y - 1), Vector2(foot.x + 10, r.end.y - 1), Vector2(foot.x, r.end.y + 11)]), Color("17141d"))
	if shown != "":
		_t2(Vector2(r.position.x + 19, r.position.y + 31), shown, 19, Color("3a2410"), -1, HORIZONTAL_ALIGNMENT_LEFT, false)


var ring_cache := {}


## 테두리 그림을 쓸 크기로 부드럽게 줄여 둠 (그대로 줄이면 계단이 짐)
func _ring_tex(name: String, px: int) -> Texture2D:
	var k := "%s%d" % [name, px]
	if not ring_cache.has(k):
		var im: Image = _tex("res://assets/ui/relic/%s.png" % name).get_image()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		im.resize(px, px, Image.INTERPOLATE_LANCZOS)
		if name.ends_with("glow"):   # 빛은 모양만 쓰고 색은 등급색으로
			for y in px:
				for x in px:
					im.set_pixel(x, y, Color(1, 1, 1, im.get_pixel(x, y).a))
		ring_cache[k] = ImageTexture.create_from_image(im)
	return ring_cache[k]


func _relic_icon(id, r: Rect2, g: int) -> void:
	var col: Color = GRADE_COL[g - 1]
	draw_rect(r, Color("17141d"))
	draw_rect(r.grow(-0.75), col, false, 1.5)
	var px := int(roundf(r.size.x * 0.9))
	var q := Rect2((r.get_center() - Vector2(px, px) / 2).round(), Vector2(px, px))
	draw_texture_rect(_ring_tex("relic_ring2", px), q, false)
	draw_texture_rect(_ring_tex("relic_ring2_glow", px), q, false, col)
	var t := _tex("res://assets/ui/relic/skill_%s.png" % id)
	if t:
		draw_texture_rect(t, q.grow(-px / 6.0), false)
	else:
		_txt(Vector2(r.position.x, r.get_center().y + 4), _sname(id).left(2), 10, Color.WHITE, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _skill_desc(id) -> String:
	var sd := _d(GameDB.skill_by_id(D, id))
	return str(sd.get("desc", "")).replace("{a}", _num(JS.num(sd.get("amount")) * 100)).replace("{d}", _num(sd.get("dur", ""))).replace("{m}", _num(sd.get("max", "")))


func _num(v) -> String:
	if v is float or v is int:
		var x := snappedf(float(v), 0.01)
		return str(int(x)) if is_equal_approx(x, roundf(x)) else str(x)
	return str(v)


## 얼굴 아이콘: 그림의 머리 꼭대기를 찾아 위 3%에 두고 2.05배로 (화면규칙 공7)
func _face(id, r: Rect2, flip := false) -> void:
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
	draw_texture_rect_region(t, Rect2(r.position, Vector2(-r.size.x, r.size.y)) if flip else r, face_cache[id])


## DPS 창의 궁극기 횟수 앞 번개 (HTML판 BOLT)
func _bolt(p: Vector2) -> void:
	var pts := PackedVector2Array()
	for q in [[3, 0], [7, 0], [5, 4], [7, 4], [2, 11], [3, 6], [0, 6], [3, 0]]:
		pts.append(p + Vector2(q[0], q[1]) * 1.45)
	draw_polyline(pts, Color("17141d"), 2.6)
	draw_colored_polygon(pts.slice(0, 7), Color("ffd34d"))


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


func _detail_open() -> bool:
	return phase == "prep" and sel_uid > 0 and _unit(sel_uid) != null and not (drag != null and drag.start.distance_to(drag.pos) > 6)


func _key_label(key: String) -> Dictionary:
	var p := Rules.loot_parse(key)
	if p.type == "h":
		return {"name": _hname(p.id), "grade": Rules.hero_grade_at(D, p.id, p.get("star", 1)), "id": p.id}
	if p.type == "s":
		return {"name": _sname(p.id), "grade": Rules.skill_grade(D, p.id)}
	if p.type == "p":
		return {"name": _pad_name(p.id), "grade": 0, "pad": p.id}
	return {"name": "%d G" % p.amt, "grade": 0}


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


func _mo(uid: int) -> Dictionary:
	if not motion.has(uid):
		motion[uid] = {"atk": 0.0, "lunge": 0.0, "cast": 0.0, "lean": 0.0, "dust": [], "dt": 0.0, "grave": 0.0}
	return motion[uid]


# ───── 궁극기 아이콘 팝업·컷인, 묘비 (HTML판 drawUltPops·ultCutIn·drawGrave) ─────
const ULT_NAMES := {"taunt": "도발", "teamShield": "수호의 방패", "strike": "강타", "multi": "연속 베기", "backstab": "그림자 습격", "snipe": "저격", "chain": "연쇄 번개", "healAll": "숲의 노래", "haste": "북소리", "teamDefUp": "철벽", "defUp": "철벽", "healPctAll": "회복", "selfHeal": "회복", "chillEnergy": "해일"}
const AK1 := 1020.0 / 720.0   # HTML판 전장 1점 = 화면 몇 점


func _ult_show(u: BattleUnit) -> void:
	var same := 0
	for p in ult_pops:
		if int(p.uid) == u.uid and float(p.t) < 0.05:
			same += 1
	ult_pops.append({"uid": u.uid, "id": str(u.id), "el": str(u.el), "t": 0.0, "off": same})
	var kind := str(_d(u.h.get("ult")).get("kind", ""))
	var un := str(u.h.get("ultName", ""))
	if un == "":
		un = str(ULT_NAMES.get(kind, ""))
	if un == "" and kind == "aoe":
		un = str({"rain": "화살비", "frost": "눈보라", "flame": "대폭발"}.get(str(u.id), "광역"))
	var L: Array = ult_cuts[u.side]
	L.push_front({"id": str(u.id), "side": u.side, "grade": clampi(u.grade, 1, 4), "el": str(u.el), "name": str(u.h.get("name", "")), "ult": un, "t": 0.0})
	if L.size() > 3:
		L.resize(3)


func _p2_ult_pops() -> void:
	for p in ult_pops:
		var u := _bu(p.uid)
		if u == null:
			continue
		var foot := BT + _bfoot(u) * BK
		var k: float = p.t
		var sc: float = 0.3 + k / 0.12 if k < 0.12 else (1.3 - (k - 0.12) / 0.1 * 0.3 if k < 0.22 else 1.0)
		var al := 1.0
		var rise := 0.0
		if k > 0.55:
			var q := (k - 0.55) / 0.3
			al = 1 - q
			rise = q * 7
		var c := Vector2(foot.x + int(p.off) * 34 * AK1, foot.y - (115.0 if u.boss else 77.0) - (8 + rise) * AK1).round()
		var sz := roundf(24 * AK1 * sc)
		var r := Rect2(c - Vector2(sz, sz) / 2, Vector2(sz, sz))
		draw_rect(r.grow(5.5), Color(ELC.get(p.el, Color("f3e6c4")), al))
		draw_rect(r.grow(3), Color(0.09, 0.08, 0.11, 0.92 * al))
		var t := _tex("res://assets/ui/ult/%s.png" % p.id)
		if t:
			draw_texture_rect(t, r, false, Color(1, 1, 1, al))


func _p2_ult_cuts() -> void:
	for side in ult_cuts:
		var L: Array = ult_cuts[side]
		for n in range(L.size() - 1, -1, -1):
			var c: Dictionary = L[n]
			var age: float = c.t
			var al := clampf((1.38 - age) / 0.28, 0, 1) * (0.8 if n > 0 else 1.0)
			var sc := 0.68 if n > 0 else 1.0
			var sz := Vector2(251, 75) * sc
			var slide := 1.0 - floorf(clampf(age / 0.17, 0, 1) * 4) / 4
			var right: bool = side == "E"
			var y := 212.0 + (0.0 if n == 0 else (59.0 + (n - 1) * 41.0) * AK1)
			var x := (1156.0 - sz.x + slide * sz.x) if right else (123.0 - slide * sz.x)
			var r := Rect2(Vector2(x, y).round(), sz)
			var cut := 20.0 * sc
			var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x - cut, r.end.y), Vector2(r.position.x, r.end.y)])
			if right:
				pts = PackedVector2Array([r.position + Vector2(cut, 0), Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
			draw_colored_polygon(pts, Color(Color("231c30"), al))
			var ec: Color = ELC.get(c.el, Color("ffd34d"))
			var x0 := r.end.x if right else r.position.x
			var x1 := x0 + r.size.x * (-0.7 if right else 0.7)
			draw_polygon(PackedVector2Array([Vector2(x0, r.position.y + 4), Vector2(x1, r.position.y + 4), Vector2(x1, r.end.y - 4), Vector2(x0, r.end.y - 4)]), PackedColorArray([Color(ec, 0.45 * al), Color(ec, 0), Color(ec, 0), Color(ec, 0.45 * al)]))
			var g: Color = Color(GRADE_COL[int(c.grade) - 1], al)
			draw_rect(Rect2(pts[0], Vector2(pts[1].x - pts[0].x, 4 * sc)), g)
			draw_rect(Rect2(Vector2(pts[3].x, r.end.y - 4 * sc), Vector2(pts[2].x - pts[3].x, 4 * sc)), g)
			var fs := 59.0 * sc
			var fr := Rect2(Vector2(r.end.x - 9 * sc - fs if right else r.position.x + 9 * sc, r.position.y + 8 * sc), Vector2(fs, fs))
			draw_rect(fr, Color(Color("17141d"), al))
			if al > 0.35:
				_face(c.id, fr.grow(-2), right)
				var tx := r.position.x + (24 * sc if right else 78 * sc)
				var tw := r.size.x - 102 * sc
				var ha := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
				_t2(Vector2(tx, r.position.y + 32 * sc), c.name, int(16 * sc), g, tw, ha)
				_t2(Vector2(tx, r.position.y + 57 * sc), c.ult, int(21 * sc), Color(1, 1, 1, al), tw, ha)


func _p2_grave(u: BattleUnit) -> void:
	var A: Dictionary = D.battle.arena
	var foot := (BT + Vector2(u.x, clampf(u.y, float(A.yMin), float(A.yMax)) + OFF + FOOT + FY) * BK).round()
	var t := _tex("res://assets/heroes/rip.png")
	if t == null:
		return
	var k := minf(1.0, float(_mo(u.uid).grave) / 0.28)
	var dy := -(1 - k / 0.7) * 18 if k < 0.7 else -sin((k - 0.7) / 0.3 * PI) * 4
	var S0 := (115.0 if u.boss else 77.0) / AK1
	var sg: float = t.get_width() * maxf(1.0, roundf(S0 * 0.7 / t.get_width())) * AK1
	var r := Rect2(Vector2(foot.x - sg / 2, foot.y + S0 * 0.04 * AK1 - sg + dy * AK1).round(), Vector2(sg, sg))
	var a := minf(1.0, 0.3 + k)
	_hero_white("rip", Vector2.ZERO, false, 0.0)
	var w: Texture2D = wsil.get("res://assets/heroes/rip.png")
	if w:
		for d in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:
			draw_texture_rect(w, Rect2(r.position + d, r.size), false, Color(Color("5fc85a") if u.side == "A" else Color("e0554f"), a))
	draw_texture_rect(t, r, false, Color(1, 1, 1, a))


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
					fx.dmg(bp + Vector2(0, -48) / 1.2, str(amt), "burn", Color("ffd04a"), Color("ff3a1a"), 13, 0.8)
					continue
				var zsrc := pzones.filter(func(z): return int(z.src) == a.uid)
				if not zsrc.is_empty():   # 바닥 효과 피해: 화살·베기 없이 숫자만
					var zc := Color("ff9a3a") if zsrc[0].k == "ember" else Color("8ee06a")
					fx.dmg(bp + Vector2(0, -56) / 1.2, str(amt), "skill", zc, zc, 16, 0.85)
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
				var more := clampi(roundi((amt / maxf(1.0, float(a.atk)) - 1) * 4), 0, 8)   # 피해가 클수록 크게
				var size := (24 if crit else (18 if mag else 14)) + more
				var kind := "crit" if crit else (("frost" if str(a.el) == "water" else "skill") if mag else "hit")
				var melee: bool = a.range == "melee"
				var auid := a.uid
				var buid := b.uid
				var land := func():
					sfx.play("crit" if crit else ("magic" if mag else "hit"), 0.0 if crit else -4.0)
					fx.play("hit", bp, 1.0 if crit else 0.7)
					_hit_stop(buid, 0.18 if crit else 0.13, 1.0)   # 맞은 쪽 멈칫+번쩍
					if melee:
						_hit_stop(auid, 0.07, 0.0)                  # 근접 공격자도 짧게 멈칫
					_combo_pop(cg, cn, amt, bp + Vector2(0, -56) / 1.2, txt, col, size, kind)
				_mo(auid).atk = 0.4
				var mm := str(ev.get("mm", ""))
				if a.range == "melee" and mm != "spit":
					_mo(auid).lunge = 0.18
					sfx.play("slash", -6.0)
					fx.play("slash", bp, 1.0, a.x > b.x, 1.4)
					land.call()
				else:
					sfx.play("shoot", -8.0)
					var shot := str(a.h.get("shot", ""))
					var wait := 0.0
					if _tex("res://assets/heroes/%s_anim.png" % a.id) != null:
						wait = 0.2 if shot in ["arrow", "firearrow", "bullet"] else 0.1
					var sk := "spit" if mm == "spit" else ("leaf" if str(a.id) == "frog" else shot)
					fx.shoot(_bfoot(a), bp, ELC.get(str(a.el), Color("ffd34d")), land, wait, sk, str(a.id) == "cannon")
			"heal":
				var hu := _bu(ev.get("to"))
				if hu and int(JS.num(ev.get("amt"))) > 0:
					sfx.play("heal", -8.0)
					fx.dmg(_bfoot(hu) + Vector2(0, -60) / 1.2, "+%d" % int(JS.num(ev.amt)), "heal", Color("e9ffd8"), Color("4fd86a"), 15, 1.1)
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
					fx.pop(_bfoot(eu) + Vector2(0, -66) / 1.2, "펑!", Color("d8d2c4"), 15)
			"crystalOff":
				var cu := _bu(ev.get("uid"))
				if cu:
					fx.play("poof", _bfoot(cu), 0.9)
					fx.pop(_bfoot(cu) + Vector2(0, -72) / 1.2, "수정 꺼짐", Color("b9b4c6"), 14, 1.1)
			"ult":
				var u := _bu(ev.get("uid"))
				if u == null:
					continue
				var uk := str(ev.get("ult", ""))
				_hit_stop(u.uid, 0.11, 0.3)
				_mo(u.uid).atk = 0.4
				_mo(u.uid).cast = 0.32
				sfx.play("ult", -3.0)
				_ult_show(u)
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
	motion = {}
	ult_pops = []
	ult_cuts = {"A": [], "E": []}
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
		var M := _mo(u.uid)
		M.grave = 0.0 if u.alive else float(M.grave) + el
		var hs = hstop.get(u.uid)
		if hs == null or float(hs.t) <= 0:
			M.lunge = float(M.lunge) - el
		M.atk = float(M.atk) - el
		M.cast = float(M.cast) - el
		var mv: bool = u.moving and u.alive
		M.lean = clampf(float(M.lean) + el * (9.0 if mv else -9.0), 0.0, 1.0)
		M.dt = float(M.dt) - el
		for d in M.dust:
			d.t = float(d.t) - el
		M.dust = M.dust.filter(func(d): return d.t > 0)
		if mv and float(M.dt) <= 0:
			M.dt = 0.05
			M.dust.append({"p": (BT + _bfoot(u) * BK) + Vector2(-u.face * (8 + randf() * 11), -1 - randf() * 4), "t": 0.38, "vy": -13 - randf() * 11})
		var has: bool = u.shield > 1 and u.alive
		if had_sh.get(u.uid, false) and not has and u.alive:
			brk[u.uid] = 0.24   # 보호막이 깨지는 4장
			sfx.play("shield_break", -6.0)
		had_sh[u.uid] = has
		if not u.alive:
			brk[u.uid] = 0.0
	for p in ult_pops:
		p.t += el
	ult_pops = ult_pops.filter(func(p): return p.t < 0.85)
	for side in ult_cuts:
		for c in ult_cuts[side]:
			c.t += el
		ult_cuts[side] = ult_cuts[side].filter(func(c): return c.t < 1.38)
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
func _combo_pop(cg: Dictionary, n: int, amt: int, pos: Vector2, txt: String, col: Color, size: int, kind: String) -> void:
	cg.sum = int(cg.sum) + amt
	var crit := kind == "crit"
	var c2: Color = Color("ff7a1a") if crit else (Color("6fc4ff") if kind == "frost" else col)
	if kind == "frost":
		col = Color("dff6ff")
	var life: float = {"crit": 1.0, "skill": 0.85, "frost": 0.95}.get(kind, 0.75)
	if n == 1:
		cg.base = pos
		cg.pops = [fx.dmg(pos, txt, kind, col, c2, size, life)]
		return
	for q in cg.pops:
		if q.fx != "combo":
			q.crit = q.fx == "crit"
			_as_combo(q)
			q.life = 0.8
		q.pos.y -= size * 0.8
		q.life = maxf(float(q.life), 0.8)
	var o := fx.pop(Vector2(cg.pops[0].pos.x, cg.base.y), txt, col, size, 1.0)
	o.merge({"c2": c2, "x0": cg.base.x, "dir": 1.0, "crit": crit})
	_as_combo(o)
	cg.pops.append(o)
	cg.tok = int(cg.tok) + 1
	var tok: int = cg.tok
	fx.after(0.42, func():
		if cg.tok != tok or battle == null:
			return
		var top: Vector2 = cg.pops[0].pos
		fx.dmg(Vector2(cg.base.x, minf(top.y, cg.base.y) - 17), "=%d" % int(cg.sum), "sum", Color.WHITE, Color("ffd34d"), 17, 0.8))


func _as_combo(q: Dictionary) -> void:
	q.fx = "combo"
	q.rot = 0.0
	q.max = 1.0
	q.life = 1.0
	if not q.crit:
		q.col = Color("ffc4ee")
		q.c2 = Color("ff4fb0")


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


func _p2_leave_warn() -> void:
	for b in btns:
		if b.id == "leave":
			var br: Rect2 = b.rect
			var t := "아무 행동도 하지 않으셨습니다. 한 번 더 터치하면 이벤트를 스킵합니다."
			var ts: Vector2 = font_b.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, 262, 16)
			var r := Rect2(br.end.x - 286, br.position.y - ts.y - 16 - 10, 286, ts.y + 16)
			draw_rect(r, Color("17141d"))
			draw_rect(r.grow(-1.5), Color("ffd34d"), false, 3.0)
			draw_colored_polygon(PackedVector2Array([Vector2(br.get_center().x - 8, r.end.y), Vector2(br.get_center().x + 8, r.end.y), Vector2(br.get_center().x, r.end.y + 8)]), Color("ffd34d"))
			draw_multiline_string(font_b, r.position + Vector2(12, 8 + font_b.get_ascent(16)), t, HORIZONTAL_ALIGNMENT_LEFT, 262, 16, -1, Color("fff8e6"))
			return


## 판 화면 하나: 틀 → 전장 → 유닛 → 위 막대·유물·HUD·옆 버튼 → 창·팝업
func _draw_prep2() -> void:
	var prep: bool = phase == "prep" and not dex_open
	var fighting: bool = phase == "battle" and battle != null
	draw_texture(_h("chrome"), Vector2.ZERO)
	_p2_field()
	var dragging: bool = drag != null and drag.start.distance_to(drag.pos) > 6
	if fighting:
		_p2_battle()
	else:
		_p2_board(dragging)
	if not dex_open and S.get("event") is Dictionary and S.stage < Rules.stage_count(D) and not _walking():
		amb.draw(self, font_b if font_b else font, _ev_kind(), fighting)
	_p2_bars()
	if fighting:
		_p2_ult_cuts()
	if fighting and dps_on:
		_p2_dps()
	_p2_relics()
	_p2_hud()
	_p2_side()
	_p2_cry_pot()
	if prep:
		var full_ok: bool = not S.cells.is_empty()
		if _ev_stage():
			var open_btn: String = {"altar": "transcend", "groll": "groll_btn"}.get(_ev_kind(), "talk")
			if _ev_kind() == "dais" and _ev_acted():
				draw_texture(_h(open_btn), Vector2(533, 614), Color(0.5, 0.5, 0.5))
			else:
				_ib(open_btn, Vector2(533, 614), "evopen")
			if _ev_kind() == "campfire" and S.units.is_empty():   # 영웅이 없으면 먼저 말 걸기
				draw_texture(_h("leave"), Vector2(757, 614), Color(0.5, 0.5, 0.5))
			else:
				_ib("leave", Vector2(757, 614), "leave")
		else:
			_ib("fight_on" if full_ok else "fight_off", Vector2(552, 613), "fight", full_ok)
		if _detail_open():
			var n0 := btns.size()
			_p2_detail(Vector2(783, 174), _unit(sel_uid), true)
			var mine := btns.slice(n0)
			btns.resize(n0)
			btns = mine + btns
		if _rel_open():
			_p2_relic_detail()
		if dragging and _unit(drag.uid):
			_spr2(_unit(drag.uid).id, drag.pos + Vector2(0, 36), false, 0)
	else:
		_p2_popup()
	if leave_arm != "" and leave_arm == _leave_key():
		_p2_leave_warn()
	if not dex_open:
		_p2_test()
	if msg_t > 0:
		_t2(Vector2(130, 596), msg, 20, Color("ffe27a"), 1020, HORIZONTAL_ALIGNMENT_CENTER)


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
				_p2_dex()


func _p2_cry_pot() -> void:
	var from_btn := btns.size()
	var sh := Vector2(140, 638 - (FY + 408))
	draw_set_transform(sh, 0, Vector2.ONE)
	_draw_cry_pot()
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for i in range(from_btn, btns.size()):
		btns[i].rect.position += sh


func _walking() -> bool:
	return walk_t >= 0 and walk_t < 0.7


func _p2_field() -> void:
	var t := _h("field%d" % clampi(int(S.ch), 1, 3))
	if not _walking():
		draw_texture(t, Vector2(130, 109))
		return
	var sz := t.get_size()
	var x := roundf(sz.x * _bez(walk_t / 0.7))
	draw_texture_rect_region(t, Rect2(130, 109, sz.x - x, sz.y), Rect2(x, 0, sz.x - x, sz.y))
	if x > 0:
		draw_texture_rect_region(t, Rect2(130 + sz.x - x, 109, x, sz.y), Rect2(0, 0, x, sz.y))


## CSS cubic-bezier(.6,0,.25,1)
func _bez(k: float) -> float:
	var lo := 0.0
	var hi := 1.0
	var u := k
	for i in 16:
		u = (lo + hi) / 2
		if bezier_interpolate(0.0, 0.6, 0.25, 1.0, u) < k:
			lo = u
		else:
			hi = u
	return bezier_interpolate(0.0, 0.0, 1.0, 1.0, u)


func _p2_whoosh() -> void:
	var k := walk_t / 0.7
	var a := 0.9 * minf(k / 0.3, (1.0 - k) / 0.3)
	var w := 1020.0 * lerpf(0.4, 1.4, k)
	var cx := 640.0 + 1020.0 * lerpf(0.6, -0.6, k)
	var y := 138.0
	var i := 0
	while y < 676:
		var la := a * (0.55 if i % 2 == 0 else 0.3)
		var x0 := cx - w / 2
		var xs := [x0, x0 + w * 0.2, x0 + w * 0.7, x0 + w]
		for j in 3:
			var p: float = clampf(xs[j], 130, 1150)
			var q: float = clampf(xs[j + 1], 130, 1150)
			if q - p > 1:
				draw_polyline_colors(PackedVector2Array([Vector2(p, y), Vector2(q, y)]), PackedColorArray([Color(1, 1, 1, 0.0 if j == 0 else la), Color(1, 1, 1, 0.0 if j == 2 else la)]), 2.7 if i % 2 == 0 else 1.4)
		y += 27 if i % 2 == 0 else 28
		i += 1


func _p2_board(dragging: bool) -> void:
	var wk := walk_t >= 0
	var grid_a := 1.0 if not wk else floorf(clampf((walk_t - 0.7) / 0.3, 0, 1) * 3) / 3.0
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
			if grid_a > 0:
				if not occ:
					_hex2(fp, Color(0.06, 0.04, 0.02, 0.36 * grid_a), Color(1, 0.93, 0.75, 0.28 * grid_a))
					fill.a *= 0.65
				fill.a *= grid_a
				_hex2(fp, fill, Color(1, 0.93, 0.75, (0.5 if side == 0 else 0.35) * grid_a))
			if side == 0:
				if S.pads.has(str(c)) and not wk:
					var pc := _pad_col(S.pads[str(c)])
					_hex2(fp, Color(pc, 0.4), pc, 2.0)
					_t2(fp + Vector2(-50, 34), _pad_name(S.pads[str(c)]), 13, pc.lightened(0.3), 100, HORIZONTAL_ALIGNMENT_CENTER)
				if dragging and fp.distance_to(drag.pos) < 46:
					_hex2(fp, Color(1, 0.9, 0.4, 0.22), Color("ffe27a"), 2.0)
	if not wk:
		_draw_marks()
	var list := []
	for k in S.cells:
		var u = _unit(S.cells[k])
		if u and not (dragging and drag.uid == int(u.uid)):
			list.append({"id": u.id, "g": Rules.hero_grade_at(D, u.id, u.star), "foot": _cell_pos(int(k)), "flip": false, "sz": 77.0})
	for e in team:
		var fp := _cell_pos(int(e.slot))
		fp.x = 1280 - fp.x
		list.append({"id": _eid(e), "g": 0 if JS.truthy(e.get("mob")) else Rules.hero_grade_at(D, _eid(e), e.get("star", 1)), "foot": fp, "flip": true, "sz": 115.0 if JS.truthy(e.get("boss")) else (58.0 if _eid(e).begins_with("mimic") else 77.0)})
	list.sort_custom(func(a, b): return a.foot.y < b.foot.y)
	var order := list.filter(func(x): return x.flip)
	order.sort_custom(func(a, b): return a.foot.x < b.foot.x)
	var na := 0
	for x in list:
		x.bar = true
		var at: Vector2 = x.foot
		var sq := Vector2.ONE
		if wk and x.flip:
			# 적: 칸이 나온 뒤 왼쪽부터 0.1초 간격으로 위에서 떨어져 납작해졌다 펴짐
			var k: float = (walk_t - 1.05 - 0.1 * order.find(x)) / 0.45
			x.bar = k >= 1
			if k < 0.08:
				continue
			if k < 0.6:
				at.y -= 0.65 * x.sz * (1.0 - pow(k / 0.6, 2))
			elif k < 0.8:
				sq = Vector2(1.14, 0.84).lerp(Vector2(0.96, 1.05), (k - 0.6) / 0.2)
			elif k < 1:
				sq = Vector2(0.96, 1.05).lerp(Vector2.ONE, (k - 0.8) / 0.2)
		elif _walking():
			x.bar = false
			var k := floorf(walk_t / 0.7 * 14) / 14
			at.x += roundf(35.0 * (k / 0.35 if k < 0.35 else (1.0 - k) / 0.65))
			var h: float = (walk_t - 0.07 * (na % 2)) / 0.27
			if h > 0 and h < 3:
				at.y -= roundf(5.0 * sin(fposmod(h, 1.0) * PI))
			na += 1
		draw_set_transform(at.round(), 0, sq)
		_spr2(x.id, Vector2.ZERO, x.flip, x.g, x.sz)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if _ev_stage() and not _walking():
		if _ev_kind() == "campfire":
			_draw_camp()
		else:
			_draw_npc()
	if _walking():
		_p2_whoosh()
	fx.draw(self, font_b if font_b else font, BT, BK, 1.0 / 1.2)
	_p2_front()
	for x in list:
		if x.bar:
			_feet_bar(x.foot, not x.flip)
	if not dragging and phase == "prep" and not dex_open and not wk:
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


## 전투 캐릭터 한 명: 동작 시트가 있으면 그 칸을, 움직일 땐 발밑 기준으로 앞으로 숙여서
func _unit_sprite(u: BattleUnit, sid: String, foot: Vector2, dir: float, sz: float, grade: int, hs) -> void:
	var M := _mo(u.uid)
	var name := sid
	var src := Rect2()
	var ms := Time.get_ticks_msec()
	var an := _tex("res://assets/heroes/%s_anim.png" % sid)
	if an:
		name = sid + "_anim"
		var atk := float(M.atk)
		var fr: int = 4 + mini(3, int((0.4 - atk) / 0.1)) if atk > 0 else int(ms / (85.0 if u.moving else 180.0) + u.uid) % 4
		if u.moving and atk <= 0 and _tex("res://assets/heroes/%s_walk.png" % sid):
			name = sid + "_walk"
		src = Rect2(fr * 64, 0, 64, 64)
	var t := _tex("res://assets/heroes/%s.png" % name)
	if t == null:
		return
	if not an:
		src = Rect2(Vector2.ZERO, t.get_size())
	_hero_white(name, Vector2.ZERO, false, 0.0)
	var w: Texture2D = wsil.get("res://assets/heroes/%s.png" % name)
	var a := 0.4 if u.stealth > 0 else 1.0
	draw_set_transform_matrix(Transform2D(Vector2(dir, 0), Vector2(-0.07 * float(M.lean) * dir, 1), foot))
	var r := Rect2(-sz / 2, -sz + 3, sz, sz)
	if w and grade > 0:
		for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			draw_texture_rect_region(w, Rect2(r.position + d, r.size), src, Color(GRADE_COL[grade - 1], 0.75 * a))
	draw_texture_rect_region(t, r, src, Color(1, 1, 1, a))
	if w:
		if u.chill > 0:
			draw_texture_rect_region(w, r, src, Color(Color("6fc3ff"), 0.45 * a))
		if u.stone > 0:
			draw_texture_rect_region(w, r, src, Color(Color("8d8a92"), 0.8 * a))
		if hs != null and float(hs.flash) > 0:
			draw_texture_rect_region(w, r, src, Color(1, 1, 1, float(hs.flash) * minf(1.0, 1.6 * float(hs.t) / float(hs.max))))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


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
			if not u.escaped:
				_p2_grave(u)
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
		var M := _mo(u.uid)
		var dir := -1.0 if u.face < 0 else 1.0
		var sz := 115.0 if u.boss else (58.0 if str(u.id).begins_with("mimic") else 77.0)
		if float(M.cast) > 0:
			sz *= 1.0 + 0.28 * sin(PI * (1.0 - float(M.cast) / 0.32))
		if float(M.lunge) > 0:
			foot.x += roundf(dir * sin((1.0 - float(M.lunge) / 0.18) * PI) * 21)
		if u.stun > 0 and not stop:
			foot.x += roundf(sin(Time.get_ticks_msec() / 110.0) * 5)
		draw_set_transform(foot, 0, Vector2(1, 0.24))
		draw_circle(Vector2.ZERO, sz * 0.34, Color(0, 0, 0, 0.4))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		for d in M.dust:
			var dk: float = float(d.t) / 0.38
			draw_circle(d.p + Vector2(0, float(d.vy) * (1 - dk) * 0.08), 7 + (1 - dk) * 11, Color(0.92, 0.87, 0.77, 0.2 * dk))
		if u.moving:
			for li in 2:
				var ly := foot.y - sz * (0.34 if li == 0 else 0.58)
				var lx := foot.x - dir * (sz * 0.22 + sin(Time.get_ticks_msec() / 60.0 + u.uid + li * 2) * 3)
				draw_polyline_colors(PackedVector2Array([Vector2(lx, ly), Vector2(lx - dir * (29 if li == 0 else 21), ly)]), PackedColorArray([Color(1, 1, 1, 0.42), Color(1, 1, 1, 0)]), 3.0)
		_unit_sprite(u, sid, foot, dir, sz, 0 if mob else clampi(u.grade, 1, 4), hs if stop else null)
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
	_p2_ult_pops()
	draw_set_transform(BT, 0, Vector2(BK, BK))
	_draw_embers()
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	fx.draw(self, font_b if font_b else font, BT, BK, 1.0 / 1.2)


## 전투 중 영웅별 피해량 (HTML판 DPS 창)
## 1234 → "1,234", 12345 → "12.3k" (HTML판 dpsFmt)
func _dps_num(v: float) -> String:
	var n := roundi(v)
	if n >= 100000:
		return "%dk" % roundi(n / 1000.0)
	if n >= 10000:
		return "%.1fk" % (n / 1000.0)
	return "%d,%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)


func _p2_dps() -> void:
	for i in 2:
		var side := "A" if i == 0 else "E"
		var rel: bool = dps_rel[i]
		var rows: Array
		if rel:
			rows = battle.skills.filter(func(sk): return sk.side == side)
			rows.sort_custom(func(a, b): return int(a.fired) > int(b.fired))
		else:
			rows = (battle.A if i == 0 else battle.E).filter(func(u): return not JS.truthy(u.h.get("mob")) or float(u.stats.dealt) > 0)
			rows.sort_custom(func(a, b): return float(a.stats.dealt) > float(b.stats.dealt))
		rows = rows.slice(0, 5)
		var top := 1.0
		for x in rows:
			top = maxf(top, float(x.fired) if rel else float(x.stats.dealt))
		var h := rows.size() * 60 if not rows.is_empty() else 42
		var x0 := 123.0 if i == 0 else 807.0
		var box := Rect2(x0, 246, 349, 63 + h)
		draw_rect(box, Color("17141d"))
		draw_rect(box.grow(-3), Color("3b3447"))
		var body := Rect2(x0 + 5, 289, 339, h + 15)
		draw_rect(body, Color("17141d"))
		draw_rect(body.grow(-3), Color("262030"))
		if i == 0:
			_t2(Vector2(x0 + 14, 275), "우리 DPS", 19, Color.WHITE)
		else:
			_t2(Vector2(x0, 275), "상대 DPS", 19, Color.WHITE, 336, HORIZONTAL_ALIGNMENT_RIGHT)
		var tx := x0 + (232 if i == 0 else 11)
		var tab := Rect2(tx, 254, 108, 25)
		draw_rect(tab.grow(1), Color("5d5470"))
		draw_rect(tab, Color("17141d"))
		for k in 2:
			var tr := Rect2(tx + (0 if k == 0 else 64), 254, 64 if k == 0 else 44, 25)
			var on: bool = rel == (k == 1)
			if on:
				draw_rect(tr, Color("6a4fb0"))
			_t2(Vector2(tr.position.x, 272), "캐릭터" if k == 0 else "유물", 15, Color.WHITE if on else Color("a99f90"), tr.size.x, HORIZONTAL_ALIGNMENT_CENTER, false)
			btns.append({"rect": tr, "id": "dpt%d%d" % [i, k]})
		if rel and rows.is_empty():
			_t2(Vector2(x0, 326), "유물 없음", 15, Color("a99f90"), 349, HORIZONTAL_ALIGNMENT_CENTER, false)
		var L := i == 0
		for k in rows.size():
			var x = rows[k]
			var y := 295.0 + k * 60
			var fr := Rect2(x0 + (14 if L else 288), y + 6, 48, 48)
			var val: float
			var label: String
			var cells: Array
			var bar := Color("f2b53a") if L else Color("e0554f")
			var dim := 1.0
			if rel:
				var id = x.def.id
				var g := Rules.skill_grade_now(D, {"id": id, "level": int(x.lv)})
				_relic_icon(id, fr, clampi(g, 1, 4))
				var cnt := -1 if str(x.def.get("trigger", "")) == "line" else int(x.fired)
				val = maxf(0.0, cnt)
				label = "상시" if cnt < 0 else "%d회" % cnt
				cells = [["deal", float(x.stats.dealt)], ["heal", float(x.stats.healed)]]
				bar = Color("a77bff")
			else:
				draw_rect(fr, Color("17141d"))
				_face(str(x.id), fr.grow(-2), not L)   # 상대는 왼쪽 보기
				draw_rect(fr.grow(-1), GRADE_COL[clampi(x.grade, 1, 4) - 1], false, 2.0)
				val = float(x.stats.dealt)
				label = _dps_num(val)
				cells = [["taken", float(x.stats.taken)], ["heal", float(x.stats.healed)], ["block", float(x.stats.shield)]]
				if not x.alive:
					dim = 0.55
			var f := val / top
			var bx := x0 + (142 if L else 14)
			if L:
				_t2(Vector2(x0 + 72, y + 28), label, 20, Color(1, 1, 1, dim))
			else:
				_t2(Vector2(x0, y + 28), label, 20, Color(1, 1, 1, dim), 283, HORIZONTAL_ALIGNMENT_RIGHT)
			draw_rect(Rect2(bx, y + 12, 195, 11), Color("17141d"))
			draw_rect(Rect2(bx + 2 + (0.0 if L else 191 * (1 - f)), y + 14, 191 * f, 7), Color(bar, dim))
			var cx := 72.0
			if not rel:
				var bolt_x := x0 + (75 if L else 265)
				_bolt(Vector2(bolt_x, y + 36))
				_t2(Vector2(bolt_x + 12, y + 50), str(int(x.stats.ults)), 15, Color("ffd34d"))
				cx = 104.0
			for cell in cells:
				if float(cell[1]) >= 0.5:
					var ic := _tex("res://assets/ui/dps_%s.png" % cell[0])
					var txt := _dps_num(cell[1])
					if L:
						if ic:
							draw_texture_rect(ic, Rect2(x0 + cx, y + 35, 18, 18), false)
						_t2(Vector2(x0 + cx + 19, y + 49), txt, 13, Color(Color("f3e6c4"), dim))
					else:
						var rx := x0 + 349 - cx
						if ic:
							draw_texture_rect(ic, Rect2(rx - 76, y + 35, 18, 18), false)
						_t2(Vector2(rx - 57, y + 49), txt, 13, Color(Color("f3e6c4"), dim))
				cx += 79.0 if not rel else 120.0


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
		if fighting and not live[1].has(int(e.slot)):
			continue
		var mob := str(Rules.hero(D, e.id).get("mob", ""))
		if mob != "":
			if mob in ["slime", "bat", "skeleton", "ogre", "mimic"]:
				for u in sides[1]:
					if int(u.slot) == int(e.slot):
						var a: float = JS.num(_d(D.events.get("mimic")).get("dmg")) if mob == "mimic" else float(u.atk)
						if a > 0:
							pws[1] += sqrt(u.maxHp * a / maxf(float(u.interval), 0.01))
			continue
		if not JS.truthy(e.get("mob")):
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
		var c := Color("ffd34d") if i == 0 else Color("ff9a8a")
		if i == 1 and pws[0] > 0 and pws[1] > 0:   # 상대 전투력: 약하면 초록, 비슷하면 노랑, 세면 빨강
			var q: float = pws[1] / pws[0]
			c = Color("5fcf6a") if q <= 0.9 else (Color("ff6b6b") if q >= 1.1 else Color("ffd34d"))
		var sx := 146.0 if i == 0 else 1088.0
		_swords(Vector2(sx - 1, 114), c)
		_t2(Vector2(sx + 14, 128), _comma(int(pw)) if i == 0 or mx > 0 else "???", 17 if pw < 10000 else 15, c)
	var t := int(battle.t) if fighting else 0
	_t2(Vector2(600, 128), "%02d:%02d" % [t / 60, t % 60], 19, INK, 80, HORIZONTAL_ALIGNMENT_CENTER)


const SWORDS := ["#.........#", "##.......##", ".##.....##.", "..##...##..", "...##.##...", "....###....", "#..##.##..#", ".###...###.", "..#.....#..", ".#.#...#.#.", "#...#.#...#"]


func _swords(at: Vector2, c: Color) -> void:
	for j in 11:
		for i in 11:
			if SWORDS[j][i] == "#":
				draw_rect(Rect2(at + Vector2(i, j) * 1.3, Vector2(1.3, 1.3)), c)


func _rel_open() -> bool:
	return phase == "prep" and not dex_open and rel_sel >= 0 and rel_sel < S.skills.size()


func _rel_rect() -> Rect2:
	return Rect2(783, 174, 368, 338)


## 내 유물 상세 창: 머리 칸 + 설명 + 판매 (HTML판 relInfoHtml)
func _p2_relic_detail() -> void:
	var sk: Dictionary = S.skills[rel_sel]
	var g := Rules.skill_grade_now(D, sk)
	var o := _rel_rect().position
	var n0 := btns.size()
	_panel2(_rel_rect(), Color("221e2b"))
	_relic_icon(sk.id, Rect2(o + Vector2(19, 19), Vector2(67, 67)), g)
	_t2(o + Vector2(95, 46), _sname(sk.id), 21, Color("ff9a3a"))
	_t2(o + Vector2(95, 77), "티어%d" % g, 15, GRADE_COL[g - 1])
	draw_rect(Rect2(o + Vector2(19, 100), Vector2(331, 160)), Color("17141d"))
	draw_multiline_string(font_b, o + Vector2(33, 134), _skill_desc(sk.id), HORIZONTAL_ALIGNMENT_LEFT, 303, 17, 6, Color("c9bfae"))
	_btn2(Rect2(o + Vector2(19, 271), Vector2(331, 52)), "판매 %dG" % Rules.skill_sell_price(D, sk, S.stage), "rxsell", true, "red", 20)
	_x2(o + Vector2(-48, 0), "rxclose")
	var mine := btns.slice(n0)
	btns.resize(n0)
	btns = mine + btns


func _p2_relics() -> void:
	var mouse := get_local_mouse_position()
	var tip := -1
	for i in maxi(int(_perk().skillSlots), S.skills.size()):
		var r := Rect2(roundf(145 + i * 58.6), 150, 53, 53)
		if i < S.skills.size():
			_relic_icon(S.skills[i].id, r, Rules.skill_grade_now(D, S.skills[i]))
			if phase == "prep" and not dex_open:
				btns.append({"rect": r, "id": "rx%d" % i})
			if r.has_point(mouse):
				tip = i
		else:
			draw_texture(_h("relic_empty"), r.position)
	if tip >= 0 and drag == null and not _detail_open() and not _rel_open() and phase in ["prep", "battle"] and not dex_open:
		var sk: Dictionary = S.skills[tip]
		var box := Rect2(145, 212, 360, 122)
		draw_rect(box, Color(0.1, 0.08, 0.14, 0.96))
		draw_rect(box, GRADE_COL[Rules.skill_grade_now(D, sk) - 1], false, 2.0)
		_t2(box.position + Vector2(12, 28), "%s  티어 %d" % [_sname(sk.id), Rules.skill_grade_now(D, sk)], 17)
		draw_multiline_string(font, box.position + Vector2(12, 56), _skill_desc(sk.id), HORIZONTAL_ALIGNMENT_LEFT, 336, 15, 4, Color(0.86, 0.86, 0.88))
	if not _ev_stage() and _bell_ok() and phase in ["prep", "battle"] and not dex_open:
		var mx := Rules.bell_max(D, S.stage, S.get("event"))
		var n := mini(int(S.get("bell", 0)), mx)
		var at := Vector2(645, 150)
		var live := phase == "prep"   # 전투 중엔 보여 주기만 (어둡게)
		var dim := 1.0 if live else 0.75
		if live:
			_ib("bell", at, "bell")
		else:
			draw_texture(_h("bell"), at, Color(dim, dim, dim))
		var ic := str(JS.g(_chap(S.ch).info, "foeIcon")).get_file().get_basename()
		ic = ic.substr(0, ic.length() - 1) + str(maxi(1, n))
		var t := _tex("res://assets/chapter/%s.png" % ic)
		if t:
			draw_texture_rect(t, Rect2(663, 153, 48, 48), false, (Color.WHITE if n > 0 else Color(0.35, 0.35, 0.4)) * Color(dim, dim, dim))
		if n > 0:
			draw_rect(Rect2(660, 150, 53, 53), [Color.WHITE, Color("ffd34d"), Color("ff9a3c"), Color("ff4a4a")][n] * Color(dim, dim, dim), false, 3.0)
		if live and Rect2(at, Vector2(83, 53)).has_point(mouse):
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
		var box := _h("stg_cur" if cur else "stg_off")
		var done: bool = not cur and idx < maxi(int(S.get("best", 0)), int(S.stage))
		draw_texture(box, p)
		if done:
			draw_rect(Rect2(p, box.get_size()).grow(-3), Color("6a2424") if Rules.is_boss(D, idx) else Color("2f4a2c"))
		if Rules.is_boss(D, idx):
			draw_texture_rect(_h("ui_boss"), Rect2(p + Vector2(4, 7 if cur else 3), Vector2(21, 21)), false)
		else:
			_t2(p + Vector2(0, 26 if cur else 20), str(i + 1), 21 if cur else 16, Color("3a2208") if cur else (Color("bfe6a8") if done else INK), 29, HORIZONTAL_ALIGNMENT_CENTER, not cur)


# ───── 치트·시험 버튼 (HTML판과 같은 것) ─────
const EV_KIND_NAME := {"crystalShop": "수정 상인", "swampShop": "늪지 상인", "mimic": "미믹", "campfire": "모닥불", "merchant": "방랑상인", "altar": "초월 제단", "fairy": "요정", "groll": "돈고블린 룰렛", "dais": "양탄자", "merc": "떠돌이 용병"}


func _test_press(id: String) -> void:
	var m: Dictionary
	match id:
		"znone":
			pass
		"zjump", "zevent", "ztool":
			var k := id.substr(1)
			test_menu = "" if test_menu == k else k
			sel_uid = 0
			rel_sel = -1
		"zauto":
			test_menu = ""
			var roster := []
			for u in S.units:
				roster.append({"uid": u.uid, "id": u.id, "level": int(u.get("level", 1)), "star": int(u.get("star", 1))})
			var f: Array = Bot.auto_formation(D, roster, 999, int(_perk().field))
			if S.units.size() - f.size() > int(_perk().bag):
				_say("백팩이 꽉 차서 자동 편성을 할 수 없어요")
				return
			S.cells = {}
			for x in f:
				S.cells[str(int(x.slot))] = int(x.uid)
			sel_uid = 0
			_save()
		"zgold":
			S.gold += 5000
			_save()
		"zlv-", "zlv+":
			var lv := clampi(_plv() + (1 if id == "zlv+" else -1), 1, D.player.need.size() + 1)
			var xp := 0
			for i in lv - 1:
				xp += int(D.player.need[i])
			S.xp = xp
			_refresh_stage()
			_save()
		"zfe-", "zfe+":
			D.events.forceEvery = clampi(int(JS.num(D.events.get("forceEvery"))) + (1 if id == "zfe+" else -1), 0, 10)
		"zmedal":
			m = _prog()
			m.medals += 50
			_prog_save(m)
		"zall":
			m = _prog()
			for L in D.meta.lines:
				for N in L.nodes:
					m.nodes[N.id] = N.cost.size()
			_prog_save(m)
			up_pan = _up_clamp(up_pan)
		"zreset":
			m = _prog()
			for L in D.meta.lines:
				for N in L.nodes:
					for i in mini(int(m.nodes.get(N.id, 0)), N.cost.size()):
						m.medals += int(N.cost[i])
			m.nodes = {}
			_prog_save(m)
			up_pan = Vector2.ZERO
		_:
			test_menu = ""
			if id.begins_with("zj"):
				S.stage = int(id.substr(2))
				for k in ["evOffer", "evLoot"]:
					S.erase(k)
				_next_event(true)
			else:
				var e = Rules.roll_event(D, S.stage, rf, _plv(), {"forceKind": id.substr(2), "noFork": true, "team": _my_ids()})
				if not (e is Dictionary):
					return
				S.event = e
				S.erase("evOffer")
				S.bell = 0
			sel_uid = 0
			_refresh_stage()
			walk_stage = -1
			_save()


func _p2_test() -> void:
	var idle: bool = phase == "prep" and not dex_open
	_btn2(Rect2(960, 41, 82, 40), "이동", "zjump", idle, "blue", 19)
	var y := 613.0
	for e in [["이벤트", "zevent"], ["자동", "zauto"], ["도구", "ztool"]]:
		_btn2(Rect2(1183, y, 78, 32), e[0], e[1], idle, "blue", 16)
		y += 36
	if not idle:
		test_menu = ""
	if test_menu == "":
		return
	var n0 := btns.size()
	var box := Rect2()
	match test_menu:
		"jump":
			var cnt := Rules.stage_count(D)
			var cols := 2 if cnt <= 20 else 4
			box = Rect2(1042 - cols * 98 - 14, 88, cols * 98 + 14, ceili(cnt / float(cols)) * 40 + 14)
			_panel2(box, Color("221e2b"))
			for i in cnt:
				var r := Rect2(box.position + Vector2(10 + i % cols * 98, 10 + i / cols * 40), Vector2(92, 35))
				var name := "%d-%d" % [int(S.ch), i + 1] + (" 보스" if Rules.is_boss(D, i) else "")
				_btn2(r, name, "zj%d" % i, true, "yellow" if i == int(S.stage) else "gray", 16)
		"event":
			var kinds := []
			var all: Array = Array(D.events.get("stageKinds", [])) + D.events.weights.keys()
			for k in all:
				if not kinds.has(k) and not k in ["mobs", "goblin", "chest"]:
					kinds.append(k)
			box = Rect2(958, 660 - kinds.size() * 39 - 56, 216, kinds.size() * 39 + 56)
			_panel2(box, Color("221e2b"))
			var fe := int(JS.num(D.events.get("forceEvery")))
			var o := box.position + Vector2(10, 10)
			_btn2(Rect2(o, Vector2(36, 34)), "-", "zfe-", fe > 0, "gray", 20)
			_t2(o + Vector2(36, 24), "%d판마다" % fe if fe else "간격 평소", 16, Color("ffd34d"), 124, HORIZONTAL_ALIGNMENT_CENTER, false)
			_btn2(Rect2(o + Vector2(160, 0), Vector2(36, 34)), "+", "zfe+", fe < 10, "gray", 20)
			for i in kinds.size():
				_btn2(Rect2(o + Vector2(0, 42 + i * 39), Vector2(196, 34)), EV_KIND_NAME.get(kinds[i], kinds[i]), "ze" + str(kinds[i]), true, "yellow" if _ev_kind() == kinds[i] else "gray", 16)
		"tool":
			box = Rect2(930, 560, 244, 150)
			_panel2(box, Color("221e2b"))
			var o := box.position + Vector2(14, 14)
			_btn2(Rect2(o, Vector2(216, 42)), "골드 +5,000", "zgold", true, "blue", 18)
			_t2(o + Vector2(0, 80), "플레이어 레벨", 16, Color("a99f90"), 216, HORIZONTAL_ALIGNMENT_CENTER, false)
			_btn2(Rect2(o + Vector2(0, 90), Vector2(48, 36)), "-", "zlv-", _plv() > 1, "gray", 22)
			_t2(o + Vector2(48, 116), "Lv %d" % _plv(), 20, INK, 120, HORIZONTAL_ALIGNMENT_CENTER, false)
			_btn2(Rect2(o + Vector2(168, 90), Vector2(48, 36)), "+", "zlv+", _plv() <= D.player.need.size(), "gray", 22)
	btns.append({"rect": box, "id": "znone"})
	var mine := btns.slice(n0)
	btns.resize(n0)
	btns = mine + btns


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
		var pt := _tex("res://assets/ui/item/pad_%s.png" % str(lb.pad).trim_prefix("r:"))
		if pt:
			var big := r.size.x > 90
			var ps := Vector2(157, 104) if big else Vector2(r.size.x, r.size.x * 0.66)
			var bob := roundf(sin(Time.get_ticks_msec() / 2400.0 * TAU) * 4) if big else 0.0
			draw_texture_rect(pt, Rect2((r.get_center() - ps / 2 + Vector2(0, bob)).round(), ps), false)
			return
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
func _p2_rbox(theme: String, keys: Array, at: int, f: float, gone: Array, extra: String) -> void:
	draw_rect(Rect2(112, 97, 1056, 591), Color(0.04, 0.03, 0.055, 0.45))
	var box := Rect2(373, 161, 533, 463)
	_panel2(box, Color(0.165, 0.145, 0.2, 0.92))
	var cur: String = keys[at]
	var lb := _key_label(cur)
	var gc: Color = GRADE_COL[int(lb.grade) - 1] if int(lb.grade) > 0 else Color("ffd54a")
	var stg := Rect2(403, 185, 475, 267)
	draw_rect(stg.grow(3), Color("17141d"))
	draw_texture_rect(_h("rstage_" + theme), stg, false)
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
		if theme == "fairy":
			var w := 53.0 * (0.91 + 0.09 * cos(Time.get_ticks_msec() / 3200.0 * TAU))
			draw_texture_rect(amb._png("wing_l"), Rect2(608 - w, 244, w, 67), false)
			draw_texture_rect(amb._png("wing_r"), Rect2(672, 244, w, 67), false)
		_key_pic(cur, Rect2(592, 261, 96, 96))
		if int(lb.grade) > 0:
			_chip2(867, 196, "티어%d" % int(lb.grade), gc)
	draw_rect(stg.grow(-2), gc, false, 4.0)
	var cr := Rect2(810, 385, 54, 54)
	draw_rect(cr, Color("17141d"))
	if lb.has("id"):
		var ut := _tex("res://assets/ui/ult/%s.png" % lb.id)
		if ut:
			draw_texture_rect(ut, cr.grow(-5), false)
	else:
		_key_pic(cur, cr.grow(-5))
	draw_rect(cr.grow(-1), gc, false, 2.0)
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
	_p2_rbox({"camp": "campfire", "fairy": "fairy", "dais": "dais", "groll": "groll"}.get(str(R.mode), "loot"), keys, at, f, R.get("gone", []), "덤" if lb.has("id") and R.bonus.has(lb.id) else "")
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
	if R.mode == "groll":
		_btn2(Rect2(471, 547, 165, 52), "받기", "take")
		_btn2(Rect2(644, 547, 165, 52), "포기", "pass", true, "blue", 19)
		var xr := Rect2(325, 161, 48, 48)
		draw_rect(xr, Color("17141d"))
		draw_rect(xr.grow(-3), Color("4a4a4f"))
		draw_line(xr.position + Vector2(15, 13), xr.position + Vector2(33, 31), Color("8d8d92"), 6.0)
		draw_line(xr.position + Vector2(33, 13), xr.position + Vector2(15, 31), Color("8d8d92"), 6.0)
		return
	if int(L.mx) <= 0:
		_btn2(Rect2(563, 547, 155, 52), "받기", "take")
	else:
		var p := _roul_price()
		var ok: bool = int(L.n) > 0 and S.gold >= p and (R.mode == "dais" or not _roul_pool().is_empty())
		_btn2(Rect2(471, 547, 165, 52), "받기", "take")
		_btn2(Rect2(644, 547, 165, 52), "리셋 %dG" % p, "roulre", ok, "blue", 19)
		_t2(Vector2(812, 580), "%d/%d" % [int(L.n), int(L.mx)], 16, Color("ffd34d"), 60, HORIZONTAL_ALIGNMENT_CENTER)
	if not str(R.mode) in ["camp", "fairy"]:
		_x2(Vector2(325, 161), "pass")


func _p2_groll() -> void:
	var ev: Dictionary = S.event
	var pool: Array = ev.pool
	var at := int(Time.get_ticks_msec() / 900) % maxi(1, pool.size())
	_p2_rbox("groll", pool, at, 0.0, [], "")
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
func _p2_own(k: int, idx: int, border: Color, pic: Callable, at := Vector2(727, 433)) -> void:
	var r := Rect2(at + Vector2(k * 64, 0), Vector2(58, 58))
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


const CRYCOL := {"hp": "5fe08c", "def": "b98a55", "care": "ff8fc4", "atk": "ff9a3c", "aspd": "7fd8ff", "crit": "b58cff", "energy": "ffe14d", "move": "f2f0ff", "reach": "4aa8ff"}


## 물약·수정 그림 (없으면 이름 글자)
func _pic_item(id, cry: bool, label: String, col: Color) -> Callable:
	var t := _tex("res://assets/ui/item/%s%s.png" % ["ui_cry_" if cry else "pot_", str(id).trim_prefix("p_")])
	if t == null:
		return _pic_text(label, col)
	return func(r: Rect2) -> void:
		draw_rect(r, Color("17141d"))
		var side := roundf(r.size.x * 0.78)
		draw_texture_rect(t, Rect2((r.get_center() - Vector2(side, side) / 2).round(), Vector2(side, side)), false)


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
	win_sel = clampi(win_sel, 0, maxi(0, n - 1))
	for i in n:
		var id = stock[i]
		var g := Rules.skill_grade(D, id)
		var own = Rules._owned(S.skills, id)
		if own != null:
			g = mini(4, Rules.skill_grade_now(D, own) + 1)
		_p2_cell(i, i == win_sel, int(Rules.skill_buy_price(D, id, S.stage, S.skills).gold), S.shop.sold.has(i), GRADE_COL[g - 1], _pic_relic(id, g))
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
		var ic: Color = Color(str(CRYCOL.get(str(it.id), "4aa8ff"))) if cry else col
		_p2_cell(i, i == win_sel, int(it.price), ev.bought.has(i), ic, _pic_item(it.id, cry, str(it.name), ic))
	if cry:
		_t2(Vector2(310, 524), "수정 슬롯", 16, Color("9fd0ff"))
		for k in slots.size():
			var c = slots[k]
			var sc: Color = Color(str(CRYCOL.get(str(c), "4aa8ff"))) if c != null else Color("4a4259")
			_p2_own(k, n + k, sc, _pic_item(c, true, _cry_name(c), sc) if c != null else _pic_text("", Color("6f6a80")), Vector2(310, 536))
	else:
		_t2(Vector2(310, 588), "물약 %d/%d" % [S.potions.size(), int(_perk().get("potion", 2))], 16, Color("a8e08a"))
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


## 초월 뒤: 본체와 얻은 스킬, 오른쪽에 상세 창, [확인]
func _p2_tr_done(u: Dictionary) -> void:
	draw_rect(Rect2(112, 97, 1056, 591), Color(0.04, 0.03, 0.055, 0.5))
	_panel2(Rect2(203, 150, 528, 485))
	var b := Rect2(234, 176, 466, 260)
	draw_rect(b.grow(3), Color("17141d"))
	draw_rect(b, Color(0.17, 0.11, 0.25))
	for j in 7:
		draw_rect(b.grow_individual(-24 - j * 28, -10 - j * 15, -24 - j * 28, -10 - j * 15), Color(0.5, 0.33, 0.75, 0.07))
	draw_rect(b.grow(-2), GRADE_COL[Rules.hero_grade_at(D, u.id, u.star) - 1], false, 4.0)
	draw_set_transform(Vector2(467, 270) * (1.0 - 1.7), 0, Vector2(1.7, 1.7))
	_fireworks(Vector2(467, 270), (Time.get_ticks_msec() - int(tr_done.t0)) / 1000.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var ped := _tex("res://assets/ui/pedestal.png")
	if ped:
		draw_texture_rect(ped, Rect2(371, 326, 192, 66), false, Color(0.9, 0.72, 1.2))
	var t := _tex("res://assets/heroes/%s.png" % u.id)
	if t:
		draw_texture_rect(t, Rect2(403, 240, 128, 128), false)
	_t2(Vector2(234, 422), _hname(u.id), 19, INK, 466, HORIZONTAL_ALIGNMENT_CENTER)
	var kb := Rect2(230, 455, 474, 87)
	draw_rect(kb, Color("221e2b"))
	draw_rect(kb.grow(-1), Color("6a4fa0"), false, 3.0)
	var txt := "%s 스킬 획득" % str(Rules.hero(D, tr_done.mid).get("ultName", "스킬"))
	var tw := font_b.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var x := roundf(kb.get_center().x - (tw + 58) / 2)
	var ut := _tex("res://assets/ui/ult/%s.png" % tr_done.mid)
	if ut:
		var ir := Rect2(x, kb.position.y + 21, 45, 45)
		draw_texture_rect(ut, ir.grow(-3), false)
		draw_rect(ir, Color("5d5470"), false, 2.0)
	_t2(Vector2(x + 58, kb.position.y + 53), txt, 26, Color("e2d4ff"))
	_btn2(Rect2(347, 562, 239, 50), "확인", "trok")
	_p2_detail(Vector2(739, 130), u, false, str(tr_done.mid))
	_x2(Vector2(151, 150), "trok")


func _p2_altar() -> void:
	var ev: Dictionary = S.event
	if not tr_done.is_empty():
		if _unit(tr_done.uid) != null:
			_p2_tr_done(_unit(tr_done.uid))
			return
		tr_done = {}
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


## 미믹 결과 (원작 showMimicPop): 상자가 하나씩 떨어지고, 잡은 것만 열린 뒤 보상이 나온다
func _p2_evloot() -> void:
	var L: Dictionary = _d(S.get("evLoot"))
	var caught: Array = L.get("m", [])
	var all: Array = caught + L.get("miss", [])
	var loot: Array = L.get("loot", [])
	if mm_t0 < 0:
		mm_t0 = Time.get_ticks_msec()
	var t := Time.get_ticks_msec() - mm_t0
	var t_open := 500 + all.size() * 300
	var t_loot := t_open + 250
	var t_btn := t_loot + maxi(loot.size() * 90 + 250, 600) if not caught.is_empty() else t_open + 100
	draw_rect(Rect2(112, 97, 1056, 591), Color(0.04, 0.03, 0.055, 0.45))
	_panel2(Rect2(373, 161, 533, 463), Color(0.165, 0.145, 0.2, 0.92))
	var stg := Rect2(403, 185, 475, 263)
	draw_rect(stg.grow(3), Color("17141d"))
	draw_texture_rect(_h("rstage_loot"), stg, false)
	var n := all.size()
	var step := minf(107.0, (stg.size.x - 12) / maxf(1.0, n))
	var x := roundf(stg.get_center().x - step * n / 2)
	for i in n:
		var king: bool = all[i] == "mimicKing"
		var sz := minf(122.0 if king else 104.0, step * (1.15 if king else 1.0))
		var at := t - 200 - i * 300
		if at >= 0:
			var p := clampf(at / 280.0, 0, 1)
			var drop := roundf(-52.0 * pow(1.0 - p, 2))
			var f := 0
			if i < caught.size() and t >= t_open:
				var q := (t - t_open) / 450.0
				f = 0 if q < 0.25 else (1 if q < 0.55 else (2 if q < 1.0 else 3))
			var tex := _tex("res://assets/events/%s_open.png" % {"mimic": "mimic", "mimic:g2": "mimic_g2", "mimicKing": "mimic_king"}.get(all[i], "mimic"))
			if tex:
				var fw := tex.get_width() / 4.0
				draw_texture_rect_region(tex, Rect2(roundf(x + (step - sz) / 2), 396 - sz + drop, sz, sz), Rect2(f * fw, 0, fw, tex.get_height()))
		x += step
	var deco := _h("mm_deco")
	if deco:
		for c in [[stg.position + Vector2(5, 5), Vector2(1, 1)], [Vector2(stg.end.x - 5, stg.position.y + 5), Vector2(-1, 1)], [Vector2(stg.position.x + 5, stg.end.y - 5), Vector2(1, -1)], [stg.end - Vector2(5, 5), Vector2(-1, -1)]]:
			draw_set_transform(c[0], 0, c[1])
			draw_texture_rect(deco, Rect2(0, 0, 42, 42), false)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_rect(stg.grow(-1), Color("5d5470"), false, 2.0)
	if caught.is_empty():
		if t >= t_btn:
			_t2(Vector2(373, 499), "잡은 미믹이 없습니다.", 19, Color("c9c1d6"), 533, HORIZONTAL_ALIGNMENT_CENTER, false)
	else:
		var lw := minf(68.0, (490.0 - 8 * (loot.size() - 1)) / maxf(1.0, loot.size()))
		var lx := roundf(640 - (lw * loot.size() + 8 * (loot.size() - 1)) / 2)
		for i in loot.size():
			var at := t - t_loot - i * 90
			if at >= 0:
				var r := Rect2(lx + i * (lw + 8), 460 + roundf(8 * (1.0 - clampf(at / 250.0, 0, 1))), lw, 68)
				draw_rect(r, Color("17141d"))
				draw_rect(r.grow(-1), Color("5d5470"), false, 2.0)
				var ic := minf(46.0, lw - 8)
				_key_pic(loot[i], Rect2(r.get_center() - Vector2(ic, ic) / 2, Vector2(ic, ic)))
				var pr := Rules.loot_parse(loot[i])
				if pr.type == "g":
					_t2(Vector2(r.position.x, r.end.y - 5), _comma(int(round(int(pr.amt) * clampf((t - t_loot) / 550.0, 0, 1)))), 16, Color("ffd34d"), lw - 4, HORIZONTAL_ALIGNMENT_RIGHT)
	if t >= t_btn and not caught.is_empty():
		draw_set_transform(Vector2(640, 280) * (1.0 - 1.7), 0, Vector2(1.7, 1.7))
		_fireworks(Vector2(640, 280), (t - t_btn) / 1000.0)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	_btn2(Rect2(589, 549, 102, 50), "받기", "evok", t >= t_btn)


func _p2_merc() -> void:
	var o: Dictionary = S.evOffer
	var star := int(o.get("star", 1))
	_p2_rbox("떠돌이 용병이 함께 가고 싶어해요", ["h:" + str(o.id) + (":%d" % star if star > 1 else "")], 0, 0.0, [], "")
	draw_rect(Rect2(415, 458, 452, 72), Color(0.165, 0.145, 0.2, 1))
	_btn2(Rect2(471, 547, 165, 52), "영입 %dG" % int(o.price), "hire", S.gold >= int(o.price), "yellow", 19)
	_btn2(Rect2(644, 547, 165, 52), "거절", "nohire", true, "gray")


## 상세 창 안 장비: 끼운 칸을 누르면 능력치와 [빼기]. 끼우는 것은 '장비' 창에서만 (화면규칙 전14)
func _eq_detail_press(id: String) -> void:
	var u = _unit(sel_uid)
	if u == null:
		return
	var i := int(eq_pick.get("i", -1)) if int(eq_pick.get("uid", 0)) == sel_uid else -1
	if id == "dqout":
		if i < 0 or S.eqBag.size() >= _eq_bag_max():
			return
		var it = u.eq[i]
		Rules.equip_put(D, u, i, null)
		S.eqBag.append(it)
		eq_pick = {}
		_save()
		return
	var k := int(id.substr(3))
	eq_pick = {} if k == i else {"uid": sel_uid, "i": k}


## 궁극기 칸 오른쪽: 발동형은 "패시브"·"전투 시작", 게이지형은 쓰는 영웅의 에너지 (원작 ultNum)
func _ult_dnum(U: Dictionary, h: Dictionary) -> String:
	var t = U.get("trig")
	if t is Dictionary:
		return "전투 시작" if t.get("kind") == "start" else "패시브"
	var B: Dictionary = _d(D.get("battle"))
	return str(int(JS.num(JS.orv(h.get("ultCost"), JS.orv(_d(B.get("energyCost")).get(h.get("job")), JS.orv(B.get("energyMax"), 100))))))


func _dnum(x: float) -> String:
	return ("%.2f" % x).rstrip("0").rstrip(".")


func _rank_val(r: Dictionary, n) -> float:
	var v := float(r.base) + float(r.per) * JS.num(n)
	return minf(v, float(r.max)) if float(r.per) > 0 else maxf(v, float(r.max))


func _rank_unit(k) -> String:
	return str(_d(_d(_d(D.get("skills")).get("rankLabels")).get(k)).get("unit", ""))


## 설명 틀 {키}에 들어갈 숫자 (원작 data.rankFmt)
func _rank_fmt(k, v: float) -> String:
	if _rank_unit(k) == "%":
		return _dnum(roundf(v * 10000) / 100 if absf(v) < 0.01 else roundf(v * 1000) / 10)
	return _dnum(roundf(v * 10) / 10)


func _ult_text(U: Dictionary, rk: Dictionary) -> String:
	var t := str(U.get("descT", ""))
	var R: Dictionary = _d(U.get("ranks"))
	if t == "" or R.is_empty():
		return str(U.get("desc", ""))
	for k in R:
		t = t.replace("{%s}" % k, _rank_fmt(k, _rank_val(R[k], rk.get(k, 0))))
	return t


## 글을 너비에 맞춰 줄로 나누고, base와 달라진 숫자에 표시를 단다: [[[조각, 초록?], ...], ...]
func _wrap_marked(txt: String, base: String, maxw: float, size: int) -> Array:
	var re := RegEx.create_from_string("[0-9]+([.][0-9]+)?")
	var old := re.search_all(base)
	var up := {}
	var ms := re.search_all(txt)
	for i in ms.size():
		if i >= old.size() or ms[i].get_string() != old[i].get_string():
			for c in range(ms[i].get_start(), ms[i].get_end()):
				up[c] = true
	var lines := [[]]
	var x := 0.0
	var at := 0
	var sw := font_b.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	for word in txt.split(" "):
		var ww := font_b.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		if x > 0 and x + sw + ww > maxw:
			lines.append([])
			x = 0.0
		elif x > 0:
			lines[-1].append([" ", false])
			x += sw
		for j in word.length():
			var g: bool = up.has(at + j)
			var L: Array = lines[-1]
			if not L.is_empty() and L[-1][1] == g:
				L[-1][0] += word[j]
			else:
				L.append([word[j], g])
		x += ww
		at += word.length() + 1
	return lines


func _ds(p: Vector2, txt: String, size: int, col: Color, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	det_clip.draw_string(font_b, p, txt, align, w, size, col)


## 스킬 줄 하나: 아이콘 + 이름 + 설명, 본 스킬은 아래에 수치 막대 (원작 skRow + rankBars)
func _det_skill(u: Dictionary, sk: Dictionary, y: float, w: float, gained: String) -> float:
	var main: bool = sk.main
	var h := Rules.hero(D, sk.from)
	var U: Dictionary = _d(GameDB.hero_ult(h, u.get("alt") if main else false))
	var rk: Dictionary = _d(u.get("rk")) if main else {}
	var lines := _wrap_marked(_ult_text(U, rk), _ult_text(U, {}), w - 82, 15)
	var R: Dictionary = _d(U.get("ranks")) if main else {}
	var top := maxf(77.0, 50.0 + lines.size() * 19)
	var box := Rect2(0, y, w, top + (0.0 if R.is_empty() else 14.0 + R.size() * 19))
	var fresh: bool = gained != "" and not main and sk.from == gained
	det_clip.draw_rect(box, Color("17141d"))
	det_clip.draw_rect(box.grow(-1), Color("c9a6ff") if fresh else Color("4a4259"), false, 3.0 if fresh else 2.0)
	var ir := Rect2(12, y + 16, 46, 46)
	var ut := _tex("res://assets/ui/ult/%s.png" % sk.from)
	if ut:
		det_clip.draw_texture_rect(ut, ir.grow(-3), false)
	det_clip.draw_rect(ir, GRADE_COL[Rules.hero_grade_at(D, sk.from, 1) - 1], false, 2.0)
	var nm := str(U.get("name", h.get("ultName", "스킬")))
	_ds(Vector2(70, y + 28), nm, 17, Color("ff9a3a"))
	if not main:
		_ds(Vector2(76 + font_b.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x, y + 28), "초월", 13, Color("c9a7ff"))
	var un := _ult_dnum(U, Rules.hero(D, u.id))
	var num := un.is_valid_int()
	_ds(Vector2(14, y + 28), un, 16, Color("f2b53a"), w - 28, HORIZONTAL_ALIGNMENT_RIGHT)
	if num:
		var bp := Vector2(w - 26 - font_b.get_string_size(un, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, y + 13)
		det_clip.draw_colored_polygon(PackedVector2Array([bp + Vector2(6, 0), bp + Vector2(0, 10), bp + Vector2(5, 10), bp + Vector2(3, 18), bp + Vector2(10, 7), bp + Vector2(5, 7), bp + Vector2(9, 0)]), Color("ffd34d"))
	for i in lines.size():
		var x := 70.0
		for run in lines[i]:
			_ds(Vector2(x, y + 53 + i * 19), run[0], 15, Color("9be37c") if run[1] else Color("c9bfae"))
			x += font_b.get_string_size(run[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	if not R.is_empty():
		det_clip.draw_rect(Rect2(14, y + top, w - 28, 1), Color("5d5470"))
		var j := 0
		var L: Dictionary = _d(_d(D.get("skills")).get("rankLabels"))
		for k in R:
			var q: Dictionary = R[k]
			var by := y + top + 9 + j * 19
			var lv := int(JS.num(rk.get(k, 0)))
			_ds(Vector2(14, by + 10), str(_d(L.get(k)).get("name", k)), 13, Color("a99f90"))
			for c in int(roundf(absf((float(q.max) - float(q.base)) / float(q.per)))) + 1:
				det_clip.draw_rect(Rect2(98 + c * 12, by, 9, 10), Color("ffd34d") if c <= lv else Color("3a3446"))
			var v := _rank_val(q, lv)
			var vt := _rank_fmt(k, v) + "%" if _rank_unit(k) == "%" else _dnum(roundf(v * 100) / 100) + _rank_unit(k)
			_ds(Vector2(14, by + 10), vt, 13, Color("9be37c") if lv > 0 else Color("f3e6c4"), w - 28, HORIZONTAL_ALIGNMENT_RIGHT)
			j += 1
	return box.end.y


func _det_draw() -> void:
	if det_args.is_empty():
		return
	var u: Dictionary = det_args.u
	var y := -det_scroll
	for sk in Rules.unit_skills(D, u):
		y = _det_skill(u, sk, y, det_clip.size.x, det_args.gained) + 12
	var h := y + det_scroll - 12
	det_scroll = clampf(det_scroll, 0, maxf(0.0, h - det_clip.size.y))


## 스킬 줄 밀어 보기: 휠과 손가락
func _det_input(ev: InputEvent) -> bool:
	if not det_clip.visible:
		det_drag = -1.0
		return false
	if ev is InputEventMouseButton:
		var pos: Vector2 = make_input_local(ev).position
		var inside := Rect2(det_clip.position, det_clip.size).has_point(pos)
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and inside:
			if ev.pressed:
				det_scroll += 40 if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN else -40
			return true
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed and inside:
				det_drag = pos.y
				return true
			if not ev.pressed and det_drag >= 0:
				det_drag = -1.0
				return true
	elif ev is InputEventMouseMotion and det_drag >= 0:
		var py: float = make_input_local(ev).position.y
		det_scroll += det_drag - py
		det_drag = py
		return true
	return false


# ───── 영웅 상세 창 (화면규칙 전5, HTML판 자리). o = 창 왼쪽 위. owned면 장비 칸과 판매, gained는 초월로 막 얻은 스킬 ─────
func _p2_detail(o: Vector2, u: Dictionary, owned: bool, gained := "") -> void:
	var h := Rules.hero(D, u.id)
	var bu = null
	if (owned or gained != "") and _cell_of(int(u.uid)) >= 0:
		for x in _preview()[0]:
			if int(x.slot) == _cell_of(int(u.uid)):
				bu = x
	if bu == null:
		bu = Battle.new(D, [Rules.battle_spec(D, u, 4, _plv())], [], {"seed": 1}).A[0]
	var pl = bu   # 효과·장비 없는 값: 바뀐 능력치를 초록·빨강으로
	if owned:
		var bare: Dictionary = u.duplicate(true)
		bare.erase("eq")
		bare.erase("keep")
		pl = Battle.new(D, [Rules.battle_spec(D, bare, 4, _plv())], [], {"seed": 1}).A[0]
	var g := Rules.hero_grade_at(D, u.id, u.star)
	_panel2(Rect2(o, Vector2(368, 505)), Color("221e2b"))
	btns.append({"rect": Rect2(o, Vector2.ZERO), "id": ""})
	var fr := Rect2(o + Vector2(19, 19), Vector2(67, 67))
	draw_rect(fr, Color("17141d"))
	_face(u.id, fr.grow(-2))
	draw_rect(fr.grow(-1), GRADE_COL[g - 1], false, 2.0)
	var nm := _hname(u.id)
	_t2(o + Vector2(95, 39), nm, 21, Color("ff9a3a"))
	var nw := font_b.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	_t2(o + Vector2(103 + nw, 39), str(h.get("alias", "")), 15, Color("c9bfae"))
	_t2(o + Vector2(250, 39), "Lv %d" % int(bu.level), 16, Color("ffd34d"), 100, HORIZONTAL_ALIGNMENT_RIGHT)
	var cx := o.x + 95
	for c in [["티어%d" % g, GRADE_COL[g - 1]], [str(D.races.get(h.get("race"), h.get("race", ""))), Color("7ccf7a")], [str(D.jobs.get(h.get("job"), h.get("job", ""))), Color("7fb0ff")]]:
		var w := ceilf(font.get_string_size(c[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 14
		var r := Rect2(cx, o.y + 63, w, 22)
		draw_rect(r, Color("17141d"))
		draw_rect(r.grow(-1), c[1], false, 2.0)
		_t2(Vector2(cx, o.y + 79), c[0], 13, c[1], w, HORIZONTAL_ALIGNMENT_CENTER, false)
		cx += w + 5
	draw_rect(Rect2(o + Vector2(19, 100), Vector2(331, 113)), Color("17141d"))
	var stats := [
		["체력", _comma(int(roundf(bu.maxHp))), bu.maxHp, pl.maxHp], ["공격", _comma(int(roundf(bu.atk))), bu.atk, pl.atk],
		["방어", _comma(int(roundf(bu.def))), bu.def, pl.def], ["공속", _dnum(1.0 / maxf(bu.interval, 0.01)), pl.interval, bu.interval],
		["치명타", "%d%%" % int(round(bu.crit * 100)), bu.crit, pl.crit],
		["사거리", {"melee": "1칸", "mid": "3칸", "long": "4칸", "far": "5칸"}.get(str(h.get("range", "")), "-"), 1.0, 1.0]]
	for i in stats.size():
		var q := o + Vector2(34 + (i % 2) * 157, 131 + (i / 2) * 32)
		var rt: float = float(stats[i][2]) / maxf(float(stats[i][3]), 0.0001)
		_t2(q, stats[i][0], 15, Color("a99f90"), -1, HORIZONTAL_ALIGNMENT_LEFT, false)
		_t2(q + Vector2(40, 0), stats[i][1], 17, Color("6fdc6f") if rt > 1.005 else (Color("ff6b6b") if rt < 0.995 else INK), 104, HORIZONTAL_ALIGNMENT_RIGHT, false)
	var y := 228.0
	if owned:
		var i := int(eq_pick.get("i", -1)) if int(eq_pick.get("uid", 0)) == int(u.uid) else -1
		var picked = u.eq[i] if i >= 0 and u.get("eq") is Array and i < u.eq.size() else null
		var bh := 55.0 if picked == null else 103.0
		draw_rect(Rect2(o + Vector2(19, y), Vector2(331, bh)), Color("17141d"))
		_t2(o + Vector2(31, y + 34), "장비", 16, INK, -1, HORIZONTAL_ALIGNMENT_LEFT, false)
		for sl in _eq_slots():
			var sr := Rect2(o + Vector2(84 + sl * 42, y + 9), Vector2(37, 37))
			var it = u.eq[sl] if u.get("eq") is Array and sl < u.eq.size() else null
			draw_rect(sr, Color("120f18"))
			if it == null:
				draw_rect(sr.grow(-1), Color("2c2735"), false, 2.0)
				_t2(Vector2(sr.position.x, sr.position.y + 26), "+", 19, Color("4a4258"), 37, HORIZONTAL_ALIGNMENT_CENTER, false)
			else:
				draw_rect(sr.grow(-1), _eq_col(it), false, 2.0)
				_t2(Vector2(sr.position.x - 2, sr.position.y + 27), _eq_name(it).left(1), 21, _eq_col(it).lightened(0.3), 37, HORIZONTAL_ALIGNMENT_CENTER, false)
				_t2(Vector2(sr.position.x, sr.position.y + 34), str(int(it.grade)), 12, INK, 34, HORIZONTAL_ALIGNMENT_RIGHT)
				if sl == i:
					draw_rect(sr.grow(1), INK, false, 2.0)
				btns.append({"rect": sr, "id": "dqs%d" % sl})
		if picked != null:
			_t2(o + Vector2(31, y + 82), "%s  %s" % [_eq_name(picked), _eq_desc(picked)], 16, Color("7effa0"), -1, HORIZONTAL_ALIGNMENT_LEFT, false)
			_btn2(Rect2(o + Vector2(258, y + 57), Vector2(80, 38)), "빼기", "dqout", S.eqBag.size() < _eq_bag_max(), "yellow", 17)
		y += bh + 15
	var kb := Rect2(o + Vector2(19, y), Vector2(331, (428 if owned else 486) - y))
	if owned or gained != "":
		if det_args.is_empty() or int(det_args.u.get("uid", 0)) != int(u.uid):
			det_scroll = 0.0
		det_args = {"u": u, "gained": gained}
		det_clip.position = kb.position
		det_clip.size = kb.size
		det_clip.visible = true
		det_clip.queue_redraw()
	else:   # 도감: 첫 궁극기 한 칸
		draw_rect(kb, Color("17141d"))
		var U: Dictionary = _d(h.get("ult"))
		_t2(kb.position + Vector2(14, 29), str(h.get("ultName", "스킬")), 17, Color("ff9a3a"), -1, HORIZONTAL_ALIGNMENT_LEFT, false)
		var un := _ult_dnum(U, h)
		_t2(kb.position + Vector2(14, 29), un, 16, Color("5fc8ff") if un.is_valid_int() else Color("f2b53a"), 303, HORIZONTAL_ALIGNMENT_RIGHT, false)
		if un.is_valid_int():
			var bp := kb.position + Vector2(312 - font_b.get_string_size(un, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x - 12, 14)
			draw_colored_polygon(PackedVector2Array([bp + Vector2(6, 0), bp + Vector2(0, 10), bp + Vector2(5, 10), bp + Vector2(3, 18), bp + Vector2(10, 7), bp + Vector2(5, 7), bp + Vector2(9, 0)]), Color("ffd34d"))
		var ut := _tex("res://assets/ui/ult/%s.png" % u.id)   # 설명 상자: 왼쪽 아이콘, 오른쪽 글 (화면규칙 전5)
		var tx := 14.0
		if ut:
			var ir := Rect2(kb.position + Vector2(14, 43), Vector2(52, 52))
			draw_texture_rect(ut, ir.grow(-3), false)
			draw_rect(ir, Color("5d5470"), false, 2.0)
			tx = 76.0
		draw_multiline_string(font_b, kb.position + Vector2(tx, 58), str(U.get("desc", "")), HORIZONTAL_ALIGNMENT_LEFT, 317 - tx, 15, int((kb.size.y - 56) / 19) + 1, Color("c9bfae"))
	if owned:
		_btn2(Rect2(o + Vector2(19, 439), Vector2(331, 50)), "판매 %dG" % Rules.hero_sell_price(D, u.id, int(u.star)), "sell", true, "red", 20)
	if gained == "":
		_x2(o + Vector2(-48, 0), "dclose")


# ───── 도감 (HTML판: 화면 전체, 왼쪽 목록 + 오른쪽 설명) ─────
func _p2_dex() -> void:
	btns = []
	draw_rect(Rect2(0, 0, 1280, 720), Color("1d1a24"))
	_btn2(Rect2(13, 11, 128, 41), "◀ 전투로", "dexclose", true, "blue", 17)
	var tx := 19.0
	for i in 5:
		var lab: String = ["영웅", "스킬", "이벤트", "몹", "레벨"][i]
		var r := Rect2(tx, 64, [80, 80, 98, 60, 80][i], 36)
		draw_rect(r, Color("ffd34d") if i == dex_tab else Color("2a2533"))
		draw_rect(r, Color("4a4259"), false, 2.0)
		_t2(Vector2(r.position.x, 89), lab, 18, Color("2a1d05") if i == dex_tab else Color("c9bfae"), r.size.x, HORIZONTAL_ALIGNMENT_CENTER, false)
		btns.append({"rect": r, "id": "dextab%d" % i})
		tx += r.size.x + 14
	match dex_tab:
		0: _dex_heroes()
		1: _dex_skills()
		2: _dex_events()
		3: _dex_mobs()
		4: _dex_levels()


## 필터 칩 한 묶음. 그린 뒤의 x를 돌려줌
func _dex_chips(x: float, y: float, key: String, items: Array) -> float:
	for it in items:
		var w := ceilf(font.get_string_size(str(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x) + 24
		var r := Rect2(x, y, w, 27)
		var on: bool = str(dex_f.get(key, "")) == str(it[0])
		var c: Color = it[2]
		draw_rect(r, c if on else Color("221e2b"))
		draw_rect(r, c, false, 2.0)
		_t2(Vector2(x, y + 19), str(it[1]), 15, Color("17141d") if on else c.lightened(0.35), w, HORIZONTAL_ALIGNMENT_CENTER, false)
		btns.append({"rect": r, "id": "dxf:%s:%s" % [key, it[0]]})
		x += w + 7
	return x + 6


func _dex_tiers() -> Array:
	var out := []
	for k in 4:
		out.append([str(k + 1), "티어%d" % (k + 1), GRADE_COL[k]])
	return out


func _dex_hint() -> void:
	_panel2(Rect2(928, 64, 333, 92), Color("221e2b"))
	draw_multiline_string(font_b, Vector2(946, 100), "칸을 누르면 여기에 자세한 정보가 나와요.", HORIZONTAL_ALIGNMENT_LEFT, 300, 16, 3, Color("a99f90"))


func _dex_heroes() -> void:
	_dex_chips(19, 114, "g", _dex_tiers())
	var jobs := []
	for k in D.jobs:
		jobs.append([k, D.jobs[k], Color("5fb0ff")])
	_dex_chips(19, 149, "job", jobs)
	var races := []
	for k in D.races:
		if k != "monster":
			races.append([k, D.races[k], Color("5fcf6a")])
	var els := []
	for k in D.elements.names:
		els.append([k, D.elements.names[k], ELC.get(k, Color("c9bfae"))])
	_dex_chips(_dex_chips(19, 184, "race", races), 184, "el", els)
	var all: Array = D.recruit.pool
	var ids := all.filter(func(id):
		var h := Rules.hero(D, id)
		if dex_f.has("g") and Rules.hero_grade_at(D, id, 1) != int(dex_f.g):
			return false
		for k in ["job", "race", "el"]:
			if dex_f.has(k) and str(h.get(k, "")) != str(dex_f[k]):
				return false
		return true)
	draw_rect(Rect2(19, 222, 893, 36), Color("2a2533"))
	_t2(Vector2(33, 248), "영웅 %d명" % ids.size() if dex_f.is_empty() else "영웅 %d / %d명" % [ids.size(), all.size()], 19, INK)
	for i in ids.size():
		var id = ids[i]
		var r := Rect2(roundf(19 + (i % 7) * 128.5), 270 + (i / 7) * 172, 122, 163)
		draw_rect(r, Color("2a2533"))
		var t := _tex("res://assets/heroes/%s.png" % id)
		if t:
			draw_texture_rect(t, Rect2(r.position + Vector2(1, 8), Vector2(120, 120)), false)
		draw_rect(r.grow(-1), GRADE_COL[Rules.hero_grade_at(D, id, 1) - 1], false, 2.0)
		if str(id) == dex_sel:
			draw_rect(r.grow(2), INK, false, 3.0)
		_t2(Vector2(r.position.x, r.end.y - 12), _hname(id), 16, INK, 122, HORIZONTAL_ALIGNMENT_CENTER)
		btns.append({"rect": r, "id": "xd:" + str(id)})
	if dex_sel != "":
		_p2_detail(Vector2(912, 117), {"uid": 0, "id": dex_sel, "star": 1}, false)
		btns[btns.size() - 1].rect.position = Vector2(1232, 64)
		draw_rect(Rect2(864, 117, 48, 48), Color("1d1a24"))
		_x2(Vector2(1213, 60), "dclose")
	else:
		_dex_hint()


func _dex_skills() -> void:
	_dex_chips(19, 114, "g", _dex_tiers())
	var ids := []
	for sk in Rules.skill_pool(D):
		var id = sk.id if sk is Dictionary else sk
		if not dex_f.has("g") or Rules.skill_grade(D, id) == int(dex_f.g):
			ids.append(id)
	draw_rect(Rect2(19, 152, 893, 36), Color("2a2533"))
	_t2(Vector2(33, 178), "스킬 %d개" % ids.size(), 19, INK)
	for i in ids.size():
		var id = ids[i]
		var r := Rect2(19 + (i % 8) * 112, 200 + (i / 8) * 134, 104, 124)
		draw_rect(r, Color("2a2533"))
		_relic_icon(id, Rect2(r.position + Vector2(16, 10), Vector2(72, 72)), Rules.skill_grade(D, id))
		draw_rect(r.grow(-1), GRADE_COL[Rules.skill_grade(D, id) - 1], false, 2.0)
		if str(id) == dex_sel:
			draw_rect(r.grow(2), INK, false, 3.0)
		_t2(Vector2(r.position.x, r.end.y - 13), _sname(id), 15, INK, 104, HORIZONTAL_ALIGNMENT_CENTER)
		btns.append({"rect": r, "id": "xd:" + str(id)})
	if dex_sel != "":
		_panel2(Rect2(928, 64, 333, 340), Color("221e2b"))
		_t2(Vector2(946, 104), _sname(dex_sel), 21, Color("ff9a3a"))
		_t2(Vector2(946, 135), "티어%d" % Rules.skill_grade(D, dex_sel), 16, GRADE_COL[Rules.skill_grade(D, dex_sel) - 1])
		draw_rect(Rect2(942, 149, 305, 2), Color("3b3447"))
		draw_multiline_string(font_b, Vector2(946, 181), _skill_desc(dex_sel), HORIZONTAL_ALIGNMENT_LEFT, 297, 17, 10, INK)
	else:
		_dex_hint()


func _dex_events() -> void:
	var info: Dictionary = _d(D.events.get("info"))
	var kinds: Array = info.keys().filter(func(k): return not k in ["oddeven", "chest"])
	var rh := minf(66.0, floorf(596.0 / maxi(1, kinds.size())))
	for i in kinds.size():
		var k: String = kinds[i]
		var r := Rect2(19, 114 + i * rh, 893, rh - 5)
		draw_rect(r, Color("2a2533"))
		draw_rect(r, Color("4a4259"), false, 2.0)
		var t := _tex("res://assets/ui/evi/%s.png" % k)
		if t:
			var side := minf(40.0, r.size.y - 8)
			var h := float(t.get_height())
			draw_texture_rect_region(t, Rect2(r.position + Vector2(10 + (40 - side) / 2, (r.size.y - side) / 2), Vector2(side, side)), Rect2(0, 0, minf(float(t.get_width()), h), h))
		var mid := r.position.y + r.size.y / 2
		_t2(Vector2(72, mid - 3), str(_d(info[k]).get("name", k)), 17, INK)
		_t2(Vector2(72, mid + 17), str(_d(info[k]).get("desc", "")), 14, Color("a99f90"), 830, HORIZONTAL_ALIGNMENT_LEFT, false)


func _dex_mobs() -> void:
	var MV: Dictionary = _d(D.events.get("mimic"))
	var RNG := {"melee": "1칸", "mid": "3칸", "long": "4칸", "far": "5칸"}
	var list := [["mimic", "갈색 미믹", 1.0, "w", "hitSlow"], ["mimicBlue", "파랑 미믹", float(JS.orv(MV.get("blueHp"), 1)), "b", "ultBlind"], ["mimicKing", "왕관 미믹", 1.0, "k", "shieldBreakStun"]]
	for i in 3:
		var e: Array = list[i]
		var hid: String = "mimic" if e[0] == "mimicBlue" else e[0]
		var h: Dictionary = Rules.hero(D, hid)
		var r := Rect2(19 + (i % 2) * 455, 114 + (i / 2) * 302, 438, 290)
		draw_rect(r, Color("2a2533"))
		draw_rect(r, Color("4a4259"), false, 2.0)
		var p := r.position
		var gc: Color = GRADE_COL[clampi(Rules.hero_grade_at(D, hid, 1), 1, 4) - 1]
		var fr := Rect2(p + Vector2(14, 14), Vector2(66, 66))
		draw_rect(fr, Color("17141d"))
		var t := _tex("res://assets/events/%s.png" % {"mimic": "mimic", "mimicBlue": "mimic_g2", "mimicKing": "mimic_king"}[e[0]])
		if t:
			var th := float(t.get_height())
			draw_texture_rect_region(t, fr.grow(-3), Rect2(0, 0, minf(float(t.get_width()), th), th))
		draw_rect(fr, gc, false, 2.0)
		_t2(p + Vector2(94, 40), str(e[1]), 21, Color("ff9a3a"))
		_t2(p + Vector2(324, 40), "Lv 1", 16, Color("ffd34d"), 100, HORIZONTAL_ALIGNMENT_RIGHT)
		_t2(p + Vector2(94, 74), "몬스터", 15, Color("5fcf6a"))
		var sb := Rect2(p + Vector2(14, 94), Vector2(410, 104))
		draw_rect(sb, Color("221e2b"))
		var rg: String = RNG.get(str(h.get("range", "")), "-")
		if e[3] == "b":
			rg = RNG.get(str(MV.get("blueRange", "")), "2칸")
		var aspd := str(snappedf(1.0 / maxf(JS.num(h.get("interval")), 0.01), 0.01)).trim_suffix(".0")
		var cells := [["체력", _comma(int(roundf(float(h.get("hp", 0)) * float(e[2]))))], ["공격", str(int(roundf(JS.num(MV.get("dmg")))))], ["방어", str(int(roundf(JS.num(h.get("def")))))], ["공속", aspd], ["사거리", rg]]
		for j in cells.size():
			var q := sb.position + Vector2(12 + (j % 2) * 205, 28 + (j / 2) * 31)
			_t2(q, cells[j][0], 15, Color("a99f90"), -1, HORIZONTAL_ALIGNMENT_LEFT, false)
			_t2(q + Vector2(58, 0), cells[j][1], 17, INK, 124, HORIZONTAL_ALIGNMENT_RIGHT)
		var sk: Dictionary = _d(_d(D.events.get("mimicSkills")).get(e[3]))
		var kb := Rect2(p + Vector2(14, 208), Vector2(410, 70))
		draw_rect(kb, Color("221e2b"))
		var ir := Rect2(kb.position + Vector2(10, 12), Vector2(46, 46))
		draw_rect(ir, Color("17141d"))
		var it := _tex("res://assets/ui/pas/%s.png" % e[4])
		if it:
			draw_texture_rect(it, ir.grow(-5), false)
		draw_rect(ir, gc, false, 2.0)
		_t2(kb.position + Vector2(68, 25), str(sk.get("name", "")), 17, Color("ff9a3a"), -1, HORIZONTAL_ALIGNMENT_LEFT, false)
		draw_multiline_string(font_b, kb.position + Vector2(68, 46), str(sk.get("desc", "")), HORIZONTAL_ALIGNMENT_LEFT, 332, 14, 2, Color("c9bfae"))


func _dex_levels() -> void:
	var need: Array = D.player.need
	var rows := need.size() + 1
	var rh := minf(37.0, floorf(560.0 / rows))
	var me := int(Rules.player_level(D, int(S.get("xp", 0))).level)
	var cols := ["레벨", "영웅 Lv", "전장 칸", "유물 칸", "다음 경험치"]
	var xs := [19.0, 130.0, 284.0, 456.0, 628.0, 912.0]
	for j in 5:
		_t2(Vector2(xs[j], 138), cols[j], 16, Color("a99f90"), xs[j + 1] - xs[j], HORIZONTAL_ALIGNMENT_CENTER, false)
	draw_rect(Rect2(19, 150, 893, 2), Color("3b3447"))
	var P: Dictionary = D.player
	for L in range(1, rows + 1):
		var y := 154 + (L - 1) * rh
		if L == me:
			draw_rect(Rect2(19, y, 893, rh), Color("24344f"))
			draw_rect(Rect2(19, y, 893, rh), Color("4aa8ff"), false, 2.0)
		var f: Array = P.field
		var sl: Array = P.skillSlots
		var vals := [str(L), str(Rules.hero_level(D, L)), str(int(f[L - 1])) if L <= f.size() else "-", str(int(sl[L - 1])) if L <= sl.size() else "-", str(int(need[L - 1])) if L <= need.size() else "MAX"]
		for j in 5:
			_t2(Vector2(xs[j], y + rh / 2 + 6), vals[j], 16, INK, xs[j + 1] - xs[j], HORIZONTAL_ALIGNMENT_CENTER, false)


# ───── 전체 화면: 저장 칸 · 챕터 고르기 · 업그레이드 (HTML판 머리줄·틀) ─────
const GOLD_LINE := Color("8a7652")
var ch_feat := 0


func _p2_page(title: String) -> void:
	if font_b == null:
		_t2(Vector2(-999, -999), "", 12)
	draw_rect(Rect2(0, 0, 1280, 720), Color("120e20"))
	draw_rect(Rect2(0, 0, 1280, 82), Color("241c38"))
	draw_rect(Rect2(0, 81, 1280, 4), GOLD_LINE)
	_t2(Vector2(0, 58), title, 40, Color("ffe9a8"), 1280, HORIZONTAL_ALIGNMENT_CENTER)


func _frame2(r: Rect2, fill := Color("1b1530")) -> void:
	draw_rect(r, GOLD_LINE)
	draw_rect(r.grow(-4), fill)


func _p2_slots() -> void:
	_p2_page("저장 칸")
	for i in SLOTS:
		var n := i + 1
		var q: Dictionary = slot_info[i]
		var r := Rect2(95 + i * 375, 108, 340, 432)
		var pic := Rect2(r.position + Vector2(16, 56), Vector2(308, 192))
		if q.is_empty():
			draw_rect(r, Color("2a2533"))
			draw_rect(r.grow(-4), Color("0c0a14"))
			draw_rect(pic, Color("08060e"))
			_t2(Vector2(pic.position.x, pic.position.y + 132), "+", 96, Color(1, 1, 1, 0.12), pic.size.x, HORIZONTAL_ALIGNMENT_CENTER, false)
			_t2(Vector2(r.position.x, r.position.y + 39), "칸 %d" % n, 24, Color("6f6a80"), 340, HORIZONTAL_ALIGNMENT_CENTER)
			_t2(Vector2(r.position.x, r.position.y + 330), "빈 칸", 24, Color("6f6a80"), 340, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_frame2(r)
			_t2(Vector2(r.position.x, r.position.y + 39), "칸 %d" % n, 24, Color("ffe9a8"), 340, HORIZONTAL_ALIGNMENT_CENTER)
			var t := _tex("res://assets/bg/%s" % str(_chap(q.ch).get("bg", "bg_field.png")).get_file())
			if t:
				var tw := float(t.get_width())
				var sh := tw * pic.size.y / pic.size.x
				draw_texture_rect_region(t, pic, Rect2(0, t.get_height() - sh, tw, sh))
			var ids: Array = q.ids
			for k in ids.size():
				_spr2(ids[k], Vector2(pic.get_center().x + (k - (ids.size() - 1) / 2.0) * 70, pic.end.y - 14), false, 0)
			var lines := [
				["%d장 %s" % [q.ch, _chap(q.ch).get("name", "")], INK],
				["%s  ·  스테이지 %s" % [str(q.diff).to_upper(), q.stage], Color("a3a8c6")],
				["체력 %d/%d" % [q.life, q.max], Color("ff8a8f")],
				["훈장 %d" % q.medals, Color("ffd34d")],
			]
			for k in lines.size():
				_t2(Vector2(r.position.x, r.position.y + 294 + k * 38), lines[k][0], 19, lines[k][1], 340, HORIZONTAL_ALIGNMENT_CENTER)
		_btn2(Rect2(r.position.x, 558, 340, 60), "시작하기" if q.is_empty() else "이어 하기", "slot%d" % n, true, "yellow", 23)
		_btn2(Rect2(r.position.x + 80, 634, 180, 46), "지우기", "sdel%d" % n, not q.is_empty(), "red", 19)
	if slot_del > 0:
		btns = []   # 뒤에 깔린 버튼은 안 눌리게
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.7))
		var b := Rect2(390, 220, 500, 270)
		_panel2(b)
		_t2(Vector2(b.position.x, b.position.y + 82), "칸 2를 지울까요?" if slot_del == 2 else "칸 %d을 지울까요?" % slot_del, 28, INK, 500, HORIZONTAL_ALIGNMENT_CENTER)
		_t2(Vector2(b.position.x, b.position.y + 134), "진행, 훈장, 영구 강화가 모두 없어져요.", 19, Color("a3a8c6"), 500, HORIZONTAL_ALIGNMENT_CENTER)
		_btn2(Rect2(b.position.x + 46, b.position.y + 176, 196, 56), "지우기", "sdelok", true, "red")
		_btn2(Rect2(b.position.x + 258, b.position.y + 176, 196, 56), "취소", "sdelno", true, "gray")


func _p2_chsel() -> void:
	_p2_page("챕터")
	var m := _prog()
	_btn2(Rect2(22, 22, 158, 40), "업그레이드", "meta", true, "blue", 18)
	_t2(Vector2(980, 54), "훈장 %d" % m.medals, 22, Color("ffd34d"), 214, HORIZONTAL_ALIGNMENT_RIGHT)
	if not S.get("units", []).is_empty() and S.stage < Rules.stage_count(D) and S.life > 0:
		_x2(Vector2(1210, 17), "chx")
	# 왼쪽: 챕터 그림 + 난이도 + 설명
	_frame2(Rect2(22, 97, 628, 609))
	var map := Rect2(29, 104, 614, 595)
	var C := _chap(pick_c)
	var I: Dictionary = C.get("info", {})
	var bgt := _tex("res://assets/bg/%s" % str(C.get("bg", "bg_field.png")).get_file())
	if bgt:
		var sw := minf(bgt.get_width(), bgt.get_height() * map.size.x / map.size.y)
		draw_texture_rect_region(bgt, map, Rect2((bgt.get_width() - sw) / 2.0, 0, sw, sw * map.size.y / map.size.x))
	draw_rect(Rect2(29, 104, 614, 64), Color(0.09, 0.08, 0.114, 0.82))
	_t2(Vector2(29, 148), "챕터 %d %s" % [pick_c, C.get("name", "")], 29, Color("ffe9a8"), 614, HORIZONTAL_ALIGNMENT_CENTER)
	var tiers: Array = CHI.get("tiers", [])
	for i in tiers.size():
		var tr: Dictionary = tiers[i]
		var r := Rect2(40 + i * 123, 178, 117, 50)
		var ok := _diff_ok(pick_c, tr.id)
		var on: bool = tr.id == pick_d
		draw_rect(r, Color("17141d"))
		draw_rect(r.grow(-3), Color("2e6a3a") if on else Color("1f1f1f"))
		if on:
			draw_rect(r.grow(2), Color("ffc93c"), false, 4.0)
		_t2(Vector2(r.position.x, r.position.y + 35), str(tr.id).to_upper(), 23, Color.WHITE if ok else Color("6b6b6b"), 117, HORIZONTAL_ALIGNMENT_CENTER, on)
		btns.append({"rect": r, "id": "chd" + str(tr.id)})
	draw_rect(Rect2(43, 587, 587, 98), Color(0.09, 0.08, 0.114, 0.8))
	if ch_why != "":
		draw_multiline_string(font_b, Vector2(58, 625), "잠김: " + ch_why, HORIZONTAL_ALIGNMENT_LEFT, 560, 19, 3, Color("ff9a8a"))
	else:
		for tr in tiers:
			if tr.id == pick_d:
				_t2(Vector2(58, 617), str(tr.name), 19, Color("ffd34d"))
				var lines: Array = tr.get("lines", [tr.get("desc", "")])
				for k in mini(2, lines.size()):
					_t2(Vector2(58, 643 + k * 25), str(lines[k]), 17, Color.WHITE)
	# 오른쪽 위: 챕터 고르기
	_frame2(Rect2(667, 97, 592, 105))
	var chs: Array = CHI.get("chapters", [])
	var x := 963.0 - (67 + chs.size() * 64) / 2.0
	for i in chs.size() + 1:
		var no := int(chs[i].no) if i < chs.size() else 0
		var big: bool = no == pick_c
		var sz := 67.0 if big else 51.0
		var r := Rect2(roundf(x), 149 - sz / 2, sz, sz)
		x += sz + 13
		if i >= chs.size():
			draw_rect(r, Color("b9aecf"))
			draw_rect(r.grow(-3), Color("17141d"))
			_t2(Vector2(r.position.x, r.position.y + sz / 2 + 6), "???", 15, Color("9d94ab"), sz, HORIZONTAL_ALIGNMENT_CENTER, false)
			continue
		var ok := _ch_ok(no)
		draw_rect(r, Color("ffc93c") if big else Color("b9aecf"))
		var t := _tex("res://assets/bg/%s" % str(chs[i].bg).get_file())
		var ir := r.grow(-4 if big else -3)
		if t:
			var q := float(t.get_height())
			draw_texture_rect_region(t, ir, Rect2((t.get_width() - q) / 2.0, 0, q, q), Color.WHITE if ok else Color(0.35, 0.35, 0.35))
		_t2(ir.position + Vector2(3, ir.size.y - 4), str(no), 19, Color.WHITE)
		var mx := 0
		for d in DIFFS:
			if JS.truthy(m.cleared.get("%d:%s" % [no, d])):
				var mt := _tex("res://assets/chapter/ch_medal_%s.png" % d)
				if mt:
					draw_texture_rect(mt, Rect2(r.position + Vector2(mx * 16 - 4, -10), Vector2(18, 18)), false)
				mx += 1
		btns.append({"rect": r, "id": "chc%d" % no})
	# 오른쪽: 특징 (아이콘을 누르면 아래에 설명)
	_frame2(Rect2(667, 219, 592, 393))
	_t2(Vector2(688, 259), "특징", 22, Color("ffe9a8"))
	draw_rect(Rect2(688, 268, 549, 3), Color("3b3252"))
	var items := []
	for f in I.get("feats", []):
		items.append({"icon": "res://assets/chapter/%s" % ("ui_swampcell.png" if f.name == "늪지대" else "ui_crycell.png"), "name": str(f.name), "desc": str(f.desc)})
	for v in I.get("events", []):
		items.append({"icon": "res://assets/chapter/%s" % str(v.icon).get_file(), "name": str(v.name), "desc": str(v.desc) + " " + str(v.get("note", ""))})
	var BL: Array = I.get("bell", [])
	if not BL.is_empty():
		var rows := []
		for b in BL:
			rows.append("%d단계 %s · %s" % [int(b.tier), str(b.name), str(b.desc)])
		items.append({"icon": "res://assets/chapter/%s" % str(BL[0].get("tierIcon", "")).get_file(), "name": str(I.get("rageName", "분노")), "desc": "\n".join(rows)})
	if items.is_empty():
		_t2(Vector2(688, 316), "기본 챕터예요.", 17, Color("c9bfae"))
	else:
		ch_feat = clampi(ch_feat, 0, items.size() - 1)
		for k in items.size():
			var r := Rect2(687 + k * 71, 276, 63, 63)
			draw_rect(r, Color("ffc93c") if k == ch_feat else Color("3b3252"))
			draw_rect(r.grow(-4), Color("100d18"))
			var t := _tex(items[k].icon)
			if t:
				draw_texture_rect(t, r.grow(-9), false)
			btns.append({"rect": r, "id": "chf%d" % k})
		var box := Rect2(689, 351, 548, 176)
		draw_rect(box, Color("3b3252"))
		draw_rect(box.grow(-3), Color("100d18"))
		_t2(box.position + Vector2(10, 30), items[ch_feat].name, 19, Color("ffe9a8"))
		draw_multiline_string(font_b, box.position + Vector2(10, 60), items[ch_feat].desc, HORIZONTAL_ALIGNMENT_LEFT, 528, 17, 6, Color("e4dcf2"))
	draw_multiline_string(font, Vector2(689, 558), str(I.get("story", "")), HORIZONTAL_ALIGNMENT_LEFT, 548, 15, 3, Color("8d84a6"))
	_btn2(Rect2(667, 629, 592, 69), "입장", "chgo", _ch_ok(pick_c) and _diff_ok(pick_c, pick_d), "yellow", 27)
	_t2(Vector2(667, 716), "입장하면 지금 판은 새 판으로 바뀌어요.", 13, Color("8d84a6"), 592, HORIZONTAL_ALIGNMENT_CENTER, false)


# ───── 업그레이드: 가운데(모닥불)에서 뻗는 거미줄 망 (HTML판 upRender) ─────
const UP_K := 4.0 / 3.0   # HTML판 960x540 -> 1280x720
const UP_C := Vector2(585, 332)
const UP_CELL := Vector2(82, 74) * UP_K
## 칸 자리(가로 칸, 세로 칸). 데이터에 새 칸이 생기면 여기에 자리를 더해요
const UP_POS := {"mercCost": [5, 2], "rg2": [6, 2], "rg3": [7, 2], "rg4": [8, 2], "sg2": [-4, 0], "sg3": [-5, 0], "sg4": [-6, 0], "mg2": [-4, 1], "mg3": [-5, 1], "mg4": [-6, 1], "lg2": [5, 0], "lg3": [6, 0], "lg4": [7, 0], "hg2": [4, 2], "hg3": [4, 3], "hg4": [4, 4], "gg2": [1, 2], "gg3": [1, 3], "gg4": [1, 4], "start": [0, 0], "bag": [0, -1], "relic": [-1, -1], "potion": [0, -2], "shopSlot": [-2, 0], "shopReset": [-3, 0], "merchSlot": [-2, 1], "merchHero": [-3, 1], "swampSlot": [-2, 2], "merchOff": [-1, 1], "merchOffMin": [-1, 2], "startGold": [2, 0], "life": [2, -1], "clearGold": [3, 0], "lootReset": [4, 0], "campfire": [2, 1], "eventReset": [3, 1], "daisReset": [4, 1], "groll": [1, 1], "mimic": [2, 2], "mBlueUp": [2, 3], "mKingUp": [3, 3], "fairyReset": [3, 2], "merchReset": [-3, 2], "swampReset": [-2, 3], "crystalSlot": [-4, 2], "crystalReset": [-4, 3], "grollCost": [1, -1], "t_hp": [0, 5], "t_atk": [0, 6], "g_hp": [-3, 6], "g_def": [-3, 7], "w_atk": [-2, 6], "w_hp": [-2, 7], "a_atk": [-1, 6], "a_crit": [-1, 7], "r_atk": [1, 6], "r_crit": [1, 7], "m_atk": [2, 6], "m_hp": [2, 7], "b_hp": [3, 6], "b_def": [3, 7]}
var up_pan := Vector2.ZERO
var up_press = null   # { id, start, pan, moved }
var up_mouse := Vector2(-999, -999)
var up_list := false
var up_scroll := 0.0
var up_list_h := 0.0
var up_fx := {}
var up_bg: Texture2D


func _up_nodes(nodes: Dictionary) -> Dictionary:
	var out := {}
	var extra := 0
	for L in D.meta.lines:
		for N in L.nodes:
			if Rules.meta_status(D, nodes, N.id) == "locked":
				continue
			var p: Array = [-3 + extra % 8, 8]
			if UP_POS.has(str(N.id)):
				p = UP_POS[str(N.id)]
			else:
				extra += 1
			out[str(N.id)] = {"N": N, "L": L, "at": UP_C + up_pan + Vector2(p[0], p[1]) * UP_CELL, "n": mini(int(nodes.get(N.id, 0)), N.cost.size())}
	return out


## 열린 칸이 전부 화면 안으로 끌려 올 수 있는 만큼만 움직여요
func _up_clamp(p: Vector2) -> Vector2:
	var lo := Vector2(-120, -120)
	var hi := Vector2(120, 120)
	var V := _up_nodes(_prog().nodes)
	for id in V:
		var at: Vector2 = V[id].at - up_pan
		lo = lo.min(Vector2(1180, 630) - at)
		hi = hi.max(Vector2(100, 170) - at)
	return p.clamp(lo, hi)


func _up_input(ev: InputEvent) -> bool:
	if ev is InputEventMouseMotion:
		up_mouse = make_input_local(ev).position
	if ev is InputEventMouseButton:
		var pos: Vector2 = make_input_local(ev).position
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if ev.pressed and up_list and pos.x > 640:
				up_scroll = clampf(up_scroll + (60 if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN else -60), 0, maxf(0, up_list_h - 635))
			return true
		if ev.button_index != MOUSE_BUTTON_LEFT:
			return false
		if ev.pressed:
			if pos.y < 85 or (up_list and pos.x > 640):
				return false
			# 칸은 누른 채 끌면 이동, 그대로 떼면 강화
			var id := ""
			for b in btns:
				if b.rect.has_point(pos):
					id = b.id
					break
			up_press = {"id": id, "start": pos, "pan": up_pan, "moved": false}
			return true
		if up_press != null:
			var p: Dictionary = up_press
			up_press = null
			if not p.moved and p.id != "":
				_press(p.id)
			return true
	elif ev is InputEventMouseMotion and up_press != null:
		var pos: Vector2 = make_input_local(ev).position
		if up_press.start.distance_to(pos) > 6:
			up_press.moved = true
		if up_press.moved:
			up_pan = _up_clamp(up_press.pan + pos - up_press.start)
		return true
	return false


## 도트 바탕: 점 1개 = 4px, 색 띠를 계단처럼 끊고 경계는 체크 점 섞기
func _up_bg() -> Texture2D:
	if up_bg == null:
		var C := ["7a5058", "634264", "4d3566", "3a2a57", "2a2045", "1c1631"]
		var B := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
		var im := Image.create(300, 260, false, Image.FORMAT_RGBA8)
		for j in 260:
			for i in 300:
				var d := Vector2((i - 150) * 3, (j - 130) * 3 * 1.15).length() / 62.0
				var b := int(d)
				var f := d - b
				if f > 0.62 and (f - 0.62) / 0.38 > (B[(j % 4) * 4 + i % 4] + 0.5) / 16.0:
					b += 1
				if b < C.size():
					im.set_pixel(i, j, Color(C[b]))
		up_bg = ImageTexture.create_from_image(im)
	return up_bg


## 설명 한 줄 [앞, 초록(다음 단계에서 더), 뒤] (HTML판 upDesc)
func _up_desc(N: Dictionary, L: Dictionary, n: int) -> Array:
	var more: bool = n < N.cost.size()
	var u := str(N.unit) if N.get("unit") != null else ""
	var sp := "" if n > 0 else " "
	var base = Rules.meta_base(D, N)
	if base != null:
		var add := JS.num(N.add)
		return [str(N.name).replace(" +1", "") + ((" +%s%s" % [_num(add * n), u]) if n > 0 else ""), ("%s(+%s%s)" % [sp, _num(add), u]) if more else "", " (기존 %s%s)" % [_num(base), u]]
	if JS.truthy(N.get("shift")) or JS.truthy(N.get("gradeUp")):
		var su := u if u != "" else "단계"
		var sa := JS.num(N.get("add")) if JS.truthy(N.get("add")) else 1.0
		return [str(N.name) + ((" +%s%s" % [_num(sa * n), su]) if n > 0 else ""), ("%s(+%s%s)" % [sp, _num(sa), su]) if more else "", ""]
	var hero: bool = JS.truthy(N.get("hero"))
	var unit := "%" if hero else u
	var add2 := roundf(JS.num(N.add) * 100) if hero else JS.num(N.add)
	var who := str(N.name)
	if hero:
		who = str(L.name) + " 영웅의 " + str({"atk": "공격력", "hp": "체력", "def": "방어력", "crit": "치명타 확률"}.get(N.hero, ""))
	var c := who.unicode_at(who.length() - 1)
	var j := "이" if c >= 0xAC00 and c <= 0xD7A3 and (c - 0xAC00) % 28 != 0 else "가"
	return [who + j + " " + ((_num(add2 * n) + unit) if n > 0 else ""), ("(+%s%s)" % [_num(add2), unit]) if more else "", "씩 오른다."]


func _up_w(t: String, size: int) -> float:
	return font_b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _up_line(p: Vector2, parts: Array, size: int, col: Color) -> void:
	for k in 3:
		if parts[k] != "":
			_t2(p, parts[k], size, Color("7ee08a") if k == 1 else col, -1, HORIZONTAL_ALIGNMENT_LEFT, false)
			p.x += _up_w(parts[k], size)


func _up_cell(r: Rect2, id: String, on: bool, b: float) -> void:
	draw_rect(r.grow(b + 2), Color("17141d"))
	draw_rect(r.grow(b), Color("ffd34d") if on else Color.WHITE)
	draw_rect(r, Color("3a2a57") if on else Color("0f0c15"))
	var t := _tex("res://assets/ui/up/%s.png" % id)
	if t:
		var w := 48.0 * r.size.x / 75.0 if r.size.x > 60 else 48.0
		draw_texture_rect(t, Rect2(r.get_center() - Vector2(w, w) / 2, Vector2(w, w)), false)


func _up_medal(p: Vector2, sz: float) -> void:
	draw_rect(Rect2(p, Vector2(sz, sz)), Color("17141d"))
	draw_rect(Rect2(p + Vector2(3, 3), Vector2(sz - 6, sz - 6)), Color("ffd34d"))


func _p2_meta() -> void:
	_p2_page("")
	draw_texture_rect(_up_bg(), Rect2(UP_C + up_pan - Vector2(600, 520), Vector2(1200, 1040)), false)
	var m := _prog()
	var V := _up_nodes(m.nodes)
	# 연결선: 가로·세로만. 어두운 테 먼저, 색은 그 위에
	for pass_i in 2:
		var w := 5.0 if pass_i == 0 else 2.0
		for id in V:
			var it: Dictionary = V[id]
			var col := Color("17141d")
			if pass_i == 1:
				col = Color("d9b45a") if it.n > 0 else (Color("d8d0ee") if m.medals >= int(it.N.cost[it.n]) else Color("8a7fb0"))
			for q in _arr_req(it.N):
				if not V.has(str(q)):
					continue
				var a: Vector2 = V[str(q)].at
				var b: Vector2 = it.at
				var pts := [a, b]
				if not (is_equal_approx(a.x, b.x) or is_equal_approx(a.y, b.y)):
					var my := b.y - UP_CELL.y / 2
					pts = [a, Vector2(a.x, my), Vector2(b.x, my), b]
				for k in pts.size() - 1:
					var lo: Vector2 = pts[k].min(pts[k + 1]) - Vector2(w, w) / 2
					var hi: Vector2 = pts[k].max(pts[k + 1]) + Vector2(w, w) / 2
					draw_rect(Rect2(lo.round(), (hi - lo).round()), col)
	var mouse := up_mouse
	var area := Rect2(0, 85, 640 if up_list else 1280, 635)
	var hover := ""
	var now := Time.get_ticks_msec()
	for id in V:
		var it: Dictionary = V[id]
		var r := Rect2((it.at - Vector2(37, 37)).round(), Vector2(75, 75))
		var hit := r.intersection(area)
		if hit.has_area():
			btns.append({"rect": hit, "id": "mu" + id})
			if hit.has_point(mouse) and up_press == null:
				hover = id
		var fx_t := -1.0
		if up_fx.get("id") == id:
			fx_t = (now - int(up_fx.t)) / 1000.0
			if up_fx.ok and fx_t < 0.28:
				var sc: float = [0.86, 0.95, 1.07, 1.18, 1.09, 1.0][int(fx_t / 0.047) % 6]
				r = Rect2(r.get_center() - r.size * sc / 2, r.size * sc)
			elif not up_fx.ok and fx_t < 0.26:
				r.position.x += [0, -8, 8, -4, 0][int(fx_t / 0.052) % 5]
		draw_rect(Rect2(r.position + Vector2(-5, 3), r.size + Vector2(10, 10)), Color(0, 0, 0, 0.35))
		_up_cell(r, id, it.n > 0, 3)
		if _tex("res://assets/ui/up/%s.png" % id) == null:
			draw_multiline_string(font_b, r.position + Vector2(3, 32), str(it.N.name), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 6, 14, 3, Color.WHITE)
		if hover == id:
			draw_rect(r, Color(1, 1, 1, 0.08))
		if it.n >= it.N.cost.size():
			var e := Rect2(r.end - Vector2(33, 19), Vector2(31, 16))
			draw_rect(e.grow(1), Color("8a8296"))
			draw_rect(e, Color("17141d"))
			_t2(Vector2(e.position.x, e.position.y + 13), "MAX", 12, INK, 31, HORIZONTAL_ALIGNMENT_CENTER, false)
		elif it.N.cost.size() > 1 and it.n > 0:
			var e := Rect2(r.end - Vector2(21, 20), Vector2(20, 19))
			draw_rect(e.grow(1), Color("17141d"))
			draw_rect(e, Color("ffd34d"))
			_t2(Vector2(e.position.x, e.position.y + 16), str(it.n), 15, Color("4a2f0a"), 20, HORIZONTAL_ALIGNMENT_CENTER, false)
		if fx_t >= 0 and fx_t < 0.42 and up_fx.ok:
			# 도트 폭죽 한 발 (화면규칙 아5)
			var q := floorf(fx_t / 0.42 * 7) / 7
			for k in 8:
				var p: Vector2 = it.at + Vector2.from_angle(PI / 4 * k) * lerpf(35, 61, q) + Vector2(0, 8 * q)
				draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color(0.09, 0.08, 0.11, 1 - q))
				draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(Color("ffd34d") if k % 2 else Color.WHITE, 1 - q))
	if up_list:
		_up_list_draw(V)
	elif hover != "":
		var it: Dictionary = V[hover]
		var parts := _up_desc(it.N, it.L, it.n)
		var dw := _up_w(parts[0] + parts[1] + parts[2], 16)
		var w := maxf(453, dw + 28)
		var x: float = it.at.x + 49
		if x + w > 1275:
			x = it.at.x - 49 - w
		var b := Rect2(roundf(x), roundf(clampf(it.at.y - 37, 90, 630)), w, 82)
		draw_rect(b.grow(3), Color("17141d"))
		draw_rect(b, Color("b99a5a"))
		draw_rect(b.grow(-3), Color("221b36"))
		var nm: String = str(it.N.name).replace(" +1", "")
		_t2(b.position + Vector2(14, 34), nm, 20, Color("ffd34d"), -1, HORIZONTAL_ALIGNMENT_LEFT, false)
		var mx: bool = it.n >= it.N.cost.size()
		_t2(b.position + Vector2(24 + _up_w(nm, 20), 34), "MAX" if mx else "LV %d/%d" % [it.n, it.N.cost.size()], 16, Color("9d94ab"), -1, HORIZONTAL_ALIGNMENT_LEFT, false)
		if not mx:
			var cost := str(int(it.N.cost[it.n]))
			var cx := b.end.x - 14 - _up_w(cost, 19)
			_t2(Vector2(cx, b.position.y + 34), cost, 19, Color("ff8a80") if m.medals < int(cost) else INK, -1, HORIZONTAL_ALIGNMENT_LEFT, false)
			_up_medal(Vector2(cx - 27, b.position.y + 15), 21)
		_up_line(b.position + Vector2(14, 64), parts, 16, Color("d9d0e6"))
	draw_rect(Rect2(0, 0, 1280, 82), Color("241c38"))
	draw_rect(Rect2(0, 81, 1280, 4), GOLD_LINE)
	_t2(Vector2(0, 58), "업그레이드", 40, Color("ffe9a8"), 1280, HORIZONTAL_ALIGNMENT_CENTER)
	_btn2(Rect2(23, 25, 147, 35), "훈장 +50 (시험)", "zmedal", true, "blue", 16)
	_btn2(Rect2(181, 25, 95, 35), "모두 찍기", "zall", true, "blue", 16)
	_btn2(Rect2(287, 25, 58, 35), "리셋", "zreset", true, "blue", 16)
	var ms := str(m.medals)
	var mw := _up_w(ms, 30)
	_t2(Vector2(1132 - mw, 56), ms, 30, INK)
	_up_medal(Vector2(1097 - mw, 29), 27)
	var menu := Rect2(1151, 17, 50, 50)
	draw_rect(menu, Color("17141d"))
	draw_rect(menu.grow(-3), Color("5a5068") if up_list else Color("3b3546"))
	var mt := _tex("res://assets/ui/up/_menu.png")
	if mt:
		draw_texture_rect(mt, Rect2(menu.get_center() - Vector2(24, 24), Vector2(48, 48)), false)
	btns.append({"rect": menu, "id": "upmenu"})
	_x2(Vector2(1210, 17), "mclose")
	if not up_list:
		_t2(Vector2(648, 706), "누르기: 강화 · 끌기: 이동", 16, Color("bdb2d6"), 600, HORIZONTAL_ALIGNMENT_RIGHT)


func _arr_req(N: Dictionary) -> Array:
	return N.req if N.get("req") is Array else []


## ≡ 목록: 갈래별로 한눈에. 망처럼 안 열린 칸은 숨겨요. 머리줄보다 먼저 그려서 위로 넘친 줄은 가려짐
func _up_list_draw(V: Dictionary) -> void:
	draw_rect(Rect2(640, 85, 640, 635), Color("1b1530"))
	draw_rect(Rect2(640, 85, 4, 635), GOLD_LINE)
	var y := 93.0 - up_scroll
	for L in D.meta.lines:
		var ids := []
		for N in L.nodes:
			if V.has(str(N.id)):
				ids.append(str(N.id))
		if ids.is_empty():
			continue
		_t2(Vector2(660, y + 30), str(L.name), 17, Color("ffe9a8"), -1, HORIZONTAL_ALIGNMENT_LEFT, false)
		y += 42
		for id in ids:
			var it: Dictionary = V[id]
			var on: bool = it.n > 0
			var r := Rect2(658, y, 606, 61)
			draw_rect(r, Color("ffd34d") if on else Color.WHITE)
			draw_rect(r.grow(-3), Color("3a2a57") if on else Color("0f0c15"))
			_up_cell(Rect2(r.position + Vector2(8, 6), Vector2(49, 49)), id, on, 2)
			_t2(r.position + Vector2(72, 27), str(it.N.name).replace(" +1", ""), 16, Color.WHITE, -1, HORIZONTAL_ALIGNMENT_LEFT, false)
			_t2(r.position + Vector2(72, 27), "MAX" if it.n >= it.N.cost.size() else "LV %d/%d" % [it.n, it.N.cost.size()], 15, INK, 520, HORIZONTAL_ALIGNMENT_RIGHT, false)
			_up_line(r.position + Vector2(72, 49), _up_desc(it.N, it.L, it.n), 14, Color("bdb2d6"))
			y += 68
	up_list_h = y + up_scroll - 85 + 16
