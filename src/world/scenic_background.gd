class_name ScenicBackground
extends CanvasLayer
## 代码绘制的多层视差背景：渐变天空 + 带光晕的太阳 + 飞鸟 + 飘动的云 + 远/中/近山丘(带树丛)
## + 空气中的花粉光点。画在 layer=-10（世界后面），远近层按镜头 x 做视差，产生纵深。

var sky_top := Palette.FOREST_SKY_TOP
var sky_bot := Palette.FOREST_SKY_BOT
var hill_far := Palette.FOREST_HILL_FAR
var hill_near := Palette.FOREST_HILL_NEAR

var _ctrl: Control
var _t := 0.0


func _ready() -> void:
	layer = -10
	_ctrl = Control.new()
	_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctrl.draw.connect(_draw_bg)
	add_child(_ctrl)
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	_ctrl.queue_redraw()


func _cam_x() -> float:
	var cam := get_viewport().get_camera_2d()
	return cam.global_position.x if cam else 0.0


func _draw_bg() -> void:
	var s := _ctrl.size
	if s.x < 2.0:
		return
	DrawUtil.vgradient(_ctrl, Rect2(Vector2.ZERO, s), sky_top, sky_bot)

	# 太阳 + 柔和光晕
	var sun := Vector2(s.x * 0.8, s.y * 0.19)
	_ctrl.draw_circle(sun, 78.0, Color(1, 0.96, 0.75, 0.22), true, -1.0, true)
	_ctrl.draw_circle(sun, 58.0, Color(1, 0.95, 0.7, 0.28), true, -1.0, true)
	_ctrl.draw_circle(sun, 42.0, Palette.SUN, true, -1.0, true)

	var camx := _cam_x()
	_draw_birds(s)
	_draw_clouds(s, camx)
	_draw_hills(s, s.y * 0.56, -camx * 0.05, 90.0, hill_far, 0)       # 远山
	_draw_hills(s, s.y * 0.68, -camx * 0.11, 120.0, Palette.darker(hill_near, 0.06), 1)  # 中景
	_draw_hills(s, s.y * 0.80, -camx * 0.2, 140.0, hill_near, 2)      # 近景(带树+灌木)
	_draw_pollen(s)


func _draw_birds(s: Vector2) -> void:
	var col := Color(0.25, 0.23, 0.3, 0.55)
	for i in 3:
		var bx := fposmod(-_t * 16.0 + i * 420.0, s.x + 160.0) - 80.0
		var by := s.y * (0.16 + 0.05 * float(i % 3)) + sin(_t * 0.8 + i) * 6.0
		var flap := 3.0 * sin(_t * 4.0 + i * 1.7)
		_ctrl.draw_polyline(PackedVector2Array([
			Vector2(bx - 9, by + flap), Vector2(bx, by - 3), Vector2(bx + 9, by + flap)]), col, 2.0, true)


func _draw_clouds(s: Vector2, camx: float) -> void:
	var drift := _t * 10.0 - camx * 0.03
	for i in 4:
		var span := s.x + 260.0
		var cx := fposmod(i * 360.0 + drift, span) - 130.0
		var cy := s.y * (0.12 + 0.08 * float(i % 2))
		_cloud(Vector2(cx, cy), 0.8 + 0.25 * float(i % 3))


func _cloud(p: Vector2, sc: float) -> void:
	var c := Palette.CLOUD
	_ctrl.draw_rect(Rect2(p + Vector2(-26 * sc, -2 * sc), Vector2(52 * sc, 16 * sc)), c)
	_ctrl.draw_circle(p, 24 * sc, c, true, -1.0, true)
	_ctrl.draw_circle(p + Vector2(26 * sc, 4 * sc), 17 * sc, c, true, -1.0, true)
	_ctrl.draw_circle(p + Vector2(-26 * sc, 4 * sc), 17 * sc, c, true, -1.0, true)


func _draw_pollen(s: Vector2) -> void:
	var col := Color(1.0, 0.98, 0.72, 0.5)
	for i in 22:
		var fx := fposmod(i * 137.0 + _t * (8.0 + float(i % 4) * 4.0), s.x + 40.0) - 20.0
		var fy := fposmod(i * 71.0 - _t * 6.0, s.y) + sin(_t * 1.3 + i) * 8.0
		_ctrl.draw_circle(Vector2(fx, fy), 2.0 + float(i % 2), col, true, -1.0, true)


func _hill_y(x: float, base_y: float, offset: float, amp: float) -> float:
	var period := 560.0
	return base_y - amp * (0.5 + 0.5 * sin((x - offset) / period * TAU))


func _draw_hills(s: Vector2, base_y: float, offset: float, amp: float, color: Color, decor: int) -> void:
	var pts := PackedVector2Array()
	pts.append(Vector2(-60, s.y + 10))
	var x := -60.0
	while x <= s.x + 60.0:
		pts.append(Vector2(x, _hill_y(x, base_y, offset, amp)))
		x += 24.0
	pts.append(Vector2(s.x + 60, s.y + 10))
	_ctrl.draw_colored_polygon(pts, color)

	if decor == 0:
		return
	var step := 260.0 if decor == 2 else 360.0
	var sxp := fposmod(offset, step) - step
	var k := 0
	while sxp < s.x + 40.0:
		var ty := _hill_y(sxp, base_y, offset, amp)
		if decor == 2 and k % 2 == 0:
			_bush(Vector2(sxp, ty + 8.0), 0.9 + 0.2 * float(k % 3))
		else:
			_tree(Vector2(sxp, ty + 6.0), 0.8 + 0.25 * float(k % 2))
		sxp += step
		k += 1


func _tree(base: Vector2, sc: float) -> void:
	_ctrl.draw_rect(Rect2(base + Vector2(-5 * sc, -32 * sc), Vector2(10 * sc, 38 * sc)), Palette.FOREST_WOOD)
	_ctrl.draw_circle(base + Vector2(0, -56 * sc), 27 * sc, Palette.FOREST_TREE_DARK, true, -1.0, true)
	_ctrl.draw_circle(base + Vector2(-16 * sc, -44 * sc), 19 * sc, Palette.FOREST_TREE, true, -1.0, true)
	_ctrl.draw_circle(base + Vector2(16 * sc, -44 * sc), 19 * sc, Palette.FOREST_TREE, true, -1.0, true)
	_ctrl.draw_circle(base + Vector2(0, -66 * sc), 21 * sc, Palette.FOREST_TREE, true, -1.0, true)


func _bush(base: Vector2, sc: float) -> void:
	_ctrl.draw_circle(base + Vector2(-16 * sc, 0), 16 * sc, Palette.FOREST_TREE_DARK, true, -1.0, true)
	_ctrl.draw_circle(base + Vector2(16 * sc, 0), 16 * sc, Palette.FOREST_TREE_DARK, true, -1.0, true)
	_ctrl.draw_circle(base + Vector2(0, -8 * sc), 20 * sc, Palette.FOREST_TREE, true, -1.0, true)
