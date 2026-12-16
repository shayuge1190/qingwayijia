class_name BalloonAbility
extends Ability
## 紫老二：长按吸气变气球，像真气球一样【慢慢飘】。
##
## 物理按浮力做，不是喷气：充气 → 向上浮力略大于重力 + 很强的空气阻力
## → 缓慢上升、有低终端速度（飘，不是冲）。左右吹气会飘出一段距离（有惯性）。
## 一直按就一直飘，松手慢慢泄气、轻轻落下。【没有气量、没有冷却】。
## 载重：身上站 1 只还能飘（更慢），站 2 只浮力抵不过重量 → 飘不动。

const INFLATE_RATE := 3.0       # 充气（air→1）速度
const DEFLATE_RATE := 1.3       # 松手泄气速度（泄得慢 → 轻轻落下，不是直接掉）
const FLY_AIR := 0.18           # air 超过这个值才算飘起来

const BUOY := 2700.0            # 满气时的向上浮力加速度
const RIDER_WEIGHT := 660.0     # 每多站一只蛙增加的“重量”加速度
const V_DRAG := 5.0             # 竖直空气阻力（越大越飘、终端速度越低）
const H_STEER := 820.0          # 左右吹气加速度
const H_DRAG := 2.4             # 水平空气阻力（小 → 飘得远、有惯性）

const MAX_RIDERS := 1

var air := 0.0                  # 充气程度 0..1


func tick(delta: float) -> void:
	var holding := frog.input.ability_held and not frog.external_lock
	if holding:
		air = minf(1.0, air + INFLATE_RATE * delta)
	else:
		air = maxf(0.0, air - DEFLATE_RATE * delta)

	frog.puff = air

	if air <= FLY_AIR:
		frog.control_scale = 1.0        # 没飘起来：交回普通操控
		return

	# 飘起来：本能力全权接管竖直 + 水平
	frog.physics_override = true
	frog.control_scale = 0.0

	var g := ProjectSettings.get_setting("physics/2d/default_gravity", 1800.0) as float
	var riders: int = (frog.get_meta("riders", []) as Array).size()
	var weight := g + riders * RIDER_WEIGHT
	var buoy := air * BUOY

	# 竖直：重力(下) − 浮力(上)，再加线性阻力 → 低终端速度，慢慢飘
	frog.velocity.y += (weight - buoy) * delta
	frog.velocity.y -= frog.velocity.y * V_DRAG * delta

	# 水平：缓缓吹 + 小阻力 → 有惯性地飘出一段距离
	frog.velocity.x += frog.input.move.x * H_STEER * delta
	frog.velocity.x -= frog.velocity.x * H_DRAG * delta


func is_busy() -> bool:
	return air > FLY_AIR


func status_text() -> String:
	if air > FLY_AIR:
		var riders: int = (frog.get_meta("riders", []) as Array).size()
		if riders > MAX_RIDERS:
			return "太重了！%d 只站上来，飘不动" % riders
		return "气球飘行中（左右吹气飘远，松手慢慢落）"
	return "长按 能力：吸气慢慢飘起（一直按一直飘，载 1 只蛙）"


func _on_setup() -> void:
	z_index = -1   # 画在身体后面


func _draw() -> void:
	if air <= 0.05:
		return
	var r := frog.body_radii()
	var body: Color = Palette.FROG_BODY[frog.kind]
	# 打结的小尖 + 高光
	var knot := Vector2(0, r.y + 2.0)
	var tri := PackedVector2Array([
		knot + Vector2(-5, -2), knot + Vector2(5, -2), knot + Vector2(0, 8 * air)])
	self.draw_colored_polygon(tri, Palette.darker(body, 0.1))
	self.draw_polyline(tri, Palette.OUTLINE, 2.0, true)
	self.draw_circle(Vector2(-r.x * 0.42, -r.y * 0.5), 6.0 * air, Color(1, 1, 1, 0.55), true, -1.0, true)
