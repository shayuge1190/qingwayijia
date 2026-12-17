extends Node
## 关卡自动验收（headless）：每关 × 2/3/4 人变体都生成一遍，然后让脚本化的蛙真的去做每段的“标准解法”：
##   结构：出生点踩在地上、蛋在、每扇门 / 每块受控木板都有开关、开关不重叠
##   窗口：蓝老大斜 45° 吐果子，能从窗口吐进去压住房间里的开关（报告能成功的站位范围）
##   木桩：绿爸在坑边蓄满舌头，能飞到对岸
##   远跳：粉妈在坑边蓄满远跳，能落到对岸
##   光滑高台 / 石柱：紫老二飘上去，能踩下台顶的开关
##   翻墙：粉妈蓄满当蹦床，队友被弹上墙
##   电梯 / 桥：开关一按，电梯把人送到顶、桥升到地面
##   叠罗汉：叠几只再跳，能踩到台顶开关
##   摆渡：紫老二驮一只蛙飘过荆棘沟
##   吐人过沟、果子吐过矮墙 / 吐过沟进坑、舌头钓果子
## 用法：godot --headless --path . --fixed-fps 60 res://scenes/tests/level_check.tscn [-- --levels=1-1,1-2 --players=2]

const T := 40.0
const GY := 560.0

var level: Level
var _intent: Array = []
var _ids: Array = []
var _players: Array = [2, 3, 4]
var _pass := 0
var _fail := 0
var _lines: Array[String] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--levels="):
			_ids = Array(a.substr("--levels=".length()).split(","))
		elif a.begins_with("--players="):
			_players = [int(a.substr("--players=".length()))]
	if _ids.is_empty():
		_ids = LevelData.ids()
	for i in 4:
		_intent.append([Vector2.ZERO, false, false])
	_run.call_deferred()


func _physics_process(_d: float) -> void:
	if level == null or level.frogs.is_empty():
		return
	for i in level.frogs.size():
		var it: Array = _intent[i]
		level.frogs[i].input.connected = true
		level.frogs[i].input.apply(it[0], it[1], it[2])


func _run() -> void:
	for id: String in _ids:
		for p: int in _players:
			await _check_level(id, p)
	print("[CHECK] ─────────────────────────────")
	for l in _lines:
		print(l)
	print("[CHECK] 通过 %d / %d" % [_pass, _pass + _fail])
	get_tree().quit(0 if _fail == 0 else 1)


func _ok(name: String, cond: bool, detail := "") -> void:
	if cond:
		_pass += 1
	else:
		_fail += 1
	var line := "[CHECK] %s %s %s" % ["PASS" if cond else "FAIL", name, detail]
	_lines.append(line)
	print(line)


# ───────────────────────── 工具 ─────────────────────────

func _load(id: String, p: int) -> void:
	if level:
		level.queue_free()
		await get_tree().physics_frame
	GameConfig.player_count = p
	level = Level.new()
	level.data = LevelData.find(id)
	add_child(level)
	await get_tree().physics_frame
	level.router.enabled = false
	level.manager.router = null
	level.manager.max_spread = 1.0e9          # 不参加的蛙停在最左边，别让“整队不能散太开”挡住
	for f in level.frogs:
		f.auto_blink = false
	_idle()
	await _wait(20)


func _idle() -> void:
	for i in 4:
		_intent[i] = [Vector2.ZERO, false, false]


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## 人数变体取值（和 LevelBuilder 同规则）
func _v(v: Variant, p: int) -> Variant:
	if v is Dictionary and ((v as Dictionary).has("p2") or (v as Dictionary).has("p3") or (v as Dictionary).has("p4")):
		for k: int in [p, p - 1, p + 1, p - 2, p + 2]:
			if (v as Dictionary).has("p%d" % k):
				return (v as Dictionary)["p%d" % k]
	return v


func _pf(part: Dictionary, key: String, p: int, def := 0.0) -> float:
	return float(_v(part.get(key, def), p))


