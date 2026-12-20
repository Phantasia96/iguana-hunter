## 產品、種子、飼料的小圖示（程式畫的，不用圖檔）。
## FarmIcons.icon(key) 給背包用；FarmIcons.bubble(key) 是動物頭上的泡泡。
class_name FarmIcons
extends RefCounted

const OUTLINE := Color(0.42, 0.28, 0.2)
const SIZE := 64

static var _icons := {}
static var _bubbles := {}

# ---------- 距離函數（負的 = 在形狀裡面） ----------

static func _circle(p: Vector2, c: Vector2, r: float) -> float:
	return p.distance_to(c) - r

static func _ellipse(p: Vector2, c: Vector2, r: Vector2) -> float:
	var q := (p - c) / r
	return (q.length() - 1.0) * minf(r.x, r.y)

static func _rbox(p: Vector2, c: Vector2, half: Vector2, r: float) -> float:
	var q := (p - c).abs() - half + Vector2(r, r)
	return Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() + minf(maxf(q.x, q.y), 0.0) - r

static func _tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> float:
	# 三角形：三條邊的有號距離取最大
	var d := -INF
	for e in [[a, b], [b, c], [c, a]]:
		var n: Vector2 = (e[1] - e[0]).orthogonal().normalized()
		if n.dot(a + b + c - 3.0 * e[0]) > 0:
			n = -n
		d = maxf(d, n.dot(p - e[0]))
	return d

## 每種圖示 = 好幾層 [形狀函數, 顏色]，先畫整體外框再依序上色
static func _layers(id: String, col: Color) -> Array:
	var c := Vector2(32, 32)
	match id:
		"egg", "egg_large":
			return [[func(p): return _ellipse(p, c + Vector2(0, 3), Vector2(17, 21)) if p.y > c.y else _ellipse(p, c + Vector2(0, 3), Vector2(15, 24)), col],
				[func(p): return _circle(p, c + Vector2(-6, -6), 4), Color(1, 1, 1)]]
		"milk", "milk_large":
			return [[func(p): return _rbox(p, c + Vector2(0, 8), Vector2(14, 17), 6), Color(0.98, 0.98, 1.0)],
				[func(p): return _rbox(p, c + Vector2(0, -12), Vector2(7, 8), 3), Color(0.98, 0.98, 1.0)],
				[func(p): return _rbox(p, c + Vector2(0, -21), Vector2(9, 4), 2), Color(0.45, 0.65, 0.95) if id == "milk" else Color(0.95, 0.75, 0.3)],
				[func(p): return _rbox(p, c + Vector2(0, 10), Vector2(14, 6), 0), Color(0.55, 0.75, 0.98) if id == "milk" else Color(1.0, 0.82, 0.4)]]
		"wool", "wool_fine":
			var puffs := [[Vector2(-12, 4), 11], [Vector2(12, 4), 11], [Vector2(0, -6), 13], [Vector2(-5, 10), 10], [Vector2(7, 11), 10]]
			var base := [func(p):
				var d := INF
				for pf in puffs:
					d = minf(d, _circle(p, c + pf[0], pf[1]))
				return d, col]
			return [base, [func(p): return _circle(p, c + Vector2(-3, -9), 4), Color(1, 1, 1)],
				[func(p): return _circle(p, c + Vector2(-13, 2), 3), Color(1, 1, 1)]]
		"truffle":
			var lumps := [[Vector2(-7, 3), 13], [Vector2(8, 5), 12], [Vector2(0, -7), 12], [Vector2(2, 12), 10]]
			var spots := [Vector2(-9, 0), Vector2(5, -6), Vector2(9, 8), Vector2(-2, 10), Vector2(0, -12), Vector2(-12, 9)]
			return [[func(p):
				var d := INF
				for l in lumps:
					d = minf(d, _circle(p, c + l[0], l[1]))
				return d, Color(0.42, 0.3, 0.24)],
				[func(p):
				var d := INF
				for s in spots:
					d = minf(d, _circle(p, c + s, 1.8))
				return d, Color(0.62, 0.48, 0.38)]]
		"carrot":
			return [[func(p): return _tri(p, c + Vector2(-11, -8), c + Vector2(11, -8), c + Vector2(0, 24)) - 2.0, col],
				[func(p): return minf(_ellipse(p, c + Vector2(-5, -17), Vector2(4, 9)), _ellipse(p, c + Vector2(5, -17), Vector2(4, 9))), Color(0.45, 0.75, 0.4)]]
		"turnip":
			return [[func(p): return minf(_ellipse(p, c + Vector2(-5, -18), Vector2(4, 9)), _ellipse(p, c + Vector2(5, -18), Vector2(4, 9))), Color(0.45, 0.75, 0.4)],
				[func(p): return _circle(p, c + Vector2(0, 4), 16), Color(0.98, 0.95, 0.98)],
				[func(p): return maxf(_circle(p, c + Vector2(0, 4), 16), (c.y - 2) - p.y), Color(0.8, 0.55, 0.85)]]
		"wheat":
			var grains := []
			for i in 4:
				grains.append(c + Vector2(-6, -16 + i * 8))
				grains.append(c + Vector2(6, -16 + i * 8))
			return [[func(p): return _rbox(p, c + Vector2(0, 8), Vector2(2, 20), 1), Color(0.8, 0.65, 0.3)],
				[func(p):
				var d := _ellipse(p, c + Vector2(0, -22), Vector2(4, 6))
				for g in grains:
					d = minf(d, _ellipse(p, g, Vector2(5, 4)))
				return d, col]]
		"pumpkin":
			return [[func(p): return _rbox(p, c + Vector2(0, -19), Vector2(3, 6), 2), Color(0.45, 0.65, 0.3)],
				[func(p): return minf(minf(_ellipse(p, c + Vector2(-9, 5), Vector2(13, 15)), _ellipse(p, c + Vector2(9, 5), Vector2(13, 15))), _ellipse(p, c + Vector2(0, 5), Vector2(11, 16))), col],
				[func(p): return absf(p.x - c.x) - 1.0 if absf(p.y - c.y - 5) < 12 else INF, col.darkened(0.2)]]
		"feed:hay":
			return [[func(p): return _rbox(p, c, Vector2(24, 16), 7), col],
				[func(p):
				var d := INF
				for x in [-12, 0, 12]:
					d = minf(d, _rbox(p, c + Vector2(x, 0), Vector2(1, 14), 1))
				return d, col.darkened(0.2)],
				[func(p): return _rbox(p, c, Vector2(25, 2), 1), Color(0.75, 0.45, 0.3)]]
	# 種子袋、改良飼料袋、其他：小袋子
	var bag_col := col
	return [[func(p): return minf(_ellipse(p, c + Vector2(0, 8), Vector2(19, 19)), _rbox(p, c + Vector2(0, -14), Vector2(8, 6), 3)), bag_col],
		[func(p): return _rbox(p, c + Vector2(0, -7), Vector2(10, 2), 1), Color(0.75, 0.45, 0.3)],
		[func(p): return _circle(p, c + Vector2(0, 10), 5) if id != "feed:improved" else _tri(p, c + Vector2(0, 0), c + Vector2(-6, 14), c + Vector2(6, 14)), bag_col.darkened(0.3) if id != "feed:improved" else Color(0.95, 0.9, 1.0)]]

