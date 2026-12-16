@tool
class_name Hazard
extends Area2D
## 荆棘丛：碰到的蛙回到复活点（respawn_point 有值时用它，否则回出生点）。
## 外观：暗绿藤蔓底 + 一排弯弯的紫红尖刺 + 几片小叶子。原点 = 区域中心。

@export var size := Vector2(120, 26)
@export var respawn_point := Vector2.ZERO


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
	if f == null or not f.active:
		return
	var target: Vector2 = respawn_point if respawn_point != Vector2.ZERO else f.get_meta("respawn", f.global_position)
	f.global_position = target
	f.velocity = Vector2.ZERO
	f.toss_time = 0.0
	Dust.spawn(f.get_parent(), target + Vector2(0, Frog.RADIUS_Y), 1.0)
	Sfx.play("miss", 0.9)


func _draw() -> void:
	var rect := Rect2(-size * 0.5, size)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(size.x * 3.0 + size.y)
	var top := rect.position.y + 6.0
	# 尖刺（先画，藤蔓盖住刺根）
	var n := maxi(3, int(rect.size.x / 22.0))
	for i in n:
		var x := lerpf(rect.position.x + 12.0, rect.end.x - 12.0, float(i) / float(n - 1))
		var h := rng.randf_range(20.0, 30.0)
		var lean := rng.randf_range(-6.0, 6.0)
		var spike := PackedVector2Array([
			Vector2(x - 8, top + 10), Vector2(x - 3 + lean * 0.4, top - h * 0.5),
			Vector2(x + lean, top - h), Vector2(x + 2 + lean * 0.5, top - h * 0.45), Vector2(x + 8, top + 10)])
		DrawUtil.outline_fill(self, spike, 2.4)
		DrawUtil.fill_bands(self, spike, [[top - h, Color("e07aa0")], [top - h * 0.3, Palette.THORN], [top + 10.0, Palette.THORN_DARK]])
		draw_line(Vector2(x - 2 + lean * 0.3, top - h * 0.45), Vector2(x + lean * 0.8, top - h * 0.85), Palette.with_alpha(Color.WHITE, 0.4), 1.4, true)
	# 藤蔓底座
	var bumps: Array = []
	var x2 := rect.position.x
	while x2 <= rect.end.x:
		bumps.append([x2, rng.randf_range(10.0, 15.0)])
		x2 += rng.randf_range(14.0, 22.0)
	var vine := DrawUtil.puff_points(Vector2(0, rect.end.y), bumps, 4.0)
	var clipped := Geometry2D.intersect_polygons(vine, PackedVector2Array([
		Vector2(rect.position.x - 4, rect.position.y - 40), Vector2(rect.end.x + 4, rect.position.y - 40),
		Vector2(rect.end.x + 4, rect.end.y), Vector2(rect.position.x - 4, rect.end.y)]))
	for v: PackedVector2Array in clipped:
		DrawUtil.outline_fill(self, v, 2.6)
		DrawUtil.fill_bands(self, v, [[top, Palette.BRAMBLE.lightened(0.15)], [rect.end.y, Palette.BRAMBLE.darkened(0.3)]])
	for i in int(rect.size.x / 40.0):
		var lp := Vector2(rng.randf_range(rect.position.x + 10, rect.end.x - 10), top + rng.randf_range(2.0, 10.0))
		DrawUtil.stroked_shape(self, FrogArt._leaf(lp, Vector2(6, 3), rng.randf_range(-0.6, 0.6)), Palette.LEAF, Palette.OUTLINE, 1.4)
