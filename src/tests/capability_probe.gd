extends Node2D
## 能力测量（headless）：量出每只蛙实际能跳多高、多远，给关卡设计留余量用。
## 结果打印成一张表（世界单位；关卡里 1 格 = 40）。
##   godot --headless --path . res://scenes/tests/capability_probe.tscn

const FrogScript := preload("res://src/frog/frog.gd")
const GY := 600.0

var frogs: Array[Frog] = []
var manager: FrogManager
var _case := -1
var _f := 0
var _rec := {}
var _results: Array[String] = []

const CASES := ["jump", "stack_jump", "stack2_jump", "bounce_full", "bounce_min", "pink_long", "balloon", "balloon_rider",
	"zip_max", "spit_up", "spit_diag", "spit_ball"]


func _ready() -> void:
	var ground := Block.new()
	ground.size = Vector2(20000, 400)
	add_child(ground)
	ground.global_position = Vector2(8000, GY + 200)
	# 舌头测量用的墙（能粘），很远
	var wall := Block.new()
	wall.size = Vector2(40, 2000)
	add_child(wall)
	wall.global_position = Vector2(14000, GY - 1000)
	var kinds := [Frog.Kind.GREEN, Frog.Kind.PINK, Frog.Kind.BLUE, Frog.Kind.PURPLE]
	var abilities := [TongueAbility.new(), ChargeJumpAbility.new(), SwallowAbility.new(), BalloonAbility.new()]
	for i in 4:
		var f: Frog = FrogScript.new()
		var shape := CollisionShape2D.new()
		shape.name = "Shape"
		f.add_child(shape)
		add_child(f)
		f.configure(kinds[i], abilities[i])
		frogs.append(f)
	manager = FrogManager.new()
	add_child(manager)
	manager.setup(frogs, null)
	manager.max_spread = 100000.0
	_next()


func _place(i: int, x: float, y_feet := GY) -> void:
	var f := frogs[i]
	f.global_position = Vector2(x, y_feet - Frog.RADIUS_Y - 1.0)
	f.velocity = Vector2.ZERO
	f.facing = 1.0
	f.toss_time = 0.0
	f.squash = Vector2.ONE
	f.puff = 0.0
	f.active = true
	f.visible = true


func _next() -> void:
	_case += 1
	_f = 0
	_rec = {"peak": 0.0, "x0": 0.0, "far": 0.0}
	if _case >= CASES.size():
		print("[PROBE] ───── 能力表（世界单位，1 格 = 40）─────")
		for r in _results:
			print("[PROBE] ", r)
		get_tree().quit(0)
		return
	# 全部归位，离得远远的；上一个测量留下的能力状态清干净
	for i in 4:
		_place(i, 1000.0 + i * 1500.0)
		frogs[i].input.clear()
		frogs[i].control_scale = 1.0
		frogs[i].gravity_scale = 1.0
		frogs[i].external_lock = false
	(frogs[0].ability as TongueAbility)._reset()
	(frogs[0].ability as TongueAbility)._cooldown = 0.0
	(frogs[1].ability as ChargeJumpAbility)._cancel()
	(frogs[2].ability as SwallowAbility).held = null
	var bl := frogs[3].ability as BalloonAbility
	bl.air = 0.0
	bl.gas = 1.0
	bl._flying = false
	bl._need_repress = false
	match CASES[_case]:
		"stack_jump":
			_place(2, 3000.0)
			_place(0, 3000.0, frogs[2].head_point().y - 1.0)
		"bounce_full":
			_place(1, 3000.0)
		"bounce_min":
			_place(1, 3000.0)
			_place(0, 3000.0, frogs[1].head_point().y - 1.0)
		"balloon_rider":
			_place(3, 3000.0)
			_place(0, 3000.0, frogs[3].head_point().y - 1.0)
		"spit_up", "spit_diag":
			_place(2, 3000.0)
			_place(0, 3040.0)
		"spit_ball":
			_place(2, 3000.0)
			var ball := Ball.new()
			add_child(ball)
			ball.global_position = Vector2(3040.0, GY - 21.0)
			_rec["ball"] = ball
		"zip_max":
			_place(0, 14000.0 - 20.0 - 400.0)
		"stack2_jump":
			_place(2, 3000.0)
			_place(1, 3000.0, frogs[2].head_point().y - 1.0)
			_place(0, 3000.0, frogs[2].head_point().y - 52.0)


func _feet(i: int) -> float:
	return GY - (frogs[i].global_position.y + Frog.RADIUS_Y)