static func _draw(img: Image, layers: Array, offset := Vector2.ZERO, scale := 1.0) -> void:
	var n := img.get_width()
	for y in n:
		for x in n:
			var p := (Vector2(x + 0.5, y + 0.5) - offset) / scale
			var out := INF
			for l in layers:
				out = minf(out, l[0].call(p))
			if out > 3.0:
				continue
			var px := OUTLINE
			for l in layers:
				if l[0].call(p) < 0.0:
					px = l[1]
			# 外框邊緣柔一點
			if out > 2.0:
				px.a = 3.0 - out
			var under := img.get_pixel(x, y)
			img.set_pixel(x, y, under.blend(px) if under.a > 0 else px)

## 背包用的圖示（64×64，透明背景）
static func icon(key: String) -> Texture2D:
	var id := FarmData.base_id(key)
	if _icons.has(id):
		return _icons[id]
	# Tools use pictures rendered from their 3D models (tools/render_tool_icons.tscn).
	var tool_png := "res://assets/farm/icons/tool_%s.png" % id
	if FarmData.item(id).get("kind", "") == "tool" and ResourceLoader.exists(tool_png):
		_icons[id] = load(tool_png)
		return _icons[id]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	_draw(img, _layers(id, FarmData.item(id).get("color", Color.WHITE)), Vector2(0, 0), 1.0)
	var tex := ImageTexture.create_from_image(img)
	_icons[id] = tex
	return tex

## 動物頭上的泡泡：白底圓框 + 中間的產品圖示
static func bubble(key: String) -> Texture2D:
	var id := FarmData.base_id(key)
	if _bubbles.has(id):
		return _bubbles[id]
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n / 2.0, n / 2.0)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(c)
			if d < 44 or (y > n - 10 and absf(x - n / 2.0) < (n - y) * 0.9):
				img.set_pixel(x, y, OUTLINE)
			if d < 40:
				img.set_pixel(x, y, Color(1, 0.98, 0.93))
	var s := 0.95
	_draw(img, _layers(id, FarmData.item(id).get("color", Color.WHITE)), c - Vector2(32, 32) * s, s)
	var tex := ImageTexture.create_from_image(img)
	_bubbles[id] = tex
	return tex
