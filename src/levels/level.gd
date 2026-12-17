class_name Level
extends Node2D
## 一关：搭骨架（生成四蛙、输入、manager、镜头、HUD、过关/重开），地形由 LevelBuilder 按数据生成。
## 关卡数据在 LevelData 里（每关一个字典，含 2/3/4 人变体），这里不逐关手摆场景。
##
## 人数（GameConfig.player_count）只决定用哪套变体（机关降/升规格）；场上永远是四只蛙，
## 每关每只蛙都有高光。人比蛙少时，玩家按「换蛙」键切到没人控制的蛙（同《失落的维京人》/《三位一体》的做法）。

signal request(action: String)       # "restart" / "next" / "menu"：由 Main 处理

const FrogScript := preload("res://src/frog/frog.gd")
const KEY_COLORS := [[Palette.KEY_RED, Palette.KEY_RED_DARK], [Palette.KEY_AMBER, Palette.KEY_AMBER_DARK],
	[Palette.KEY_BLUE, Palette.KEY_BLUE_DARK]]

var data: Dictionary = {}
var world: Node2D
var scenery: ScenicBackground
var manager: FrogManager
var router: InputRouter
var camera: CoopCamera
var hud: Hud
var frogs: Array[Frog] = []
var egg: Egg
var title := ""
var subtitle := ""
var overview := false                # 只生成地形和蛙（关卡总览截图用），不接输入、镜头、HUD
var switch_ids := {}                 # 开关 id → PressureSwitch（检查 / 总览图用）

var spawn_points: Array[Vector2] = []
var level_bounds := Rect2(-200, -1200, 5000, 2200)
var ground_y := 560.0
var won := false


func _ready() -> void:
	scenery = ScenicBackground.new()
	scenery.name = "ScenicBackground"
	add_child(scenery)

	world = Node2D.new()
	world.name = "World"
	add_child(world)

	LevelBuilder.new(self).build(data, GameConfig.player_count)
	scenery.horizon_world = ground_y
	scenery.level_right = level_bounds.end.x

	_spawn_frogs()
	if overview:
		return

	router = InputRouter.new()
	router.frog_count = frogs.size()
	add_child(router)

	manager = FrogManager.new()
	manager.name = "FrogManager"
	add_child(manager)
	manager.setup(frogs, router)
	manager.kill_y = level_bounds.end.y + 200.0

	camera = CoopCamera.new()
	add_child(camera)
	camera.setup(manager, level_bounds)

	hud = Hud.new()
	hud.title = title
	hud.subtitle = subtitle
	hud.has_next = LevelData.next_id(String(data.get("id", ""))) != ""
	add_child(hud)
	hud.setup(frogs, router)

	var args := OS.get_cmdline_user_args()
	if "--debug-polys" in args:
		DrawUtil.debug_polys = true
	if "--smoke" in args or "--smoke" in OS.get_cmdline_args():
		router.enabled = false
		manager.router = null
		var bot := SmokeBot.new()
		bot.frogs = frogs
		add_child(bot)
	for a in args:
		if a.begins_with("--shot-dir=") and String(data.get("id", "")) == "test":
			var director := ShotDirector.new()
			director.level = self
			add_child(director)
			break


func _spawn_frogs() -> void:
	var kinds := [Frog.Kind.GREEN, Frog.Kind.PINK, Frog.Kind.BLUE, Frog.Kind.PURPLE]
	var abilities := [
		TongueAbility.new(), ChargeJumpAbility.new(),
		SwallowAbility.new(), BalloonAbility.new(),
	]
	for i in GameConfig.frog_count:
		var f: Frog = FrogScript.new()
		var shape := CollisionShape2D.new()
		shape.name = "Shape"
		f.add_child(shape)
		world.add_child(f)
		f.global_position = spawn_points[i] if i < spawn_points.size() else Vector2(80 + i * 60, 0)
		f.set_meta("respawn", f.global_position)
		f.last_ground = f.global_position
		f.configure(kinds[i], abilities[i])
		frogs.append(f)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_R:
			_ask("restart")
		KEY_ESCAPE:
			_ask("menu")
		KEY_F2, KEY_F3, KEY_F4:
			GameConfig.player_count = {KEY_F2: 2, KEY_F3: 3, KEY_F4: 4}[k.physical_keycode]
			_ask("restart")
		KEY_ENTER, KEY_KP_ENTER:
			if won:
				_ask("next")


func _unhandled_input(event: InputEvent) -> void:
	# 手柄：过关后按 A 进下一关
	var jb := event as InputEventJoypadButton
	if won and jb and jb.pressed and jb.button_index == JOY_BUTTON_A:
		_ask("next")


func _ask(action: String) -> void:
	if not request.get_connections().is_empty():
		request.emit(action)
	elif action == "restart":
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file("res://scenes/main.tscn")


func win(_by: Frog) -> void:
	if won:
		return
	won = true
	for f in frogs:
		f.happy = true
	if hud:
		hud.show_banner("找到蛋啦")
