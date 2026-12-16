class_name BalloonAbility
extends Ability
## 紫老二：长按吸气变气球飘起，可操控方向；松开慢慢泄气。
## 别的蛙能站在它身上被带飞 —— 载重上限 1 只，站 2 只就飞不动（由 manager 数 riders）。

const INFLATE_RATE := 2.2
const DEFLATE_RATE := 1.1
const LIFT := -520.0           # 满气时的上升重力（负 = 往上）
const STEER := 240.0
const RISE_CAP := -260.0
const MAX_RIDERS := 1

var inflate := 0.0             # 0 泄气 / 1 满气


func tick(delta: float) -> void:
	if frog.external_lock:
		inflate = move_toward(inflate, 0.0, DEFLATE_RATE * delta)
		_apply()
		return

	if frog.input.ability_held:
		inflate = minf(1.0, inflate + INFLATE_RATE * delta)
	else:
		inflate = maxf(0.0, inflate - DEFLATE_RATE * delta)
	_apply()


func _apply() -> void:
	frog.puff = inflate
	var rider_count: int = (frog.get_meta("riders", []) as Array).size()
	var overloaded := rider_count > MAX_RIDERS

	if inflate <= 0.01:
		frog.gravity_scale = 1.0
		return

	# 升力：满气且不超载 → 往上飘；超载 → 只能减速下坠，飞不起来
	var lift_frac := inflate
	if overloaded:
		lift_frac = inflate * 0.35      # 两只太重，抵不过重力
	# 用 gravity_scale 做净浮力：1 - lift_frac*某系数
	frog.gravity_scale = lerpf(1.0, -0.42, lift_frac)

	# 可操控方向
	if not frog.external_lock:
		frog.control_scale = 0.0
		frog.velocity.x = move_toward(frog.velocity.x, frog.input.move.x * STEER, 900.0 * get_physics_process_delta_time_safe())
		# 轻微上下微调 + 上升封顶，别冲太快
		if frog.input.move.y < -0.3 and not overloaded:
			frog.velocity.y = minf(frog.velocity.y, RISE_CAP - 120.0)
		frog.velocity.y = maxf(frog.velocity.y, RISE_CAP if not overloaded else -40.0)
	if inflate <= 0.01:
		frog.control_scale = 1.0


func get_physics_process_delta_time_safe() -> float:
	return 1.0 / 60.0


func post_move(_delta: float) -> void:
	if inflate <= 0.01:
		frog.control_scale = 1.0
		frog.gravity_scale = 1.0


func is_busy() -> bool:
	return inflate > 0.05


func status_text() -> String:
	if inflate > 0.05:
		var riders: int = (frog.get_meta("riders", []) as Array).size()
		if riders > MAX_RIDERS:
			return "太重了！%d 只站上来，飞不动" % riders
		return "气球飞行中（方向键操控，松开泄气）"
	return "长按 能力：吸气变气球飘起（可载 1 只蛙）"


func _on_setup() -> void:
	z_index = -1   # 画在身体后面


func _draw() -> void:
	if inflate <= 0.05:
		return
	var r := frog.body_radii()
	# 气球打结 + 高光
	var knot := Vector2(0, r.y * 0.98)
	DrawUtil.circle(self, knot, 5.0 + 3.0 * inflate, Palette.FROG_BODY[frog.kind])
	self.draw_circle(Vector2(-r.x * 0.4, -r.y * 0.45), 6.0 * inflate, Color(1, 1, 1, 0.5), true, -1.0, true)
