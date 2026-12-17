class_name ChargeJumpAbility
extends Ability
## 粉妈：长按蓄力远跳（蓄力时身体压扁，松开弹射）。
## 蓄力时就是一张人肉蹦床：队友踩头上会被弹飞，弹力随蓄力增大。

const MAX_CHARGE := 1.1
const MIN_LAUNCH := 560.0
const MAX_LAUNCH := 1180.0
const BOUNCE_MIN := 540.0
const BOUNCE_MAX := 1150.0
const FULL_HOLD := 2.0            # 蓄满后最多再憋这么久就自动跳走，不能无限憋着

var charging := false
var charge := 0.0
var _full_timer := 0.0


func tick(delta: float) -> void:
	if frog.external_lock:
		# 被拔河 / 被吞接管：只收回自己的蓄力，不去动别人设置的操控
		if charging:
			_cancel()
		return

	if frog.input.ability_held and (frog.on_floor_cached or charging):
		charging = true
		charge = minf(MAX_CHARGE, charge + delta)
		frog.control_scale = 0.0
		frog.velocity.x = move_toward(frog.velocity.x, 0.0, 2000.0 * delta)
		var t := charge / MAX_CHARGE
		frog.squash = Vector2(1.0 + 0.4 * t, 1.0 - 0.5 * t)     # 压扁：蓄满 = 1.4 / 0.5（角色设计参考）
		_try_bounce_riders()
		# 蓄满后开始倒计时，憋太久自动弹射
		if charge >= MAX_CHARGE:
			_full_timer += delta
			if _full_timer >= FULL_HOLD:
				_release()
	elif charging and not frog.input.ability_held:
		_release()
	else:
		charging = false
		charge = 0.0
		_full_timer = 0.0


func _release() -> void:
	var t := charge / MAX_CHARGE
	var power := lerpf(MIN_LAUNCH, MAX_LAUNCH, t)
	var dir := Vector2(frog.facing * 0.82, -1.0)
	if absf(frog.input.move.x) > 0.3:
		dir.x = signf(frog.input.move.x) * 0.82
	frog.launch(dir.normalized() * power)
	frog.squash = Vector2(0.7, 1.35)
	frog.control_scale = 1.0
	charging = false
	charge = 0.0
	_full_timer = 0.0
	Sfx.play("perfect", 0.8)


func _cancel() -> void:
	charging = false
	charge = 0.0
	_full_timer = 0.0
	frog.control_scale = 1.0


## 蓄力中若有蛙站在头上，把它弹飞并消耗部分蓄力
func _try_bounce_riders() -> void:
	if charge < 0.25:
		return
	for rider: Frog in frog.get_meta("riders", []):
		if rider == frog or not rider.active:
			continue
		var t := charge / MAX_CHARGE
		rider.launch(Vector2(rider.velocity.x * 0.2, -lerpf(BOUNCE_MIN, BOUNCE_MAX, t)))
		charge = maxf(0.0, charge - 0.5)
		frog.squash = Vector2(1.15, 0.85)
		Sfx.play("perfect", 1.1)


func is_busy() -> bool:
	return charging


func status_text() -> String:
	if charging:
		if charge >= MAX_CHARGE:
			return "蓄满！%.1f 秒后自动跳" % maxf(0.0, FULL_HOLD - _full_timer)
		return "蓄力 %d%% · 可当蹦床" % int(charge / MAX_CHARGE * 100.0)
	return "长按：蓄力跳 / 当蹦床"
