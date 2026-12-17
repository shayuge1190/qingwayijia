class_name Dust
extends Node2D
## 起跳 / 落地扬起的一小撮像素尘土（2x2 像素的方块往两边飞，变小消失）。纯视觉。

var _t := 0.0
var _life := 0.35
var _power := 1.0
var _bits: Array[Dictionary] = []


static func spawn(parent: Node, pos: Vector2, power := 1.0) -> void:
	if parent == null:
		return
	var d := Dust.new()
	d._power = power
	d.z_index = 2
	parent.add_child(d)
	d.global_position = pos


func _ready() -> void:
	var n := 2 + int(_power * 2.0)
	for i in n:
		var side := -1.0 if i % 2 == 0 else 1.0
		_bits.append({
			"p": Vector2(side * randf_range(6.0, 16.0), -2.0),
			"v": Vector2(side * randf_range(60.0, 140.0) * _power, -randf_range(20.0, 70.0)),
		})


func _process(delta: float) -> void:
	_t += delta
	if _t >= _life:
		queue_free()
		return
	for b in _bits:
		b.p += b.v * delta
		b.v *= 0.85
	queue_redraw()


func _draw() -> void:
	var k := _t / _life
	var size_px := 2 if k < 0.5 else 1
	for b in _bits:
		Px.dot(self, b.p, Palette.with_alpha(Palette.TERRAIN_DARK, 0.55 * (1.0 - k)), size_px)
