extends RefCounted
## 이벤트 판의 분위기 효과: 하늘·가장자리 색 + 알갱이 (HTML판 #amb 그대로, CSS 1점 = 1.3점)

const AREA := Rect2(130, 109, 1020, 567)
const K := 1.3
## [알갱이 수, 가로 최소·최대 %, 세로 최소·최대 %]
const SET := {"altar": [7, 0, 100, 45, 100], "campfire": [6, 0, 100, 40, 100], "mimic": [0, 0, 0, 0, 0], "dais": [6, 4, 96, 3, 34], "fairy": [6, 0, 100, 0, 40], "groll": [15, 2, 98, 82, 100], "merchant": [5, 3, 97, 20, 95], "swampShop": [5, 6, 94, 56, 90], "crystalShop": [12, 3, 97, 18, 92]}
## [하늘 색, 가장자리 색, 가장자리가 시작하는 곳]
const TINT := {"altar": [Color8(55, 20, 120, 51), Color8(55, 20, 120, 71), 0.52], "campfire": [Color8(170, 60, 20, 46), Color8(110, 35, 15, 71), 0.52], "merchant": [Color8(150, 100, 20, 36), Color8(120, 75, 10, 56), 0.52], "dais": [Color8(48, 28, 120, 107), Color8(55, 30, 120, 56), 0.55], "swampShop": [Color8(60, 120, 50, 41), Color8(35, 80, 30, 66), 0.52], "crystalShop": [Color8(60, 90, 170, 46), Color8(30, 45, 110, 66), 0.52]}
const STAR := {"altar": Color("d9c4ff"), "campfire": Color("ffb347"), "dais": Color("d9c4ff"), "fairy": Color("9dff8a")}

var kind := ""
var parts: Array = []
var coins: Array = []
var next_coin := 0.0
var cache := {}
var tex := {}


func _png(n: String) -> Texture2D:
	if not tex.has(n):
		tex[n] = load("res://assets/ui/amb/%s.png" % n)
	return tex[n]


func _tint(k: String) -> Texture2D:
	if cache.has(k):
		return cache[k]
	var w := 170
	var h := 95
	var im := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u := (x + 0.5) / w
			var v := (y + 0.5) / h
			var c: Color
			if k == "fairy":
				var a := Color(1, 0.627, 0.863, 0.14)
				var m := Color(1, 0.784, 0.902, 0.04)
				c = a.lerp(m, v / 0.6) if v < 0.6 else m.lerp(Color(0.549, 0.902, 0.706, 0.12), (v - 0.6) / 0.4)
			elif k == "groll":
				var d := minf(Vector2((u - 0.25) / 1.06, v / 1.41).length(), Vector2((u - 0.75) / 1.06, v / 1.41).length())
				c = Color(1, 0.863, 0.353, 0.26 * clampf(1.0 - d / 0.55, 0, 1))
			else:
				var t: Array = TINT[k]
				c = Color(t[0], t[0].a * clampf(1.0 - v / (0.48 if k == "dais" else 0.4), 0, 1))
				var e := Vector2((u - 0.5) / 0.707, (v - 0.62) / 0.877).length()
				var ea: float = t[1].a * clampf((e - t[2]) / (1.0 - t[2]), 0, 1)
				c = c.blend(Color(t[1], ea))
			im.set_pixel(x, y, c)
	cache[k] = ImageTexture.create_from_image(im)
	return cache[k]


func _reset(k: String) -> void:
	kind = k
	parts = []
	coins = []
	var a: Array = SET.get(k, [0])
	for i in int(a[0]):
		var x: float = randf_range(a[1], a[2]) if k == "groll" else a[1] + (a[2] - a[1]) * (i + randf_range(0.2, 0.8)) / a[0]
		parts.append({"p": AREA.position + AREA.size * Vector2(x, randf_range(a[3], a[4])) / 100.0, "du": randf_range(4, 8), "ph": randf()})


func _text(c: CanvasItem, f: Font, p: Vector2, s: String, size: int, col: Color) -> void:
	c.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0.09, 0.08, 0.114, col.a))
	c.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _twk(x: float) -> float:
	return 0.5 - 0.5 * cos(fposmod(x, 1.0) * TAU)


