@tool
class_name Egg
extends Area2D
## 关卡终点的青蛙蛋。任意一只蛙碰到就过关。

signal reached(by: Frog)

@export var radius := 24.0
var _got := false
var _t := 0.0


func _ready() -> void:
	collision_layer = Layers.TRIGGERS
	collision_mask = Layers.FROGS
	var s := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = radius
	s.shape = c
	add_child(s)
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body)
		set_process(true)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _on_body(b: Node) -> void:
	if _got or not (b is Frog) or not (b as Frog).active:
		return
	_got = true
	Sfx.play("win", 1.0)
	reached.emit(b)


func _draw() -> void:
	var bob := sin(_t * 2.0) * 4.0
	var glow := 0.5 + 0.5 * sin(_t * 3.0)
	# 底座光圈
	draw_circle(Vector2(0, radius + 6), radius * 1.2, Color(1, 1, 0.7, 0.18 * glow), true, -1.0, true)
	# 蛋
	DrawUtil.ellipse(self, Vector2(0, bob), Vector2(radius * 0.82, radius), Palette.EGG)
	# 里面的小青蛙核
	DrawUtil.circle(self, Vector2(0, bob + 2), radius * 0.4, Palette.FOREST_GRASS, Palette.OUTLINE, 3.0)
	draw_circle(Vector2(-5, bob - 1), 3.0, Palette.INK, true, -1.0, true)
	draw_circle(Vector2(5, bob - 1), 3.0, Palette.INK, true, -1.0, true)