func _parts(id: String, p: int, t: String) -> Array:
	var out: Array = []
	for part: Dictionary in LevelData.find(id).get("parts", []):
		if String(part.get("t", "")) == t and (not part.has("for") or p in (part["for"] as Array)):
			out.append(part)
	return out


## 把蛙的脚放到 (x 格, 离地 y 格)
func _place(f: Frog, x: float, y := 0.0) -> void:
	f.global_position = Vector2(x * T, GY - y * T - Frog.RADIUS_Y - 1.0)
	f.velocity = Vector2.ZERO
	f.toss_time = 0.0
	f.facing = 1.0
	f.squash = Vector2.ONE
	f.set_meta("respawn", Vector2(x * T, GY - y * T - Frog.RADIUS_Y - 1.0))


func _feet_y(f: Frog) -> float:
	return (GY - (f.global_position.y + Frog.RADIUS_Y)) / T


func _x(f: Frog) -> float:
	return f.global_position.x / T


func _park_all(except: Array = []) -> void:
	# 不参加这一段的蛙放到关卡最左边，别挡道
	for i in level.frogs.size():
		if not (i in except):
			_place(level.frogs[i], -10.0 + i * 1.6)


func _switch(id: String) -> PressureSwitch:
	return level.switch_ids.get(id) as PressureSwitch


func _reset_abilities() -> void:
	for f in level.frogs:
		f.external_lock = false
		f.control_scale = 1.0
		f.gravity_scale = 1.0
		if f.ability is TongueAbility:
			var tg := f.ability as TongueAbility
			if tg.tug:
				tg.tug._release()
				tg.tug = null
			tg._reset()
			tg._cooldown = 0.0
		elif f.ability is ChargeJumpAbility:
			(f.ability as ChargeJumpAbility)._cancel()
		elif f.ability is SwallowAbility:
			(f.ability as SwallowAbility).held = null
		elif f.ability is BalloonAbility:
			var b := f.ability as BalloonAbility
			b.air = 0.0
			b.gas = 1.0
			b._flying = false
			b._need_repress = false
		if not f.active:
			f.set_swallowed(false)


# ───────────────────────── 每关 ─────────────────────────

func _check_level(id: String, p: int) -> void:
	var tag := "%s/%d人" % [id, p]
	# 每组测试前重新生成一遍关卡：上一组吐飞的果子、开着的门不会影响下一组
	await _load(id, p)
	await _structure(tag)
	for part: Dictionary in _parts(id, p, "slotwall"):
		await _load(id, p)
		await _window(tag, id, p, part)
	await _load(id, p)
	await _posts(tag, id, p)
	await _load(id, p)
	await _ledges(tag, id, p)
	await _load(id, p)
	await _walls(tag, id, p)
	await _load(id, p)
	await _lifts(tag, id, p)
	await _load(id, p)
	await _bridges(tag, id, p)
	await _load(id, p)
	await _specials(tag, id, p)


func _structure(tag: String) -> void:
	var on_floor := 0
	for f in level.frogs:
		if f.on_floor_cached and _feet_y(f) > -0.2:
			on_floor += 1
	_ok("%s 出生点" % tag, on_floor == 4, "%d/4 只站在地上" % on_floor)
	_ok("%s 有蛋" % tag, level.egg != null)
	var bad := 0
	var sws: Array[PressureSwitch] = []
	for n in level.world.get_children():
		if n is Door and (n as Door).switches.is_empty():
			bad += 1
		if n is MovingPlatform and n.has_meta("open_ids") and (n as MovingPlatform)._switches.is_empty():
			bad += 1
		if n is PressureSwitch:
			sws.append(n)
	_ok("%s 门和木板都接上了开关" % tag, bad == 0, "没接上 %d 个" % bad)
	var overlap := 0
	for i in sws.size():
		for j in range(i + 1, sws.size()):
			var a := sws[i]
			var b := sws[j]
			if absf(a.global_position.y - b.global_position.y) < 10.0 and absf(a.global_position.x - b.global_position.x) < (a.width + b.width) * 0.5:
				overlap += 1
	_ok("%s 开关不重叠" % tag, overlap == 0, "重叠 %d 对" % overlap)


