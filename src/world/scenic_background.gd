class_name ScenicBackground
extends CanvasLayer
## 代码绘制的多层视差背景：渐变天空 + 太阳 + 飘动的云 + 远/近山丘 + 树。
## 画在 layer=-10（世界后面）。远近层按当前镜头 x 做视差，产生纵深感。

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
	_ctrl.draw_circle(Vector2(s.x * 0.8, s.y * 0.2), 50.0, Palette.SUN, true, -1.0, true)

	var camx := _cam_x()
	_draw_clouds(s, camx)
	_draw_hills(s, s.y * 0.60, -camx * 0.06, 110.0, hill_far, false)
	_draw_hills(s, s.y * 0.74, -camx * 0.16, 130.0, hill_near, true)


func _draw_clouds(s: Vector2, camx: float) -> void:
	var drift := _t * 10.0 - camx * 0.03
	for i in 4:
		var span := s.x + 260.0
		var cx := fposmod(i * 360.0 + drift, span) - 130.0
		var cy := s.y * (0.13 + 0.08 * float(i % 2))
		_cloud(Vector2(cx, cy), 0.8 + 0.25 * float(i % 3))


func _cloud(p: Vector2, sc: float) -> void:
	var c := Palette.CLOUD
	_ctrl.draw_rect(Rect2(p + Vector2(-26 * sc, -2 * sc), Vector2(52 * sc, 16 * sc)), c)
	_ctrl.draw_circle(p, 24 * sc, c, true, -1.0, true)
	_ctrl.draw_circle(p + Vector2(26 * sc, 4 * sc), 17 * sc, c, true, -1.0, true)
	_ctrl.draw_circle(p + Vector2(-26 * sc, 4 * sc), 17 * sc, c, true, -1.0, true)


func _hill_y(x: float, base_y: float, offset: float, amp: float) -> float:
	var period := 560.0
	return base_y - amp * (0.5 + 0.5 * sin((x - offset) / period * TAU))


func _draw_hills(s: Vector2, base_y: float, offset: float, amp: float, color: Color, trees: bool) -> void:
	var pts := PackedVector2Array()
	pts.append(Vector2(-60, s.y + 10))
	var x := -60.0
	while x <= s.x + 60.0:
		pts.append(Vector2(x, _hill_y(x, base_y, offset, amp)))
		x += 24.0
	pts.append(Vector2(s.x + 60, s.y + 10))
	_ctrl.draw_colored_polygon(pts, color)

	if not trees:
		return
	var step := 300.0
	var sxp := fposmod(offset, step) - step
	var k := 0
	while sxp < s.x + 40.0:
		var ty := _hill_y(sxp, base_y, offset, amp)
		_tree(Vector2(sxp, ty + 6.0), 0.85 + 0.25 * float(k % 2))
		sxp += step
		k += 1


func _tree(base: Vector2, sc: float) -> void:
	_ctrl.draw_rect(Rect2(base + Vector2(-5 * sc, -32 * sc), Vector2(10 * sc, 38 * sc)), Palette.FOREST_WOOD)
	_ctrl.draw_circle(base + Vector2(0, -56 * sc), 27 * sc, Palette.FOREST_TREE_DARK, true, -1.0, true)
	_ctrl.draw_circle(base + Vector2(-16 * sc, -44 * sc), 19 * sc, Palette.FOREST_TREE, true, -1.0, true)
	_ctrl.draw_circle(base + Vector2(16 * sc, -44 * sc), 19 * sc, Palette.FOREST_TREE, true, -1.0, true)
	_ctrl.draw_circle(base + Vector2(0, -66 * sc), 21 * sc, Palette.FOREST_TREE, true, -1.0, true)
