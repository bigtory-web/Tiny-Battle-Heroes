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
		var k: float = 1.0 - p.life / p.max
		var a := clampf(p.life / (p.max * 0.4), 0, 1)
		var pos: Vector2 = off + (p.pos + Vector2(0, -22 * k)) * z
		var fs := roundi(p.size * (1.0 + (z - 1.0) * 0.5))
		var col: Color = p.col
		col.a = a
		ci.draw_string_outline(font, pos + Vector2(-40, 0), p.s, HORIZONTAL_ALIGNMENT_CENTER, 80, fs, 4, Color(0.09, 0.08, 0.11, a))
		ci.draw_string(font, pos + Vector2(-40, 0), p.s, HORIZONTAL_ALIGNMENT_CENTER, 80, fs, col)
