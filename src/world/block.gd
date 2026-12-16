@tool
class_name Block
extends StaticBody2D
## 一块实体地形。按 color 选材质，全部代码绘制，统一描边：
##   草地(GRASS)  泥土渐变 + 石子 + 根须 + 30px 扇贝草皮 + 草簇 / 小花
##   木头(WOOD)   小块 = 木箱（框 + 斜撑 + 钉子）；大块 = 横向木板墙（板缝 + 木纹 + 钉子）
##   原木(LOG)    树皮纹 + 两端年轮
##   石头(STONE)  错缝石砖 + 青苔；石头光滑，绿爸舌头粘不住
## 静态物件只在内容变化时重画一次。

@export var size := Vector2(100, 40): set = _set_size
@export var color := Palette.FOREST_GROUND: set = _set_color
@export var sticky := true: set = _set_sticky
@export var corner := 12
@export var decorate := true

var _shape: CollisionShape2D


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	_ensure_shape()
	set_meta("sticky", sticky)
	queue_redraw()


func _ensure_shape() -> void:
	if _shape == null:
		_shape = get_node_or_null("Shape")
	if _shape == null:
		_shape = CollisionShape2D.new()
		_shape.name = "Shape"
		add_child(_shape)
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect


func _set_size(v: Vector2) -> void:
	size = v
	if is_inside_tree():
		_ensure_shape()
		queue_redraw()


func _set_color(v: Color) -> void:
	color = v
	queue_redraw()


func _set_sticky(v: bool) -> void:
	sticky = v
	set_meta("sticky", v)
	queue_redraw()


