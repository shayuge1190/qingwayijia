class_name BalloonAbility
extends Ability
## 紫老二：长按吸气变气球，像真气球一样【慢慢飘】。
##
## 物理按浮力做，不是喷气：充气 → 向上浮力略大于重力 + 很强的空气阻力
## → 缓慢上升、有低终端速度（飘，不是冲）。左右吹气会飘出一段距离（有惯性）。
## 一直按就一直飘，松手慢慢泄气、轻轻落下。【没有气量、没有冷却】。
## 载重：身上站 1 只还能飘（更慢），站 2 只浮力抵不过重量 → 飘不动。
## 外形（变圆、高光）由 FrogArt 根据 frog.puff 画。

const INFLATE_RATE := 3.0
const DEFLATE_RATE := 1.3
const FLY_AIR := 0.18

const BUOY := 2700.0
const RIDER_WEIGHT := 660.0
const V_DRAG := 5.0
const H_STEER := 820.0
const H_DRAG := 2.4

const MAX_RIDERS := 1

var air := 0.0


func tick(delta: float) -> void:
	var holding := frog.input.ability_held and not frog.external_lock
	if holding:
		air = minf(1.0, air + INFLATE_RATE * delta)
	else:
		air = maxf(0.0, air - DEFLATE_RATE * delta)

	frog.puff = air

	if air <= FLY_AIR:
		frog.control_scale = 1.0
		return

	frog.physics_override = true
	frog.control_scale = 0.0

	var g := ProjectSettings.get_setting("physics/2d/default_gravity", 1800.0) as float
	var riders: int = (frog.get_meta("riders", []) as Array).size()
	var weight := g + riders * RIDER_WEIGHT
	var buoy := air * BUOY

	frog.velocity.y += (weight - buoy) * delta
	frog.velocity.y -= frog.velocity.y * V_DRAG * delta

	frog.velocity.x += frog.input.move.x * H_STEER * delta
	frog.velocity.x -= frog.velocity.x * H_DRAG * delta


func is_busy() -> bool:
	return air > FLY_AIR


func status_text() -> String:
	if air > FLY_AIR:
		var riders: int = (frog.get_meta("riders", []) as Array).size()
		if riders > MAX_RIDERS:
			return "太重了，飘不动！"
		return "飘呀飘～"
	return "长按：变气球"


func _draw() -> void:
	# 飘起来时在身下画一根细细的气球绳，随速度轻摆
	if air <= 0.3:
		return
	var a := clampf((air - 0.3) / 0.7, 0.0, 1.0)
	var sway := clampf(-frog.velocity.x / 300.0, -1.0, 1.0) * 10.0
	var base := Vector2(0, Frog.RADIUS_Y - 2.0)
	var pts := DrawUtil.qbezier(base, base + Vector2(sway * 0.5, 14), base + Vector2(sway, 28), 10)
	draw_polyline(pts, Palette.with_alpha(Palette.OUTLINE, 0.75 * a), 1.6, true)
