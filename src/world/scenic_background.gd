class_name ScenicBackground
extends CanvasLayer
## 多层视差背景。按规范改：
##  - 云 / 山改成【折线剪影】：平底多边形 + 顶棱统一描边（不再是一堆圆）
##  - 修【zoom 基线】：地平线与远景缩放都从镜头 zoom 推出来，镜头拉远拉近都贴着地面
##
## horizon_world 由 Level 设成关卡地面顶的世界 y。

var horizon_world := 560.0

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


func _draw_bg() -> void:
	var s := _ctrl.size
	if s.x < 2.0:
		return
	DrawUtil.vgradient(_ctrl, Rect2(Vector2.ZERO, s), Palette.FOREST_SKY_TOP, Palette.FOREST_SKY_BOT)

	var cam := get_viewport().get_camera_2d()
	var z: float = clampf(cam.zoom.y, 0.2, 3.0) if cam else 1.0
	var cx: float = cam.global_position.x if cam else 0.0
	var cy: float = cam.global_position.y if cam else 0.0
	# zoom 基线：世界地面 y → 屏幕 y（镜头缩放/平移都算进来）
	var horizon: float = s.y * 0.5 + (horizon_world - cy) * z

	# 太阳 + 光晕（天上，固定屏幕位置）
	var sun := Vector2(s.x * 0.8, minf(horizon - 120.0 * z, s.y * 0.26))
	_ctrl.draw_circle(sun, 72.0, Color(1, 0.95, 0.72, 0.22), true, -1.0, true)
	_ctrl.draw_circle(sun, 42.0, Palette.SUN, true, -1.0, true)

	_draw_birds(s)
	_draw_clouds(s)
	# 三层山丘：基线贴着地平线、幅度随 zoom 缩放、越近描边越粗
	_draw_hill(s, horizon + 4.0 * z, 70.0 * z, 540.0, 0.05, cx, z, Palette.FOREST_HILL_FAR, 1.5, 0)
	_draw_hill(s, horizon + 20.0 * z, 96.0 * z, 470.0, 0.11, cx, z, Palette.FOREST_HILL_MID, 2.0, 1)
	_draw_hill(s, horizon + 40.0 * z, 118.0 * z, 400.0, 0.2, cx, z, Palette.FOREST_HILL_NEAR, Palette.OUTLINE_W_BG, 2)
	_draw_pollen(s)


func _draw_birds(s: Vector2) -> void:
	var col := Color(0.2, 0.17, 0.25, 0.6)
	for i in 3:
		var bx := fposmod(-_t * 16.0 + i * 420.0, s.x + 160.0) - 80.0
		var by := s.y * (0.16 + 0.05 * float(i % 3)) + sin(_t * 0.8 + i) * 6.0
		var flap := 3.0 * sin(_t * 4.0 + i * 1.7)
		_ctrl.draw_polyline(PackedVector2Array([
			Vector2(bx - 9, by + flap), Vector2(bx, by - 3), Vector2(bx + 9, by + flap)]), col, 2.0, true)


func _draw_clouds(s: Vector2) -> void:
	var drift := _t * 10.0
	for i in 4:
		var span := s.x + 300.0
		var p := Vector2(fposmod(i * 360.0 + drift, span) - 150.0, s.y * (0.12 + 0.08 * float(i % 2)))
		var sc := 0.85 + 0.3 * float(i % 3)
		# 平底 + 几个起伏的折线剪影云（带统一细描边）
		var pts := PackedVector2Array([
			p + Vector2(-32 * sc, 11 * sc), p + Vector2(-32 * sc, 2 * sc),
			p + Vector2(-19 * sc, -9 * sc), p + Vector2(-5 * sc, -3 * sc),
			p + Vector2(9 * sc, -13 * sc), p + Vector2(23 * sc, -2 * sc),
			p + Vector2(33 * sc, 3 * sc), p + Vector2(33 * sc, 11 * sc)])
		DrawUtil.stroked_shape(_ctrl, pts, Palette.CLOUD, Palette.OUTLINE, Palette.OUTLINE_W_BG)


func _draw_pollen(s: Vector2) -> void:
	var col := Color(1.0, 0.98, 0.72, 0.5)
	for i in 20:
		var fx := fposmod(i * 137.0 + _t * (8.0 + float(i % 4) * 4.0), s.x + 40.0) - 20.0
		var fy := fposmod(i * 71.0 - _t * 6.0, s.y) + sin(_t * 1.3 + i) * 8.0
		_ctrl.draw_circle(Vector2(fx, fy), 2.0 + float(i % 2), col, true, -1.0, true)


func _draw_hill(s: Vector2, base_y: float, amp: float, period: float, parallax: float,
		cx: float, z: float, color: Color, outline_w: float, decor: int) -> void:
	var off := cx * parallax * z
	var per := maxf(80.0, period * z)
	var ridge := PackedVector2Array()
	var x := -60.0
	while x <= s.x + 60.0:
		ridge.append(Vector2(x, base_y - amp * (0.5 + 0.5 * sin((x - off) / per * TAU))))
		x += 20.0
	# 填充多边形（棱线 + 两角垂到屏幕底）
	var fill := ridge.duplicate()
	fill.append(Vector2(s.x + 60.0, s.y + 10.0))
	fill.append(Vector2(-60.0, s.y + 10.0))
	_ctrl.draw_colored_polygon(fill, color)
	# 顶棱统一描边（折线剪影的“边”）
	_ctrl.draw_polyline(ridge, Palette.OUTLINE, outline_w, true)

	if decor == 0:
		return
	var step := 230.0 * z if decor == 2 else 320.0 * z
	var sxp := fposmod(off, step) - step
	var k := 0
	while sxp < s.x + 40.0:
		var ty := base_y - amp * (0.5 + 0.5 * sin((sxp - off) / per * TAU))
		if decor == 2 and k % 2 == 0:
			_bush(Vector2(sxp, ty + 2.0), z)
		else:
			_pine(Vector2(sxp, ty + 2.0), z)
		sxp += step
		k += 1


## 松树：两层三角（折线剪影，不是圆）
func _pine(base: Vector2, z: float) -> void:
	_ctrl.draw_rect(Rect2(base + Vector2(-3 * z, -6 * z), Vector2(6 * z, 12 * z)), Palette.FOREST_WOOD)
	for layer in 2:
		var cy := base.y - (4.0 + layer * 12.0) * z
		var hw := (22.0 - layer * 5.0) * z
		var h := (20.0 - layer * 2.0) * z
		DrawUtil.stroked_shape(_ctrl, PackedVector2Array([
			Vector2(base.x - hw, cy), Vector2(base.x + hw, cy), Vector2(base.x, cy - h)]),
			Palette.FOREST_TREE if layer == 1 else Palette.FOREST_TREE_DARK, Palette.OUTLINE, Palette.OUTLINE_W_BG)


## 灌木：起伏折线小丘（不是两个圆）
func _bush(base: Vector2, z: float) -> void:
	var w := 22.0 * z
	DrawUtil.stroked_shape(_ctrl, PackedVector2Array([
		base + Vector2(-w, 2 * z), base + Vector2(-w * 0.6, -10 * z), base + Vector2(-w * 0.15, -4 * z),
		base + Vector2(w * 0.3, -12 * z), base + Vector2(w * 0.7, -3 * z), base + Vector2(w, 2 * z)]),
		Palette.FOREST_TREE_DARK, Palette.OUTLINE, Palette.OUTLINE_W_BG)
