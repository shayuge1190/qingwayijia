@tool
class_name Door
extends StaticBody2D
## 机关门：所看守的开关全部按下 → 门板沉进地里（碰撞随之关闭）。
## 像素风：一块和开关同色的门板 + 1 像素深色描边 + 中间一把小锁；打开后锁变成对勾。

@export var size := Vector2(44, 150)
@export var color := Palette.KEY_RED
@export var color_dark := Palette.KEY_RED_DARK

var switches: Array[PressureSwitch] = []
var _open := false
var _slide := 0.0
var _shape: CollisionShape2D


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta("sticky", false)
	if _shape == null:
		_shape = CollisionShape2D.new()
		add_child(_shape)
	var rect := RectangleShape2D.new()
	rect.size = size
	_shape.shape = rect
	set_physics_process(not Engine.is_editor_hint())


func watch(list: Array) -> void:
	for s in list:
		var sw := s as PressureSwitch
		if sw:
			switches.append(sw)
			sw.changed.connect(func(_p: bool) -> void: _evaluate())
	_evaluate()


func _evaluate() -> void:
	var all := not switches.is_empty()
	for s in switches:
		if not s.pressed:
			all = false
			break
	_open = all


func _physics_process(delta: float) -> void:
	var target := 1.0 if _open else 0.0
	var before := _slide
	_slide = move_toward(_slide, target, delta * 1.8)
	_shape.position.y = size.y * _slide
	_shape.disabled = _slide > 0.9
	if not is_equal_approx(before, _slide):
		queue_redraw()


func _draw() -> void:
	var half := size * 0.5
	var ground := half.y
	var top := -half.y + size.y * _slide
	if top >= ground - Px.U:
		return
	var panel := Rect2(Vector2(-half.x, top), Vector2(size.x, ground - top))
	Px.rrect(self, panel, color_dark, 1)
	Px.rect(self, Px.srect(panel).grow(-Px.U), color)
	# 门板上的竖缝
	for i in range(1, 3):
		var x := -half.x + size.x * float(i) / 3.0
		Px.rect(self, Rect2(Vector2(x, top + Px.U * 2.0), Vector2(Px.U, maxf(0.0, ground - top - Px.U * 4.0))), Palette.with_alpha(color_dark, 0.35))
	# 小锁（5x6 像素）
	var lc := Px.snap(Vector2(-5.0, top + minf(size.y * 0.5, ground - top - 16.0) - 6.0))
	if lc.y + 12.0 < ground:
		var lock := [".XXX.", "X...X", "XXXXX", "XX.XX", "XX.XX", "XXXXX"] if not _open else [".....", "....X", "...X.", "X.X..", ".X...", "....."]
		for r in lock.size():
			var row: String = lock[r]
			for c in row.length():
				if row[c] == "X":
					Px.dot(self, lc + Vector2(c, r) * Px.U, Palette.WHITE if _open else color_dark)
