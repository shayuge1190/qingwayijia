extends Node
## 关卡巡览截图：真的进关（镜头、HUD 都在），把四只蛙依次摆到出生点、每个集合点、蛋前面，
## 每个位置截一张游戏画面，拼成一张图。看的是玩家实际看到的样子。
##   godot --path . res://scenes/tests/level_tour.tscn -- --levels=1-1 --players=4 --shot-dir=DIR

const T := 40.0

var _out := ""
var _ids: Array = []
var _players := 4


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-dir="):
			_out = a.substr("--shot-dir=".length())
		elif a.begins_with("--levels="):
			_ids = Array(a.substr("--levels=".length()).split(","))
		elif a.begins_with("--players="):
			_players = int(a.substr("--players=".length()))
	if _ids.is_empty():
		_ids = LevelData.ids()
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	for id: String in _ids:
		await _tour(id)
	print("[TOUR] done")
	get_tree().quit(0)


func _tour(id: String) -> void:
	GameConfig.player_count = _players
	var lv := Level.new()
	lv.data = LevelData.find(id)
	add_child(lv)
	await _wait(3)
	lv.router.enabled = false
	lv.manager.router = null
	lv.manager.max_spread = 1.0e9
	lv.hud._t = 10.0                     # 不显示开场标题
	for f in lv.frogs:
		f.auto_blink = false
	var stops: Array[Vector2] = [lv.spawn_points[0] + Vector2(70, 0)]
	for n in lv.world.get_children():
		if n is Checkpoint:
			stops.append((n as Node2D).global_position + Vector2(40, -Frog.RADIUS_Y - 4.0))
	if lv.egg:
		stops.append(lv.egg.global_position + Vector2(-320, 0))
	var shots: Array[Image] = []
	for s in stops:
		for i in lv.frogs.size():
			var f := lv.frogs[i]
			f.global_position = Vector2(s.x - 90.0 + i * 60.0, s.y - 40.0)
			f.velocity = Vector2.ZERO
			f.input.clear()
		lv.camera.snap()
		await _wait(40)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		shots.append(img)
	var cols := 2
	var rows := int(ceil(shots.size() / float(cols)))
	var sheet := Image.create(640 * cols + 6, 360 * rows + 6 * (rows - 1) + 30, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.2, 0.22, 0.26))
	for k in shots.size():
		var im := shots[k]
		im.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i((k % cols) * 646, 30 + (k / cols) * 366))
	var path := "%s/tour_%s_p%d.png" % [_out, id, _players]
	sheet.save_png(path)
	print("[TOUR] ", path, " ", shots.size(), " 张")
	lv.queue_free()
	await _wait(3)
