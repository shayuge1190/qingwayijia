extends Node2D
## headless 行为测试（--behavior）：验证冒烟测试没覆盖到的“机关接线”：
##   1) 碰到蛋会触发过关回调
##   2) 青蛙压上开关 → 开关按下 → 门打开
## 若干帧后打印 PASS/FAIL 并退出。

const FrogScript := preload("res://src/frog/frog.gd")

var _egg_hit := false
var _switch: PressureSwitch
var _door: Door
var _t := 0.0
var _done := false


func _ready() -> void:
	# 地面
	var ground := Block.new()
	ground.size = Vector2(2000, 200)
	add_child(ground)
	ground.global_position = Vector2(900, 700)

	# 测试 1：蛋
	var egg := Egg.new()
	add_child(egg)
	egg.global_position = Vector2(300, 560)
	egg.reached.connect(func(_f: Frog) -> void: _egg_hit = true)
	_spawn_frog(Frog.Kind.GREEN, Vector2(300, 560))   # 直接压在蛋上

	# 测试 2：开关 + 门
	_switch = PressureSwitch.new()
	_switch.required = 1
	_switch.latching = true
	add_child(_switch)
	_switch.global_position = Vector2(900, 560)
	_door = Door.new()
	_door.size = Vector2(44, 160)
	add_child(_door)
	_door.global_position = Vector2(1050, 480)
	_door.watch([_switch])
	_spawn_frog(Frog.Kind.PINK, Vector2(900, 538))    # 直接压在开关上


func _spawn_frog(kind: int, pos: Vector2) -> void:
	var f: Frog = FrogScript.new()
	var shape := CollisionShape2D.new()
	shape.name = "Shape"
	f.add_child(shape)
	add_child(f)
	f.global_position = pos
	f.set_meta("respawn", pos)
	f.configure(kind, Ability.new())
	f.set_physics_process(false)   # 行为测试里不需要移动，静止压住即可


func _physics_process(delta: float) -> void:
	_t += delta
	if _t < 1.2 or _done:
		return
	_done = true
	var ok := 0
	var total := 3
	_check("碰蛋触发过关", _egg_hit, ok)
	ok += 1 if _egg_hit else 0
	_check("青蛙压上开关 → 按下", _switch.pressed, ok)
	ok += 1 if _switch.pressed else 0
	var door_opening := _door._slide > 0.05
	_check("开关按下 → 门打开", door_opening, ok)
	ok += 1 if door_opening else 0
	print("[BEHAVIOR] 通过 %d/%d" % [_count_pass(), total])
	get_tree().quit(0 if _count_pass() == total else 1)


var _passes := 0
func _check(name: String, cond: bool, _ok: int) -> void:
	print("[BEHAVIOR] %s : %s" % [name, "PASS" if cond else "FAIL"])
	if cond:
		_passes += 1


func _count_pass() -> int:
	return _passes
