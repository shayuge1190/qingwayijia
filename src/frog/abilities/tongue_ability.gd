class_name TongueAbility
extends Ability
## 绿爸的舌头。
##  长按能力：站定蓄力，用方向键瞄准（8 个方向）；地上一串虚点显示能射多远，按得越久越远。
##  松手：舌头从嘴里射出去，打到什么看什么：
##    - 普通地形（能粘）→ 舌头粘住，绿爸被“嗖”地直线拉过去，撞到就停，再顺势小跳一下（好爬上台子）
##    - 光滑石头 → 粘不住，弹回来
##    - 同伴 → 拔河（TugContest：两只蛙都钉在原地比节拍，输的被扯到赢的身边）
##    - 果子 → 把果子拽过来
##  什么都没打到就收回。舌头只在射出到收回这一小会儿露在外面。

enum State { IDLE, CHARGE, EXTEND, ZIP, PROP, TUG, RETRACT }

const MIN_LEN := 120.0
const MAX_LEN := 420.0
const CHARGE_TIME := 0.6
const EXTEND_SPEED := 2400.0
const RETRACT_SPEED := 2200.0
const ZIP_SPEED := 1000.0
const ZIP_ACCEL := 6000.0
const ZIP_TIMEOUT := 1.0
const ZIP_ARRIVE := 10.0
const POP_VY := -380.0
const PROP_PULL_TIME := 1.0
const COOLDOWN := 0.18

var state := State.IDLE
var charge := 0.0
var tug: TugContest
var _len := 0.0
var _target_len := 0.0
var _dir := Vector2.RIGHT
var _aim := Vector2.RIGHT
var _anchor := Vector2.ZERO        # 粘住的点：地形 = 世界坐标；同伴 / 果子 = 相对它的偏移
var _anchor_node: Node2D
var _timer := 0.0
var _cooldown := 0.0
var _owns_control := false


func _on_setup() -> void:
	z_index = 2


