@tool
class_name Door
extends StaticBody2D
## 机关门：所看守的开关全部按下 → 门板沉进地里（碰撞随之关闭）。
## 像素风：一块和开关同色的门板 + 1 像素深色描边 + 中间一把小锁；打开后锁变成对勾。

@export var size := Vector2(44, 150)
@export var color := Palette.KEY_RED
@export var color_dark := Palette.KEY_RED_DARK

var switches: Array[PressureSwitch] = []
var any := false                     # true：任意一个开关按下就开；false：全部按下才开
var linger := 0.0                    # 开关松开后门还多开几秒（门上一根小条倒计时）
var _cond := false
var _linger_t := 0.0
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
	var one := false
	for s in switches:
		if s.pressed:
			one = true
		else:
			all = false
	_cond = one if any else all
	if _cond:
		_open = true
		_linger_t = linger


func _physics_process(delta: float) -> void:
	if not _cond and _open:
		_linger_t -= delta
		if _linger_t <= 0.0:
			_open = false
		queue_redraw()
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
	# 松开后还开着的几秒：门顶上一根和门同色的条，越来越短
	if linger > 0.0 and _open and not _cond:
		var k := clampf(_linger_t / linger, 0.0, 1.0)
		var bw := size.x + Px.U * 8.0
		Px.rect(self, Rect2(Vector2(-bw * 0.5, -half.y - Px.U * 5.0), Vector2(bw, Px.U * 3.0)), Palette.with_alpha(color_dark, 0.5))
		Px.rect(self, Rect2(Vector2(-bw * 0.5, -half.y - Px.U * 5.0), Vector2(bw * k, Px.U * 3.0)), color)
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
