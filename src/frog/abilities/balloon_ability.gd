class_name BalloonAbility
extends Ability
## 紫老二：长按吸气变气球，像真气球一样“慢慢飘”起来。
##
## 物理按浮力做，不是喷气飞行：
##  - 充气 → 产生向上的浮力，浮力 ≈ 略大于重力，再加很强的空气阻力
##    → 只能缓慢上升，有低的终端速度（飘，不是冲）。玩家只能左右吹气微调方向。
##  - 气是有限的：充气会耗「气量」，耗光就自动泄气往下沉；落地才慢慢回气。
##    所以飞不了无限高/无限久，必须落地回气。
##  - 载重：身上站 1 只还能飘（更慢），站 2 只浮力抵不过重量 → 飞不动，往下沉。

const INFLATE_RATE := 2.6       # 充气（air 变 1）速度
const DEFLATE_RATE := 1.5       # 松手/没气时泄气速度
const FLY_AIR := 0.18           # air 超过这个值才算飘起来

const GAS_MAX := 1.0
const GAS_DRAIN := 0.34         # 充气时每秒耗气（满气约 3 秒）
const GAS_REFILL := 0.5         # 落地每秒回气

const BUOY := 2700.0            # 满气时的向上浮力加速度
const RIDER_WEIGHT := 650.0     # 每多站一只蛙增加的向下“重量”加速度
const V_DRAG := 5.5             # 竖直空气阻力（越大越飘、终端速度越低）
const H_STEER := 760.0          # 左右吹气加速度
const H_DRAG := 3.0             # 水平空气阻力
const MAX_RIDERS := 1

var air := 0.0                  # 充气程度 0..1
var gas := GAS_MAX              # 剩余气量 0..1


func tick(delta: float) -> void:
	var holding := frog.input.ability_held and not frog.external_lock
	var can_inflate := holding and gas > 0.01

	if can_inflate:
		air = minf(1.0, air + INFLATE_RATE * delta)
		gas = maxf(0.0, gas - GAS_DRAIN * delta)
	else:
		air = maxf(0.0, air - DEFLATE_RATE * delta)
	if frog.on_floor_cached and not holding:
		gas = minf(GAS_MAX, gas + GAS_REFILL * delta)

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

	# 竖直：重力(下) − 浮力(上)，再加线性阻力 → 低终端速度，飘
	frog.velocity.y += (weight - buoy) * delta
	frog.velocity.y -= frog.velocity.y * V_DRAG * delta

	# 水平：缓缓吹 + 阻力 → 有惯性地飘
	frog.velocity.x += frog.input.move.x * H_STEER * delta
	frog.velocity.x -= frog.velocity.x * H_DRAG * delta


func is_busy() -> bool:
	return air > FLY_AIR


func status_text() -> String:
	var gas_pct := int(gas * 100.0)
	if air > FLY_AIR:
		var riders: int = (frog.get_meta("riders", []) as Array).size()
		if riders > MAX_RIDERS:
			return "太重了！%d 只站上来，飘不动（气 %d%%）" % [riders, gas_pct]
		return "气球飘行中 · 气 %d%%（左右吹气微调，会越飘越慢）" % gas_pct
	if gas < 0.25:
		return "没气了，落地回回气再飞（气 %d%%）" % gas_pct
	return "长按 能力：吸气慢慢飘起（载 1 只蛙，气会用完）"


func _on_setup() -> void:
	z_index = -1   # 画在身体后面


func _draw() -> void:
	if air <= 0.05:
		return
	var r := frog.body_radii()
	var body: Color = Palette.FROG_BODY[frog.kind]
	# 打结的小尖 + 一小截线
	var knot := Vector2(0, r.y + 2.0)
	var tri := PackedVector2Array([
		knot + Vector2(-5, -2), knot + Vector2(5, -2), knot + Vector2(0, 8 * air)])
	self.draw_colored_polygon(tri, Palette.darker(body, 0.1))
	self.draw_polyline(tri, Palette.OUTLINE, 2.0, true)
	# 气球高光
	self.draw_circle(Vector2(-r.x * 0.42, -r.y * 0.5), 6.0 * air, Color(1, 1, 1, 0.55), true, -1.0, true)
