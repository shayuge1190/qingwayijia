class_name Level
extends Node2D
## 关卡基类：负责搭骨架（生成四蛙、输入、manager、镜头、HUD、过关/重开），
## 具体地形由子类的 build() 往 $World 里摆。
##
## 关卡按人数动态调整（2 人局把机关降规格）通过 scaled(...) 读 GameConfig.player_count。

const FrogScript := preload("res://src/frog/frog.gd")

var world: Node2D
var scenery: ScenicBackground
var manager: FrogManager
var router: InputRouter
var camera: CoopCamera
var hud: Hud
var frogs: Array[Frog] = []

var spawn_points: Array[Vector2] = []
var level_bounds := Rect2(-200, -1200, 5000, 2200)
var ground_y := 560.0            # 地面顶的世界 y，供背景把地平线对齐（子类在 build() 里设）
var _won := false


func _ready() -> void:
	scenery = ScenicBackground.new()
	scenery.name = "ScenicBackground"
	add_child(scenery)

	world = Node2D.new()
	world.name = "World"
	add_child(world)

	build()
	scenery.horizon_world = ground_y
	scenery.level_right = level_bounds.end.x

	_spawn_frogs()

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
	add_child(hud)
	hud.setup(frogs, router)

	if "--debug-polys" in OS.get_cmdline_user_args():
		DrawUtil.debug_polys = true
	if "--smoke" in OS.get_cmdline_user_args() or "--smoke" in OS.get_cmdline_args():
		router.enabled = false
		manager.router = null
		var bot := SmokeBot.new()
		bot.frogs = frogs
		add_child(bot)

	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-dir="):
			var director := ShotDirector.new()
			director.level = self
			add_child(director)
			break


## 子类实现：往 world 里加 Block / Door / Switch / Ball / Egg / Sign，
## 设置 spawn_points、level_bounds，连接 egg.reached → win。
func build() -> void:
	pass


func _spawn_frogs() -> void:
	var kinds := [Frog.Kind.GREEN, Frog.Kind.PINK, Frog.Kind.BLUE, Frog.Kind.PURPLE]
	var abilities := [
		TongueAbility.new(), ChargeJumpAbility.new(),
		SwallowAbility.new(), BalloonAbility.new(),
	]
	var n: int = GameConfig.frog_count
	for i in n:
		var f: Frog = FrogScript.new()
		var shape := CollisionShape2D.new()
		shape.name = "Shape"
		f.add_child(shape)
		world.add_child(f)
		f.global_position = spawn_points[i] if i < spawn_points.size() else Vector2(80 + i * 60, 0)
		f.set_meta("respawn", f.global_position)
		f.configure(kinds[i], abilities[i])
		frogs.append(f)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_R:
		get_tree().reload_current_scene()
	elif k.physical_keycode == KEY_F2:
		GameConfig.player_count = 2
		get_tree().reload_current_scene()
	elif k.physical_keycode == KEY_F4:
		GameConfig.player_count = 4
		get_tree().reload_current_scene()


func win(_by: Frog) -> void:
	if _won:
		return
	_won = true
	for f in frogs:
		f.happy = true
	hud.show_banner("找到蛋啦")


# ---- 子类建关用的便捷方法 ----

## 加一个节点到世界。pos 不传就保留节点自己的 position（Decor.make 已经设好）
func add_node(n: Node, pos: Variant = null) -> Node:
	if n is Node2D and pos != null:
		(n as Node2D).position = pos
	world.add_child(n)
	return n


## 一段地板/墙：以左上角 + 尺寸给出，内部转成中心
func add_box(top_left: Vector2, size: Vector2, color := Palette.FOREST_GROUND, sticky := true) -> Block:
	var b := Block.new()
	b.size = size
	b.color = color
	b.sticky = sticky
	world.add_child(b)
	b.global_position = top_left + size * 0.5
	return b


func add_floor(left_x: float, right_x: float, top_y: float, color := Palette.FOREST_GROUND, h := 160.0) -> Block:
	return add_box(Vector2(left_x, top_y), Vector2(right_x - left_x, h), color)


## 开关和它控制的门用同一种颜色（key 0 = 红，1 = 橙）
const KEY_COLORS := [[Palette.KEY_RED, Palette.KEY_RED_DARK], [Palette.KEY_AMBER, Palette.KEY_AMBER_DARK]]


func add_switch(pos: Vector2, required := 1, latching := true, accept_frog := true, accept_prop := true, key := 0) -> PressureSwitch:
	var s := PressureSwitch.new()
	s.required = _scaled_required(required)
	s.latching = latching
	s.accept_frog = accept_frog
	s.accept_prop = accept_prop
	s.color = KEY_COLORS[key][0]
	s.color_dark = KEY_COLORS[key][1]
	world.add_child(s)
	s.global_position = pos
	return s


func add_door(pos: Vector2, size: Vector2, switches: Array, key := 0) -> Door:
	var d := Door.new()
	d.size = size
	d.color = KEY_COLORS[key][0]
	d.color_dark = KEY_COLORS[key][1]
	world.add_child(d)
	d.global_position = pos
	d.watch(switches)
	return d


## 关卡里的提示字（pos = 文字块中心底边）
func add_hint(pos: Vector2, text: String, sub := "", frog_kind := -1) -> Hint:
	var h := Hint.new()
	h.text = text
	h.sub = sub
	h.frog_kind = frog_kind
	world.add_child(h)
	h.global_position = pos
	return h


func add_ball(pos: Vector2) -> Ball:
	var b := Ball.new()
	world.add_child(b)
	b.global_position = pos
	return b


func add_egg(pos: Vector2) -> Egg:
	var e := Egg.new()
	world.add_child(e)
	e.global_position = pos
	e.reached.connect(win)
	return e


## 2 人局把“需要的重量/开关数”降一档，保证两人也能过
func _scaled_required(required: int) -> int:
	if GameConfig.player_count <= 2 and required > 1:
		return maxi(1, required - 1)
	return required