func _physics_process(_delta: float) -> void:
	if _case < 0 or _case >= CASES.size():
		return
	_f += 1
	var c: String = CASES[_case]
	match c:
		"jump":
			frogs[0].input.apply(Vector2(1, 0), _f > 30 and _f < 40, false)
			if _f == 30:
				_rec.x0 = frogs[0].global_position.x
			if _f > 30:
				_rec.peak = maxf(_rec.peak, _feet(0))
			if _f > 45 and frogs[0].on_floor_cached and not _rec.has("land"):
				_rec["land"] = frogs[0].global_position.x - float(_rec.x0)
			if _f == 150:
				_done("普通跳：最高 %.0f，跑着跳一次走 %.0f（含起跳前助跑 0 帧）" % [_rec.peak, float(_rec.get("land", 0.0))])
		"stack_jump":
			frogs[2].input.clear()
			frogs[0].input.apply(Vector2.ZERO, _f > 30 and _f < 40, false)
			if _f > 30:
				_rec.peak = maxf(_rec.peak, _feet(0))
			if _f == 20:
				_rec["head"] = GY - frogs[2].head_point().y
			if _f == 150:
				_done("叠一只再跳：下面那只头顶 %.0f；上面那只脚最高 %.0f" % [_rec.head, _rec.peak])
		"stack2_jump":
			frogs[2].input.clear()
			frogs[1].input.clear()
			frogs[0].input.apply(Vector2.ZERO, _f > 40 and _f < 50, false)
			if _f == 35:
				_rec["head"] = GY - frogs[1].head_point().y
			if _f > 40:
				_rec.peak = maxf(_rec.peak, _feet(0))
			if _f == 160:
				_done("叠两只再跳：第二只头顶 %.0f；最上面那只脚最高 %.0f" % [float(_rec.get("head", 0.0)), _rec.peak])
		"bounce_full", "bounce_min":
			# 蓄满：先空蓄 1.1 秒，再让乘客落到头上（落上去那一刻就被弹）；刚够：一开始就站着，0.25 时弹
			var full := c == "bounce_full"
			frogs[1].input.apply(Vector2.ZERO, false, _f < 160)
			if full and _f == 70:
				_place(0, 3000.0, frogs[1].head_point().y - 6.0)
			frogs[0].input.clear()
			if _f > 5:
				_rec.peak = maxf(_rec.peak, _feet(0))
			if _f == 240:
				_done("粉妈蹦床（%s）：站头上的蛙被弹到 %.0f" % ["蓄满" if c == "bounce_full" else "刚够 0.25", _rec.peak])
		"pink_long":
			frogs[1].input.apply(Vector2(1, 0) if _f > 78 else Vector2.ZERO, false, _f < 80)
			if _f == 80:
				_rec.x0 = frogs[1].global_position.x
			if _f > 80:
				_rec.peak = maxf(_rec.peak, _feet(1))
				if frogs[1].on_floor_cached and _f > 95 and not _rec.has("land"):
					_rec["land"] = frogs[1].global_position.x - float(_rec.x0)
			if _f == 300:
				_done("粉妈蓄满远跳：最高 %.0f，落地远 %.0f" % [_rec.peak, float(_rec.get("land", 0.0))])
		"balloon", "balloon_rider":
			frogs[3].input.apply(Vector2(0.6, 0) if _f > 60 else Vector2.ZERO, false, true)
			frogs[0].input.clear()
			if _f == 2:
				_rec.x0 = frogs[3].global_position.x
			_rec.peak = maxf(_rec.peak, _feet(3))
			_rec.far = frogs[3].global_position.x - float(_rec.x0)
			if c == "balloon_rider":
				_rec["rider_ok"] = absf(frogs[0].global_position.x - frogs[3].global_position.x) < 40.0
			if _f == 420:
				_done("紫老二气球%s：最高 %.0f，7 秒里横着飘 %.0f%s" % ["（驮一只）" if c == "balloon_rider" else "", _rec.peak, _rec.far,
					("，乘客还在头上" if _rec.get("rider_ok", false) else "，乘客掉了") if c == "balloon_rider" else ""])
		"zip_max":
			frogs[0].input.apply(Vector2(1, 0) if _f < 50 else Vector2.ZERO, false, _f < 50)
			if _f == 2:
				_rec.x0 = frogs[0].global_position.x
			if _f == 160:
				_done("绿爸舌头蓄满：粘住 %.0f 外的墙，被拉过去 %.0f" % [470.0, frogs[0].global_position.x - float(_rec.x0)])
		"spit_up", "spit_diag":
			var aim := Vector2(0.15, -1) if c == "spit_up" else Vector2(1, -1)
			frogs[2].input.apply(aim if _f > 20 else Vector2.ZERO, false, _f == 5 or _f == 30)
			frogs[0].input.clear()
			if _f == 31:
				_rec.x0 = frogs[0].global_position.x
			if _f > 31:
				_rec.peak = maxf(_rec.peak, _feet(0))
				_rec.far = maxf(_rec.far, frogs[0].global_position.x - float(_rec.x0))
			if _f == 260:
				_done("蓝老大吐蛙（%s）：最高 %.0f，最远 %.0f" % ["朝上" if c == "spit_up" else "斜 45°", _rec.peak, _rec.far])
		"spit_ball":
			var ball: Ball = _rec.ball
			frogs[2].input.apply(Vector2(1, -0.3) if _f > 20 else Vector2.ZERO, false, _f == 5 or _f == 30)
			if _f == 31:
				_rec.x0 = ball.global_position.x
			if _f > 31:
				_rec.peak = maxf(_rec.peak, GY - ball.global_position.y)
				_rec.far = maxf(_rec.far, ball.global_position.x - float(_rec.x0))
			if _f == 200:
				_done("蓝老大吐果子（默认方向）：最高 %.0f，2.8 秒内滚出 %.0f" % [_rec.peak, _rec.far])
				ball.queue_free()


func _done(line: String) -> void:
	_results.append(line)
	_next()
