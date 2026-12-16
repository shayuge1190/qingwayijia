class_name Dust
extends Node2D
## 起跳 / 落地的一小团尘土（代码绘制、自动消失）。纯视觉，不参与物理。

var _t := 0.0
var _life := 0.45
var _power := 1.0
var _puffs: Array[Dictionary] = []


static func spawn(parent: Node, pos: Vector2, power := 1.0) -> void:
	if parent == null:
		return
	var d := Dust.new()
	d._power = power
	d.z_index = 2
	parent.add_child(d)
	d.global_position = pos


func _ready() -> void:
	var n := 3 + int(_power * 3.0)
	for i in n:
		var side := -1.0 if i % 2 == 0 else 1.0
		_puffs.append({
			"v": Vector2(side * randf_range(40.0, 120.0) * _power, -randf_range(10.0, 50.0)),
			"r": randf_range(4.0, 7.5) * (0.7 + 0.3 * _power),
			"p": Vector2(side * randf_range(4.0, 14.0), 0.0),
		})


func _process(delta: float) -> void:
	_t += delta
	if _t >= _life:
		queue_free()
		return
	for p in _puffs:
		p.p += p.v * delta
		p.v *= 0.86
	queue_redraw()


func _draw() -> void:
	var k := _t / _life
	var a := 0.75 * (1.0 - k)
	for p in _puffs:
		var r: float = p.r * (1.0 + k * 0.9)
		draw_circle(p.p + Vector2(0, -r * 0.6), r, Color(1.0, 0.98, 0.92, a), true, -1.0, true)
