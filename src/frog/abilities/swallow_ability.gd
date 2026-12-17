class_name SwallowAbility
extends Ability
## 蓝老大：按一下吞下附近的青蛙或道具（球），嘴里有时间限制；再按一下朝瞄准方向喷出。

const REACH := 58.0
const HOLD_TIME := 4.5
const SPIT_FROG := 1150.0
const SPIT_PROP := 1450.0
const SPIT_TOSS := 0.6          # 被吐出的蛙保留冲量飞一段距离

var held: Node2D              # 嘴里的东西（Frog 或 RigidBody2D）
var _time_left := 0.0
var _prop_restore := {}


func tick(delta: float) -> void:
	if frog.external_lock:
		return

	if held == null:
		frog.mouth_open = lerpf(frog.mouth_open, 0.15, delta * 8.0)
		if frog.input.ability_pressed:
			_try_swallow()
	else:
		frog.puff = 1.0
		frog.mouth_open = 0.0   # 含着东西：闭嘴鼓腮（靠 puff 表现），不张大嘴
		_time_left -= delta
		_follow_mouth()
		if frog.input.ability_pressed:
			_spit()
		elif _time_left <= 0.0:
			_spit(true)   # 超时自动吐


func _try_swallow() -> void:
	var mouth := _mouth_world()
	var best: Node2D
	var best_d := REACH
	var space := frog.get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = REACH
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0.0, mouth)
	q.collision_mask = Layers.FROGS | Layers.PROPS
	q.collide_with_bodies = true
	q.exclude = [frog.get_rid()]
	for hit in space.intersect_shape(q, 8):
		var col := hit.collider as Node2D
		if col == null or col == frog:
			continue
		if col is Frog and (not (col as Frog).active or (col as Frog).external_lock or (col as Frog).frozen):
			continue
		var d := mouth.distance_to(col.global_position)
		# 只吞嘴前方的
		if signf(col.global_position.x - frog.global_position.x) != frog.facing and absf(col.global_position.x - frog.global_position.x) > 10.0:
			continue
		if d < best_d:
			best_d = d
			best = col
	if best == null:
		Sfx.play("miss", 1.3)
		frog.mouth_open = 0.9
		return
	_swallow(best)


func _swallow(node: Node2D) -> void:
	held = node
	_time_left = HOLD_TIME
	frog.mouth_open = 0.9
	Sfx.play("good", 0.9)
	if node is Frog:
		(node as Frog).set_swallowed(true)
		(node as Frog).external_lock = true
	else:
		var rb := node as RigidBody2D
		if rb:
			_prop_restore = {"layer": rb.collision_layer, "mask": rb.collision_mask, "freeze": rb.freeze}
			rb.freeze = true
			rb.collision_layer = 0
			rb.collision_mask = 0
			rb.visible = false


func _follow_mouth() -> void:
	if not is_instance_valid(held):
		held = null
		return
	held.global_position = _mouth_world()


func _spit(gentle := false) -> void:
	if not is_instance_valid(held):
		held = null
		return
	var dir := frog.input.aim_or(Vector2(frog.facing, -0.28))
	if gentle:
		dir = Vector2(frog.facing * 0.3, -0.2)
	var node := held
	held = null
	frog.puff = 0.0
	frog.mouth_open = 1.0
	var power := 0.0 if gentle else 1.0
	if node is Frog:
		var f := node as Frog
		f.set_swallowed(false)
		f.external_lock = false
		f.global_position = _mouth_world() + dir * 22.0
		f.launch(dir.normalized() * SPIT_FROG * maxf(0.4, power), SPIT_TOSS if not gentle else 0.2)
	else:
		var rb := node as RigidBody2D
		if rb:
			rb.visible = true
			rb.collision_layer = _prop_restore.get("layer", Layers.PROPS)
			rb.collision_mask = _prop_restore.get("mask", Layers.PROP_MASK)
			rb.global_position = _mouth_world() + dir * 24.0
			rb.freeze = _prop_restore.get("freeze", false)
			rb.linear_velocity = dir.normalized() * SPIT_PROP * maxf(0.5, power)
	Sfx.play("perfect" if not gentle else "beat", 1.0)


func is_busy() -> bool:
	return held != null


func status_text() -> String:
	if held:
		return "含着呢 %.1f 秒 · 按能力吐" % _time_left
	return "按一下：吞 / 再按：吐"


func _mouth_world() -> Vector2:
	return frog.global_position + Vector2(frog.facing * (Frog.RADIUS_X - 4), 2)
