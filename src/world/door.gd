@tool
class_name Door
extends StaticBody2D
## 一扇门：所看守的所有开关都被按下时，升起打开（碰撞关闭、画面上滑开）。

@export var size := Vector2(44, 150)
@export var color := Palette.DOOR

var switches: Array[PressureSwitch] = []
var _open := false
var _slide := 0.0          # 0 关 / 1 全开
var _shape: CollisionShape2D


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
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
	_slide = move_toward(_slide, target, delta * 2.2)
	_shape.position.y = -size.y * _slide
	_shape.disabled = _slide > 0.92
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(-size * 0.5 + Vector2(0, -size.y * _slide), size)
	DrawUtil.rounded_rect(self, rect, color, 6)
	# 门框（固定）
	var frame := Rect2(-size * 0.5 - Vector2(6, 0), size + Vector2(12, 6))
	draw_rect(frame, Palette.OUTLINE, false, Palette.OUTLINE_W, true)
	# 门上横纹
	for i in 3:
		var y := rect.position.y + size.y * (0.25 + i * 0.25)
		draw_line(Vector2(rect.position.x + 6, y), Vector2(rect.end.x - 6, y), Palette.darker(color, 0.2), 3.0, true)
