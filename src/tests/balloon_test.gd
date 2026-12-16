extends Node2D
## headless 气球物理测试：验证紫蛙气球是“慢慢飘、按住就一直飘、松手轻轻落、没冷却、超载飘不动”。
##  A：0 乘客，按住 3.5s 再松手 → 能飘起来、速度有上限、全程不中断、松手后落回
##  B：2 乘客，一直按 → 飘不动
##  C：按→松→再按 → 第二次还能立刻飘（没有冷却）

const FrogScript := preload("res://src/frog/frog.gd")
const GY := 560.0

var a: Frog
var b: Frog
var c: Frog
var a_spawn := 0.0
var b_spawn := 0.0
var a_peak := 0.0
var a_up_max := 0.0
var a_rise_at_hold_end := 0.0
var b_peak := 0.0
var c_up2 := 0.0
var _t := 0.0
var _done := false


func _ready() -> void:
	var ground := Block.new()
	ground.size = Vector2(4000, 200)
	add_child(ground)
	ground.global_position = Vector2(0, GY + 100)

	a = _spawn(Vector2(-300, GY - Frog.RADIUS_Y))
	b = _spawn(Vector2(200, GY - Frog.RADIUS_Y))
	c = _spawn(Vector2(600, GY - Frog.RADIUS_Y))
	a_spawn = a.global_position.y
	b_spawn = b.global_position.y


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

	# A：按住到 3.5s 再松手
	var a_hold := _t < 3.5
	a.set_meta("riders", [])
	a.input.apply(Vector2.ZERO, false, a_hold)
	a.tick(delta)
	a_peak = maxf(a_peak, a_spawn - a.global_position.y)
	a_up_max = maxf(a_up_max, -a.velocity.y)
	if _t >= 3.3 and _t < 3.5:
		a_rise_at_hold_end = a_spawn - a.global_position.y

	# B：2 乘客一直按
	b.set_meta("riders", [b, b])
	b.input.apply(Vector2.ZERO, false, true)
	b.tick(delta)
	b_peak = maxf(b_peak, b_spawn - b.global_position.y)

	# C：按 1.0s → 松 0.4s → 再按（第二次应还能飘）
	var c_hold := _t < 1.0 or _t >= 1.4
	c.set_meta("riders", [])
	c.input.apply(Vector2.ZERO, false, c_hold)
	c.tick(delta)
	if _t >= 1.4:
		c_up2 = maxf(c_up2, -c.velocity.y)

	if _t < 5.5:
		return
	_done = true
	_report()


func _report() -> void:
	var a_now := a_spawn - a.global_position.y
	var passes := 0
	passes += _check("A 能飘起来（上升过 ≥100px）", a_peak >= 100.0)
	passes += _check("A 慢慢飘（上升速度 ≤300，不是火箭）", a_up_max <= 300.0)
	passes += _check("A 按住全程不中断（3.5s 时仍在高处 >120px）", a_rise_at_hold_end > 120.0)
	passes += _check("A 松手后轻轻落回（已明显低于峰值）", a_now < a_peak - 80.0)
	passes += _check("B 超载飘不起来（几乎没上升）", b_peak < 40.0)
	passes += _check("C 没有冷却（松手后再按还能飘起来）", c_up2 > 40.0)
	print("[BALLOON] a_peak=%.0f a_up=%.0f a_hold_end=%.0f a_now=%.0f b_peak=%.0f c_up2=%.0f"
		% [a_peak, a_up_max, a_rise_at_hold_end, a_now, b_peak, c_up2])
	print("[BALLOON] 通过 %d/6" % passes)
	get_tree().quit(0 if passes == 6 else 1)


func _check(name: String, cond: bool) -> int:
	print("[BALLOON] %s : %s" % [name, "PASS" if cond else "FAIL"])
	return 1 if cond else 0