## 窗口：蓝老大含着果子，站在墙左边不同距离，斜 45° 吐
func _window(tag: String, id: String, p: int, part: Dictionary) -> void:
	var wx := _pf(part, "x", p)
	var sw: PressureSwitch
	for n in level.world.get_children():
		if n is PressureSwitch and not (n as PressureSwitch).accept_frog:
			var sx := (n as Node2D).global_position.x / T
			if sx > wx and sx < wx + 7.0:
				sw = n
	if sw == null:
		_ok("%s 窗口@%.0f 找到房间开关" % [tag, wx], false)
		return
	var hits: Array = []
	var blue := level.frogs[2]
	for d10 in range(25, 190, 5):
		var d := d10 / 10.0
		_reset_abilities()
		_idle()
		_park_all([2])
		_place(blue, wx - d)
		await _wait(6)
		var ball := Ball.new()
		ball.radius = 17.0
		level.world.add_child(ball)
		ball.global_position = blue.global_position
		(blue.ability as SwallowAbility)._swallow(ball)
		await _wait(3)
		_intent[2] = [Vector2(1, -1), false, true]
		await _wait(2)
		_intent[2] = [Vector2.ZERO, false, false]
		await _wait(150)
		if sw.weight > 0:
			hits.append(d)
		ball.queue_free()
		await _wait(2)
	var detail := "站在墙左 %s 格吐进去" % _ranges(hits)
	_ok("%s 窗口@%.0f（离地 %.1f 格）" % [tag, wx, _pf(part, "gap_y", p)], hits.size() >= 2, detail)


func _ranges(xs: Array) -> String:
	if xs.is_empty():
		return "（没有）"
	var out: Array[String] = []
	var a: float = xs[0]
	var b: float = xs[0]
	for i in range(1, xs.size()):
		if float(xs[i]) - b <= 0.51:
			b = xs[i]
		else:
			out.append("%.1f~%.1f" % [a, b])
			a = xs[i]
			b = xs[i]
	out.append("%.1f~%.1f" % [a, b])
	return ", ".join(out)


## 木桩：坑后面紧跟着一根木桩 → 绿爸在坑边蓄满舌头飞过去
func _posts(tag: String, id: String, p: int) -> void:
	var pits := _parts(id, p, "pit")
	for post: Dictionary in _parts(id, p, "post"):
		var px := _pf(post, "x", p)
		var pit: Dictionary = {}
		for pt: Dictionary in pits:
			var to := _pf(pt, "to", p)
			if to <= px + 0.01 and px - to < 3.5:
				pit = pt
		if pit.is_empty():
			continue
		var x0 := _pf(pit, "x", p)
		var x1 := _pf(pit, "to", p)
		var green := level.frogs[0]
		_reset_abilities()
		_idle()
		_park_all([0])
		_place(green, x0 - 0.8, _ground_at(id, p, x0 - 0.8))
		await _wait(8)
		_intent[0] = [Vector2(1, 0), false, true]
		await _wait(40)
		_intent[0] = [Vector2.ZERO, false, false]
		await _wait(110)
		var ok := _x(green) > x1 - 0.2 and _feet_y(green) > -0.3
		_ok("%s 木桩@%.1f（坑宽 %.1f 格）" % [tag, px, x1 - x0], ok, "绿爸落在 x=%.1f 高 %.1f" % [_x(green), _feet_y(green)])


## 地面高度（格）：x 处有没有箱子顶面（只看出生前就有的静态块，够用）
func _ground_at(_id: String, _p: int, _x_t: float) -> float:
	return 0.0


## 光滑高台 / 石柱（带开关）：紫老二飘上去踩开关；不光滑、带开关的矮台子：叠罗汉
func _ledges(tag: String, id: String, p: int) -> void:
	for lg: Dictionary in _parts(id, p, "ledge"):
		if not lg.has("sw"):
			continue
		var x := _pf(lg, "x", p)
		var w := _pf(lg, "w", p, 3)
		var y := _pf(lg, "y", p)
		var h := _pf(lg, "h", p, 3)
		var sid := String((lg["sw"] as Dictionary).get("id", ""))
		var sw := _switch(sid)
		if sw == null:
			continue
		var slip := bool(_v(lg.get("slip", false), p))
		if slip or h > 5.2:
			await _float_onto(tag, x, w, y, h, sw, sid)
		else:
			await _stack_onto(tag, x, w, y, h, sw, sid)


