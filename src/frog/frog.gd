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
var on_floor_cached := false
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
	if ability:
		ability.tick(delta)
	_update_timers(delta)
	_apply_movement(delta)

	# 先把载体带来的位移吃掉（不经过碰撞，跟随载体），再做自身碰撞移动
	if carry_delta != Vector2.ZERO:
		global_position += carry_delta
		carry_delta = Vector2.ZERO

	move_and_slide()
	on_floor_cached = is_on_floor()
	if ability:
		ability.post_move(delta)
	if absf(input.move.x) > 0.1 and control_scale > 0.05:
		facing = signf(input.move.x)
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
	if randf() < 0.004 and blink <= 0.0:
		blink = 0.12


func launch(impulse: Vector2, toss := 0.45) -> void:
	velocity = Vector2(velocity.x * 0.25, 0.0) + impulse
	squash = Vector2(0.8, 1.25)
	toss_time = toss


func set_swallowed(state: bool) -> void:
	active = not state
	visible = not state
	if _shape:
		_shape.set_deferred("disabled", state)


## 头顶中心的世界坐标（叠罗汉/载人用）
func head_point() -> Vector2:
	return global_position + Vector2(0, -RADIUS_Y * squash.y)


func body_radii() -> Vector2:
	return Vector2(RADIUS_X * squash.x * (1.0 + puff * 0.35), RADIUS_Y * squash.y * (1.0 + puff * 0.35))


func _draw() -> void:
	if not active:
		return
	# 轻微呼吸（空闲时），让静止的蛙也有生气
	var breathe := 0.0
	if ability == null or not ability.is_busy():
		breathe = sin((Time.get_ticks_msec() / 1000.0 + kind) * 2.2) * 0.02
	var base := body_radii()
	var r := Vector2(base.x * (1.0 - breathe), base.y * (1.0 + breathe))
	# 设计稿以 80x72 的身体为基准画；这里按比例映射到实际体型，保证和预览一致
	var kx := r.x / 80.0
	var ky := r.y / 72.0
	var body: Color = Palette.FROG_BODY[kind]
	var belly: Color = Palette.FROG_BELLY[kind]
	var dark := Palette.darker(body, 0.22)
	var lite := Palette.lighter(body, 0.18)
	var celsh := Palette.darker(body, 0.14)
	var o := Palette.OUTLINE
	var ow := Palette.OUTLINE_W
	var none := Color(0, 0, 0, 0)
	var baby := kind == Kind.PURPLE

	var eye := Vector2(38.0 * kx, -50.0 * ky)
	var eye_r := (37.0 if baby else 33.0) * kx
	var foot := Vector2(46.0 * kx, 64.0 * ky)
	var foot_r := Vector2(24.0 * kx, 13.0 * ky)
	var hand := Vector2(58.0 * kx, 22.0 * ky)
	var hand_r := Vector2(15.0 * kx, 13.0 * ky)

	# 地面影子（固定在脚下）
	DrawUtil.ellipse(self, Vector2(0, RADIUS_Y + 6), Vector2(base.x * 0.95, 8), Palette.SHADOW, none, 0.0)
	# 挤压时把身体往下顶，脚不离地（影子已画在地面）
	draw_set_transform(Vector2(0, RADIUS_Y * (1.0 - squash.y)), 0.0, Vector2.ONE)

	# —— 整体剪影：各部件放大一圈画成深色，叠成一整条干净统一描边 ——
	DrawUtil.ellipse(self, Vector2(-foot.x, foot.y), foot_r + Vector2(ow, ow), o, none, 0.0)
	DrawUtil.ellipse(self, Vector2(foot.x, foot.y), foot_r + Vector2(ow, ow), o, none, 0.0)
	DrawUtil.ellipse(self, Vector2(-hand.x, hand.y), hand_r + Vector2(ow, ow), o, none, 0.0)
	DrawUtil.ellipse(self, Vector2(hand.x, hand.y), hand_r + Vector2(ow, ow), o, none, 0.0)
	DrawUtil.ellipse(self, Vector2(-eye.x, eye.y), Vector2(eye_r + ow, eye_r + ow), o, none, 0.0)
	DrawUtil.ellipse(self, Vector2(eye.x, eye.y), Vector2(eye_r + ow, eye_r + ow), o, none, 0.0)
	DrawUtil.ellipse(self, Vector2.ZERO, r + Vector2(ow, ow), o, none, 0.0)

	# —— 填充（无单独描边，外轮廓全靠剪影）——
	for sx in [-1.0, 1.0]:
		DrawUtil.ellipse(self, Vector2(sx * hand.x, hand.y), hand_r, body, none, 0.0)
	DrawUtil.ellipse(self, Vector2.ZERO, r, body, none, 0.0)
	DrawUtil.ellipse(self, Vector2(0, 30.0 * ky), Vector2(44.0 * kx, 46.0 * ky), belly, none, 0.0)   # 肚皮
	DrawUtil.ellipse(self, Vector2(0, -30.0 * ky), Vector2(56.0 * kx, 40.0 * ky), lite, none, 0.0)   # 顶部受光
	DrawUtil.ellipse(self, Vector2(22.0 * kx, 40.0 * ky), Vector2(30.0 * kx, 26.0 * ky), celsh, none, 0.0) # 右下阴影
	DrawUtil.ellipse(self, Vector2(0, 30.0 * ky), Vector2(44.0 * kx, 46.0 * ky), belly, none, 0.0)   # 肚皮盖回
	for sx in [-1.0, 1.0]:
		DrawUtil.ellipse(self, Vector2(sx * foot.x, foot.y), foot_r, dark, none, 0.0)                # 脚（在肚皮之上露出）
		self.draw_line(Vector2(sx * foot.x, foot.y - 3 * ky), Vector2(sx * foot.x, foot.y + 11 * ky), Palette.darker(body, 0.34), 2.0, true)
	DrawUtil.ellipse(self, Vector2(-eye.x, eye.y), Vector2(eye_r, eye_r), body, none, 0.0)            # 眼鼓包
	DrawUtil.ellipse(self, Vector2(eye.x, eye.y), Vector2(eye_r, eye_r), body, none, 0.0)

	_draw_face(r, kx, ky, body, eye, eye_r, baby)
	if ability:
		ability.queue_redraw()


