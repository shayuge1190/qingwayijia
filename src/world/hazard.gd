@tool
class_name Hazard
extends Area2D
## 荆棘 / 坑：碰到的蛙回到各自的复活点（原型期不做死亡，摔了重来即可）。

@export var size := Vector2(120, 26)
@export var color := Palette.THORN


func _ready() -> void:
	collision_layer = Layers.TRIGGERS
	collision_mask = Layers.FROGS
	var s := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	s.shape = r
	add_child(s)
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body)


func _on_body(b: Node) -> void:
	var f := b as Frog
	if f and f.active and f.has_meta("respawn"):
		f.global_position = f.get_meta("respawn")
		f.velocity = Vector2.ZERO
		Sfx.play("miss", 0.9)


func _draw() -> void:
	DrawUtil.spikes(self, Rect2(-size * 0.5, size), color)
