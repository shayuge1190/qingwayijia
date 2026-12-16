@tool
class_name Block
extends StaticBody2D
## 一块实体地形（地面、墙、平台、木头、石头）。全部走 DrawUtil 的统一描边。
## sticky=false 的表面绿蛙舌头粘不住（光滑石头）。

@export var size := Vector2(100, 40): set = _set_size
@export var color := Palette.FOREST_GROUND: set = _set_color
@export var sticky := true: set = _set_sticky
@export var corner := 10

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
		DrawUtil.stroked_rrect(self, rect, color, corner)
		_volume(rect, color)
	if not sticky:
		for i in 3:
			var x := rect.position.x + size.x * (0.25 + i * 0.25)
			draw_line(Vector2(x, rect.position.y + 7), Vector2(x - 9, rect.end.y - 7), Color(1, 1, 1, 0.22), 4.0, true)


## 顶部受光 + 底部阴影，拉开同一块里的明度
func _volume(rect: Rect2, base: Color) -> void:
	var m := 6.0
	draw_rect(Rect2(rect.position + Vector2(m, 5), Vector2(rect.size.x - m * 2, 5)), Palette.lighter(base, 0.16))
	draw_rect(Rect2(Vector2(rect.position.x + m, rect.end.y - 11), Vector2(rect.size.x - m * 2, 6)), Palette.darker(base, 0.2))


## 泥土 + 加厚草皮（30px，扇贝下缘，带描边）
func _draw_ground(rect: Rect2) -> void:
	DrawUtil.stroked_rrect(self, rect, Palette.FOREST_GROUND, corner)
	# 泥土底部阴影 + 几颗小石子（明度层次）
	draw_rect(Rect2(Vector2(rect.position.x + 6, rect.end.y - 12), Vector2(rect.size.x - 12, 7)), Palette.darker(Palette.FOREST_GROUND, 0.22))
	# 草皮（加厚到 30）
	var cap_h := minf(30.0, rect.size.y * 0.7)
	var pad := float(corner) * 0.6
	var left := rect.position.x + pad
	var right := rect.end.x - pad
	var top := rect.position.y + 2.0
	var bumps := maxi(3, int(rect.size.x / 30.0))
	var pts := PackedVector2Array()
	pts.append(Vector2(left, top))
	pts.append(Vector2(right, top))
	for i in range(bumps + 1):
		var t := 1.0 - float(i) / float(bumps)
		var x := lerpf(left, right, t)
		var y := top + cap_h + sin(t * PI * bumps) * 5.0
		pts.append(Vector2(x, y))
	DrawUtil.stroked_shape(self, pts, Palette.FOREST_GRASS)
	# 草顶高光
	draw_line(Vector2(left + 6, top + 5), Vector2(right - 6, top + 5), Palette.lighter(Palette.FOREST_GRASS, 0.22), 3.0, true)


## 木头：加明显的横向木板缝（每道缝下再描一条高光）
func _draw_wood(rect: Rect2) -> void:
	DrawUtil.stroked_rrect(self, rect, color, corner)
	var planks := maxi(2, int(rect.size.y / 24.0))
	for i in range(1, planks):
		var y := rect.position.y + rect.size.y * float(i) / float(planks)
		draw_line(Vector2(rect.position.x + 5, y), Vector2(rect.end.x - 5, y), Palette.darker(color, 0.26), 3.0, true)
		draw_line(Vector2(rect.position.x + 5, y + 2), Vector2(rect.end.x - 5, y + 2), Palette.lighter(color, 0.16), 1.5, true)
	_volume(rect, color)


## 石头：圆角块 + 固定斑点（按位置播种，不闪）+ 明度层次
func _draw_stone(rect: Rect2) -> void:
	DrawUtil.stroked_rrect(self, rect, color, corner)
	_volume(rect, color)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(position.x) * 13.0 + absf(position.y) * 7.0 + size.x)
	for _i in 6:
		var p := Vector2(
			rng.randf_range(rect.position.x + 8, rect.end.x - 8),
			rng.randf_range(rect.position.y + 8, rect.end.y - 8))
		draw_circle(p, rng.randf_range(2.5, 5.0), Palette.darker(color, 0.14), true, -1.0, true)
