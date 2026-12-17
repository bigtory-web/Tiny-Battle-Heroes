extends Node2D
## 전투 확인용 화면. 왼쪽·오른쪽 화살표: 스테이지 바꾸기, 스페이스: 다시 시작, F: 빠르게(1x/2x/4x).
## 우리 편은 TEST_TEAM, 적은 원작에서 뽑아 둔 data/stage_teams.json.

const TEST_TEAM := [
	{"id": "knight", "level": 3, "slot": 1},
	{"id": "bear", "level": 3, "slot": 0},
	{"id": "flame", "level": 3, "slot": 4},
	{"id": "rain", "level": 3, "slot": 7},
	{"id": "nun", "level": 3, "slot": 5},
]

var data: Dictionary
var stages: Array = []
var stage_i := 0
var battle: Battle
var acc := 0.0
var speed := 1.0
var tex := {}
var bg: Texture2D
var res_text := ""
var font: Font

func _ready() -> void:
	data = GameDB.data()
	font = load("res://fonts/Galmuri11.woff2") if ResourceLoader.exists("res://fonts/Galmuri11.woff2") else ThemeDB.fallback_font
	stages = GameDB.load_json("res://data/stage_teams.json")
	if ResourceLoader.exists("res://assets/bg/bg_field.png"):
		bg = load("res://assets/bg/bg_field.png")
	_start()

func _start() -> void:
	var st: Dictionary = stages[stage_i]
	battle = Battle.new(data, TEST_TEAM.duplicate(true), st.team.duplicate(true), {"seed": 1 + stage_i, "record": false})
	acc = 0.0
	res_text = ""

func _tex(id: String) -> Texture2D:
	if not tex.has(id):
		var p := "res://assets/heroes/%s.png" % id
		tex[id] = load(p) if ResourceLoader.exists(p) else null
	return tex[id]

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_RIGHT: stage_i = (stage_i + 1) % stages.size(); _start()
			KEY_LEFT: stage_i = (stage_i - 1 + stages.size()) % stages.size(); _start()
			KEY_SPACE: _start()
			KEY_F: speed = 1.0 if speed >= 4.0 else speed * 2.0

func _process(delta: float) -> void:
	if battle.result == null:
		acc += delta * speed
		var dt := float(battle.B.dt)
		while acc >= dt and battle.result == null:
			acc -= dt
			battle.step()
		if battle.result != null:
			var r: Dictionary = battle.finish()
			res_text = "승리" if r.get("win") else "패배"
	queue_redraw()

const OFF := 92.0   # 원작 전장 캔버스(720x400)에서 칸·캐릭터를 내린 만큼
const FOOT := 26.0
const BGUP := 58.0  # 원작 배경을 위로 올린 만큼(아래는 뒤집어 채움)
const S := 48.0     # 캐릭터 그림 크기

func _draw() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color("b8a0a6"))
	if bg:
		var k := vs.x / bg.get_width()
		var bh := bg.get_height() * k
		var y0 := 401.0 - bh - BGUP
		draw_texture_rect(bg, Rect2(Vector2(0, y0), Vector2(vs.x, bh)), false)
		# 올리고 남은 아랫부분: 원작처럼 맨 아래 띠를 뒤집어서 채움
		var src := Rect2(0, bg.get_height() - BGUP / k, bg.get_width(), BGUP / k)
		var yb := y0 + bh
		draw_set_transform(Vector2(0, 2.0 * yb + BGUP), 0, Vector2(1, -1))
		draw_texture_rect_region(bg, Rect2(Vector2(0, yb), Vector2(vs.x, BGUP)), src)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var units: Array = battle.A + battle.E
	units.sort_custom(func(a, b): return a.y < b.y)
	for u in units:
		if not u.alive:
			continue
		var foot := Vector2(u.x, u.y + OFF + FOOT)
		var t := _tex(u.id)
		var r := Rect2(foot.x - S / 2.0, foot.y - S + S * 0.04, S, S)
		if t:
			if u.side == "E":
				r = Rect2(r.position.x + S, r.position.y, -S, S)
			draw_texture_rect(t, r, false)
		else:
			draw_circle(foot - Vector2(0, S / 2.0), S / 3.0, Color.RED if u.side == "E" else Color.CORNFLOWER_BLUE)
			draw_string(font, foot + Vector2(-20, 0), u.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		var w := 36.0
		var top := Vector2(foot.x - w / 2.0, foot.y - S - 6.0)
		draw_rect(Rect2(top, Vector2(w, 4)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(top, Vector2(w * clampf(u.hp / maxf(u.maxHp, 1.0), 0, 1), 4)), Color.LIME_GREEN if u.side == "A" else Color.ORANGE_RED)
		if u.shield > 0:
			draw_rect(Rect2(top + Vector2(0, -2), Vector2(w * clampf(u.shield / maxf(u.maxHp, 1.0), 0, 1), 2)), Color.WHITE)
		draw_rect(Rect2(top + Vector2(0, 5), Vector2(w * clampf(u.energy / maxf(u.enMax, 1.0), 0, 1), 2)), Color.GOLD)
	var st: Dictionary = stages[stage_i]
	draw_string(font, Vector2(8, 18), "%s  %.1fs  x%d  (←→ 스테이지, 스페이스 다시, F 속도)" % [st.get("name", ""), battle.t, int(speed)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	if res_text != "":
		draw_string(font, Vector2(vs.x / 2 - 40, vs.y / 2), res_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.YELLOW)
