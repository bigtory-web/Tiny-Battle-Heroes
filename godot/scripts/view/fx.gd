class_name FxPlayer
extends RefCounted
## 스프라이트 시트 이펙트와 떠오르는 숫자 (원작 fx.js의 시트 재생 부분)
## 시트 출처: pixelfx (MIT), assets/fx/LICENSE_pixelfx.txt

# 칸 크기·열 수·프레임 수·fps·기준점·배속·크기 보정·앞쪽 몇 %만 재생 (원작 SHEETS 값 그대로)
const SHEETS := {
	"poof": {"w": 112, "h": 92, "cols": 7, "n": 49, "fps": 30, "px": 56, "py": 80, "speed": 2.2, "k": 1.0, "cut": 0.85},
	"coin": {"w": 160, "h": 88, "cols": 8, "n": 91, "fps": 30, "px": 80, "py": 78, "speed": 4.0, "k": 1.0, "cut": 1.0},
	"levelup": {"w": 176, "h": 138, "cols": 9, "n": 97, "fps": 30, "px": 88, "py": 114, "speed": 4.3, "k": 1.0, "cut": 0.85},
	"heal": {"w": 256, "h": 136, "cols": 7, "n": 88, "fps": 30, "px": 128, "py": 104, "speed": 3.9, "k": 0.6, "cut": 0.85},
	"shield": {"w": 88, "h": 84, "cols": 9, "n": 72, "fps": 30, "px": 44, "py": 68, "speed": 3.2, "k": 1.0, "cut": 1.0},
	"frost": {"w": 140, "h": 120, "cols": 10, "n": 97, "fps": 30, "px": 70, "py": 106, "speed": 4.3, "k": 1.0, "cut": 1.0},
	"chain": {"w": 248, "h": 104, "cols": 5, "n": 55, "fps": 30, "px": 40, "py": 82, "speed": 2.4, "k": 0.6, "cut": 0.85},
	"hit": {"w": 128, "h": 88, "cols": 5, "n": 28, "fps": 30, "px": 64, "py": 72, "speed": 1.25, "k": 1.0, "cut": 1.0},
	"slash": {"w": 136, "h": 104, "cols": 5, "n": 24, "fps": 30, "px": 44, "py": 92, "speed": 1.05, "k": 1.0, "cut": 1.0},
	"bigslash": {"w": 64, "h": 64, "cols": 4, "n": 8, "fps": 20, "px": 32, "py": 32, "speed": 1.0, "k": 0.5, "cut": 1.0},
}

var list: Array = []     # 재생 중인 시트 {name, pos, t, scale, speed, flip}
var pops: Array = []     # 떠오르는 글자 {pos, s, col, life, max, size}
var shots: Array = []    # 날아가는 화살·마법 {from, to, t, dur, col, land}
var dots: Array = []     # 작은 점 입자 {pos, vel, t, max, col}
var later: Array = []    # 잠시 뒤 할 일 {t, fn}
var tex := {}


func clear() -> void:
	list.clear()
	pops.clear()
	shots.clear()
	dots.clear()
	later.clear()


func play(name: String, pos: Vector2, scale := 1.0, flip := false, speed := 1.0) -> void:
	if not SHEETS.has(name):
		return
	list.append({"name": name, "pos": pos, "t": 0.0, "scale": scale, "speed": speed, "flip": flip})


func pop(pos: Vector2, s: String, col: Color, size := 14, life := 0.8) -> Dictionary:
	var o := {"pos": pos, "s": s, "col": col, "life": life, "max": life, "size": size}
	pops.append(o)
	return o


## 피해·회복 숫자 (원작 dmgPop). kind: hit, crit, skill, frost, burn, heal, combo, sum. 겹치면 좌우로 번갈아 흩어요
func dmg(pos: Vector2, s: String, kind: String, c: Color, c2: Color, size: int, life: float) -> Dictionary:
	var n := 0
	for q in pops:
		if q.has("fx") and q.max - q.life < 0.35 and absf(q.x0 - pos.x) < 22 and absf(q.pos.y - pos.y) < 15:
			n += 1
	var p := pos + Vector2((20.0 * ceilf(n / 2.0) * (1 if n % 2 else -1) if n else 0.0) + randf_range(-3, 3), -(n % 3) * 7.5)
	var o := pop(p, s, c, size, life)
	o.merge({"fx": kind, "c2": c2, "x0": pos.x, "dir": -1.0 if p.x < pos.x or (p.x == pos.x and randf() < 0.5) else 1.0, "rot": 0.0})
	if kind == "crit":
		o.rot = -0.2 if randf() < 0.5 else 0.2
	return o


