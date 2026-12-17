class_name MovingPlatform
extends AnimatableBody2D
## 会动的木板平台。站在上面的蛙会被带着走（AnimatableBody2D + sync_to_physics）。
##   mode = "loop"  一直来回
##          "start" 开关按下以后才开始来回（之后一直动）
##          "hold"  开关按着时往终点走，松开就回起点
##          "latch" 开关按下一次就开到终点停住
## 像素风：木色板子；被开关控制的板子两头有一道和开关同色的条，一眼看出谁控制谁。

@export var size := Vector2(120, 20)
var travel := Vector2.ZERO       # 从起点到终点的位移（世界单位）
var period := 3.0                # 单程秒数
var mode := "loop"
var key_color := Color(0, 0, 0, 0)

var _home := Vector2.ZERO
var _t := 0.0
var _dir := 1.0
var _armed := false
var _switches: Array[PressureSwitch] = []


func _ready() -> void:
	collision_layer = Layers.PLATFORMS
	collision_mask = 0
	sync_to_physics = true
	set_meta("sticky", true)
	var s := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	s.shape = r
	add_child(s)


## 生成器调用：起点（世界坐标）。显式传进来，不回读 global_position
## （sync_to_physics 的刚体刚设完位置时回读不可靠，实测会读到 (0, 0)）
func begin(home: Vector2) -> void:
	_home = home
	global_position = home


func watch(list: Array) -> void:
	for s: Variant in list:
		var sw := s as PressureSwitch
		if sw:
			_switches.append(sw)
			key_color = sw.color
	queue_redraw()


func _any_pressed() -> bool:
	for s in _switches:
		if s.pressed:
			return true
	return false


func _physics_process(delta: float) -> void:
	var step := delta / maxf(0.2, period)
	match mode:
		"loop":
			_ping_pong(step)
		"start":
			if _any_pressed():
				_armed = true
			if _armed:
				_ping_pong(step)
		"hold":
			_t = move_toward(_t, 1.0 if _any_pressed() else 0.0, step)
		"latch":
			if _any_pressed():
				_armed = true
			if _armed:
				_t = move_toward(_t, 1.0, step)
	global_position = _home + travel * smoothstep(0.0, 1.0, _t)


func _ping_pong(step: float) -> void:
	_t += step * _dir
	if _t >= 1.0:
		_t = 1.0
		_dir = -1.0
	elif _t <= 0.0:
		_t = 0.0
		_dir = 1.0


func _draw() -> void:
	var r := Rect2(-size * 0.5, size)
	Px.rrect(self, r, Palette.PLATFORM_DARK, 1)
	Px.rrect(self, Rect2(r.position, Vector2(r.size.x, r.size.y - Px.U * 2.0)), Palette.PLATFORM, 1)
	# 木纹
	var x := r.position.x + 18.0
	while x < r.end.x - 10.0:
		Px.rect(self, Rect2(Vector2(x, r.position.y + Px.U * 2.0), Vector2(Px.U, maxf(Px.U, r.size.y - Px.U * 6.0))), Palette.PLATFORM_DARK)
		x += 36.0
	if key_color.a > 0.0:
		Px.rect(self, Rect2(r.position + Vector2(Px.U * 2.0, Px.U * 2.0), Vector2(Px.U * 4.0, r.size.y - Px.U * 5.0)), key_color)
		Px.rect(self, Rect2(Vector2(r.end.x - Px.U * 6.0, r.position.y + Px.U * 2.0), Vector2(Px.U * 4.0, r.size.y - Px.U * 5.0)), key_color)