func _draw_face(r: Vector2, kx: float, ky: float, body: Color, eye: Vector2, eye_r: float, baby: bool) -> void:
	var look := Vector2(facing * 3.0, 3.0) * kx
	if input.move.length() > 0.3:
		look = input.move.normalized() * 4.0 * kx
	var sclera_r := eye_r * (0.66 if baby else 0.6)
	var pupil_r := eye_r * (0.42 if baby else 0.34)

	# 眼白 + 上眼睑 + 瞳孔 + 高光（眨眼画成闭眼弧线）
	for sx in [-1.0, 1.0]:
		var c := Vector2(sx * eye.x, eye.y)
		if blink > 0.0:
			self.draw_arc(c, sclera_r, deg_to_rad(20), deg_to_rad(160), 12, Palette.INK, 3.0, true)
		else:
			DrawUtil.circle(self, c, sclera_r, Palette.WHITE, Palette.OUTLINE, 2.0)
			self.draw_arc(c, sclera_r, deg_to_rad(200), deg_to_rad(340), 14, Palette.OUTLINE, 2.5, true)  # 上眼睑
			self.draw_circle(c + look, pupil_r, Palette.INK, true, -1.0, true)
			self.draw_circle(c + look - Vector2(pupil_r * 0.4, pupil_r * 0.5), pupil_r * 0.42, Palette.WHITE, true, -1.0, true)

	# 腮红 + 鼻孔
	for sx in [-1.0, 1.0]:
		self.draw_circle(Vector2(sx * 52.0 * kx, 8.0 * ky), 9.0 * kx, Palette.CHEEK, true, -1.0, true)
		self.draw_circle(Vector2(sx * 12.0 * kx, -16.0 * ky), 2.4 * kx, Palette.darker(body, 0.4), true, -1.0, true)

	_draw_accent(r, kx, ky, body, eye, eye_r)

	# 嘴巴：张开 → 红嘴 + 舌头；否则一条弯弯的笑
	if mouth_open > 0.05:
		var mh := r.y * 0.36 * mouth_open + r.y * 0.12
		var mc := Vector2(0, r.y * 0.14)
		var none2 := Color(0, 0, 0, 0)
		DrawUtil.ellipse(self, mc, Vector2(r.x * 0.4, mh), Palette.MOUTH_INNER, none2, 0.0)
		DrawUtil.ellipse(self, mc + Vector2(0, mh * 0.32), Vector2(r.x * 0.24, mh * 0.55), Palette.TONGUE, none2, 0.0)  # 舌头收在嘴里
	else:
		var a := Vector2(-26.0 * kx, -2.0 * ky)
		var b := Vector2(26.0 * kx, -2.0 * ky)
		var depth := 18.0 * ky
		var pts := PackedVector2Array()
		for i in 13:
			var t := i / 12.0
			pts.append(a.lerp(b, t) + Vector2(0, sin(t * PI) * depth))
		self.draw_polyline(pts, Palette.INK, 3.5, true)


