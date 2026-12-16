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
	var body: Color = Palette.FROG_BODY[kind]
	var belly: Color = Palette.FROG_BELLY[kind]
	var dark := Palette.darker(body, 0.16)
	var lite := Palette.lighter(body, 0.14)

	# 地面影子
	DrawUtil.ellipse(self, Vector2(0, RADIUS_Y + 5), Vector2(r.x * 0.95, 8), Palette.SHADOW, Color(0, 0, 0, 0), 0.0)

	# 后腿 + 脚掌（画在身体后面，蹲坐姿）
	for sx in [-1.0, 1.0]:
		DrawUtil.ellipse(self, Vector2(sx * r.x * 0.64, r.y * 0.52), Vector2(15, 13), body)
		DrawUtil.ellipse(self, Vector2(sx * r.x * 0.95, r.y * 0.9), Vector2(13, 7), dark)

	# 眼睛鼓包（画在身体之前，让身体盖住下半，只在头顶露出两个圆顶，青蛙特征）
	var eye_dx := r.x * 0.5
	var eye_y := -r.y * 0.82
	var eye_r := r.x * 0.42
	DrawUtil.circle(self, Vector2(-eye_dx, eye_y), eye_r, body)
	DrawUtil.circle(self, Vector2(eye_dx, eye_y), eye_r, body)

	# 身体 + 顶部受光 + 肚皮
	DrawUtil.ellipse(self, Vector2.ZERO, r, body)
	DrawUtil.ellipse(self, Vector2(0, -r.y * 0.26), Vector2(r.x * 0.8, r.y * 0.58), lite, Color(0, 0, 0, 0), 0.0)
	DrawUtil.ellipse(self, Vector2(0, r.y * 0.33), Vector2(r.x * 0.58, r.y * 0.52), belly, Color(0, 0, 0, 0), 0.0)

	# 前手
	for sx in [-1.0, 1.0]:
		DrawUtil.ellipse(self, Vector2(sx * r.x * 0.52, r.y * 0.62), Vector2(9, 7), body)

	_draw_face(r, body, Vector2(eye_dx, eye_y), eye_r)
	if ability:
		ability.queue_redraw()


func _draw_face(r: Vector2, body: Color, eye: Vector2, eye_r: float) -> void:
	var eye_dx := eye.x
	var eye_y := eye.y
	var look := Vector2(facing * 2.2, 1.2)
	if input.move.length() > 0.3:
		look = input.move.normalized() * 3.2

	# 腮红
	for sx in [-1.0, 1.0]:
		self.draw_circle(Vector2(sx * r.x * 0.62, r.y * 0.04), 5.0, Palette.CHEEK, true, -1.0, true)

	# 眼白 + 瞳孔 + 高光（眨眼时画成闭眼弧线）
	for sx in [-1.0, 1.0]:
		var c := Vector2(sx * eye_dx, eye_y)
		if blink > 0.0:
			self.draw_arc(c, eye_r * 0.6, PI * 0.15, PI * 0.85, 10, Palette.INK, 3.0, true)
		else:
			DrawUtil.circle(self, c, eye_r * 0.62, Palette.WHITE, Palette.OUTLINE, 2.0)
			self.draw_circle(c + look, eye_r * 0.34, Palette.INK, true, -1.0, true)
			self.draw_circle(c + look - Vector2(eye_r * 0.14, eye_r * 0.2), eye_r * 0.12, Palette.WHITE, true, -1.0, true)

	# 鼻孔
	for sx in [-1.0, 1.0]:
		self.draw_circle(Vector2(sx * r.x * 0.16, -r.y * 0.26), 1.8, Palette.darker(body, 0.35), true, -1.0, true)

	# 嘴巴：张开时红色大嘴 + 舌头底；否则一条弯弯的笑
	if mouth_open > 0.05:
		var mr := Vector2(r.x * 0.46, r.y * 0.4 * mouth_open + 4)
		DrawUtil.ellipse(self, Vector2(0, r.y * 0.06), mr, Palette.MOUTH_INNER)
		self.draw_circle(Vector2(0, r.y * 0.06 + mr.y * 0.42), mr.x * 0.5, Palette.TONGUE, true, -1.0, true)
	else:
		var a := Vector2(-r.x * 0.3, -r.y * 0.02)
		var b := Vector2(r.x * 0.3, -r.y * 0.02)
		var depth := r.y * 0.26
		var pts := PackedVector2Array()
		for i in 13:
			var t := i / 12.0
			pts.append(a.lerp(b, t) + Vector2(0, sin(t * PI) * depth))
		self.draw_polyline(pts, Palette.INK, 3.5, true)