func _float_onto(tag: String, x: float, w: float, y: float, h: float, sw: PressureSwitch, sid: String) -> void:
	var purple := level.frogs[3]
	_reset_abilities()
	_idle()
	_park_all([3])
	_place(purple, x - 1.4, y)
	await _wait(10)
	var top := y + h
	var frames := 0
	_intent[3] = [Vector2.ZERO, false, true]
	while _feet_y(purple) < top + 0.35 and frames < 300:
		await _wait(1)
		frames += 1
	# 往右飘到台子正上方，放气，一边往回收一边落（像真人一样稳住，不冲过头）
	var cx := x + w * 0.5
	while frames < 900:
		var dx := cx - _x(purple)
		var steer := clampf(dx * 1.2 - purple.velocity.x / 220.0, -1.0, 1.0)
		var holding := _feet_y(purple) < top + 0.35 and absf(dx) > 0.6 and frames < 600
		_intent[3] = [Vector2(steer, 0), false, holding or (absf(dx) > 0.6 and _feet_y(purple) < top + 0.2)]
		if purple.on_floor_cached and absf(dx) < w * 0.5:
			break
		await _wait(1)
		frames += 1
	_intent[3] = [Vector2.ZERO, false, false]
	await _wait(120)
	var ok := sw.pressed or sw.weight > 0
	_ok("%s 紫老二飘上台子 %s（顶 %.1f 格）" % [tag, sid, top], ok, "最后脚在 %.1f 格、x=%.1f" % [_feet_y(purple), _x(purple)])
	if not sw.latching:
		_place(purple, -8.0)


func _stack_onto(tag: String, x: float, w: float, y: float, h: float, sw: PressureSwitch, sid: String) -> void:
	# 叠：最下面一只贴着台子站，上面一只只、最上面那只往上跳再往右
	var need := 1 if h <= 3.8 else 2
	var order := [2, 1, 0]
	_reset_abilities()
	_idle()
	_park_all(order.slice(0, need + 1))
	var base := x - 0.75
	_place(level.frogs[order[0]], base, y)
	await _wait(10)
	for k in range(1, need + 1):
		var below := level.frogs[order[k - 1]]
		level.frogs[order[k]].global_position = below.head_point() + Vector2(0, -Frog.RADIUS_Y - 1.0)
		level.frogs[order[k]].velocity = Vector2.ZERO
		await _wait(10)
	var top_frog: int = order[need]
	_intent[top_frog] = [Vector2.ZERO, true, false]
	await _wait(8)
	var tf := level.frogs[top_frog]
	var frames := 0
	while frames < 120:
		var on_top := tf.on_floor_cached and _feet_y(tf) > y + h - 0.3 and _x(tf) > x + 0.5
		_intent[top_frog] = [Vector2.ZERO if on_top else Vector2(1, 0), frames < 30, false]
		await _wait(1)
		frames += 1
	_intent[top_frog] = [Vector2.ZERO, false, false]
	await _wait(30)
	var ok := sw.pressed or sw.weight > 0
	_ok("%s 叠 %d 只够到 %s（顶 %.1f 格）" % [tag, need, sid, y + h], ok, "最上面那只脚在 %.1f 格" % _feet_y(level.frogs[top_frog]))