func _rng(salt := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(absf(global_position.x) * 7.0 + absf(global_position.y) * 13.0 + size.x * 3.0 + size.y + salt)
	return r


func _draw() -> void:
	var rect := Rect2(-size * 0.5, size)
	if color.is_equal_approx(Palette.GRASS):
		_draw_ground(rect)
	elif color.is_equal_approx(Palette.WOOD):
		if size.x <= 120.0 and size.y <= 120.0:
			_draw_crate(rect)
		else:
			_draw_planks(rect)
	elif color.is_equal_approx(Palette.BARK):
		_draw_log(rect)
	elif color.is_equal_approx(Palette.STONE):
		_draw_stone(rect)
	else:
		var pts := DrawUtil.rrect_points(rect, corner)
		DrawUtil.outline_fill(self, pts)
		DrawUtil.fill_bands(self, pts, [[rect.position.y, color.lightened(0.15)], [rect.end.y, color.darkened(0.15)]])


# ───────────────────────── 草地 ─────────────────────────

func _draw_ground(rect: Rect2) -> void:
	var r := 16.0
	var body := DrawUtil.rrect_points(rect, r, 8)
	DrawUtil.outline_fill(self, body)
	var top := rect.position.y
	DrawUtil.fill_bands(self, body, [
		[top, Palette.DIRT_TOP], [top + 70.0, Palette.DIRT], [top + 300.0, Palette.DIRT_DEEP]])

	var rng := _rng(1)
	# 地层：几条很淡的波浪暗带
	for i in 3:
		var y := top + 70.0 + i * 70.0 + rng.randf_range(-12.0, 12.0)
		if y > rect.end.y - 20.0:
			break
		var band := PackedVector2Array()
		var x := rect.position.x + 8.0
		while x < rect.end.x - 8.0:
			band.append(Vector2(x, y + sin(x * 0.02 + i) * 4.0))
			x += 18.0
		if band.size() > 1:
			draw_polyline(band, Palette.with_alpha(Palette.DIRT_DEEP, 0.35), 3.0, true)
	# 石子（稀一点，大块泥土不要太花）
	var area := (rect.size.x * minf(rect.size.y, 320.0)) / 4800.0
	for i in int(area):
		var p := Vector2(rng.randf_range(rect.position.x + 14.0, rect.end.x - 14.0), rng.randf_range(top + 44.0, minf(rect.end.y - 14.0, top + 320.0)))
		var w := rng.randf_range(4.0, 9.0)
		var peb := DrawUtil.blob_points(p, Vector2(w, w * 0.7), rng.randi(), 0.1, 3, 16)
		DrawUtil.fill(self, peb, Palette.PEBBLE_DARK)
		DrawUtil.fill(self, DrawUtil.blob_points(p - Vector2(0.6, 1.4), Vector2(w, w * 0.62) * 0.86, rng.randi(), 0.08, 3, 16), Palette.PEBBLE)
		draw_circle(p + Vector2(-w * 0.35, -w * 0.3), w * 0.18, Palette.with_alpha(Color.WHITE, 0.45), true, -1.0, true)
	# 根须
	for i in int(rect.size.x / 260.0) + 1:
		var x0 := rng.randf_range(rect.position.x + 30.0, rect.end.x - 30.0)
		var root := PackedVector2Array()
		var y := top + 26.0
		var x := x0
		for k in 6:
			root.append(Vector2(x, y))
			y += rng.randf_range(8.0, 14.0)
			x += rng.randf_range(-7.0, 7.0)
		draw_polyline(DrawUtil.smooth(root, 4), Palette.with_alpha(Palette.DIRT_DEEP, 0.55), 2.2, true)

	# 草皮：顶部平缓起伏，底部扇贝下垂，裁进圆角里
	var cap := 30.0
	var grass := PackedVector2Array()
	var x := rect.position.x - 2.0
	while x <= rect.end.x + 2.0:
		grass.append(Vector2(x, top - 1.0 + sin(x * 0.045) * 1.2))
		x += 10.0
	var n := maxi(2, int(rect.size.x / 34.0))
	for i in range(n * 4, -1, -1):
		var t := float(i) / float(n * 4)
		var gx := lerpf(rect.position.x - 2.0, rect.end.x + 2.0, t)
		var phase := fposmod(t * n, 1.0)
		var drop := sin(phase * PI) * 8.0
		grass.append(Vector2(gx, top + cap - 6.0 + drop))
	var clipped := Geometry2D.intersect_polygons(grass, body)
	for gp: PackedVector2Array in clipped:
		DrawUtil.fill_bands(self, gp, [[top, Palette.GRASS_TOP], [top + 12.0, Palette.GRASS], [top + cap + 2.0, Palette.GRASS_DARK]], 0.0)
		var lower := PackedVector2Array()
		for p in gp:
			if p.y > top + cap * 0.5:
				lower.append(p)
		if lower.size() > 2:
			var sorted := Array(lower)
			sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
			draw_polyline(PackedVector2Array(sorted), Palette.with_alpha(Palette.GRASS_DARK.darkened(0.35), 0.8), 2.0, true)
	draw_line(Vector2(rect.position.x + 10.0, top + 4.0), Vector2(rect.end.x - 10.0, top + 4.0), Palette.with_alpha(Color.WHITE, 0.35), 2.5, true)
	# 外轮廓再描一次，保证草皮边缘也被统一描边包住
	DrawUtil.stroke(self, body, Palette.OUTLINE, 2.0)

	if decorate:
		_grass_tufts(rect, rng)


func _grass_tufts(rect: Rect2, rng: RandomNumberGenerator) -> void:
	var top := rect.position.y
	var x := rect.position.x + rng.randf_range(10.0, 40.0)
	while x < rect.end.x - 14.0:
		var h := rng.randf_range(7.0, 12.0)
		for b in 3:
			var bx := x + (b - 1) * 4.0
			var lean := (b - 1) * 3.0 + rng.randf_range(-1.5, 1.5)
			var bh := h * (1.0 if b == 1 else 0.72)
			var blade := PackedVector2Array([Vector2(bx - 2.6, top + 2.0), Vector2(bx + lean, top - bh), Vector2(bx + 2.6, top + 2.0)])
			DrawUtil.fill(self, DrawUtil.grow(blade, 1.4), Palette.with_alpha(Palette.OUTLINE, 0.85), 0.6)
			DrawUtil.fill_vgrad(self, blade, Palette.GRASS_TOP, Palette.GRASS, top - bh, top + 2.0, 0.6)
		if rng.randf() < 0.22:
			_flower(Vector2(x + rng.randf_range(10.0, 20.0), top - 2.0), rng)
		x += rng.randf_range(36.0, 84.0)


func _flower(base: Vector2, rng: RandomNumberGenerator) -> void:
	var h := rng.randf_range(9.0, 14.0)
	var head := base + Vector2(rng.randf_range(-2.0, 2.0), -h)
	draw_line(base, head, Palette.OUTLINE, 3.2, true)
	draw_line(base, head, Palette.GRASS_DARK, 1.6, true)
	var cols := [Palette.FLOWER_WHITE, Palette.FLOWER_PINK, Palette.FLOWER_YELLOW, Palette.FLOWER_BLUE]
	var pc: Color = cols[rng.randi() % cols.size()]
	for i in 5:
		var a := TAU * float(i) / 5.0
		DrawUtil.stroked_circle(self, head + Vector2(cos(a), sin(a)) * 3.2, 2.6, pc, Palette.OUTLINE, 1.4)
	draw_circle(head, 2.2, Palette.FLOWER_YELLOW if pc != Palette.FLOWER_YELLOW else Palette.FLOWER_WHITE, true, -1.0, true)


# ───────────────────────── 木头 ─────────────────────────

func _draw_crate(rect: Rect2) -> void:
	var pts := DrawUtil.rrect_points(rect, 8.0, 5)
	DrawUtil.outline_fill(self, pts)
	DrawUtil.fill_bands(self, pts, [[rect.position.y, Palette.WOOD_LIGHT], [rect.end.y, Palette.WOOD_DARK]])
	var f := clampf(minf(rect.size.x, rect.size.y) * 0.16, 7.0, 12.0)
	var inner := rect.grow(-f)
	# 内板（凹进去，稍暗）
	var ip := DrawUtil.rrect_points(inner, 3.0, 3)
	DrawUtil.fill_bands(self, ip, [[inner.position.y, Palette.WOOD], [inner.end.y, Palette.WOOD_DARK]])
	# 内板竖纹
	var k := int(inner.size.x / 14.0)
	for i in range(1, k):
		var x := inner.position.x + inner.size.x * float(i) / float(k)
		draw_line(Vector2(x, inner.position.y + 2), Vector2(x, inner.end.y - 2), Palette.with_alpha(Palette.WOOD_DARK.darkened(0.2), 0.45), 1.5, true)
	# 斜撑
	var brace := PackedVector2Array()
	var bw := f * 0.9
	brace.append(inner.position + Vector2(0, 0))
	brace.append(inner.position + Vector2(bw, 0))
	brace.append(inner.end)
	brace.append(inner.end - Vector2(bw, 0))
	DrawUtil.fill(self, DrawUtil.grow(brace, 1.5), Palette.OUTLINE)
	DrawUtil.fill_bands(self, brace, [[inner.position.y, Palette.WOOD_LIGHT], [inner.end.y, Palette.WOOD]])
	DrawUtil.stroke(self, ip, Palette.with_alpha(Palette.OUTLINE, 0.9), 2.0)
	# 框上高光 + 钉子
	draw_line(rect.position + Vector2(8, 3.5), Vector2(rect.end.x - 8, rect.position.y + 3.5), Palette.with_alpha(Color.WHITE, 0.35), 2.0, true)
	for c in [rect.position + Vector2(f * 0.5, f * 0.5), Vector2(rect.end.x - f * 0.5, rect.position.y + f * 0.5),
			Vector2(rect.position.x + f * 0.5, rect.end.y - f * 0.5), rect.end - Vector2(f * 0.5, f * 0.5)]:
		_nail(c)


func _draw_planks(rect: Rect2) -> void:
	var pts := DrawUtil.rrect_points(rect, 10.0, 6)
	DrawUtil.outline_fill(self, pts)
	var ph := 28.0
	var rows := maxi(1, int(round(rect.size.y / ph)))
	var h := rect.size.y / rows
	var rng := _rng(5)
	for i in rows:
		var y0 := rect.position.y + i * h
		var plank := Geometry2D.intersect_polygons(pts, PackedVector2Array([
			Vector2(rect.position.x - 1, y0), Vector2(rect.end.x + 1, y0),
			Vector2(rect.end.x + 1, y0 + h), Vector2(rect.position.x - 1, y0 + h)]))
		var tint := rng.randf_range(-0.04, 0.04)
		for pp: PackedVector2Array in plank:
			DrawUtil.fill_bands(self, pp, [[y0, Palette.WOOD_LIGHT.lightened(tint)], [y0 + h, Palette.WOOD.darkened(0.06 - tint)]], 0.0)
		# 木纹
		var gy := y0 + h * rng.randf_range(0.35, 0.65)
		var grain := PackedVector2Array()
		var x := rect.position.x + 8.0
		while x < rect.end.x - 8.0:
			grain.append(Vector2(x, gy + sin(x * 0.08 + i) * 1.5))
			x += 8.0
		if grain.size() > 1:
			draw_polyline(grain, Palette.with_alpha(Palette.WOOD_DARK, 0.45), 1.5, true)
		# 板缝（暗线 + 下方一条亮线）
		if i > 0:
			draw_line(Vector2(rect.position.x + 2, y0), Vector2(rect.end.x - 2, y0), Palette.with_alpha(Palette.OUTLINE, 0.8), 2.2, true)
			draw_line(Vector2(rect.position.x + 4, y0 + 2.2), Vector2(rect.end.x - 4, y0 + 2.2), Palette.with_alpha(Color.WHITE, 0.28), 1.4, true)
		_nail(Vector2(rect.position.x + 9.0, y0 + h * 0.5))
		_nail(Vector2(rect.end.x - 9.0, y0 + h * 0.5))
	DrawUtil.stroke(self, pts, Palette.OUTLINE, 1.5)


func _nail(c: Vector2) -> void:
	draw_circle(c, 2.6, Palette.OUTLINE, true, -1.0, true)
	draw_circle(c + Vector2(-0.5, -0.5), 1.5, Color("c9c2d6"), true, -1.0, true)


# ───────────────────────── 原木 ─────────────────────────

func _draw_log(rect: Rect2) -> void:
	var horizontal := rect.size.x >= rect.size.y
	var rr := minf(rect.size.x, rect.size.y) * 0.5
	var pts := DrawUtil.rrect_points(rect, rr, 10)
	DrawUtil.outline_fill(self, pts)
	if horizontal:
		DrawUtil.fill_bands(self, pts, [[rect.position.y, Palette.BARK.lightened(0.18)], [rect.position.y + rect.size.y * 0.45, Palette.BARK], [rect.end.y, Palette.BARK_DARK]])
	else:
		DrawUtil.fill_bands(self, pts, [[rect.position.y, Palette.BARK.lightened(0.1)], [rect.end.y, Palette.BARK_DARK]])
	var rng := _rng(9)
	# 树皮纹
	if horizontal:
		for i in int(rect.size.x / 26.0):
			var x := rect.position.x + rr + rng.randf_range(0.0, rect.size.x - rr * 2.0)
			var y := rect.position.y + rect.size.y * rng.randf_range(0.3, 0.75)
			var l := rng.randf_range(10.0, 24.0)
			draw_line(Vector2(x, y), Vector2(x + l, y + rng.randf_range(-1.5, 1.5)), Palette.with_alpha(Palette.BARK_DARK.darkened(0.25), 0.7), 1.8, true)
		draw_line(Vector2(rect.position.x + rr, rect.position.y + 3.5), Vector2(rect.end.x - rr, rect.position.y + 3.5), Palette.with_alpha(Color.WHITE, 0.3), 2.0, true)
		# 右端年轮截面
		var cc := Vector2(rect.end.x - rr, rect.get_center().y)
		var er := Vector2(rr * 0.62, rr * 0.92)
		var cap := DrawUtil.ellipse_points(cc, er, 28)
		DrawUtil.fill(self, cap, Palette.RING)
		for k in 2:
			DrawUtil.stroke(self, DrawUtil.ellipse_points(cc, er * (0.66 - 0.3 * k), 24), Palette.with_alpha(Palette.WOOD_DARK, 0.7), 1.4)
		DrawUtil.stroke(self, cap, Palette.OUTLINE, 2.2)
	else:
		for i in int(rect.size.y / 22.0):
			var y := rect.position.y + rr + rng.randf_range(0.0, rect.size.y - rr * 2.0)
			var x := rect.position.x + rect.size.x * rng.randf_range(0.25, 0.75)
			draw_line(Vector2(x, y), Vector2(x + rng.randf_range(-1.5, 1.5), y + rng.randf_range(10.0, 22.0)), Palette.with_alpha(Palette.BARK_DARK.darkened(0.25), 0.7), 1.8, true)


# ───────────────────────── 石头 ─────────────────────────

func _draw_stone(rect: Rect2) -> void:
	var pts := DrawUtil.rrect_points(rect, 10.0, 6)
	DrawUtil.outline_fill(self, pts)
	DrawUtil.fill(self, pts, Palette.STONE_DARK)
	var rng := _rng(3)
	if rect.size.x <= 90.0 and rect.size.y <= 90.0:
		# 小块：一整块圆润的石头
		var inner := DrawUtil.rrect_points(rect.grow(-2.5), 8.0, 6)
		DrawUtil.fill_bands(self, inner, [[rect.position.y, Palette.STONE_LIGHT], [rect.end.y, Palette.STONE]], 0.0)
		_speckle(rect, rng)
	else:
		var row_h := 34.0
		var rows := maxi(1, int(round(rect.size.y / row_h)))
		var h := rect.size.y / rows
		for i in rows:
			var y0 := rect.position.y + i * h
			var bw := clampf(rect.size.x * 0.5, 34.0, 64.0)
			var x := rect.position.x - (bw * 0.5 if i % 2 == 1 else 0.0)
			while x < rect.end.x:
				var brick := Rect2(Vector2(maxf(x, rect.position.x) + 2.0, y0 + 2.0),
					Vector2(minf(x + bw, rect.end.x) - maxf(x, rect.position.x) - 4.0, h - 4.0))
				if brick.size.x > 6.0:
					var bp := Geometry2D.intersect_polygons(DrawUtil.rrect_points(brick, 6.0, 4), pts)
					var tint := rng.randf_range(-0.05, 0.05)
					for b: PackedVector2Array in bp:
						DrawUtil.fill_bands(self, b, [[brick.position.y, Palette.STONE_LIGHT.lightened(tint)], [brick.end.y, Palette.STONE.darkened(-tint)]], 0.8)
					draw_line(brick.position + Vector2(4, 2.5), Vector2(brick.end.x - 4, brick.position.y + 2.5), Palette.with_alpha(Color.WHITE, 0.4), 1.6, true)
				x += bw
		_speckle(rect, rng)
	# 光滑的高光斜纹：提示“舌头粘不住”
	if not sticky:
		for i in range(int(rect.size.x / 50.0) + 1):
			var sx := rect.position.x + 14.0 + i * 50.0
			var shine := Geometry2D.intersect_polygons(PackedVector2Array([
				Vector2(sx, rect.position.y + 6), Vector2(sx + 7, rect.position.y + 6),
				Vector2(sx - 3, rect.position.y + 34), Vector2(sx - 10, rect.position.y + 34)]), pts)
			for s: PackedVector2Array in shine:
				DrawUtil.poly(self, s, Palette.with_alpha(Color.WHITE, 0.32))
	# 顶上青苔
	var mx := rect.position.x + 8.0
	while mx < rect.end.x - 12.0:
		if rng.randf() < 0.6:
			var w := rng.randf_range(10.0, 22.0)
			var moss := DrawUtil.blob_points(Vector2(mx + w * 0.5, rect.position.y + 1.0), Vector2(w * 0.6, 5.5), rng.randi(), 0.18, 3, 20)
			var mc := Geometry2D.intersect_polygons(moss, DrawUtil.grow(pts, 1.0))
			for m: PackedVector2Array in mc:
				DrawUtil.fill(self, m, Palette.MOSS)
		mx += rng.randf_range(14.0, 30.0)
	DrawUtil.stroke(self, pts, Palette.OUTLINE, 1.5)


func _speckle(rect: Rect2, rng: RandomNumberGenerator) -> void:
	for i in int(rect.size.x * rect.size.y / 900.0):
		var p := Vector2(rng.randf_range(rect.position.x + 6, rect.end.x - 6), rng.randf_range(rect.position.y + 8, rect.end.y - 6))
		draw_circle(p, rng.randf_range(1.0, 2.2), Palette.with_alpha(Palette.STONE_DARK, 0.6), true, -1.0, true)
