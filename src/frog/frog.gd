class_name Frog
extends CharacterBody2D
## 一只青蛙。四色共用这套，差别只在 kind 和挂的 Ability。
##
## 不走 _physics_process：由 Level 的 FrogManager 统一按顺序驱动 tick()，
## 这样“被驮着的蛙”能在“驮它的蛙”之后移动，叠罗汉/气球载人才稳。
## 青蛙只读 input（FrogInput），不直接读键盘，方便联机期房主喂输入。

enum Kind { GREEN, PINK, BLUE, PURPLE }

const RADIUS_X := 26.0
const RADIUS_Y := 22.0
const MOVE_SPEED := 300.0
const AIR_ACCEL := 1400.0
const GROUND_ACCEL := 3000.0
const FRICTION := 2600.0
const JUMP_VELOCITY := -620.0          # 轻微跳高
const MAX_FALL := 1400.0
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.1

var kind := Kind.GREEN
var input := FrogInput.new()
var ability: Ability

var facing := 1.0                       # 朝向：-1 左 / +1 右
var gravity_scale := 1.0
var physics_override := false           # 能力本帧全权接管竖直移动（气球浮空用）；每帧重置
var control_scale := 1.0                # 能力可临时削弱玩家移动（0 = 完全接管）
var extra_velocity := Vector2.ZERO      # 能力施加的一次性冲量（拔河被拉、弹飞等）
var carry_delta := Vector2.ZERO         # 本帧被下方载体带动的位移（manager 填）

# 参数化形变（能力改这些值，_draw 读）
var toss_time := 0.0                    # 被抛出/弹飞/远跳后保留水平惯性的时间窗（内不受空气阻力干扰）
var squash := Vector2.ONE               # x>1 压扁、y>1 拉高
var puff := 0.0                         # 身体鼓起 0..1（吞东西 / 充气）
var mouth_open := 0.0                   # 嘴巴张开 0..1
var blink := 0.0

var active := true                      # 被吞进肚子时 false：不动、不画、不碰撞
var external_lock := false              # 被别的系统接管（拔河/被吞/被叼住）时，自身能力不触发
var frozen := false                     # 钉在原地（拔河）：不走、不跳、不受重力，位置由接管方设置
var happy := false                      # 过关时开心（睁大眼、小半圆张嘴、原地小跳）
var auto_blink := true                  # 随机眨眼（截图验收时关掉，免得正好拍到眨眼那一帧）
var on_floor_cached := false
var last_ground := Vector2.ZERO          # 最近一次稳稳站在实心地面上的位置（没人控制的蛙跟上来时落脚用）
var _coyote := 0.0
var _jump_buffer := 0.0
var _carriers: Array[Frog] = []         # 现在站在“我”头上的蛙（manager 维护）

@onready var _shape := $Shape as CollisionShape2D


func _ready() -> void:
	add_to_group("frogs")
	collision_layer = Layers.FROGS
	# 蛙之间不做移动阻挡（叠罗汉 / 载人全由 FrogManager 手动处理，避免顶死），
	# 但保留 FROGS 层，让舌头 / 吞吐的物理查询还能探到彼此。
	collision_mask = Layers.WORLD | Layers.PROPS | Layers.PLATFORMS
	floor_snap_length = 6.0
	floor_max_angle = deg_to_rad(50)
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	if _shape and _shape.shape == null:
		var rect := RectangleShape2D.new()
		rect.size = Vector2(RADIUS_X * 2.0 - 6.0, RADIUS_Y * 2.0)
		_shape.shape = rect
	set_physics_process(false)          # manager 驱动


func configure(new_kind: int, ability_node: Ability) -> void:
	kind = new_kind
	if ability_node:
		ability = ability_node
		add_child(ability)
		ability.setup(self)
	queue_redraw()


## manager 每帧调用。返回本帧实际位移（供载体把位移传给乘客）。
func tick(delta: float) -> Vector2:
	if not active:
		velocity = Vector2.ZERO
		return Vector2.ZERO
	var before := global_position
	_decay_visuals(delta)
	physics_override = false
	if frozen:
		# 被钉住：自己完全不动，只让需要的能力（拔河发起方的舌头）继续跑
		velocity = Vector2.ZERO
		if ability and ability.runs_when_frozen():
			ability.tick(delta)
		queue_redraw()
		return global_position - before
	if ability:
		ability.tick(delta)
	if frozen:
		# 能力在这一帧把自己钉住了（比如舌头刚粘到队友开始拔河）：这一帧就不再移动
		velocity = Vector2.ZERO
		queue_redraw()
		return global_position - before
	_update_timers(delta)
	_apply_movement(delta)

	# 先把载体带来的位移吃掉（不经过碰撞，跟随载体），再做自身碰撞移动
	if carry_delta != Vector2.ZERO:
		global_position += carry_delta
		carry_delta = Vector2.ZERO

	move_and_slide()
	on_floor_cached = is_on_floor()
	if on_floor_cached:
		for i in get_slide_collision_count():
			var c := get_slide_collision(i)
			if c.get_normal().y < -0.7 and c.get_collider() is Block:
				last_ground = global_position
				break
	_push_props()
	if ability:
		ability.post_move(delta)
	if absf(input.move.x) > 0.1 and control_scale > 0.05:
		facing = signf(input.move.x)
	_update_feel()
	queue_redraw()
	return global_position - before