func dot(pos: Vector2, vel: Vector2, life: float, col: Color) -> void:
	dots.append({"pos": pos, "vel": vel, "t": life, "max": life, "col": col})


func after(sec: float, fn: Callable) -> void:
	later.append({"t": sec, "fn": fn})


## wait: 동작 그림의 쏘는 칸까지 기다렸다 출발
func shoot(from: Vector2, to: Vector2, col: Color, land: Callable, wait := 0.0) -> void:
	shots.append({"from": from, "to": to, "t": -wait, "dur": clampf(from.distance_to(to) / 900.0, 0.08, 0.3), "col": col, "land": land})


func update(dt: float) -> void:
	for d in dots:
		d.t -= dt
		d.pos += d.vel * dt
	dots = dots.filter(func(d): return d.t > 0)
	var due := []
	for l in later:
		l.t -= dt
		if l.t <= 0:
			due.append(l)
	for l in due:
		later.erase(l)
		l.fn.call()
	for f in list:
		f.t += dt * float(f.speed) * float(SHEETS[f.name].speed)
	list = list.filter(func(f): return f.t < _dur(f.name))
	for p in pops:
		p.life -= dt
	pops = pops.filter(func(p): return p.life > 0)
	var done := []
	for s in shots:
		s.t += dt
		if s.t >= s.dur:
			done.append(s)
	for s in done:
		shots.erase(s)
		s.land.call()


func _dur(name: String) -> float:
	var sh: Dictionary = SHEETS[name]
	return maxf(1.0, floorf(float(sh.n) * float(sh.cut))) / float(sh.fps)


func _tex(name: String) -> Texture2D:
	if not tex.has(name):
		var p := "res://assets/fx/fx_%s.png" % name
		tex[name] = load(p) if ResourceLoader.exists(p) else null
	return tex[name]


## off·z: 전장 좌표를 화면으로 옮기는 값 (1280x720 판 화면)
const DMG_LINE := {"crit": "5a1500", "combo": "3a0a34", "burn": "4a0d00", "heal": "0f3a1c", "frost": "123a6a"}


## 숫자 하나 (원작 drawDmg): 쾅 커졌다 줄고, 잠깐 머문 뒤 떠올라요. K = 원작 점 → 화면
func _draw_dmg(ci: CanvasItem, font: Font, p: Dictionary, off: Vector2, z: float, K: float) -> void:
	var f: String = p.fx
	var mx: float = p.max
	var a: float = mx - p.life
	var u := a / mx
	var hold := 0.42 if f == "crit" else 0.24
	var k := clampf((a - hold) / maxf(0.01, mx - hold), 0, 1)
	var sc := 1.0
	var d := Vector2.ZERO
	var al := minf(1.0, p.life / mx * 3)
	if f in ["hit", "crit", "skill", "combo", "sum"]:
		if a < 0.1:
			sc = 1 + (0.9 if f == "crit" else 0.6) * (1 - a / 0.1)
		elif a < 0.22 and f != "combo":
			d.x += sin(a * 110) * 3 * (1 - (a - 0.1) / 0.12)
	if f == "skill":
		var m := minf(1.0, a / 0.45)
		d += Vector2(p.dir * 20 * (1 - (1 - m) * (1 - m)), -sin(m * PI) * 14)
	match f:
		"combo":
			d.y -= k * 8
		"heal":
			d.y -= (1 - (1 - u) * (1 - u)) * 30 - 8
			al = minf(minf(1.0, a / 0.2), p.life / 0.35)
			sc = 0.85 + 0.15 * minf(1.0, a / 0.25)
		"burn":
			d += Vector2(sin(a * 22) * 2.5, -u * 26)
			sc = 1 + sin(a * 30) * 0.07
		"frost":
			sc = 1.35 - a / 0.12 * 0.35 if a < 0.12 else 1.0
			if a > 0.12:
				d.x += sin((a - 0.12) * 26) * 7 * maxf(0.0, 1 - (a - 0.12) / 0.75)
		_:
			d.y -= k * 22
	var size: float = p.size
	var at: Vector2 = off + p.pos * z + (d + Vector2(0, -size * 0.35)) * K
	var fs := roundi(size * K)
	var s: String = p.s
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := Vector2(-w / 2, (font.get_ascent(fs) - font.get_descent(fs)) / 2)
	var t := Transform2D(p.rot, Vector2(sc, sc), 0.0, at)
	if f == "combo":
		t = t * Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2.ZERO)
	ci.draw_set_transform_matrix(t)
	var lw := 4 if f in ["hit", "burn", "heal"] else 6
	ci.draw_string_outline(font, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, roundi(lw * K), Color(Color(DMG_LINE.get(f, "17141d")), al))
	_grad_string(ci, font, base, s, fs, Color(p.col, al), Color(p.c2, al))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## 위는 c, 아래는 c2로 번지는 글자: 글자 그림을 가로띠 6개로 잘라 색을 달리해 그려요
