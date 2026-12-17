@tool
class_name Block
extends StaticBody2D
## 一块实体地形。像素风：整块纯色、不描边、角上切 2 个像素的台阶圆角。
##  - 能粘的地形（sticky = true）：世界地形色（森林 = 叶绿）
##  - 光滑石头（sticky = false）：浅灰蓝 + 几道斜高光，一眼看出“舌头粘不住”
## color 参数保留给以后的世界换色；森林里统一用地形色。

@export var size := Vector2(100, 40): set = _set_size
@export var color := Palette.TERRAIN: set = _set_color
@export var sticky := true: set = _set_sticky
@export var corner := 2
@export var decorate := true          # 兼容旧接口（像素风不再画装饰）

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
	var r := Rect2(-size * 0.5, size)
	if sticky:
		Px.rrect(self, r, Palette.TERRAIN if color == Palette.TERRAIN else color, corner)
		return
	# 光滑石头：浅灰蓝 + 斜着的高光条（每 24 像素一条，2 像素宽）
	Px.rrect(self, r, Palette.SLIPPERY, corner)
	var s := Px.srect(r).grow(-Px.U * 2.0)
	var step := 48.0
	var x := s.position.x - s.size.y
	while x < s.end.x:
		var a := Vector2(x, s.end.y)
		var b := Vector2(x + s.size.y, s.position.y)
		var seg := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]),
			PackedVector2Array([s.position, Vector2(s.end.x, s.position.y), s.end, Vector2(s.position.x, s.end.y)]))
		for piece: PackedVector2Array in seg:
			if piece.size() >= 2:
				draw_line(piece[0], piece[piece.size() - 1], Palette.SLIPPERY_SHINE, 4.0, false)
		x += step
