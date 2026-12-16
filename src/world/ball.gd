@tool
class_name Ball
extends RigidBody2D
## 可推、可被蓝老大吞吐的果子球（红浆果）。转起来能看到花纹在转，高光保持在左上不转。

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
	var r := radius
	# 接触阴影（画在世界“正下方”，不随球转）
	var inv := -rotation
	draw_set_transform(Vector2.ZERO, inv, Vector2.ONE)
	DrawUtil.soft_shadow(self, Vector2(0, r + 1.0), Vector2(r * 0.9, 4.5), 0.3)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 球体（随刚体旋转）
	var body := DrawUtil.ellipse_points(Vector2.ZERO, Vector2(r, r), 40)
	DrawUtil.outline_fill(self, body)
	DrawUtil.fill(self, body, color)
	# 花纹：一圈浅色波点（会跟着转）
	for i in 5:
		var a := TAU * float(i) / 5.0
		draw_circle(Vector2(cos(a), sin(a)) * r * 0.55, r * 0.13, Palette.with_alpha(Color("ffd6c8"), 0.85), true, -1.0, true)
	# 叶柄（跟着转，滚起来看得出在滚）
	var stem := Vector2(r * 0.1, -r)
	draw_line(stem, stem + Vector2(3, -7), Palette.OUTLINE, 4.0, true)
	draw_line(stem, stem + Vector2(3, -7), Palette.BARK, 2.0, true)
	DrawUtil.stroked_shape(self, FrogArt._leaf(stem + Vector2(9, -6), Vector2(7, 3.5), -0.3), Palette.LEAF, Palette.OUTLINE, 1.6)
	# 明暗与高光固定在世界方向（反向转回去）
	draw_set_transform(Vector2.ZERO, inv, Vector2.ONE)
	var shade := Geometry2D.clip_polygons(body, FrogArt._shift(body, Vector2(-r * 0.25, -r * 0.3)))
	for s: PackedVector2Array in shade:
		DrawUtil.poly(self, s, Palette.with_alpha(Palette.BALL_DARK, 0.6))
	DrawUtil.poly(self, DrawUtil.ellipse_points(Vector2(-r * 0.36, -r * 0.4), Vector2(r * 0.24, r * 0.16), 18), Palette.with_alpha(Color.WHITE, 0.75))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	rotation = state.transform.get_rotation()
