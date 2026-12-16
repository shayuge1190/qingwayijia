class_name TugContest
extends RefCounted
## 舌头粘到同伴 → 角力拔河。双方跟着节拍按“跳”键，踩点越准把绳结拉向自己越多。
## 分出胜负后，【输家被径直拉到赢家身边】（谁赢把谁拉过来），可用来把队友拽过缺口。

const DURATION := 5.5
const BEAT := 0.5
const PERFECT := 0.12
const GOOD := 0.26
const PERFECT_GAIN := 0.13
const GOOD_GAIN := 0.08
const MISS_LOSS := 0.06
const WIN_AT := 1.0
const YANK_TIME := 0.5                 # 拉过来的动画时长
const YANK_SPACING := Frog.RADIUS_X * 2.0 + 6.0

var puller: Frog        # 绿蛙（吐舌头的一方）
var target: Frog        # 被粘住的同伴
var anchor: Vector2

var offset := 0.0       # >0 偏向 puller（target 被拉过去），<0 偏向 target
var time_left := DURATION
var finished := false
var winner: Frog
var loser: Frog

var _resolving := false
var _yank_time := 0.0
var _yank_target := Vector2.ZERO
var _beat_timer := 0.0
var _beat_index := 0
var _pull_prev := false
var _targ_prev := false
var _pull_flash := 0.0
var _targ_flash := 0.0
var _pull_judge := ""
var _targ_judge := ""


func start(a: Frog, b: Frog) -> void:
	puller = a
	target = b
	a.external_lock = true
	b.external_lock = true
	a.control_scale = 0.0
	b.control_scale = 0.0
	Sfx.play("beat_strong")


func tick(delta: float) -> void:
	if finished:
		return
	if _resolving:
		_yank(delta)
		return

	time_left -= delta
	anchor = (puller.global_position + target.global_position) * 0.5

	_beat_timer += delta
	if _beat_timer >= BEAT:
		_beat_timer -= BEAT
		_beat_index += 1
		Sfx.play("beat_strong" if _beat_index % 2 == 0 else "beat")

	var err: float = minf(_beat_timer, BEAT - _beat_timer)

	var p_tap := puller.input.jump_held and not _pull_prev
	_pull_prev = puller.input.jump_held
	if p_tap:
		_judge(err, 1.0, true)
	var t_tap := target.input.jump_held and not _targ_prev
	_targ_prev = target.input.jump_held
	if t_tap:
		_judge(err, -1.0, false)

	_pull_flash = maxf(0.0, _pull_flash - delta)
	_targ_flash = maxf(0.0, _targ_flash - delta)

	# 画面上随 offset 轻微角力拉扯
	var lean := offset * 36.0
	_lean(puller, anchor.x - 46 + lean)
	_lean(target, anchor.x + 46 + lean)

	offset = clampf(offset, -WIN_AT, WIN_AT)
	if time_left <= 0.0 or absf(offset) >= WIN_AT:
		_begin_resolve()


func _judge(err: float, dir: float, is_puller: bool) -> void:
	var gain := 0.0
	var tag := "miss"
	if err <= PERFECT:
		gain = PERFECT_GAIN
		tag = "perfect"
	elif err <= GOOD:
		gain = GOOD_GAIN
		tag = "good"
	else:
		gain = -MISS_LOSS
		tag = "miss"
	offset += dir * gain
	Sfx.play(tag)
	if is_puller:
		_pull_flash = 0.22
		_pull_judge = tag
	else:
		_targ_flash = 0.22
		_targ_judge = tag


func _lean(f: Frog, target_x: float) -> void:
	f.velocity = Vector2.ZERO
	f.global_position.x = lerpf(f.global_position.x, target_x, 0.25)


func _begin_resolve() -> void:
	_resolving = true
	_yank_time = YANK_TIME
	if offset >= 0.0:
		winner = puller
		loser = target
	else:
		winner = target
		loser = puller
	# 输家被拉到赢家身边（留在原来那侧，不重叠）
	var side := signf(loser.global_position.x - winner.global_position.x)
	if side == 0.0:
		side = 1.0
	_yank_target = Vector2(winner.global_position.x + side * YANK_SPACING, winner.global_position.y)
	Sfx.play("win")


func _yank(delta: float) -> void:
	_yank_time -= delta
	loser.velocity = Vector2.ZERO
	loser.global_position = loser.global_position.lerp(_yank_target, 0.32)
	loser.toss_time = 0.0
	if _yank_time <= 0.0:
		loser.global_position = _yank_target
		_release()


func _release() -> void:
	finished = true
	puller.external_lock = false
	target.external_lock = false
	puller.control_scale = 1.0
	target.control_scale = 1.0


## 供 UI 画拔河条
func hud_state() -> Dictionary:
	return {
		"offset": offset, "time_left": time_left,
		"pull_flash": _pull_flash, "targ_flash": _targ_flash,
		"pull_judge": _pull_judge, "targ_judge": _targ_judge,
		"pull_color": Palette.FROG_BODY[puller.kind],
		"targ_color": Palette.FROG_BODY[target.kind],
	}
