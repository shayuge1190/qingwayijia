class_name Checkpoint
extends Area2D
## 集合点：小旗子。任意一只蛙碰到就升旗，全家的复活点挪到这里（掉进刺里 / 掉出关卡回到这儿）。
## 原点 = 旗杆脚（贴地点）。

var active := false
var _wave := 0.0


func _ready() -> void:
	collision_layer = Layers.TRIGGERS
	collision_mask = Layers.FROGS
	var s := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(60, 140)
	s.shape = r
	s.position = Vector2(0, -70)
	add_child(s)
	body_entered.connect(_on_body)
	set_process(true)


func _on_body(b: Node) -> void:
	if active or not (b is Frog) or not (b as Frog).active:
		return
	active = true
	var i := 0
	for f: Node in get_tree().get_nodes_in_group("frogs"):
		if f is Frog:
			(f as Frog).set_meta("respawn", global_position + Vector2(-90.0 + i * 60.0, -Frog.RADIUS_Y - 2.0))
			i += 1
	Sfx.play("good", 1.25)
	queue_redraw()


func _process(delta: float) -> void:
	if active and _wave < 1.0:
		_wave = minf(1.0, _wave + delta * 2.5)
		queue_redraw()


func _draw() -> void:
	var pole := Rect2(Vector2(-2, -120), Vector2(4, 120))
	Px.rect(self, pole, Palette.INK_SOFT)
	Px.rect(self, Rect2(Vector2(-6, -4), Vector2(12, 4)), Palette.INK_SOFT)
	# 旗：没升起时是灰色、挂在杆子下半截；升起后是黄色、到杆顶
	var y := lerpf(-56.0, -116.0, _wave)
	var col := Palette.UI_ACCENT if active else Color("c9c4cf")
	for r in 7:
		var w := 26.0 - absf(r - 3.0) * 6.0
		Px.rect(self, Rect2(Vector2(2, y + r * 4.0), Vector2(w, 4)), col)