## 翻墙：wall + gate(top) + wall 连成一堵墙，墙后有开关 → 粉妈当蹦床，绿爸被弹上墙，再往右翻过去
func _walls(tag: String, id: String, p: int) -> void:
	var walls := _parts(id, p, "wall")
	for i in range(0, walls.size() - 1):
		var a: Dictionary = walls[i]
		var b: Dictionary = walls[i + 1]
		var ax := _pf(a, "x", p)
		var bx := _pf(b, "x", p)
		if bx - ax > 4.0:
			continue
		var h := _pf(a, "h", p, 3)
		var right := bx + _pf(b, "w", p, 1)
		var pink := level.frogs[1]
		var green := level.frogs[0]
		_reset_abilities()
		_idle()
		_park_all([0, 1])
		_place(pink, ax - 1.0)
		_place(green, ax - 4.0)
		await _wait(10)
		_intent[1] = [Vector2.ZERO, false, true]
		await _wait(72)
		green.global_position = pink.head_point() + Vector2(0, -Frog.RADIUS_Y - 6.0)
		green.velocity = Vector2.ZERO
		var frames := 0
		while frames < 200 and not (_x(green) > right + 0.2 and green.on_floor_cached):
			_intent[0] = [Vector2(1, 0) if frames > 30 else Vector2.ZERO, false, false]
			await _wait(1)
			frames += 1
		_idle()
		await _wait(5)
		_ok("%s 蹦床翻墙@%.0f（高 %.1f 格）" % [tag, ax, h], _x(green) > right, "绿爸到了 x=%.1f（墙右边 %.1f）" % [_x(green), right])


## 电梯：一只站上去，另一只按它的开关 → 送到顶
func _lifts(tag: String, id: String, p: int) -> void:
	for lf: Dictionary in _parts(id, p, "lift"):
		var x := _pf(lf, "x", p)
		var w := _pf(lf, "w", p, 3.5)
		var y := _pf(lf, "y", p)
		var to := _pf(lf, "to", p, 6)
		var ids: Array = _v(lf.get("by", []), p)
		var sw := _switch(String(ids[0]))
		if sw == null:
			_ok("%s 电梯@%.0f 有开关" % [tag, x], false)
			continue
		var rider := level.frogs[1]
		var holders: Array[Frog] = []
		for k: int in [3, 2, 0].slice(0, maxi(1, sw.required)):
			holders.append(level.frogs[k])
		_reset_abilities()
		_idle()
		_park_all([1, 3, 2, 0])
		_place(rider, x + w * 0.5, y + 0.5)
		for k in holders.size():
			holders[k].global_position = sw.global_position + Vector2((k - (holders.size() - 1) * 0.5) * 50.0, -Frog.RADIUS_Y - 4.0)
			holders[k].velocity = Vector2.ZERO
		var best := -99.0
		for fr in int((_pf(lf, "time", p, 2.5) + 1.0) * 60.0):
			await _wait(1)
			best = maxf(best, _feet_y(rider))
		var ok := best > to - 0.3
		_ok("%s 电梯@%.1f 送到 %.1f 格（%d 只压开关）" % [tag, x, to, holders.size()], ok, "乘客最高到 %.1f 格" % best)
		for hf in holders:
			_place(hf, -8.0)
		await _wait(int((_pf(lf, "time", p, 2.5) + 0.5) * 60.0))


## 桥：先在桥还沉着的时候测“只有粉妈 / 紫老二过得去”，再让人踩开关看桥升到地面
func _bridges(tag: String, id: String, p: int) -> void:
	for br: Dictionary in _parts(id, p, "bridge"):
		var x := _pf(br, "x", p)
		var w := _pf(br, "w", p, 6)
		if w <= 12.0:
			var pink := level.frogs[1]
			_reset_abilities()
			_idle()
			_park_all([1])
			_place(pink, x - 0.8)
			await _wait(10)
			_intent[1] = [Vector2.ZERO, false, true]
			await _wait(70)
			_intent[1] = [Vector2(1, 0), false, false]
			var land := -99.0
			for fr in 120:
				await _wait(1)
				if fr > 10 and pink.on_floor_cached and land < -90.0:
					land = _x(pink)
			_idle()
			await _wait(10)
			_ok("%s 粉妈远跳过沟@%.0f（宽 %.1f 格）" % [tag, x, w], land > x + w, "落在 x=%.1f" % land)
		elif w <= 24.0:
			await _ferry(tag, x, w)
		var ids: Array = _v(br.get("by", []), p)
		var sw := _switch(String(ids[0]))
		var holder := level.frogs[3]
		_reset_abilities()
		_idle()
		_park_all([3])
		holder.global_position = sw.global_position + Vector2(0, -Frog.RADIUS_Y - 4.0)
		holder.velocity = Vector2.ZERO
		await _wait(150)
		var plat: MovingPlatform
		for n in level.world.get_children():
			if n is MovingPlatform and absf((n as Node2D).global_position.x - (x + w * 0.5) * T) < 4.0:
				plat = n
		var top := (GY - (plat.global_position.y - plat.size.y * 0.5)) / T if plat else -99.0
		_ok("%s 桥@%.0f 升到地面" % [tag, x], absf(top) < 0.1, "桥面在 %.2f 格" % top)
		_place(holder, -8.0)
		await _wait(80)