func _update_timers(delta: float) -> void:
	if on_floor_cached:
		_coyote = COYOTE_TIME
	else:
		_coyote = maxf(0.0, _coyote - delta)
	if input.jump_pressed:
		_jump_buffer = JUMP_BUFFER
	else:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)


func _apply_movement(delta: float) -> void:
	# 能力接管竖直物理（气球）：默认重力/操控/跳跃全不走，只保留冲量
	if physics_override:
		velocity += extra_velocity
		extra_velocity = Vector2.ZERO
		velocity.y = minf(velocity.y, MAX_FALL)
		return

	# 抛出惯性窗：落地（竖直速度耗尽）就结束
	if toss_time > 0.0:
		toss_time = maxf(0.0, toss_time - delta)
		if on_floor_cached and velocity.y >= -10.0:
			toss_time = 0.0

	# 水平
	if toss_time > 0.0:
		# 抛飞途中：只有极轻阻力，保留冲量飞一段距离，玩家不抢方向
		velocity.x = move_toward(velocity.x, 0.0, 160.0 * delta)
	else:
		var target := input.move.x * MOVE_SPEED * control_scale
		var accel := GROUND_ACCEL if on_floor_cached else AIR_ACCEL
		if absf(target) < 1.0 and on_floor_cached:
			velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		else:
			velocity.x = move_toward(velocity.x, target, accel * delta)

	# 重力
	if gravity_scale != 0.0:
		var g := ProjectSettings.get_setting("physics/2d/default_gravity", 1800.0) as float
		velocity.y = minf(velocity.y + g * gravity_scale * delta, MAX_FALL)
	else:
		velocity.y = move_toward(velocity.y, 0.0, 600.0 * delta)

	# 跳跃（含 coyote + 缓冲），能力接管 / 抛飞途中不许跳
	if _jump_buffer > 0.0 and _coyote > 0.0 and control_scale > 0.05 and toss_time <= 0.0:
		velocity.y = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0
		Sfx.play("good", 1.4)

	# 能力冲量
	velocity += extra_velocity
	extra_velocity = Vector2.ZERO


func _decay_visuals(delta: float) -> void:
	squash = squash.move_toward(Vector2.ONE, delta * 6.0)
	if ability == null or not ability.is_busy():
		puff = move_toward(puff, 0.0, delta * 4.0)
		mouth_open = move_toward(mouth_open, 0.0, delta * 6.0)
	blink = maxf(0.0, blink - delta)
	if auto_blink and randf() < 0.004 and blink <= 0.0:
		blink = 0.12                    # 眨眼：眼皮下盖的短暂一下


## 走着撞到果子就把它推着滚（CharacterBody2D 不会自己推刚体）
func _push_props() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var rb := c.get_collider() as RigidBody2D
		var n := c.get_normal()
		if rb and absf(n.x) > 0.5 and input.move.x * -n.x > 0.2 and control_scale > 0.05:
			rb.apply_central_impulse(Vector2(-n.x * 9.0, 0.0))


func launch(impulse: Vector2, toss := 0.45) -> void:
	velocity = Vector2(velocity.x * 0.25, 0.0) + impulse
	squash = Vector2(0.8, 1.25)
	toss_time = toss


func set_swallowed(state: bool) -> void:
	active = not state
	visible = not state
	if _shape:
		_shape.set_deferred("disabled", state)


## 头顶中心的世界坐标（叠罗汉/载人用）：取画面上眼包的顶，站上去不会陷进去
func head_point() -> Vector2:
	return global_position + _art().top_point(FEET, Palette.FROG_UNIT, base_pose())


## 嘴的世界坐标（舌头从这里出来）
func mouth_world() -> Vector2:
	return global_position + _art().mouth_point(FEET, Palette.FROG_UNIT, base_pose())


