@tool
class_name Ball
extends RigidBody2D
## 可推、可被蓝蛙吞吐的滚球。

@export var radius := 20.0
@export var color := Palette.BALL


func _ready() -> void:
	add_to_group("props")
	collision_layer = Layers.PROPS
	collision_mask = Layers.PROP_MASK
	gravity_scale = 1.0
	mass = 0.7
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.25
	physics_material_override.friction = 0.8
	contact_monitor = true
	max_contacts_reported = 4
	if get_node_or_null("Shape") == null:
		var s := CollisionShape2D.new()
		s.name = "Shape"
		var c := CircleShape2D.new()
		c.radius = radius
		s.shape = c
		add_child(s)
	set_meta("sticky", true)


func _draw() -> void:
	DrawUtil.circle(self, Vector2.ZERO, radius, color)
	# 两道高光 + 花纹，转起来看得出
	draw_circle(Vector2(-radius * 0.35, -radius * 0.35), radius * 0.22, Color(1, 1, 1, 0.6), true, -1.0, true)
	draw_arc(Vector2.ZERO, radius * 0.6, 0.3, 2.2, 16, Palette.darker(color, 0.25), 3.0, true)


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	# 跟着自转画面（纯视觉）
	rotation = state.transform.get_rotation()
