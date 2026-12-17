extends Node
## headless：关卡期新加的合作机制
##  1. 人少换蛙：设备第一次有输入才加入、自动分到没人控制的蛙；换蛙跳过别人控制的蛙
##  2. 没人控制的蛙落在屏幕外会跟上来，屏幕里的不动
##  3. 集合点：碰到后全家复活点挪过去
##  4. 门：任意一个开关 / 松开后还开几秒
##  5. 木板：hold（按住去、松开回）/ latch（按一下开到底）/ start（按一下开始来回）
##  6. 果子掉进荆棘回到原位
##  7. 选关 → 进关 → 下一关 → 回选关
##   godot --headless --path . --fixed-fps 60 res://scenes/tests/coop_test.tscn

const T := 40.0
const GY := 560.0

var _pass := 0
var _total := 0


func _ready() -> void:
	_run.call_deferred()


func _ok(name: String, cond: bool, detail := "") -> void:
	_total += 1
	if cond:
		_pass += 1
	print("[COOP] %s : %s %s" % [name, "PASS" if cond else "FAIL", detail])


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	_router()
	await _catch_up()
	await _checkpoint_and_doors()
	await _platforms()
	await _ball_reset()
	await _menu_flow()
	print("[COOP] 通过 %d/%d" % [_pass, _total])
	get_tree().quit(0 if _pass == _total else 1)


func _router() -> void:
	var r := InputRouter.new()
	r.frog_count = 4
	r._join("kb1")
	_ok("键盘1 加入后控制第 1 只", int(r.targets["kb1"]) == 0)
	r.targets["pad7"] = 0
	r._join("pad7")
	_ok("手柄加入时第 1 只有人了 → 分到第 2 只", int(r.targets["pad7"]) == 1, "→ %d" % int(r.targets["pad7"]))
	r.swap("kb1")
	_ok("键盘1 换蛙跳过手柄控制的第 2 只 → 第 3 只", int(r.targets["kb1"]) == 2, "→ %d" % int(r.targets["kb1"]))
	r.swap("kb1")
	r.swap("kb1")
	_ok("再换两次绕回第 1 只", int(r.targets["kb1"]) == 0, "→ %d" % int(r.targets["kb1"]))
	_ok("没加入的键盘2 不算占着第 2 只以外的蛙", not r._taken(1, "pad7") and r._taken(1, "kb1"))
	r.free()


func _make_level(data: Dictionary) -> Level:
	GameConfig.player_count = 2
	var lv := Level.new()
	lv.data = data
	add_child(lv)
	return lv


func _catch_up() -> void:
	var lv := _make_level({"id": "t1", "floor": [-12, 200], "spawn": [2, 0], "parts": [{"t": "egg", "x": 190}]})
	await _wait(5)
	lv.router.enabled = false
	lv.manager.router = null
	var leader := lv.frogs[0]
	var idle_near := lv.frogs[1]
	var idle_far := lv.frogs[2]
	var lead_on := true
	# 只有 0 号有人控制，一直往右走
	for f in 300:
		for i in 4:
			lv.frogs[i].input.connected = i == 0
			lv.frogs[i].input.apply(Vector2(1, 0) if i == 0 else Vector2.ZERO, false, false)
		if f == 1:
			idle_near.global_position = Vector2(leader.global_position.x - 200, idle_near.global_position.y)
		await _wait(1)
	var gap_far := absf(idle_far.global_position.x - leader.global_position.x)
	_ok("落后太远的没人控制的蛙跟上来了", gap_far < CoopCamera.ZOOM * 2000.0, "离领头的 %.0f" % gap_far)
	# 屏幕里的不动：领头的站住，放一只在 300 外
	idle_near.global_position = leader.global_position + Vector2(-300, 0)
	var before := idle_near.global_position
	for f in 60:
		for i in 4:
			lv.frogs[i].input.connected = i == 0
			lv.frogs[i].input.apply(Vector2.ZERO, false, false)
		await _wait(1)
	_ok("屏幕里没人控制的蛙原地待着", idle_near.global_position.distance_to(before) < 4.0)
	lead_on = false
	lv.queue_free()
	await _wait(2)


func _checkpoint_and_doors() -> void:
	var lv := _make_level({"id": "t2", "floor": [-12, 120], "spawn": [2, 0], "parts": [
		{"t": "checkpoint", "x": 20},
		{"t": "switch", "id": "a", "x": 40, "latch": false},
		{"t": "switch", "id": "b", "x": 46, "latch": false},
		{"t": "door", "x": 50, "open": ["a", "b"], "any": true},
		{"t": "switch", "id": "c", "x": 60, "latch": false},
		{"t": "door", "x": 66, "open": ["c"], "linger": 2.0},
		{"t": "egg", "x": 110},
	]})
	await _wait(5)
	lv.router.enabled = false
	lv.manager.router = null
	lv.manager.max_spread = 1e9
	var f := lv.frogs[0]
	f.global_position = Vector2(20 * T, GY - 30)
	await _wait(10)
	var resp: Vector2 = lv.frogs[3].get_meta("respawn", Vector2.ZERO)
	_ok("碰到集合点，别的蛙的复活点也挪过来", absf(resp.x - 20 * T) < 120.0, "x=%.0f" % resp.x)
	var doors: Array[Door] = []
	for n in lv.world.get_children():
		if n is Door:
			doors.append(n)
	f.global_position = Vector2(46 * T, GY - 30)
	await _wait(10)
	_ok("任意一个开关就开的门：只踩 b 也开", doors[0]._open)
	f.global_position = Vector2(60 * T, GY - 30)
	await _wait(10)
	_ok("延时门：踩着时开", doors[1]._open)
	f.global_position = Vector2(30 * T, GY - 30)
	await _wait(60)
	_ok("延时门：松开 1 秒后还开着", doors[1]._open)
	await _wait(90)
	_ok("延时门：松开 2.5 秒后关上", not doors[1]._open)
	lv.queue_free()
	await _wait(2)


