class_name TongueAbility
extends Ability
## 绿爸：长按伸舌头。
##  - 粘到可粘的墙/固定物 → 把自己拉过去（抓钩）
##  - 粘到同伴 → 开始拔河
##  - 粘到道具（球）→ 把球拽向自己

enum State { IDLE, SHOOT, STICK_WORLD, STICK_PROP, TUG }

const MAX_LEN := 190.0
const SHOOT_SPEED := 1400.0
const PULL_ACCEL := 2600.0
const PULL_MAX := 820.0
const ARRIVE := 30.0

var state := State.IDLE
var _len := 0.0
var _dir := Vector2.RIGHT
var _anchor := Vector2.ZERO
var _hit_prop: Node2D
var tug: TugContest


func _on_setup() -> void:
	z_index = 2


func tick(delta: float) -> void:
	if frog.external_lock and state != State.TUG:
		_reset()
		return

	match state:
		State.IDLE:
			if frog.input.ability_pressed:
				_begin_shoot()
		State.SHOOT:
			_shooting(delta)
		State.STICK_WORLD:
			_pull_self(delta)
			if not frog.input.ability_held:
				_reset()
		State.STICK_PROP:
			_pull_prop(delta)
			if not frog.input.ability_held:
				_reset()
		State.TUG:
			if tug:
				tug.tick(delta)
				if tug.finished:
					tug = null
					_reset()
	queue_redraw()


func _begin_shoot() -> void:
	state = State.SHOOT
	_len = 0.0
	_dir = frog.input.aim_or(Vector2(frog.facing, -0.15))
	frog.mouth_open = 1.0


func _shooting(delta: float) -> void:
	frog.mouth_open = 1.0
	if not frog.input.ability_held:
		_reset()
		return
	_len = minf(MAX_LEN, _len + SHOOT_SPEED * delta)
	var from := _mouth_world()
	var to := from + _dir * _len
	var hit := _raycast(from, to)
	if hit.is_empty():
		if _len >= MAX_LEN:
			pass  # 够不着，保持伸长，松手收回
		return
	var collider: Object = hit.collider
	_anchor = hit.position
	_len = from.distance_to(_anchor)
	if collider is Frog:
		_start_tug(collider)
	elif (collider as Node).is_in_group("props"):
		_hit_prop = collider
		state = State.STICK_PROP
	else:
		if _is_sticky(collider):
			state = State.STICK_WORLD
		else:
			# 不可粘（光滑石头）：弹回
			_reset()
			Sfx.play("miss", 1.2)


func _pull_self(delta: float) -> void:
	frog.control_scale = 0.15
	frog.mouth_open = 1.0
	var to_anchor := _anchor - _mouth_world()
	if to_anchor.length() <= ARRIVE:
		frog.velocity *= 0.6
		return
	var dir := to_anchor.normalized()
	frog.velocity = frog.velocity.move_toward(dir * PULL_MAX, PULL_ACCEL * delta)
	frog.gravity_scale = 0.15


func _pull_prop(delta: float) -> void:
	frog.mouth_open = 1.0
	if not is_instance_valid(_hit_prop):
		_reset()
		return
	var body := _hit_prop as RigidBody2D
	if body:
		var dir := (_mouth_world() - body.global_position)
		if dir.length() < ARRIVE:
			body.linear_velocity *= 0.5
		else:
			body.apply_central_force(dir.normalized() * 2400.0)
		_anchor = body.global_position


func _start_tug(other: Frog) -> void:
	state = State.TUG
	tug = TugContest.new()
	tug.start(frog, other)


func post_move(_delta: float) -> void:
	if state == State.STICK_WORLD and frog.global_position.distance_to(_anchor) <= ARRIVE + 6.0:
		frog.gravity_scale = 1.0


func _reset() -> void:
	state = State.IDLE
	_len = 0.0
	_hit_prop = null
	frog.control_scale = 1.0
	frog.gravity_scale = 1.0


func is_busy() -> bool:
	return state != State.IDLE


func status_text() -> String:
	match state:
		State.TUG: return "拔河！跟着节拍按 跳"
		State.STICK_WORLD: return "被拉过去…"
		State.STICK_PROP: return "拽住了！"
		State.SHOOT: return "伸舌头…"
		_: return "长按 能力：吐舌头（粘墙拉过去 / 粘同伴拔河）"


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
	if state == State.IDLE or state == State.TUG:
		return
	var from := to_local(_mouth_world())
	var tip: Vector2
	if state == State.SHOOT:
		tip = from + _dir * _len
	else:
		tip = to_local(_anchor)
	var mid := from.lerp(tip, 0.5) + Vector2(0, 8)
	# 舌头：略带下垂的两段线
	DrawUtil.thick_line(self, from, mid, Palette.TONGUE, 9.0)
	DrawUtil.thick_line(self, mid, tip, Palette.TONGUE, 9.0)
	DrawUtil.circle(self, tip, 8.0, Palette.TONGUE)
