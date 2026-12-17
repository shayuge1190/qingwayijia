extends Node2D
## headless 气球物理测试：紫蛙气球要“慢慢飘、飘不高、一口气有限、落地马上能再飘、超载飘不动”。
##  A：0 乘客，一直按住 9 秒 → 飘起来、上升慢、高度有上限、3.5 秒时还在天上、气用完以后自己落回地面
##  B：2 乘客，一直按 → 飘不动
##  C：按 1 秒 → 松手落地 → 再按 → 马上又能飘（没有冷却）
##  D：按住并往右吹 → 横着飘出一段距离

const FrogScript := preload("res://src/frog/frog.gd")
const GY := 560.0

var a: Frog
var b: Frog
var c: Frog
var d: Frog
var a_spawn := 0.0
var b_spawn := 0.0
var c_spawn := 0.0
var d_spawn_x := 0.0
var a_peak := 0.0
var a_up_max := 0.0
var a_at_35 := 0.0
var b_peak := 0.0
var c_rise2 := 0.0
var c_landed_between := false
var d_dx := 0.0
var _t := 0.0
var _done := false


func _ready() -> void:
	var ground := Block.new()
	ground.size = Vector2(8000, 200)
	add_child(ground)
	ground.global_position = Vector2(0, GY + 100)
	a = _spawn(Vector2(-1500, GY - Frog.RADIUS_Y))
	b = _spawn(Vector2(-500, GY - Frog.RADIUS_Y))
	c = _spawn(Vector2(500, GY - Frog.RADIUS_Y))
	d = _spawn(Vector2(1500, GY - Frog.RADIUS_Y))
	a_spawn = a.global_position.y
	b_spawn = b.global_position.y
	c_spawn = c.global_position.y
	d_spawn_x = d.global_position.x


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
	_run(a, [], Vector2.ZERO, true, delta)
	a_peak = maxf(a_peak, a_spawn - a.global_position.y)
	a_up_max = maxf(a_up_max, -a.velocity.y)
	if absf(_t - 3.5) < delta * 0.5:
		a_at_35 = a_spawn - a.global_position.y

	_run(b, [b, b], Vector2.ZERO, true, delta)
	b_peak = maxf(b_peak, b_spawn - b.global_position.y)

	var c_hold := _t < 1.0 or _t >= 5.0
	_run(c, [], Vector2.ZERO, c_hold, delta)
	if _t > 4.0 and _t < 5.0 and c.on_floor_cached:
		c_landed_between = true
	if _t >= 5.0:
		c_rise2 = maxf(c_rise2, c_spawn - c.global_position.y)

	_run(d, [], Vector2(1, 0), true, delta)
	if not d.on_floor_cached:
		d_dx = d.global_position.x - d_spawn_x

	if _t < 9.0:
		return
	_done = true
	_report()


func _run(f: Frog, riders: Array, move: Vector2, hold: bool, delta: float) -> void:
	f.set_meta("riders", riders)
	f.input.apply(move, false, hold)
	f.tick(delta)


func _report() -> void:
	var a_now := a_spawn - a.global_position.y
	var cap := BalloonAbility.H_CAP
	var passes := 0
	passes += _check("A 能飘起来（最高 ≥ 250）", a_peak >= 250.0)
	passes += _check("A 慢慢飘（上升速度 ≤ 300）", a_up_max <= 300.0)
	passes += _check("A 飘不高（最高不超过起飞点 + %d）" % int(cap + 20.0), a_peak <= cap + 20.0)
	passes += _check("A 3.5 秒时还在天上（> 200）", a_at_35 > 200.0)
	passes += _check("A 不能无限飘（一直按着，9 秒时已经落回地面）", a_now < 8.0 and a.on_floor_cached)
	passes += _check("B 站 2 只飘不动（上升 < 40）", b_peak < 40.0)
	passes += _check("C 没冷却（落地后再按，马上又飘起来 > 60）", c_landed_between and c_rise2 > 60.0)
	passes += _check("D 能横着飘出一段距离（≥ 300）", d_dx >= 300.0)
	print("[BALLOON] a_peak=%.0f a_up=%.0f a_35=%.0f a_now=%.0f b=%.0f c2=%.0f d_dx=%.0f"
		% [a_peak, a_up_max, a_at_35, a_now, b_peak, c_rise2, d_dx])
	print("[BALLOON] 通过 %d/8" % passes)
	get_tree().quit(0 if passes == 8 else 1)


func _check(name: String, cond: bool) -> int:
	print("[BALLOON] %s : %s" % [name, "PASS" if cond else "FAIL"])
	return 1 if cond else 0
