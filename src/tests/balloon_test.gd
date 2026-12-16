extends Node2D
## headless 气球物理测试（--quit-after）：验证紫蛙气球是“慢慢飘、会用完”，不是无限飞。
##  A 蛙：0 乘客、一直按住 → 会飘起来，但上升速度有上限、且气用完后自己落回（有限）
##  B 蛙：2 乘客、一直按住 → 浮力抵不过重量，飘不起来

const FrogScript := preload("res://src/frog/frog.gd")
const GY := 560.0

var a: Frog
var b: Frog
var a_spawn_y := 0.0
var b_spawn_y := 0.0
var a_peak_rise := 0.0
var a_max_up := 0.0
var b_max_rise := 0.0
var _t := 0.0
var _done := false


func _ready() -> void:
	var ground := Block.new()
	ground.size = Vector2(3000, 200)
	add_child(ground)
	ground.global_position = Vector2(0, GY + 100)

	a = _spawn(Vector2(-200, GY - Frog.RADIUS_Y))
	b = _spawn(Vector2(200, GY - Frog.RADIUS_Y))
	a_spawn_y = a.global_position.y
	b_spawn_y = b.global_position.y


func _spawn(pos: Vector2) -> Frog:
	var f: Frog = FrogScript.new()
	var shape := CollisionShape2D.new()
	shape.name = "Shape"
	f.add_child(shape)
	add_child(f)
	f.global_position = pos
	f.set_meta("respawn", pos)
	f.configure(Frog.Kind.PURPLE, BalloonAbility.new())
	f.set_physics_process(false)
	return f


func _physics_process(delta: float) -> void:
	_t += delta
	if _done:
		return

	# A：0 乘客，一直按能力
	a.set_meta("riders", [])
	a.input.apply(Vector2.ZERO, false, true)
	a.tick(delta)
	a_peak_rise = maxf(a_peak_rise, a_spawn_y - a.global_position.y)
	a_max_up = maxf(a_max_up, -a.velocity.y)

	# B：2 乘客（只看 size），一直按能力
	b.set_meta("riders", [b, b])
	b.input.apply(Vector2.ZERO, false, true)
	b.tick(delta)
	b_max_rise = maxf(b_max_rise, b_spawn_y - b.global_position.y)

	if _t < 5.5:
		return
	_done = true
	_report()


func _report() -> void:
	var gas_a := (a.ability as BalloonAbility).gas
	var passes := 0
	passes += _check("A 能飘起来（上升过 ≥100px）", a_peak_rise >= 100.0)
	passes += _check("A 上升速度有上限（≤260，慢慢飘不是火箭）", a_max_up <= 260.0)
	passes += _check("A 是有限的（气耗尽 <20%% 且已落回接近起点）",
		gas_a < 0.2 and (a_spawn_y - a.global_position.y) < 60.0)
	passes += _check("B 超载飘不起来（几乎没上升）", b_max_rise < 40.0)
	print("[BALLOON] peak_rise=%.0f max_up=%.0f gasA=%.2f b_rise=%.0f" % [a_peak_rise, a_max_up, gas_a, b_max_rise])
	print("[BALLOON] 通过 %d/4" % passes)
	get_tree().quit(0 if passes == 4 else 1)


func _check(name: String, cond: bool) -> int:
	print("[BALLOON] %s : %s" % [name, "PASS" if cond else "FAIL"])
	return 1 if cond else 0