## 这个位置能不能放下一只蛙：不和地形重叠，而且脚下踩得到地
func spot_is_safe(pos: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	var box := RectangleShape2D.new()
	box.size = Vector2(RADIUS_X * 2.0 - 10.0, RADIUS_Y * 2.0 - 8.0)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = box
	q.transform = Transform2D(0.0, pos + Vector2(0, -3))
	q.collision_mask = Layers.WORLD
	if not space.intersect_shape(q, 1).is_empty():
		return false
	for ox: float in [-RADIUS_X * 0.6, 0.0, RADIUS_X * 0.6]:
		var a := pos + Vector2(ox, 0.0)
		var rq := PhysicsRayQueryParameters2D.create(a, a + Vector2(0, RADIUS_Y + 16.0), Layers.WORLD)
		if not space.intersect_ray(rq).is_empty():
			return true
	return false


func body_radii() -> Vector2:
	return Vector2(RADIUS_X * squash.x * (1.0 + puff * 0.35), RADIUS_Y * squash.y * (1.0 + puff * 0.35))



# ───────────────────────── 绘制（矢量 FrogArt） ─────────────────────────

## 本地坐标里的脚底中心（碰撞盒底边）：FrogArt 的原点
const FEET := Vector2(0, RADIUS_Y)

var art: FrogArt
var _prev_on_floor := true
var _air_peak_vy := 0.0
var _look := Vector2(1, 0)


func _art() -> FrogArt:
	if art == null or art.kind != kind:
		art = FrogArt.new(kind)
	return art


## 物理要用的“基础姿态”（不含走路颠、呼吸这些纯装饰）：头顶和嘴的位置按它算
func base_pose() -> FrogArt.Pose:
	var p := FrogArt.Pose.new()
	p.squash = squash
	p.facing = facing
	match kind:
		Kind.BLUE:
			p.mouth_open = mouth_open       # 吞 / 吐的一瞬间嘴张到最大
			p.cheek_puff = puff             # 含着东西：鼓腮
		Kind.PURPLE:
			p.inflate = puff                # 充气成气球
	return p


## 把游戏状态翻译成 FrogArt 的参数（全部动作都是同一套形状的参数变形）
func draw_pose() -> FrogArt.Pose:
	var p := base_pose()
	var t := Time.get_ticks_msec() / 1000.0
	p.time = t
	var busy := ability != null and ability.is_busy()
	var sq := squash
	if not frozen and not busy:
		if on_floor_cached:
			var speed := absf(velocity.x)
			if speed > 40.0:
				p.walk = t * 14.0 + kind
				p.walk_amt = clampf(speed / MOVE_SPEED, 0.35, 1.0)
			else:
				var br := sin(t * 2.4 + kind * 0.9) * 0.5 + 0.5     # 呼吸：很轻的一起一伏
				sq = Vector2(sq.x * (1.0 + 0.012 * br), sq.y * (1.0 - 0.02 * br))
		else:
			var st := clampf(-velocity.y / 900.0, -0.5, 0.6)      # 起跳拉长、下落压扁一点
			sq = Vector2(sq.x * (1.0 - 0.1 * st), sq.y * (1.0 + 0.14 * st))
			p.hop = clampf(-velocity.y / 500.0, -1.0, 1.0)        # 青蛙跳：往上蹬腿、往下张腿，手不动
	p.squash = sq
	p.look = Vector2(_look.x * facing, -_look.y)
	p.blink = 1.0 if blink > 0.0 else 0.0
	p.wind = clampf(velocity.length() / 900.0, 0.0, 1.0)
	p.shadow = on_floor_cached
	if happy:
		p.happy = 1.0
		p.lift = absf(sin(t * 7.0 + kind)) * 6.0               # 开心：原地小跳
	if kind != Kind.BLUE and mouth_open > 0.2:
		p.happy = 1.0                                           # 张开小嘴（舌头蓄力等）
	if kind == Kind.PINK and busy:
		p.look = Vector2(0, 1)                                  # 蓄力：睁大眼往上看
	var tongue := ability as TongueAbility
	if tongue and tongue.tongue_visible():
		var tip := to_local(tongue.tip_world())
		var ang := atan2(-(tip - FEET).y, (tip - FEET).x * facing)
		var lean_k := 0.16 if tongue.state != TongueAbility.State.TUG else -0.12   # 拔河时往后仰
		p.lean = lean_k * maxf(0.0, cos(ang))
		if tongue.state == TongueAbility.State.ZIP:
			p.wind = 1.0
		var m := _art().mouth_point(FEET, Palette.FROG_UNIT, p)
		var v := tip - m
		p.tongue_len = v.length() / (Palette.FROG_UNIT * float(Palette.FROG_SIZE[kind]))
		p.tongue_angle = atan2(-v.y, v.x * facing)
	return p


func _draw() -> void:
	if not active:
		return
	_art().draw(self, FEET, Palette.FROG_UNIT, draw_pose(), FrogArt.screen_scale_of(self))
	if ability:
		ability.queue_redraw()


## 每帧更新视线、落地挤压、尘土（在 tick 末尾调用）
func _update_feel() -> void:
	var want := Vector2(facing * 0.75, 0.15)
	if input.move.length() > 0.3:
		want = input.move.normalized()
	elif not on_floor_cached:
		want = Vector2(facing * 0.5, clampf(velocity.y / 700.0, -0.8, 0.8))
	_look = _look.lerp(want, 0.25)
	if not on_floor_cached:
		_air_peak_vy = maxf(_air_peak_vy, velocity.y)
	if on_floor_cached and not _prev_on_floor:
		var hard := clampf(_air_peak_vy / 900.0, 0.0, 1.0)
		if hard > 0.25:
			squash = Vector2(1.0 + 0.3 * hard, 1.0 - 0.28 * hard)
			Dust.spawn(get_parent(), global_position + Vector2(0, RADIUS_Y), 0.6 + hard * 0.8)
		_air_peak_vy = 0.0
	if not on_floor_cached and _prev_on_floor and velocity.y < -200.0:
		Dust.spawn(get_parent(), global_position + Vector2(0, RADIUS_Y), 0.5)
	_prev_on_floor = on_floor_cached
