@tool
class_name Door
extends StaticBody2D
## 木栅门：所看守的开关全部按下 → 门板缓缓沉进地里（碰撞随之关闭）。
## 两侧门柱 + 顶上横梁 + 门板中间的锁牌（开关没按时金色带锁孔，打开后变绿亮起）。
## 门柱和横梁只是装饰，没有碰撞；挡路的只有门板（宽 = size.x）。

@export var size := Vector2(44, 150)
@export var color := Palette.GATE

var switches: Array[PressureSwitch] = []
var _open := false
var _slide := 0.0
var _shape: CollisionShape2D
var _glow := 0.0


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta("sticky", false)
	if _shape == null:
		_shape = CollisionShape2D.new()
		add_child(_shape)
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect
	set_physics_process(not Engine.is_editor_hint())


func watch(list: Array) -> void:
	for s in list:
		var sw := s as PressureSwitch
		if sw:
			switches.append(sw)
			sw.changed.connect(func(_p: bool) -> void: _evaluate())
	_evaluate()


func _evaluate() -> void:
	var all := not switches.is_empty()
	for s in switches:
		if not s.pressed:
			all = false
			break
	_open = all


func _physics_process(delta: float) -> void:
	var target := 1.0 if _open else 0.0
	var before := _slide
	_slide = move_toward(_slide, target, delta * 1.6)
	_glow = move_toward(_glow, target, delta * 3.0)
	_shape.position.y = size.y * _slide
	_shape.disabled = _slide > 0.9
	if not is_equal_approx(before, _slide) or _glow > 0.0 and _glow < 1.0:
		queue_redraw()


func _draw() -> void:
	var half := size * 0.5
	var ground := half.y
	var post_w := 16.0
	var beam_y := -half.y - 22.0
	# 门柱（装饰）
	for sx: float in [-1.0, 1.0]:
		var px := sx * (half.x + post_w * 0.5 + 2.0)
		var post := DrawUtil.rrect_points(Rect2(Vector2(px - post_w * 0.5, beam_y + 4.0), Vector2(post_w, ground - beam_y - 4.0)), 4.0, 3)
		DrawUtil.outline_fill(self, post)
		DrawUtil.fill_bands(self, post, [[beam_y, Palette.WOOD_LIGHT], [ground, Palette.WOOD_DARK]])
		draw_circle(Vector2(px, beam_y + 18.0), 2.4, Palette.OUTLINE, true, -1.0, true)
	# 门板：随 _slide 下沉，地面以下不画
	var panel := Rect2(Vector2(-half.x, -half.y + size.y * _slide), size)
	var vis := Rect2(panel.position, Vector2(panel.size.x, maxf(0.0, ground - panel.position.y)))
	if vis.size.y > 2.0:
		var full := DrawUtil.rrect_points(panel, 6.0, 4)
		var clip := PackedVector2Array([Vector2(-half.x - 8, panel.position.y - 8), Vector2(half.x + 8, panel.position.y - 8), Vector2(half.x + 8, ground), Vector2(-half.x - 8, ground)])
		var outer := Geometry2D.intersect_polygons(DrawUtil.grow(full, Palette.OUTLINE_W), clip)
		for p: PackedVector2Array in outer:
			DrawUtil.fill(self, p, Palette.OUTLINE)
		for p: PackedVector2Array in Geometry2D.intersect_polygons(full, clip):
			DrawUtil.fill_bands(self, p, [[panel.position.y, color.lightened(0.12)], [panel.end.y, Palette.GATE_DARK]], 0.8)
		# 竖向木条缝
		for i in range(1, 3):
			var x := -half.x + size.x * float(i) / 3.0
			draw_line(Vector2(x, maxf(panel.position.y + 4, panel.position.y)), Vector2(x, minf(ground, panel.end.y) - 2), Palette.with_alpha(Palette.OUTLINE, 0.6), 1.6, true)
		# 金属箍
		for k in 3:
			var by := panel.position.y + size.y * (0.16 + 0.34 * k)
			if by + 8.0 < ground:
				var band := Rect2(Vector2(-half.x - 1, by), Vector2(size.x + 2, 9))
				DrawUtil.stroked_rrect(self, band, Palette.GATE_METAL, 2.0, Palette.OUTLINE, 2.0)
				draw_circle(Vector2(-half.x + 6, by + 4.5), 1.6, Color("c9c2d6"), true, -1.0, true)
				draw_circle(Vector2(half.x - 6, by + 4.5), 1.6, Color("c9c2d6"), true, -1.0, true)
		# 锁牌
		var lc := Vector2(0, panel.position.y + size.y * 0.5)
		if lc.y + 12.0 < ground:
			var col := Palette.GOLD.lerp(Palette.SWITCH_ON, _glow)
			DrawUtil.stroked_circle(self, lc, 11.0, col, Palette.OUTLINE, 2.5)
			if _glow < 0.5:
				draw_circle(lc + Vector2(0, -2), 3.0, Palette.OUTLINE, true, -1.0, true)
				draw_line(lc + Vector2(0, -1), lc + Vector2(0, 5), Palette.OUTLINE, 3.0, true)
			else:
				draw_polyline(PackedVector2Array([lc + Vector2(-5, 0), lc + Vector2(-1, 4), lc + Vector2(5, -4)]), Palette.OUTLINE, 2.6, true)
	# 横梁 + 小屋檐（装饰，画在最上面）
	var beam := DrawUtil.rrect_points(Rect2(Vector2(-half.x - post_w - 10.0, beam_y - 6.0), Vector2(size.x + post_w * 2.0 + 20.0, 16.0)), 5.0, 3)
	DrawUtil.outline_fill(self, beam)
	DrawUtil.fill_bands(self, beam, [[beam_y - 6.0, Palette.WOOD_LIGHT], [beam_y + 10.0, Palette.WOOD]])
	var roof := PackedVector2Array([
		Vector2(-half.x - post_w - 18.0, beam_y - 4.0), Vector2(0, beam_y - 26.0), Vector2(half.x + post_w + 18.0, beam_y - 4.0)])
	DrawUtil.outline_fill(self, roof)
	DrawUtil.fill_bands(self, roof, [[beam_y - 26.0, Color("e2584f")], [beam_y - 4.0, Color("b83d3d")]])
