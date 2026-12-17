@tool
class_name Egg
extends Area2D
## 关卡终点的青蛙蛋（像素风）：白色的蛋 + 1 像素灰绿描边 + 两个绿点，一上一下轻轻跳，旁边闪小星星。
## 原点 = 蛋的中心。任意一只蛙碰到就过关。

signal reached(by: Frog)

@export var radius := 24.0
var _got := false
var _t := 0.0
var _frame := -1


func _ready() -> void:
	collision_layer = Layers.TRIGGERS
	collision_mask = Layers.FROGS
	var s := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = radius + 6.0
	s.shape = c
	add_child(s)
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body)
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	var f := int(_t * 3.0)
	if f != _frame:
		_frame = f
		queue_redraw()


func _on_body(b: Node) -> void:
	if _got or not (b is Frog) or not (b as Frog).active:
		return
	_got = true
	Sfx.play("win", 1.0)
	reached.emit(b)


func _draw() -> void:
	var bob := -Px.U if _frame % 2 == 0 else 0.0
	var c := Vector2(0, bob)
	var r := Vector2(radius * 0.78, radius)
	Px.ellipse(self, c, r + Vector2(Px.U, Px.U), Palette.EGG_LINE)
	Px.ellipse(self, c, r, Palette.EGG)
	Px.rect(self, Rect2(c + Vector2(-8, 2), Vector2(6, 6)), Palette.EGG_SPOT)
	Px.rect(self, Rect2(c + Vector2(4, -8), Vector2(4, 4)), Palette.EGG_SPOT)
	Px.rect(self, Rect2(c + Vector2(4, 10), Vector2(4, 4)), Palette.EGG_SPOT)
	# 星星：三个位置轮流闪
	var spots := [Vector2(-34, -22), Vector2(32, -30), Vector2(30, 12)]
	var on: int = _frame % 3
	var p: Vector2 = spots[on]
	for d: Vector2 in [Vector2.ZERO, Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		Px.dot(self, p + d * Px.U, Color("ffcf3a"))
