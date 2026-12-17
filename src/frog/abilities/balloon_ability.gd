class_name BalloonAbility
extends Ability
## 紫老二：长按吸气变气球，像真气球一样慢慢飘。
##
##  - 有限的一口气：一口气最多飘约 GAS_TIME 秒；气用完就慢慢漏气、轻轻落下（不能无限飘）
##  - 飘不高：浮力随高度减弱，最多比起飞点高 H_CAP，到顶就悬着（不能一直往上）
##  - 没有冷却：脚一沾地（或站到队友头上）气就回满，马上能再飘
##  - 左右可以吹着飘一段距离；身上站 1 只还能飘（飘得低一些），站 2 只太重飘不动
## 头顶有一根小气量条，看得到还剩多少气。

const INFLATE_RATE := 3.0
const DEFLATE_RATE := 0.6       # 漏气慢 → 落得慢
const FLY_AIR := 0.18
const GAS_TIME := 5.0
const BUOY_NET := 1300.0        # 起飞高度上的净浮力（已经扣掉自重）
const H_CAP := 340.0            # 最多比起飞点高这么多
const RIDER_WEIGHT := 700.0
const V_DRAG := 5.0
const H_STEER := 620.0
const H_DRAG := 2.4
const MAX_RIDERS := 1

var air := 0.0                  # 充气程度 0..1
var gas := 1.0                  # 这一口气还剩多少 0..1
var takeoff_y := 0.0
var _flying := false
var _need_repress := false      # 一口气用完后，要松开再按才会再吸气（一直按着不会落地又自动飞起来）


func tick(delta: float) -> void:
	var grounded := frog.on_floor_cached and not _flying
	if frog.on_floor_cached:
		gas = 1.0                                   # 一落地马上回满，没有冷却
		if not _flying or air <= FLY_AIR:
			takeoff_y = frog.global_position.y
	var holding := frog.input.ability_held and not frog.external_lock
	if not frog.input.ability_held:
		_need_repress = false
	if holding and gas > 0.0 and not _need_repress:
		air = minf(1.0, air + INFLATE_RATE * delta)
	else:
		air = maxf(0.0, air - DEFLATE_RATE * delta)
	frog.puff = air

	if air <= FLY_AIR:
		if _flying:
			_flying = false
			frog.control_scale = 1.0
		return
	if grounded and not holding:
		return

	_flying = true
	if holding and not _need_repress:
		gas = maxf(0.0, gas - delta / GAS_TIME)
		if gas <= 0.0:
			_need_repress = true
	frog.physics_override = true
	frog.control_scale = 0.0

	var g := ProjectSettings.get_setting("physics/2d/default_gravity", 1800.0) as float
	var riders: int = (frog.get_meta("riders", []) as Array).size()
	var h := takeoff_y - frog.global_position.y
	# 向上的合力：满气时在起飞高度 = BUOY_NET，越高越弱，到 H_CAP 正好抵消重力
	var lift := (BUOY_NET + g) * air - BUOY_NET * air * (h / H_CAP)
	var down := g + riders * RIDER_WEIGHT - lift
	frog.velocity.y += down * delta
	frog.velocity.y -= frog.velocity.y * V_DRAG * delta
	frog.velocity.x += frog.input.move.x * H_STEER * delta
	frog.velocity.x -= frog.velocity.x * H_DRAG * delta


func is_busy() -> bool:
	return air > FLY_AIR


func status_text() -> String:
	if air > FLY_AIR:
		var riders: int = (frog.get_meta("riders", []) as Array).size()
		if riders > MAX_RIDERS:
			return "太重了，飘不动"
		if gas <= 0.0:
			return "没气了，慢慢落"
		return "飘呀飘 · 气 %d%%" % int(gas * 100.0)
	return "长按：变气球"


func _draw() -> void:
	if air <= 0.3:
		return
	# 气量条画在最上面那只蛙的头顶（驮着队友时不挡队友的脸）
	var head := frog.head_point().y - frog.global_position.y
	for r: Frog in frog.get_meta("riders", []):
		if is_instance_valid(r):
			head = minf(head, r.head_point().y - frog.global_position.y)
	# 气球绳：1 像素，随左右速度轻轻摆
	var sway := roundf(clampf(-frog.velocity.x / 300.0, -1.0, 1.0) * 3.0) * 2.0
	var base := Vector2(0, Frog.RADIUS_Y - 2.0)
	draw_line(base, base + Vector2(sway * 0.5, 12), Palette.FROG_LINE[frog.kind], 2.0, false)
	draw_line(base + Vector2(sway * 0.5, 12), base + Vector2(sway, 24), Palette.FROG_LINE[frog.kind], 2.0, false)
	# 气量条：头顶 20x2 像素的小进度条（深色框 + 灰底 + 紫色气量，快没气时闪红）
	var w := 40.0
	var bar := Rect2(Vector2(-w * 0.5, head - 16.0).snapped(Vector2(2, 2)), Vector2(w, 4))
	var low := gas < 0.25 and int(Time.get_ticks_msec() / 150) % 2 == 0
	draw_rect(bar.grow(2.0), Palette.INK)
	draw_rect(bar, Color("d9d4df"))
	if gas > 0.0:
		var fill := Rect2(bar.position, Vector2(maxf(2.0, snappedf(w * gas, 2.0)), bar.size.y))
		draw_rect(fill, Palette.KEY_RED if low else Palette.FROG_LINE[frog.kind])
