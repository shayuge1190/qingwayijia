extends Node2D
## headless 机制测试：拔河 + 舌头。
##  1. 拔河（绿爸赢）：两只蛙一直在按「跳」，比赛过程中谁都不许挪动；结束后粉妈被扯到绿爸身边
##  2. 拔河（粉妈赢）：结束后绿爸被扯到粉妈身边
##  3. 舌头粘墙：绿爸被直线拉到墙边（不穿墙）
##  4. 光滑石头：粘不住，绿爸不动

const FrogScript := preload("res://src/frog/frog.gd")
const GY := 560.0
const BEAT_FRAMES := 30          # TugContest.BEAT = 0.5 秒 = 30 帧

var green: Frog
var pink: Frog
var _scene := 0
var _f := 0
var _tug_start := -1
var _max_move := 0.0
var _pin_g := Vector2.ZERO
var _pin_p := Vector2.ZERO
var _start_x := 0.0
var _passes := 0
var _total := 0
var _done := false


func _ready() -> void:
	var ground := Block.new()
	ground.size = Vector2(12000, 200)
	add_child(ground)
	ground.global_position = Vector2(4000, GY + 100)
	_wall(Vector2(2300, GY - 120), Vector2(40, 120), true)
	_wall(Vector2(3300, GY - 120), Vector2(40, 120), false)
	green = _spawn(Frog.Kind.GREEN, TongueAbility.new())
	pink = _spawn(Frog.Kind.PINK, ChargeJumpAbility.new())
	_setup(0)


func _wall(top_left: Vector2, size: Vector2, sticky: bool) -> void:
	var b := Block.new()
	b.size = size
	b.sticky = sticky
	add_child(b)
	b.global_position = top_left + size * 0.5


func _spawn(kind: int, ab: Ability) -> Frog:
	var f: Frog = FrogScript.new()
	var shape := CollisionShape2D.new()
	shape.name = "Shape"
	f.add_child(shape)
	add_child(f)
	f.configure(kind, ab)
	f.set_physics_process(false)
	return f


func _place(f: Frog, x: float) -> void:
	f.global_position = Vector2(x, GY - Frog.RADIUS_Y - 1.0)
	f.velocity = Vector2.ZERO
	f.facing = 1.0


func _setup(s: int) -> void:
	_scene = s
	_f = 0
	_tug_start = -1
	_max_move = 0.0
	var tg := green.ability as TongueAbility
	tg._reset()
	tg._cooldown = 0.0
	match s:
		0, 1:
			_place(green, 1000.0 * s)
			_place(pink, 1000.0 * s + 150.0)
		2:
			_place(green, 2000.0)
			_place(pink, 2600.0)
		3:
			_place(green, 3000.0)
			_place(pink, 3600.0)
	_start_x = green.global_position.x


func _physics_process(delta: float) -> void:
	if _done:
		return
	_f += 1
	var tg := green.ability as TongueAbility
	var g_jump := false
	var p_jump := false
	var g_ability := false
	match _scene:
		0, 1:
			g_ability = _f < 6
			if tg.tug and _tug_start < 0:
				_tug_start = _f
				_pin_g = green.global_position
				_pin_p = pink.global_position
			if _tug_start >= 0 and tg.tug and tg.tug.phase == TugContest.Phase.PLAY:
				var k := _f - _tug_start
				var on_beat := k > 0 and k % BEAT_FRAMES == 0
				var off_beat := k > 0 and k % BEAT_FRAMES == BEAT_FRAMES / 2
				# 场景 0：绿爸踩拍、粉妈乱按；场景 1 反过来
				g_jump = on_beat if _scene == 0 else off_beat
				p_jump = off_beat if _scene == 0 else on_beat
				_max_move = maxf(_max_move, green.global_position.distance_to(_pin_g))
				_max_move = maxf(_max_move, pink.global_position.distance_to(_pin_p))
		2, 3:
			g_ability = _f < 40
	green.input.apply(Vector2(1, 0) if _f < 40 else Vector2.ZERO, g_jump, g_ability)
	pink.input.apply(Vector2.ZERO, p_jump, false)
	for f: Frog in [green, pink]:
		f.set_meta("riders", [])
		f.tick(delta)

	match _scene:
		0, 1:
			if _tug_start >= 0 and tg.tug == null and not green.frozen and _f > _tug_start + 20:
				_finish_tug()
			elif _f > 600:
				_check("拔河场景 %d 没有开始或没有结束" % _scene, false)
				_next()
		2:
			if _f == 100:
				var gx := green.global_position.x
				_check("舌头粘墙：绿爸被拉过去（移动 %.0f ≥ 200）" % (gx - _start_x), gx - _start_x >= 200.0)
				_check("舌头粘墙：停在墙边、没穿墙（x=%.0f，墙左边 2300）" % gx, gx < 2300.0 and gx > 2300.0 - 90.0)
				_next()
		3:
			if _f == 100:
				var dx := absf(green.global_position.x - _start_x)
				_check("光滑石头：粘不住，绿爸不动（移动 %.0f < 10）" % dx, dx < 10.0)
				_next()


func _finish_tug() -> void:
	var winner := green if _scene == 0 else pink
	var loser := pink if _scene == 0 else green
	_check("拔河 %d：比赛中两只蛙都钉在原地（最大移动 %.2f）" % [_scene, _max_move], _max_move < 0.5)
	var gap := absf(loser.global_position.x - winner.global_position.x)
	_check("拔河 %d：输家被扯到赢家身边（间距 %.0f）" % [_scene, gap], gap <= TugContest.SPACING + 4.0)
	_check("拔河 %d：结束后两只都能动了" % _scene, not green.frozen and not pink.frozen and not green.external_lock and not pink.external_lock)
	_next()


func _next() -> void:
	if _scene >= 3:
		_done = true
		print("[MECH] 通过 %d/%d" % [_passes, _total])
		get_tree().quit(0 if _passes == _total else 1)
		return
	_setup(_scene + 1)


func _check(name: String, cond: bool) -> void:
	_total += 1
	if cond:
		_passes += 1
	print("[MECH] %s : %s" % [name, "PASS" if cond else "FAIL"])