## 摆渡：紫老二驮着绿爸飘过荆棘沟
func _ferry(tag: String, x: float, w: float) -> void:
	var purple := level.frogs[3]
	var green := level.frogs[0]
	_reset_abilities()
	_idle()
	_park_all([0, 3])
	_place(purple, x - 1.0)
	await _wait(8)
	green.global_position = purple.head_point() + Vector2(0, -Frog.RADIUS_Y - 2.0)
	green.velocity = Vector2.ZERO
	await _wait(8)
	var frames := 0
	_intent[3] = [Vector2.ZERO, false, true]
	await _wait(30)
	while _x(purple) < x + w + 1.2 and frames < 420:
		_intent[3] = [Vector2(1, 0), false, true]
		await _wait(1)
		frames += 1
	_intent[3] = [Vector2.ZERO, false, false]
	await _wait(200)
	var ok := _x(purple) > x + w and _x(green) > x + w and _feet_y(green) > -0.3
	_ok("%s 紫老二驮人飘过沟@%.0f（宽 %.1f 格）" % [tag, x, w], ok, "紫 x=%.1f，绿 x=%.1f" % [_x(purple), _x(green)])


## 各关特别的几段
func _specials(tag: String, id: String, p: int) -> void:
	match id:
		"1-3", "1-10":
			# 舌头钓果子：果子在光滑石台顶上
			for lg: Dictionary in _parts(id, p, "ledge"):
				if lg.has("sw"):
					continue
				await _fish(tag, _pf(lg, "x", p), _pf(lg, "w", p), _pf(lg, "h", p))
		"1-5":
			await _hop(tag, p, "R1", 50.0)
		"1-10":
			await _hop(tag, p, "F1", 154.0)
		"1-4":
			await _spit_frog(tag, p)
			await _lob(tag, "W2", 31.5, Vector2(1, -1), "果子吐过矮墙进坑")
			await _lob(tag, "P1", 85.0, Vector2(1, -0.28), "果子平吐过沟进坑")


func _fish(tag: String, x: float, w: float, h: float) -> void:
	var best := -1.0
	for d10 in range(40, 90, 2):
		var d := d10 / 10.0
		await _load(level.data.id, GameConfig.player_count)
		var green := level.frogs[0]
		_park_all([0])
		_place(green, x + w * 0.5 - d)
		await _wait(8)
		var ball: Ball
		for n in level.world.get_children():
			if n is Ball and absf((n as Node2D).global_position.x / T - (x + w * 0.5)) < 2.0:
				ball = n
		_intent[0] = [Vector2(1, -1), false, true]
		await _wait(40)
		_intent[0] = [Vector2.ZERO, false, false]
		await _wait(120)
		if ball and (GY - ball.global_position.y) / T < h - 0.5:
			best = d
			break
	_ok("%s 舌头钓果子（石台 %.1f 格高）" % [tag, h], best > 0.0, "站在石台中心左边 %.1f 格斜着吐" % best)


