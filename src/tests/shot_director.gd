class_name ShotDirector
extends Node
## 美术验收用的“自动截图导演”（只在命令行带 --shot-dir=... 时启用，正常游戏不加载）。
## 按预设机位把四蛙摆到关卡各段、按脚本按键触发能力，等画面稳定后截图存 PNG，然后退出。
## 用法：godot --path . -- --shot-dir=/abs/out [--shot-only=name]

var level: Level
var out_dir := ""
var only := ""

var _shots: Array[Dictionary] = []
var _idx := -1
var _frame := 0
var _wait := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-dir="):
			out_dir = a.substr("--shot-dir=".length())
		elif a.begins_with("--shot-only="):
			only = a.substr("--shot-only=".length())
	DirAccess.make_dir_recursive_absolute(out_dir)
	_build_shots()
	level.router.enabled = false
	level.manager.router = null
	_next()


## 每个机位：x 站位中心；xs 四蛙相对站位；frames 等待帧数；
## input(i, frame) 返回 [move, jump, ability]；special 额外布置
func _build_shots() -> void:
	_shots = [
		{"name": "01_start", "x": 300.0, "frames": 70},
		{"name": "02_abilities", "x": 560.0, "frames": 40, "input": func(i: int, _f: int) -> Array:
			match i:
				0: return [Vector2(1, -0.3), false, true]
				1: return [Vector2.ZERO, false, true]
				3: return [Vector2.ZERO, false, true]
			return [Vector2.ZERO, false, false]},
		{"name": "03_purple_gate", "x": 1420.0, "frames": 70},
		{"name": "04_canyon", "x": 1960.0, "frames": 70},
		{"name": "05_wall", "x": 2760.0, "frames": 70},
		{"name": "06_slot", "x": 3300.0, "frames": 70},
		{"name": "07_egg", "x": 4230.0, "frames": 70},
		# 拔河：绿爸点一下舌头打中右边的粉妈
		{"name": "08_tug", "x": 900.0, "xs": [-60.0, 70.0, -200.0, -280.0], "frames": 150, "input": func(i: int, f: int) -> Array:
			if i == 0:
				return [Vector2(1, 0), f == 100 or f == 130, f < 6]
			if i == 1:
				return [Vector2.ZERO, f == 115, false]
			return [Vector2.ZERO, false, false]},
		# 蓝老大吞下紫老二再往右上吐出去
		{"name": "09_spit", "x": 900.0, "xs": [-300.0, -200.0, -20.0, 30.0], "frames": 72, "input": func(i: int, f: int) -> Array:
			if i == 2:
				return [Vector2(1, -0.6) if f > 40 else Vector2(1, 0), false, f == 4 or f == 62]
			return [Vector2.ZERO, false, false]},
		# 紫老二变气球驮着绿爸
		{"name": "10_balloon", "x": 900.0, "xs": [0.0, -200.0, -300.0, 0.0], "frames": 90, "stack": [0, 3], "input": func(i: int, _f: int) -> Array:
			if i == 3:
				return [Vector2(0.4, 0), false, true]
			return [Vector2.ZERO, false, false]},
		{"name": "11_help", "x": 300.0, "frames": 20, "special": "help"},
		# 拔河结束：粉妈（输）被扯到绿爸身边
		{"name": "13_tug_done", "x": 900.0, "xs": [-60.0, 70.0, -200.0, -280.0], "frames": 380, "input": func(i: int, f: int) -> Array:
			if i == 0:
				return [Vector2(1, 0), false, f < 6]
			return [Vector2.ZERO, false, false]},
		# 绿爸在峡谷边蓄满力，舌头粘住对岸木桩飞过去（中途 / 落地）
		{"name": "14_zip", "x": 2046.0, "xs": [0.0, -70.0, -140.0, -210.0], "frames": 50, "input": func(i: int, f: int) -> Array:
			if i == 0:
				return [Vector2(1, 0), false, f < 40]
			return [Vector2.ZERO, false, false]},
		{"name": "15_zip_done", "x": 2046.0, "xs": [0.0, -70.0, -140.0, -210.0], "frames": 110, "input": func(i: int, f: int) -> Array:
			if i == 0:
				return [Vector2(1, 0) if f < 40 else Vector2.ZERO, false, f < 40]
			return [Vector2.ZERO, false, false]},
		# 过关横幅放最后（之后不能再拍别的）
		{"name": "16_win", "x": 4230.0, "frames": 50, "special": "win"},
	]
	if only != "":
		_shots = _shots.filter(func(s: Dictionary) -> bool: return s.name == only)


func _next() -> void:
	_idx += 1
	if _idx >= _shots.size():
		print("[SHOT] done %d" % _shots.size())
		get_tree().quit(0)
		return
	var s: Dictionary = _shots[_idx]
	var gy: float = level.ground_y
	var xs: Array = s.get("xs", [-110.0, -35.0, 40.0, 115.0])
	# 清掉上一个机位残留的拔河 / 舌头 / 嘴里的东西
	for f: Frog in level.frogs:
		if f.ability is TongueAbility:
			var tg := f.ability as TongueAbility
			if tg.tug:
				tg.tug._release()
				tg.tug = null
			tg._reset()
		f.external_lock = false
		f.control_scale = 1.0
		if not f.active:
			f.set_swallowed(false)
	for f: Frog in level.frogs:
		if f.ability is SwallowAbility:
			(f.ability as SwallowAbility).held = null
	for i in level.frogs.size():
		var f: Frog = level.frogs[i]
		f.global_position = Vector2(float(s.x) + float(xs[i]), gy - Frog.RADIUS_Y - 1.0)
		f.velocity = Vector2.ZERO
		f.facing = 1.0
		f.auto_blink = false          # 截图不拍随机眨眼那一帧
		f.blink = 0.0
	if s.has("stack"):
		var top: Frog = level.frogs[s.stack[0]]
		var bottom: Frog = level.frogs[s.stack[1]]
		top.global_position = bottom.head_point() + Vector2(0, -Frog.RADIUS_Y - 2.0)
	level.hud._help = s.get("special", "") == "help"
	if s.get("special", "") == "win":
		level.win(level.frogs[0])
	_frame = 0
	_wait = int(s.frames)
	level.camera.snap()


func _physics_process(_delta: float) -> void:
	if _idx < 0 or _idx >= _shots.size():
		return
	var s: Dictionary = _shots[_idx]
	var fn: Callable = s.get("input", Callable())
	for i in level.frogs.size():
		var inp: Array = [Vector2.ZERO, false, false]
		if fn.is_valid():
			inp = fn.call(i, _frame)
		level.frogs[i].input.connected = i < 2
		level.frogs[i].input.apply(inp[0], inp[1], inp[2])
	_frame += 1
	if _frame == _wait:
		_capture.call_deferred()


func _capture() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	# canvas_items 拉伸：画面已经按窗口分辨率（1280x720）渲染，矢量青蛙是清晰的，直接存；
	# 万一窗口比 1280 小（无头环境等），才按最近邻放大到 1280 宽方便看
	if img.get_width() < 1280:
		var k := int(ceil(1280.0 / img.get_width()))
		img.resize(img.get_width() * k, img.get_height() * k, Image.INTERPOLATE_NEAREST)
	var path := "%s/%s.png" % [out_dir, _shots[_idx].name]
	img.save_png(path)
	print("[SHOT] saved ", path)
	_next()
