class_name TongueAbility
extends Ability
## 绿爸：长按【蓄力】，按得越久舌头射得越远（蓄力时有一条预览线显示能到多远）；
## 松手才把舌头弹出去，打到东西就处理，然后收回 —— 不会一直挂在外面。
##  - 粘到可粘的墙/固定物 → 把自己拉过去（抓钩）
##  - 粘到同伴 → 拔河（谁赢把谁拉过来）
##  - 粘到道具（球）→ 把球拽向自己

enum State { IDLE, CHARGE, EXTEND, STICK_WORLD, STICK_PROP, TUG, RETRACT }

const MIN_LEN := 110.0           # 最短射程（点一下）
const MAX_LEN := 360.0           # 蓄满射程（比以前长很多）
const CHARGE_TIME := 0.7         # 蓄满需要的时间
const EXTEND_SPEED := 1700.0
const RETRACT_SPEED := 1500.0
const PULL_ACCEL := 2900.0
const PULL_MAX := 920.0
const ARRIVE := 30.0
const PROP_PULL_TIME := 1.2
const STICK_TIMEOUT := 1.8

var state := State.IDLE
var charge := 0.0
var _len := 0.0
var _target_len := 0.0
var _dir := Vector2.RIGHT
var _aim := Vector2.RIGHT
var _anchor := Vector2.ZERO
var _hit_prop: Node2D
var _timer := 0.0
var tug: TugContest


func _on_setup() -> void:
	z_index = 2


func tick(delta: float) -> void:
	if frog.external_lock and state != State.TUG:
		_hard_reset()
		return

	match state:
		State.IDLE:
			if frog.input.ability_pressed:
				state = State.CHARGE
				charge = 0.0
		State.CHARGE:
			charge = minf(1.0, charge + delta / CHARGE_TIME)
			_aim = frog.input.aim_or(Vector2(frog.facing, -0.12))
			frog.mouth_open = 0.3 + 0.35 * charge
			if not frog.input.ability_held:
				_fire()
		State.EXTEND:
			_extending(delta)
		State.STICK_WORLD:
			_pull_self(delta)
		State.STICK_PROP:
			_pull_prop(delta)
		State.TUG:
			if tug:
				_anchor = tug.target.global_position     # 舌头跟着被粘的蛙（含被拉过来时）
				_len = _mouth_world().distance_to(_anchor)
				tug.tick(delta)
				if tug.finished:
					tug = null
					state = State.RETRACT
		State.RETRACT:
			frog.mouth_open = 0.6
			_len = maxf(0.0, _len - RETRACT_SPEED * delta)
			if _len <= 1.0:
				_hard_reset()
	queue_redraw()


func _fire() -> void:
	state = State.EXTEND
	_dir = _aim.normalized()
	_target_len = lerpf(MIN_LEN, MAX_LEN, charge)
	_len = 0.0
	frog.mouth_open = 1.0
	Sfx.play("beat", 1.3)


func _extending(delta: float) -> void:
	frog.mouth_open = 1.0
	_len = minf(_target_len, _len + EXTEND_SPEED * delta)
	var from := _mouth_world()
	var hit := _raycast(from, from + _dir * _len)
	if not hit.is_empty():
		_on_hit(from, hit)
	elif _len >= _target_len:
		state = State.RETRACT


func _on_hit(from: Vector2, hit: Dictionary) -> void:
	var collider: Object = hit.collider
	_anchor = hit.position
	_len = from.distance_to(_anchor)
	_timer = 0.0
	if collider is Frog:
		state = State.TUG
		tug = TugContest.new()
		tug.start(frog, collider)
	elif (collider as Node).is_in_group("props"):
		_hit_prop = collider as Node2D
		_timer = PROP_PULL_TIME
		state = State.STICK_PROP
	elif _is_sticky(collider):
		state = State.STICK_WORLD
	else:
		state = State.RETRACT      # 光滑石头：弹回
		Sfx.play("miss", 1.2)


func _pull_self(delta: float) -> void:
	frog.control_scale = 0.15
	frog.gravity_scale = 0.15
	frog.mouth_open = 1.0
	_timer += delta
	var to_anchor := _anchor - _mouth_world()
	_len = _mouth_world().distance_to(_anchor)
	if to_anchor.length() <= ARRIVE or _timer >= STICK_TIMEOUT:
		frog.velocity *= 0.5
		frog.gravity_scale = 1.0
		frog.control_scale = 1.0
		state = State.RETRACT
		return
	frog.velocity = frog.velocity.move_toward(to_anchor.normalized() * PULL_MAX, PULL_ACCEL * delta)


func _pull_prop(delta: float) -> void:
	frog.mouth_open = 1.0
	_timer -= delta
	if not is_instance_valid(_hit_prop) or _timer <= 0.0:
		state = State.RETRACT
		return
	var body := _hit_prop as RigidBody2D
	if body:
		var to_mouth := _mouth_world() - body.global_position
		if to_mouth.length() < ARRIVE + 10.0:
			body.linear_velocity *= 0.5
			state = State.RETRACT
			return
		body.apply_central_force(to_mouth.normalized() * 2600.0)
		_anchor = body.global_position
		_len = _mouth_world().distance_to(_anchor)


func _hard_reset() -> void:
	state = State.IDLE
	charge = 0.0
	_len = 0.0
	_hit_prop = null
	frog.control_scale = 1.0
	frog.gravity_scale = 1.0


func is_busy() -> bool:
	return state != State.IDLE


func status_text() -> String:
	match state:
		State.CHARGE: return "蓄力中…（按得越久舌头越长，松手射出）"
		State.TUG: return "拔河！跟着节拍按 跳（赢了把对方拉过来）"
		State.STICK_WORLD: return "勾住了，被拉过去…"
		State.STICK_PROP: return "拽住球了！"
		State.EXTEND, State.RETRACT: return "舌头出击！"
		_: return "长按 能力：蓄力吐舌头（粘墙荡过去 / 粘同伴拔河 / 拽球）"


func _mouth_world() -> Vector2:
	return frog.global_position + Vector2(frog.facing * 6, 2)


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
	var from := to_local(_mouth_world())
	if state == State.CHARGE:
		# 预览线：显示松手能射多远（随蓄力变长）
		var preview := lerpf(MIN_LEN, MAX_LEN, charge)
		var aim := frog.input.aim_or(Vector2(frog.facing, -0.12)).normalized()
		var tip := from + aim * preview
		self.draw_dashed_line(from, tip, Color(Palette.TONGUE.r, Palette.TONGUE.g, Palette.TONGUE.b, 0.5), 3.0, 10.0, true)
		DrawUtil.circle(self, tip, 5.0, Color(1, 1, 1, 0.7), Palette.TONGUE, 2.0)
		return
	if state == State.IDLE:
		return
	var tip2: Vector2
	if state == State.EXTEND or state == State.RETRACT:
		tip2 = from + _dir * _len
	else:
		tip2 = to_local(_anchor)
	var mid := from.lerp(tip2, 0.5) + Vector2(0, 6)
	DrawUtil.thick_line(self, from, mid, Palette.TONGUE, 9.0)
	DrawUtil.thick_line(self, mid, tip2, Palette.TONGUE, 9.0)
	DrawUtil.circle(self, tip2, 8.0, Palette.TONGUE)
