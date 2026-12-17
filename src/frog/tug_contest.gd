class_name TugContest
extends RefCounted
## 拔河：绿爸的舌头粘到同伴后触发。
##
## 规则：
##  1. 两只蛙都钉在原地：不走、不跳、不放技能（frozen），谁都不会往对方身上跑。
##  2. 双方跟着节拍按「跳」：踩准拍子就把绳结往自己这边拉，乱按会松一点。
##     这里的「跳」只用来比节拍，不会真的跳。
##  3. 时间到或绳结拉满一边，比赛结束：输的一方被舌头沿弧线扯到赢的一方身边
##    （身边没有落脚的地方，就叠到赢家头上）。

const DURATION := 5.0
const BEAT := 0.5
const PERFECT := 0.09
const GOOD := 0.18
const PERFECT_GAIN := 0.16
const GOOD_GAIN := 0.09
const MISS_LOSS := 0.06
const WIN_AT := 1.0
const YANK_TIME := 0.45
const SPACING := Frog.RADIUS_X * 2.0 + 4.0

enum Phase { PLAY, YANK, DONE }

var puller: Frog        # 吐舌头的一方（绿爸）
var target: Frog        # 被粘住的同伴
var phase := Phase.PLAY
var offset := 0.0       # >0：绳结偏向 puller（puller 占优）
var time_left := DURATION
var finished := false
var winner: Frog
var loser: Frog

var _pa := Vector2.ZERO
var _pb := Vector2.ZERO
var _beat_timer := 0.0
var _beat_index := 0
var _pull_prev := false
var _targ_prev := false
var _pull_flash := 0.0
var _targ_flash := 0.0
var _pull_judge := ""
var _targ_judge := ""
var _yank_from := Vector2.ZERO
var _yank_to := Vector2.ZERO
var _yank_t := 0.0
var _yank_arc := 0.0


func start(a: Frog, b: Frog) -> void:
	puller = a
	target = b
	_pa = a.global_position
	_pb = b.global_position
	for f: Frog in [a, b]:
		f.frozen = true
		f.external_lock = true
		f.velocity = Vector2.ZERO
		f.toss_time = 0.0
	var dir := signf(_pb.x - _pa.x)
	if dir == 0.0:
		dir = a.facing
	a.facing = dir
	b.facing = -dir
	# 开局时已经按着的键不算一次按拍
	_pull_prev = a.input.jump_held
	_targ_prev = b.input.jump_held
	Sfx.play("beat_strong")


func tick(delta: float) -> void:
	match phase:
		Phase.PLAY:
			_play(delta)
		Phase.YANK:
			_yank(delta)


func _play(delta: float) -> void:
	time_left -= delta
	# 钉在原地（防止任何别的系统把它们挪走）
	puller.global_position = _pa
	target.global_position = _pb

	_beat_timer += delta
	if _beat_timer >= BEAT:
		_beat_timer -= BEAT
		_beat_index += 1
		Sfx.play("beat_strong" if _beat_index % 2 == 0 else "beat")
	var err: float = minf(_beat_timer, BEAT - _beat_timer)

	var p_now := puller.input.jump_held
	if p_now and not _pull_prev:
		_judge(err, true)
	_pull_prev = p_now
	var t_now := target.input.jump_held
	if t_now and not _targ_prev:
		_judge(err, false)
	_targ_prev = t_now

	_pull_flash = maxf(0.0, _pull_flash - delta)
	_targ_flash = maxf(0.0, _targ_flash - delta)
	offset = clampf(offset, -WIN_AT, WIN_AT)

	# 只做“原地使劲”的样子：身体压低，占优的一方更用力。位置完全不动。
	puller.squash = Vector2(1.08 + 0.06 * maxf(offset, 0.0), 0.9)
	target.squash = Vector2(1.08 + 0.06 * maxf(-offset, 0.0), 0.9)

	if time_left <= 0.0 or absf(offset) >= WIN_AT:
		_resolve()


func _judge(err: float, is_puller: bool) -> void:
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
	offset += gain if is_puller else -gain
	Sfx.play(tag)
	if is_puller:
		_pull_flash = 0.3
		_pull_judge = tag
	else:
		_targ_flash = 0.3
		_targ_judge = tag


func _resolve() -> void:
	# 平手（比如谁都没按）算吐舌头的一方赢
	if offset >= 0.0:
		winner = puller
		loser = target
	else:
		winner = target
		loser = puller
	_yank_from = loser.global_position
	_yank_to = _landing_spot()
	_yank_arc = 24.0 + _yank_from.distance_to(_yank_to) * 0.2
	_yank_t = 0.0
	phase = Phase.YANK
	Sfx.play("win")


## 输家落在赢家身边：先试“它来的那一侧”，再试另一侧，都不行就叠到赢家头上
func _landing_spot() -> Vector2:
	var w := winner
	var base := w.global_position
	var side := signf(_yank_from.x - base.x)
	if side == 0.0:
		side = -w.facing
	if w.on_floor_cached:
		for s: float in [side, -side]:
			var p := base + Vector2(s * SPACING, 0.0)
			if loser.spot_is_safe(p):
				return p
	return Vector2(base.x, w.head_point().y - Frog.RADIUS_Y - 1.0)


func _yank(delta: float) -> void:
	_yank_t += delta / YANK_TIME
	var t := clampf(_yank_t, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - t, 2.0)
	loser.global_position = _yank_from.lerp(_yank_to, e) + Vector2(0, -_yank_arc * sin(t * PI))
	winner.global_position = _pa if winner == puller else _pb
	loser.squash = Vector2(0.86, 1.14)
	if t >= 1.0:
		_release()


func _release() -> void:
	phase = Phase.DONE
	finished = true
	for f: Frog in [puller, target]:
		f.frozen = false
		f.external_lock = false
		f.control_scale = 1.0
		f.velocity = Vector2.ZERO
	if loser:
		loser.squash = Vector2(1.2, 0.8)


## 供 HUD 画拔河条
func hud_state() -> Dictionary:
	return {
		"offset": offset, "time_left": time_left, "phase": phase,
		"beat_k": _beat_timer / BEAT,
		"pull_flash": _pull_flash, "targ_flash": _targ_flash,
		"pull_judge": _pull_judge, "targ_judge": _targ_judge,
		"pull_kind": puller.kind, "targ_kind": target.kind,
	}
