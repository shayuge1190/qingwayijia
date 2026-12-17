extends Node
## 启动脚本：主场景只有一个空根节点 + 这个脚本，其余全部用代码创建。
##   没参数          → 选关界面
##   --level=1-3     → 直接进这一关（截图、测试用）；--players=2 选人数变体
##   --shot-dir=...  → 不带 --level 时进原型测试关跑截图导演
## 关卡之间不重载场景：Level 发 request("restart"/"next"/"menu")，这里换节点。

var _current: Node


func _ready() -> void:
	RenderingServer.set_default_clear_color(Palette.BG)
	var level_arg := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			level_arg = a.substr("--level=".length())
		elif a.begins_with("--players="):
			GameConfig.player_count = clampi(int(a.substr("--players=".length())), 2, 4)
	var snapping := false
	for a in OS.get_cmdline_user_args():
		snapping = snapping or a.begins_with("--snap=")
	for a in OS.get_cmdline_user_args():
		if (a.begins_with("--shot-dir=") and not snapping or a == "--smoke") and level_arg == "":
			level_arg = "test"
	if level_arg == "" and GameConfig.level_id != "":
		level_arg = GameConfig.level_id
	if level_arg != "" and LevelData.find(level_arg).size() > 0:
		open_level(level_arg)
	else:
		open_menu()
	# 文档截图：--snap=绝对路径.png → 等画面稳定后存一张图退出
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snap="):
			_snap.call_deferred(a.substr("--snap=".length()))


func _snap(path: String) -> void:
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[SNAP] ", path)
	get_tree().quit(0)


func _swap(n: Node) -> void:
	if _current:
		_current.queue_free()
	_current = n
	add_child.call_deferred(n)


func open_menu() -> void:
	GameConfig.level_id = ""
	var m := Menu.new()
	m.chosen.connect(open_level)
	_swap(m)


func open_level(id: String) -> void:
	GameConfig.level_id = id
	var lv := Level.new()
	lv.data = LevelData.find(id)
	lv.request.connect(_on_request.bind(id))
	_swap(lv)


func _on_request(action: String, id: String) -> void:
	match action:
		"restart":
			open_level(id)
		"next":
			var nxt := LevelData.next_id(id)
			if nxt == "":
				open_menu()
			else:
				open_level(nxt)
		_:
			open_menu()
