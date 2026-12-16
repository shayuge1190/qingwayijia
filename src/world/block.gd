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
	DrawUtil.rounded_rect(self, rect, color, corner)
	if not sticky:
		# 光滑石头：画几道高光斜纹，提示粘不住
		for i in 3:
			var x := rect.position.x + size.x * (0.25 + i * 0.25)
			draw_line(Vector2(x, rect.position.y + 6), Vector2(x - 10, rect.end.y - 6), Color(1, 1, 1, 0.25), 4.0, true)
