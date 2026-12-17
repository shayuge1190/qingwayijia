@tool
class_name Hazard
extends Area2D
## 尖刺：碰到的蛙回到复活点（respawn_point 有值时用它，否则回出生点）。
## 像素风：一排 6 像素宽的尖刺，刺尖颜色更亮。原点 = 区域中心，刺长在区域底边上。

@export var size := Vector2(120, 26)
@export var respawn_point := Vector2.ZERO


func _ready() -> void:
	collision_layer = Layers.TRIGGERS
	collision_mask = Layers.FROGS | Layers.PROPS
	var s := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	s.shape = r
	add_child(s)
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body)


func _on_body(b: Node) -> void:
	if b is Ball:
		(b as Ball).reset()
		return
	var f := b as Frog
	if f == null or not f.active or f.frozen:
		return
	var target: Vector2 = respawn_point if respawn_point != Vector2.ZERO else f.get_meta("respawn", f.global_position)
	f.global_position = target
	f.velocity = Vector2.ZERO
	f.toss_time = 0.0
	Dust.spawn(f.get_parent(), target + Vector2(0, Frog.RADIUS_Y), 1.0)
	Sfx.play("miss", 0.9)


func _draw() -> void:
	var u := Px.U
	var bottom := Px.snap(Vector2(0, size.y * 0.5)).y
	var left := Px.snap(Vector2(-size.x * 0.5, 0)).x
	var spike_w := 6.0 * u
	var n := int(size.x / spike_w)
	# 每根刺从上到下 5 行：宽 2,2,4,4,6 像素
	var rows := [[2.0, 2.0], [2.0, 2.0], [1.0, 4.0], [1.0, 4.0], [0.0, 6.0]]
	for i in n:
		var x0 := left + i * spike_w
		for r in rows.size():
			var off: float = rows[r][0]
			var wid: float = rows[r][1]
			var c := Palette.THORN_TIP if r == 0 else Palette.THORN
			Px.rect(self, Rect2(Vector2(x0 + off * u, bottom - (rows.size() + 1 - r) * u), Vector2(wid * u, u)), c)
	Px.rect(self, Rect2(Vector2(left, bottom - u), Vector2(n * spike_w, u)), Palette.THORN)