func _grad_string(ci: CanvasItem, font: Font, base: Vector2, s: String, fs: int, c: Color, c2: Color) -> void:
	if c.is_equal_approx(c2):
		ci.draw_string(font, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
		return
	var ts := TextServerManager.get_primary_interface()
	var tl := TextLine.new()
	tl.add_string(s, font, fs)
	var x := base.x
	var key := Vector2i(fs, 0)
	for g in ts.shaped_text_get_glyphs(tl.get_rid()):
		var fr: RID = g.font_rid
		if fr.is_valid():
			ts.font_render_glyph(fr, key, g.index)
			var tex_rid: RID = ts.font_get_glyph_texture_rid(fr, key, g.index)
			var uv: Rect2 = ts.font_get_glyph_uv_rect(fr, key, g.index)
			var pos: Vector2 = Vector2(x, base.y) + g.offset + ts.font_get_glyph_offset(fr, key, g.index)
			var gs: Vector2 = ts.font_get_glyph_size(fr, key, g.index)
			if tex_rid.is_valid() and uv.size.y > 0:
				for i in 6:
					var mix := clampf((((pos.y - base.y + gs.y * (i + 0.5) / 6) / fs + 0.85) - 0.35) / 0.6, 0, 1)
					RenderingServer.canvas_item_add_texture_rect_region(ci.get_canvas_item(), Rect2(pos + Vector2(0, gs.y * i / 6), Vector2(gs.x, gs.y / 6)), tex_rid, Rect2(uv.position + Vector2(0, uv.size.y * i / 6), Vector2(uv.size.x, uv.size.y / 6)), c.lerp(c2, mix))
		x += float(g.advance)


## s: 그림 크기 배율 (자리는 1.2배로 벌어지지만 그림은 그대로)
func draw(ci: CanvasItem, font: Font, off := Vector2.ZERO, z := 1.0, s_k := 1.0) -> void:
	ci.draw_set_transform(off, 0, Vector2(z, z))
	for d in dots:
		var dc: Color = d.col
		dc.a = clampf(d.t / d.max * 2.0, 0, 1)
		ci.draw_rect(Rect2(d.pos.round() - Vector2(1.5, 1.5), Vector2(3, 3)), dc)
	for s in shots:
		if s.t < 0:
			continue
		var k: float = clampf(s.t / s.dur, 0, 1)
		var p: Vector2 = s.from.lerp(s.to, k) + Vector2(0, -24 - sin(k * PI) * 18) * s_k
		ci.draw_circle(p, 4, s.col)
		ci.draw_circle(p, 2, Color.WHITE)
	for f in list:
		var t := _tex(f.name)
		if t == null:
			continue
		var sh: Dictionary = SHEETS[f.name]
		var n := maxi(1, int(floor(float(sh.n) * float(sh.cut))))
		var fr := mini(n - 1, int(floor(float(f.t) * float(sh.fps))))
		var src := Rect2((fr % int(sh.cols)) * float(sh.w), (fr / int(sh.cols)) * float(sh.h), sh.w, sh.h)
		var k := float(f.scale) * float(sh.k) * s_k
		var flip := -1.0 if f.flip else 1.0
		ci.draw_set_transform(off + f.pos * z, 0, Vector2(flip, 1) * z)
		ci.draw_texture_rect_region(t, Rect2(-float(sh.px) * k, -float(sh.py) * k, float(sh.w) * k, float(sh.h) * k), src)
	ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for p in pops:
		if p.has("fx"):
			_draw_dmg(ci, font, p, off, z, z * s_k)
			continue
		var k: float = 1.0 - p.life / p.max
		var a := clampf(p.life / (p.max * 0.4), 0, 1)
		var pos: Vector2 = off + (p.pos + Vector2(0, -22 * k)) * z
		var fs := roundi(p.size * (1.0 + (z - 1.0) * 0.5))
		var col: Color = p.col
		col.a = a
		ci.draw_string_outline(font, pos + Vector2(-40, 0), p.s, HORIZONTAL_ALIGNMENT_CENTER, 80, fs, 4, Color(0.09, 0.08, 0.11, a))
		ci.draw_string(font, pos + Vector2(-40, 0), p.s, HORIZONTAL_ALIGNMENT_CENTER, 80, fs, col)
