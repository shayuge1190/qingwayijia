@tool
class_name Ball
extends RigidBody2D
## 可推、可被蓝老大吞吐的果子（像素风红浆果）。画面不跟着刚体转（像素图转起来会糊），
## 只让一颗高光点绕着转，看得出在滚。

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


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, -rotation, Vector2.ONE)
	Px.circle(self, Vector2.ZERO, radius, Palette.BALL_LINE)
	Px.circle(self, Vector2.ZERO, radius - Px.U, color)
	# 高光（固定在左上）+ 绕圈转的小点（显示在滚）
	Px.rect(self, Rect2(Vector2(-radius * 0.55, -radius * 0.55), Vector2(4, 4)), Palette.with_alpha(Color.WHITE, 0.85))
	var spin := Vector2.from_angle(rotation) * radius * 0.5
	Px.dot(self, spin, Palette.BALL_LINE)
	# 叶子
	Px.rect(self, Rect2(Vector2(0, -radius - 4), Vector2(2, 4)), Palette.LEAF_DARK)
	Px.rect(self, Rect2(Vector2(2, -radius - 6), Vector2(6, 2)), Palette.LEAF)
	Px.rect(self, Rect2(Vector2(4, -radius - 8), Vector2(4, 2)), Palette.LEAF)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var _reset := false


## 果子掉进荆棘 / 掉出关卡：回到它一开始的位置（不然这关就卡死了）
func reset() -> void:
	_reset = true


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var home: Vector2 = get_meta("respawn", Vector2.ZERO)
	# 注意：这里不能再写节点的 rotation / position，否则会把刚设好的 state.transform 覆盖回去
	if home != Vector2.ZERO and (_reset or state.transform.origin.y > home.y + 1400.0):
		_reset = false
		state.transform = Transform2D(0.0, home)
		state.linear_velocity = Vector2.ZERO
		state.angular_velocity = 0.0