func tick(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if frog.external_lock and state != State.TUG:
		if state != State.IDLE:
			_reset()
		return

	match state:
		State.IDLE:
			if frog.input.ability_pressed and _cooldown <= 0.0:
				state = State.CHARGE
				charge = 0.0
				_aim = Vector2(frog.facing, 0.0)
				_take_control()
		State.CHARGE:
			charge = minf(1.0, charge + delta / CHARGE_TIME)
			# 只在按着方向时改瞄准；松开方向就保持最后瞄的方向（方向键和能力键同一帧松开也不会变成平射）
			if frog.input.move.length() > 0.35:
				_aim = _read_aim()
			if absf(_aim.x) > 0.2:
				frog.facing = signf(_aim.x)
			frog.mouth_open = 0.3
			if not frog.input.ability_held:
				_fire()
		State.EXTEND:
			_extending(delta)
		State.ZIP:
			_zip(delta)
		State.PROP:
			_pull_prop(delta)
		State.TUG:
			frog.mouth_open = 1.0
			if tug:
				tug.tick(delta)
				if tug.finished:
					tug = null
					_begin_retract()
		State.RETRACT:
			frog.mouth_open = 0.6
			_len = maxf(0.0, _len - RETRACT_SPEED * delta)
			if _len <= 1.0:
				_reset()
				_cooldown = COOLDOWN
	queue_redraw()


## 方向键瞄准，吸附到 8 个方向；不按方向就朝面前平射
func _read_aim() -> Vector2:
	var m := frog.input.move
	if m.length() > 0.35:
		return Vector2.from_angle(snappedf(m.angle(), PI / 4.0))
	return Vector2(frog.facing, 0.0)


func _fire() -> void:
	state = State.EXTEND
	_dir = _aim.normalized()
	_target_len = lerpf(MIN_LEN, MAX_LEN, charge)
	_len = 0.0
	frog.mouth_open = 1.0
	_release_control()
	Sfx.play("beat", 1.3)


func _extending(delta: float) -> void:
	frog.mouth_open = 1.0
	_len = minf(_target_len, _len + EXTEND_SPEED * delta)
	var from := frog.mouth_world()
	var hit := _raycast(from, from + _dir * _len)
	if not hit.is_empty():
		_on_hit(from, hit)
	elif _len >= _target_len:
		_begin_retract()


func _on_hit(from: Vector2, hit: Dictionary) -> void:
	var col: Object = hit.collider
	var pos: Vector2 = hit.position
	_len = from.distance_to(pos)
	_timer = 0.0
	if col is Frog:
		var other := col as Frog
		if other.active and not other.external_lock and not other.frozen:
			_anchor_node = other
			_anchor = pos - other.global_position
			state = State.TUG
			tug = TugContest.new()
			tug.start(frog, other)
		else:
			_begin_retract()
		return
	if (col as Node).is_in_group("props"):
		_anchor_node = col as Node2D
		_anchor = Vector2.ZERO
		_timer = PROP_PULL_TIME
		state = State.PROP
		return
	if _is_sticky(col):
		_anchor_node = null
		_anchor = pos
		state = State.ZIP
		_take_control()
		Sfx.play("good", 1.5)
	else:
		_begin_retract()
		Sfx.play("miss", 1.3)


## 粘住地形：直线被拉过去
func _zip(delta: float) -> void:
	_timer += delta
	frog.physics_override = true
	frog.mouth_open = 1.0
	var to := _anchor - frog.mouth_world()
	var d := to.length()
	_len = d
	if d <= ZIP_ARRIVE or _timer >= ZIP_TIMEOUT:
		_end_zip(to / d if d > 0.01 else _dir)
		return
	frog.velocity = frog.velocity.move_toward(to / d * ZIP_SPEED, ZIP_ACCEL * delta)


## 拉的途中撞到东西（就是粘住的那面墙 / 台子）→ 停下
func post_move(_delta: float) -> void:
	if state != State.ZIP:
		return
	var to := _anchor - frog.mouth_world()
	if to.length() < 0.01:
		return
	var dir := to.normalized()
	for i in frog.get_slide_collision_count():
		if frog.get_slide_collision(i).get_normal().dot(dir) < -0.4:
			_end_zip(dir)
			return


func _end_zip(dir: Vector2) -> void:
	# 到了：顺势往上小跳一下（几乎竖直往上拉的时候就不跳了）
	frog.velocity = Vector2(dir.x * 160.0, POP_VY if dir.y > -0.75 else 0.0)
	_release_control()
	_begin_retract()


func _pull_prop(delta: float) -> void:
	frog.mouth_open = 1.0
	_timer -= delta
	var body := _anchor_node as RigidBody2D
	if body == null or not is_instance_valid(body) or _timer <= 0.0:
		_begin_retract()
		return
	var to_mouth := frog.mouth_world() - body.global_position
	_len = to_mouth.length()
	if _len < 36.0:
		body.linear_velocity *= 0.4
		_begin_retract()
		return
	body.apply_central_force(to_mouth.normalized() * 2600.0)


func _begin_retract() -> void:
	var tip := _tip_world()
	var from := frog.mouth_world()
	if tip.distance_to(from) > 0.5:
		_dir = (tip - from).normalized()
	_len = from.distance_to(tip)
	_anchor_node = null
	state = State.RETRACT


## 舌头伸在外面吗（FrogArt 按 tip_world() 画舌头：粉色粗线 + 圆头 + 粘点）
func tongue_visible() -> bool:
	return state in [State.EXTEND, State.ZIP, State.PROP, State.TUG, State.RETRACT] and _len > 1.0


func tip_world() -> Vector2:
	return _tip_world()


func _tip_world() -> Vector2:
	match state:
		State.ZIP:
			return _anchor
		State.TUG, State.PROP:
			if _anchor_node and is_instance_valid(_anchor_node):
				return _anchor_node.global_position + _anchor
	return frog.mouth_world() + _dir * _len


func _take_control() -> void:
	frog.control_scale = 0.0
	_owns_control = true


func _release_control() -> void:
	if _owns_control:
		frog.control_scale = 1.0
		frog.gravity_scale = 1.0
		_owns_control = false


func _reset() -> void:
	state = State.IDLE
	charge = 0.0
	_len = 0.0
	_anchor_node = null
	_release_control()


func runs_when_frozen() -> bool:
	return state == State.TUG


func is_busy() -> bool:
	return state != State.IDLE


func status_text() -> String:
	match state:
		State.CHARGE: return "蓄力 %d%% · 松手射" % int(charge * 100.0)
		State.TUG: return "拔河！踩拍按「跳」"
		State.ZIP: return "嗖——"
		State.PROP: return "拽住果子了"
		State.EXTEND, State.RETRACT: return "舌头出击"
		_: return "长按：蓄力吐舌头"


func _raycast(from: Vector2, to: Vector2) -> Dictionary:
	var space := frog.get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(from, to, Layers.TONGUE_MASK, [frog.get_rid()])
	q.collide_with_areas = false
	q.collide_with_bodies = true
	return space.intersect_ray(q)


func _is_sticky(collider: Object) -> bool:
	if collider is Node and (collider as Node).has_meta("sticky"):
		return bool((collider as Node).get_meta("sticky"))
	return true


func _draw() -> void:
	var from := to_local(frog.mouth_world())
	if state == State.CHARGE:
		# 瞄准虚点：每隔 16 个世界单位（= 8 像素）一个 2x2 的点，末端一个小方框
		var reach := lerpf(MIN_LEN, MAX_LEN, charge)
		var n := int(reach / 16.0)
		for i in range(2, n + 1):
			var p := (from + _aim * 16.0 * i).snapped(Vector2(2, 2))
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Palette.with_alpha(Palette.TONGUE, 0.8))
		var tip := (from + _aim * reach).snapped(Vector2(2, 2))
		draw_rect(Rect2(tip - Vector2(6, 6), Vector2(12, 12)), Palette.TONGUE_TIP, false, 2.0)
		return
	# 伸出去的舌头由 FrogArt 画（Frog.draw_pose 里传 tongue_len / tongue_angle）