## 每只蛙的小特征：绿爸粗眉 / 粉妈睫毛+小白花 / 蓝老大斜刘海 / 紫老二婴儿卷毛
func _draw_accent(r: Vector2, kx: float, ky: float, body: Color, eye: Vector2, eye_r: float) -> void:
	match kind:
		Kind.GREEN:
			for sx: float in [-1.0, 1.0]:
				var bx: float = sx * eye.x
				var y0: float = eye.y - eye_r - 2.0 * ky
				self.draw_line(Vector2(bx - eye_r * 0.8, y0 - 3 * ky), Vector2(bx + eye_r * 0.8, y0 + 5 * ky), Palette.OUTLINE, maxf(4.0, r.x * 0.22), true)
		Kind.PINK:
			for sx: float in [-1.0, 1.0]:
				var c: Vector2 = Vector2(sx * (eye.x + eye_r * 0.72), eye.y - eye_r * 0.45)
				for k in 3:
					self.draw_line(c + Vector2(0, (k * 5 - 2) * ky), c + Vector2(sx * 9 * kx, (-7 + k * 4) * ky), Palette.INK, 2.0, true)
			_daisy(Vector2(2.0 * kx, eye.y - eye_r - 12.0 * ky), kx)
		Kind.BLUE:
			_quiff([Vector2(-14, 3), Vector2(-2, -3), Vector2(-7, -22), Vector2(7, -12), Vector2(18, 3)], kx, ky, Palette.darker(body, 0.08))
		Kind.PURPLE:
			_quiff([Vector2(-8, 3), Vector2(-1, -2), Vector2(-4, -15), Vector2(8, -7), Vector2(11, 3)], kx, ky, Palette.darker(body, 0.08))


func _daisy(center: Vector2, kx: float) -> void:
	var pr := 6.0 * kx
	for i in 5:
		var a := i * TAU / 5.0
		DrawUtil.circle(self, center + Vector2(cos(a), sin(a)) * 9.0 * kx, pr, Palette.WHITE, Palette.OUTLINE, 2.0)
	self.draw_circle(center, 5.0 * kx, Color("ffd25a"), true, -1.0, true)


func _quiff(raw: Array, kx: float, ky: float, col: Color) -> void:
	var base := Vector2(0, -72.0 * ky - 13.0 * ky)
	var pts := PackedVector2Array()
	for p: Vector2 in raw:
		pts.append(base + Vector2(p.x * kx, p.y * ky))
	DrawUtil.stroked_shape(self, pts, col, Palette.OUTLINE, Palette.OUTLINE_W_THIN)