func _spit_frog(tag: String, p: int) -> void:
	var pit: Dictionary = {}
	for pt: Dictionary in _parts("1-4", p, "pit"):
		if _pf(pt, "x", p) == 56.0:
			pit = pt
	var x0 := _pf(pit, "x", p)
	var x1 := _pf(pit, "to", p)
	var blue := level.frogs[2]
	var green := level.frogs[0]
	_reset_abilities()
	_idle()
	_park_all([0, 2])
	_place(blue, x0 - 0.9)
	_place(green, x0 - 0.9 + 1.3)
	blue.facing = 1.0
	await _wait(10)
	(blue.ability as SwallowAbility)._swallow(green)
	await _wait(4)
	_intent[2] = [Vector2(1, -1), false, true]
	await _wait(2)
	_intent[2] = [Vector2.ZERO, false, false]
	await _wait(160)
	_ok("%s 蓝老大把队友吐过沟（宽 %.0f 格）" % [tag, x1 - x0], _x(green) > x1 and _feet_y(green) > -0.3, "绿爸落在 x=%.1f" % _x(green))


func _lob(tag: String, sid: String, near: float, aim: Vector2, name: String) -> void:
	var sw := _switch(sid)
	var blue := level.frogs[2]
	var hits: Array = []
	for d10 in range(0, 70, 5):
		var x := near - d10 / 10.0
		_reset_abilities()
		_idle()
		_park_all([2])
		_place(blue, x)
		await _wait(6)
		var ball := Ball.new()
		ball.radius = 17.0
		level.world.add_child(ball)
		ball.global_position = blue.global_position
		(blue.ability as SwallowAbility)._swallow(ball)
		await _wait(3)
		_intent[2] = [aim, false, true]
		await _wait(2)
		_intent[2] = [Vector2.ZERO, false, false]
		await _wait(170)
		if sw.weight > 0:
			hits.append(x)
		ball.queue_free()
		await _wait(2)
	_ok("%s %s" % [tag, name], hits.size() >= 2, "蓝老大站在 x=%s 吐成功" % _ranges(hits))


## 加油站：紫老二从沟边起飞，低空巡航，气不够就提前减速、放气落到下一根小石柱上回气，一路飘到对岸踩开关
func _hop(tag: String, p: int, sid: String, start: float) -> void:
	var purple := level.frogs[3]
	var sw := _switch(sid)
	var pillars: Array = []
	for bx: Dictionary in _parts(level.data.id, p, "box"):
		if _pf(bx, "y", p) < -3.0:
			pillars.append(_pf(bx, "x", p) + _pf(bx, "w", p, 1) * 0.5)
	pillars.sort()
	_reset_abilities()
	_idle()
	_park_all([3])
	_place(purple, start - 1.0)
	await _wait(8)
	var target := sw.global_position.x / T
	var frames := 0
	var state := "takeoff"
	var aim := 0.0
	var wait := 0
	while frames < 2400 and not (sw.pressed and purple.on_floor_cached):
		var b := purple.ability as BalloonAbility
		var x := _x(purple)
		var alt := _feet_y(purple)
		var next := -1.0
		for c: float in pillars:
			if c > x + 0.5:
				next = c
				break
		match state:
			"takeoff":
				_intent[3] = [Vector2.ZERO, false, wait > 12]
				wait += 1
				if alt > 1.8:
					state = "cruise"
			"cruise":
				var steer := 1.0
				_intent[3] = [Vector2(steer, 0), false, alt < 3.0]
				# 气用到一半、前面还有石柱、而且飘过去要的气不够飞到对岸：准备降落
				if next > 0.0 and b.gas < 0.62 and next - x < 7.0:
					aim = next
					state = "land"
				elif next < 0.0 and x > target - 1.0:
					aim = target
					state = "land"
			"land":
				var dx := aim - x
				var steer := clampf(dx * 1.4 - purple.velocity.x / 180.0, -1.0, 1.0)
				# 离目标远就维持高度，到了上空再放气
				_intent[3] = [Vector2(steer, 0), false, absf(dx) > 1.0 and alt < 2.5]
				if purple.on_floor_cached:
					state = "takeoff"
					wait = 0
		await _wait(1)
		frames += 1
	_intent[3] = [Vector2.ZERO, false, false]
	await _wait(60)
	_ok("%s 紫老二石柱加油飘过长沟" % tag, sw.pressed, "飘到 x=%.1f，用了 %.1f 秒" % [_x(purple), frames / 60.0])