func draw(c: CanvasItem, f: Font, k: String, fighting: bool) -> void:
	if not SET.has(k):
		kind = ""
		return
	if k != kind:
		_reset(k)
	var t := Time.get_ticks_msec() / 1000.0
	if k == "mimic":
		_mimic(c, f, t, fighting)
		return
	var ta := 1.0
	if k == "groll" and fposmod(t, 2.4) >= 1.2:
		ta = 0.6
	c.draw_texture_rect(_tint(k), AREA, false, Color(1, 1, 1, ta))
	for i in parts.size():
		var q: Dictionary = parts[i]
		var p: Vector2 = q.p
		var tw := _twk(t / 2.4 + float(i) / parts.size())
		match k:
			"merchant":
				var sz := int(22 * lerpf(0.4, 1.0, tw))
				_text(c, f, p - Vector2(sz, -sz) / 2, "%", sz, Color(Color("ff8a3d"), lerpf(0.2, 1.0, tw)))
			"swampShop":
				var u := floorf(fposmod(t / 2.4 + float(i) / parts.size(), 1.0) * 6) / 6
				var s := 12 * K * lerpf(0.3, 1.5, u)
				var al := clampf(u / 0.15, 0, 1) * clampf((0.85 - u) / 0.15, 0, 1)
				c.draw_texture_rect(_png("bub"), Rect2(p - Vector2(s, s) / 2, Vector2(s, s)), false, Color(1, 1, 1, al))
			"crystalShop":
				var sz: Vector2 = [Vector2(10, 18), Vector2(9, 16), Vector2(7, 13)][i % 3] * K
				var u := fposmod(t / [5.5, 7.0, 4.6][i % 3] + q.ph, 1.0)
				var al: float = 0.95 * u / 0.2 if u < 0.2 else (lerpf(0.95, 0.8, (u - 0.2) / 0.55) if u < 0.75 else 0.8 * (1.0 - u) / 0.25)
				c.draw_texture_rect(_png("gem%d" % (i % 3)), Rect2(p + Vector2(0, lerpf(14, -52, u) * K), sz), false, Color(1, 1, 1, al))
			"groll":
				var u: float = fposmod(t / q.du + q.ph, 1.0)
				var al := 0.85 * clampf(u / 0.2, 0, 1) * clampf((1.0 - u) / 0.3, 0, 1)
				var col := Color("7ee08a") if i % 2 else Color("ff5a4a")
				if fposmod(t, 0.6) >= 0.3:
					col = col.lightened(0.35)
				_text(c, f, p + Vector2(4, -110) * u * K, "♣" if i % 2 else "7", 22, Color(col, al))
			_:
				var r := roundf([3.0, 2.0, 4.0][i % 3] * K * lerpf(0.4, 1.0, tw))
				var col := Color(STAR[k], lerpf(0.2, 1.0, tw))
				var w := maxf(2.0, r * 0.8)
				c.draw_rect(Rect2(p - Vector2(r + w / 2, w / 2), Vector2(2 * r + w, w)), col)
				c.draw_rect(Rect2(p - Vector2(w / 2, r + w / 2), Vector2(w, r)), col)
				c.draw_rect(Rect2(p - Vector2(w / 2, -w / 2), Vector2(w, r)), col)
	if k == "dais":
		var mp := AREA.position + Vector2(AREA.size.x * 0.87 - 30 * K, AREA.size.y * 0.09)
		c.draw_texture_rect(_png("moon"), Rect2(mp, Vector2(30, 30) * K), false)
		for wl in [[0.24, 26.0, 0.0, 30.0], [0.37, 34.0, 17.0, 22.0], [0.46, 30.0, 26.0, 40.0]]:
			var u := fposmod((t + wl[2]) / wl[1], 1.0)
			var y: float = [0.0, -10.0, 4.0, -8.0, 0.0][int(u * 4)]
			var y2: float = [0.0, -10.0, 4.0, -8.0, 0.0][int(u * 4) + 1]
			var ww: float = wl[3] * K
			var x := AREA.position.x + AREA.size.x * lerpf(-0.08, 1.06, u)
			var rr := Rect2(Vector2(x, AREA.position.y + AREA.size.y * wl[0] + lerpf(y, y2, fposmod(u * 4, 1.0)) * K), Vector2(ww, ww * 13 / 18)).intersection(AREA)
			if rr.size.x > 1:
				var sc := 18.0 / ww
				c.draw_texture_rect_region(_png("wool"), rr, Rect2(Vector2(rr.position.x - x, 0) * sc, rr.size * sc), Color(1, 1, 1, 0.75))


func _mimic(c: CanvasItem, f: Font, t: float, fighting: bool) -> void:
	if fighting:
		coins = []
		return
	if t >= next_coin:
		next_coin = t + randf_range(1.3, 1.8)
		for side in 2:
			for i in 2:
				var dx := (1.0 if side else -1.0) * (randf_range(55, 90) if i else -randf_range(20, 42))
				coins.append({"t0": t + i * 0.3 + side * 0.17, "p": AREA.position + AREA.size * Vector2(([7.0, 93.0][side] + randf_range(-3.5, 3.5)) / 100, randf_range(0.92, 0.96)), "dx": dx * K, "up": -randf_range(65, 110) * K, "d": i == 1 and randf() < 0.5})
	coins = coins.filter(func(x): return t - x.t0 < 2.1)
	for x in coins:
		var u: float = (t - x.t0) / 2.1
		if u < 0:
			continue
		var y: float = x.up * (1.0 - pow(1.0 - u / 0.45, 2)) if u < 0.45 else lerpf(x.up, x.up * 0.35, pow((u - 0.45) / 0.55, 2))
		var p: Vector2 = x.p + Vector2(x.dx * u, y)
		var al := clampf(u / 0.06, 0, 1) * clampf((1.0 - u) / 0.45, 0, 1)
		var s := lerpf(1.0, 1.25, u)
		if x.d:
			_text(c, f, p, "$", int(20 * s), Color(Color("ffe27a"), al))
		else:
			var z := 9.0 * s
			c.draw_rect(Rect2(p - Vector2(1, 1), Vector2(z + 2, z + 2)), Color(0.09, 0.08, 0.114, al))
			c.draw_rect(Rect2(p, Vector2(z, z)), Color(Color("b8861c"), al))
			c.draw_rect(Rect2(p, Vector2(z - 3, z - 3)), Color(Color("ffd34d"), al))
