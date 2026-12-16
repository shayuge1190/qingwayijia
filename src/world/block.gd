@tool
class_name Block
extends StaticBody2D
## 一块实体地形（地面、墙、平台、木头、石头）。
## sticky=false 的表面绿蛙舌头粘不住（光滑石头）。

@export var size := Vector2(100, 40): set = _set_size
@export var color := Palette.FOREST_GROUND: set = _set_color
@export var sticky := true: set = _set_sticky
@export var corner := 8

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


func _draw() -> void:
	var rect := Rect2(-size * 0.5, size)
	if color.is_equal_approx(Palette.FOREST_GRASS):
		_draw_ground(rect)
	elif color.is_equal_approx(Palette.FOREST_WOOD) or color.is_equal_approx(Palette.FOREST_LOG):
		_draw_wood(rect)
	elif color.is_equal_approx(Palette.FOREST_STONE):
		_draw_stone(rect)
	else:
		DrawUtil.rounded_rect(self, rect, color, corner)
	if not sticky:
		# 光滑表面：几道高光斜纹，提示舌头粘不住
		for i in 3:
			var x := rect.position.x + size.x * (0.25 + i * 0.25)
			draw_line(Vector2(x, rect.position.y + 6), Vector2(x - 9, rect.end.y - 6), Color(1, 1, 1, 0.22), 4.0, true)


## 泥土 + 草皮（草的下缘做成扇贝波浪）
func _draw_ground(rect: Rect2) -> void:
	DrawUtil.rounded_rect(self, rect, Palette.FOREST_GROUND, corner)
	var cap_h := minf(24.0, rect.size.y * 0.5)
	var bumps := maxi(3, int(rect.size.x / 26.0))
	var pts := PackedVector2Array()
	pts.append(Vector2(rect.position.x, rect.position.y))
	pts.append(Vector2(rect.end.x, rect.position.y))
	for i in range(bumps + 1):
		var t := 1.0 - float(i) / float(bumps)
		var x := lerpf(rect.position.x, rect.end.x, t)
		var y := rect.position.y + cap_h + sin(t * PI * bumps) * 4.0
		pts.append(Vector2(x, y))
	draw_colored_polygon(pts, Palette.FOREST_GRASS)
	# 草地高光 + 重描外框，让草盖住的顶边依然干净
	draw_line(Vector2(rect.position.x + 6, rect.position.y + 4), Vector2(rect.end.x - 6, rect.position.y + 4), Color(1, 1, 1, 0.18), 3.0, true)
	DrawUtil.rounded_rect(self, rect, Color(0, 0, 0, 0), corner, Palette.OUTLINE, int(Palette.OUTLINE_W))


## 木头：横向木板缝 + 淡竖纹
func _draw_wood(rect: Rect2) -> void:
	DrawUtil.rounded_rect(self, rect, color, corner)
	var planks := maxi(1, int(rect.size.y / 28.0))
	for i in range(1, planks):
		var y := rect.position.y + rect.size.y * float(i) / float(planks)
		draw_line(Vector2(rect.position.x + 5, y), Vector2(rect.end.x - 5, y), Palette.darker(color, 0.18), 3.0, true)
	for i in 3:
		var x := lerpf(rect.position.x + 10, rect.end.x - 10, float(i) / 2.0)
		draw_line(Vector2(x, rect.position.y + 6), Vector2(x, rect.end.y - 6), Palette.darker(color, 0.07), 2.0, true)


## 石头：圆角块 + 固定斑点（按位置播种，不闪）
func _draw_stone(rect: Rect2) -> void:
	DrawUtil.rounded_rect(self, rect, color, corner)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(position.x) * 13.0 + absf(position.y) * 7.0 + size.x)
	for _i in 6:
		var p := Vector2(
			rng.randf_range(rect.position.x + 8, rect.end.x - 8),
			rng.randf_range(rect.position.y + 8, rect.end.y - 8))
		draw_circle(p, rng.randf_range(2.5, 5.0), Palette.darker(color, 0.12), true, -1.0, true)
