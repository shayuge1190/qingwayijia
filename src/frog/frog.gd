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
var control_scale := 1.0                # 能力可临时削弱玩家移动（0 = 完全接管）
var extra_velocity := Vector2.ZERO      # 能力施加的一次性冲量（拔河被拉、弹飞等）
var carry_delta := Vector2.ZERO         # 本帧被下方载体带动的位移（manager 填）

# 参数化形变（能力改这些值，_draw 读）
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
	# 水平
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

	# 跳跃（含 coyote + 缓冲），能力接管时不许跳
	if _jump_buffer > 0.0 and _coyote > 0.0 and control_scale > 0.05:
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


func launch(impulse: Vector2) -> void:
	velocity = Vector2(velocity.x * 0.3, 0.0) + impulse
	squash = Vector2(0.8, 1.25)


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
	var r := body_radii()
	# 影子
	DrawUtil.ellipse(self, Vector2(0, RADIUS_Y - 2), Vector2(r.x * 0.9, 7), Palette.SHADOW, Color(0, 0, 0, 0), 0.0)
	var body: Color = Palette.FROG_BODY[kind]
	var belly: Color = Palette.FROG_BELLY[kind]
	# 身体
	DrawUtil.ellipse(self, Vector2.ZERO, r, body)
	# 肚皮
	DrawUtil.ellipse(self, Vector2(0, r.y * 0.28), Vector2(r.x * 0.62, r.y * 0.6), belly, Color(0, 0, 0, 0), 0.0)
	# 后腿（简单两块）
	var leg := Palette.darker(body, 0.08)
	DrawUtil.ellipse(self, Vector2(-r.x * 0.72, r.y * 0.55), Vector2(10, 8), leg)
	DrawUtil.ellipse(self, Vector2(r.x * 0.72, r.y * 0.55), Vector2(10, 8), leg)
	_draw_face(r)
	if ability:
		ability.queue_redraw()


func _draw_face(r: Vector2) -> void:
	var eye_y := -r.y * 0.45
	var eye_dx := r.x * 0.42
	var eye_r := 11.0 * clampf(squash.x, 0.7, 1.3)
	var look := Vector2(facing * 2.5, 1.0)
	if input.move.length() > 0.3:
		look = input.move.normalized() * 3.0
	for sx in [-1.0, 1.0]:
		var c := Vector2(sx * eye_dx, eye_y)
		# 眼白鼓包
		DrawUtil.circle(self, c + Vector2(0, -2), eye_r, Palette.WHITE)
		if blink > 0.0:
			self.draw_line(c + Vector2(-eye_r * 0.6, -2), c + Vector2(eye_r * 0.6, -2), Palette.INK, 3.0, true)
		else:
			self.draw_circle(c + Vector2(0, -2) + look, eye_r * 0.5, Palette.INK, true, -1.0, true)

	# 嘴巴：弧线 → 张开时变椭圆
	if mouth_open > 0.05:
		var mr := Vector2(r.x * 0.5, r.y * 0.4 * mouth_open + 4)
		DrawUtil.ellipse(self, Vector2(0, r.y * 0.05), mr, Palette.MOUTH_INNER)
	else:
		var a := Vector2(-r.x * 0.32, -r.y * 0.02)
		var b := Vector2(r.x * 0.32, -r.y * 0.02)
		var mid := Vector2(0, r.y * 0.22)
		var pts := PackedVector2Array()
		for i in 13:
			var t := i / 12.0
			pts.append(a.lerp(b, t) + Vector2(0, sin(t * PI) * (mid.y - a.y)))
		self.draw_polyline(pts, Palette.INK, 3.5, true)