func _platforms() -> void:
	var lv := _make_level({"id": "t3", "floor": [-12, 120], "spawn": [2, 0], "parts": [
		{"t": "switch", "id": "h", "x": 10, "latch": false},
		{"t": "platform", "x": 20, "y": 3, "w": 3, "to": [0, 3], "time": 1.0, "mode": "hold", "by": ["h"]},
		{"t": "switch", "id": "l", "x": 40, "latch": false},
		{"t": "platform", "x": 50, "y": 3, "w": 3, "to": [0, 3], "time": 1.0, "mode": "latch", "by": ["l"]},
		{"t": "switch", "id": "s", "x": 70, "latch": false},
		{"t": "platform", "x": 80, "y": 3, "w": 3, "to": [0, 3], "time": 1.0, "mode": "start", "by": ["s"]},
		{"t": "egg", "x": 110},
	]})
	await _wait(5)
	lv.router.enabled = false
	lv.manager.router = null
	lv.manager.max_spread = 1e9
	var plats: Array[MovingPlatform] = []
	for n in lv.world.get_children():
		if n is MovingPlatform:
			plats.append(n)
	var f := lv.frogs[0]
	var g := lv.frogs[1]
	_ok("木板没按开关时都在起点", plats[0]._t == 0.0 and plats[1]._t == 0.0 and plats[2]._t == 0.0)
	f.global_position = Vector2(10 * T, GY - 30)
	g.global_position = Vector2(40 * T, GY - 30)
	lv.frogs[2].global_position = Vector2(70 * T, GY - 30)
	await _wait(80)
	_ok("hold：按住时走到终点", plats[0]._t > 0.99)
	_ok("latch：按下开到终点", plats[1]._t > 0.99)
	f.global_position = Vector2(100 * T, GY - 30)
	g.global_position = Vector2(102 * T, GY - 30)
	lv.frogs[2].global_position = Vector2(104 * T, GY - 30)
	await _wait(80)
	_ok("hold：松开回到起点", plats[0]._t < 0.01)
	_ok("latch：松开也停在终点", plats[1]._t > 0.99)
	var t_a := plats[2]._t
	await _wait(20)
	_ok("start：按过一次以后一直来回", absf(plats[2]._t - t_a) > 0.05)
	lv.queue_free()
	await _wait(2)


func _ball_reset() -> void:
	var lv := _make_level({"id": "t4", "floor": [-12, 120], "spawn": [2, 0], "parts": [
		{"t": "pit", "x": 30, "to": 40}, {"t": "ball", "x": 20}, {"t": "egg", "x": 110},
	]})
	await _wait(5)
	lv.router.enabled = false
	lv.manager.router = null
	var ball: Ball
	for n in lv.world.get_children():
		if n is Ball:
			ball = n
	var home: Vector2 = ball.get_meta("respawn")
	ball.linear_velocity = Vector2(700, 0)
	await _wait(120)
	_ok("果子滚进荆棘坑会回到原位", ball.global_position.distance_to(home) < 60.0, "离原位 %.0f" % ball.global_position.distance_to(home))
	lv.queue_free()
	await _wait(2)


func _menu_flow() -> void:
	var main: Node = load("res://src/main.gd").new()
	GameConfig.level_id = ""
	add_child(main)
	await _wait(3)
	var menu: Menu
	for c in main.get_children():
		if c is Menu:
			menu = c
	_ok("没参数启动 → 选关界面", menu != null)
	if menu == null:
		return
	menu._focus = 3
	menu._confirm()
	await _wait(3)
	var lv: Level
	for c in main.get_children():
		if c is Level and not c.is_queued_for_deletion():
			lv = c
	_ok("选第一关 → 进 1-1", lv != null and String(lv.data.get("id", "")) == "1-1")
	lv.win(lv.frogs[0])
	lv._ask("next")
	await _wait(3)
	lv = null
	for c in main.get_children():
		if c is Level and not c.is_queued_for_deletion():
			lv = c
	_ok("过关后下一关 → 1-2", lv != null and String(lv.data.get("id", "")) == "1-2")
	lv._ask("menu")
	await _wait(3)
	menu = null
	for c in main.get_children():
		if c is Menu and not c.is_queued_for_deletion():
			menu = c
	_ok("Esc → 回到选关", menu != null)
	main.queue_free()
	await _wait(2)
