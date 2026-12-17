extends Node
## 关卡总览图：把整关缩小画出来（分上下两行），标出开关 id、门 / 木板由哪些开关控制。
##   godot --path . res://scenes/tests/level_overview.tscn -- --levels=1-1,1-2 --players=4 --shot-dir=DIR
## 每关存 DIR/level_<id>_p<n>.png。

const SCALE := 0.25
const ROW_W := 1400

var _out := ""
var _ids: Array = []
var _players := 4
var _queue: Array = []
var _vp: SubViewport
var _overlay: Node2D
var _level: Level
var _frames := 0
var _row := 0
var _rows: Array[Image] = []
var _span := Rect2()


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
	for id: String in _ids:
		for p in ([2, 3, 4] if _players == 0 else [_players]):
			_queue.append([id, p])
	DirAccess.make_dir_recursive_absolute(_out)
	_vp = SubViewport.new()
	_vp.disable_3d = true
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_next_level()


func _next_level() -> void:
	if _level:
		_level.queue_free()
		_level = null
	if _overlay:
		_overlay.queue_free()
	if _queue.is_empty():
		print("[OVERVIEW] done")
		get_tree().quit(0)
		return
	var job: Array = _queue.pop_front()
	GameConfig.player_count = int(job[1])
	_level = Level.new()
	_level.overview = true
	_level.data = LevelData.find(String(job[0]))
	_level.name = "L_%s_%d" % [job[0], job[1]]
	_vp.add_child(_level)
	_overlay = Node2D.new()
	_overlay.z_index = 50
	_overlay.draw.connect(_draw_overlay.bind(_overlay, _level))
	_level.add_child(_overlay)
	var b := _level.level_bounds
	_span = b
	var rows := 1 if b.size.x * SCALE <= ROW_W else 2
	_rows.clear()
	_row = 0
	_vp.size = Vector2i(ROW_W, int(ceil(b.size.y * SCALE)) + 4)
	_set_row(0, rows)
	_frames = 0
	set_meta("rows", rows)
	set_meta("job", job)


func _set_row(r: int, rows: int) -> void:
	var b := _span
	var seg := b.size.x / rows
	var x0 := b.position.x + seg * r - (40.0 if r > 0 else 0.0)
	_vp.canvas_transform = Transform2D(0.0, Vector2(SCALE, SCALE), 0.0, Vector2(-x0 * SCALE, -b.position.y * SCALE))


func _process(_d: float) -> void:
	if _level == null:
		return
	_frames += 1
	_overlay.queue_redraw()
	if _frames == 4:
		_capture()


func _capture() -> void:
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	_rows.append(img)
	var rows: int = get_meta("rows")
	_row += 1
	if _row < rows:
		_set_row(_row, rows)
		_frames = 1
		return
	var h := 0
	for im in _rows:
		h += im.get_height() + 6
	var out := Image.create(ROW_W, h + 22, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.85, 0.87, 0.9))
	var y := 22
	for im in _rows:
		out.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(0, y))
		y += im.get_height() + 6
	var job: Array = get_meta("job")
	var path := "%s/level_%s_p%d.png" % [_out, job[0], job[1]]
	out.save_png(path)
	print("[OVERVIEW] ", path)
	_next_level()


## 标注：开关 id（上方黑字）、门 / 木板写它听谁的；蛋和出生点
func _draw_overlay(ov: Node2D, lv: Level) -> void:
	var font := Palette.font()
	var fs := 44
	for n: Node in lv.world.get_children():
		if n is PressureSwitch:
			var s := n as PressureSwitch
			var txt := "%s%s%s" % [s.get_meta("id", "?"), "" if s.latching else "(按住)", "" if s.required <= 1 else "×%d" % s.required]
			ov.draw_string(font, s.global_position + Vector2(-60, -30), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.1, 0.2))
		elif n is Door or n is MovingPlatform:
			var ids: Array = n.get_meta("open_ids", [])
			var label := "←" + ",".join(PackedStringArray(ids.map(func(v: Variant) -> String: return str(v))))
			if n is Door and (n as Door).linger > 0.0:
				label += " 延%.0fs" % (n as Door).linger
			if n is MovingPlatform:
				label = (n as MovingPlatform).mode + label
			ov.draw_string(font, (n as Node2D).global_position + Vector2(-40, -60), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.6, 0.1, 0.1))
	# 每 10 格一个刻度
	var b := lv.level_bounds
	var x := ceilf(b.position.x / 400.0) * 400.0
	while x < b.end.x:
		ov.draw_line(Vector2(x, b.end.y - 60), Vector2(x, b.end.y), Color(0.2, 0.2, 0.3, 0.5), 6)
		ov.draw_string(font, Vector2(x + 8, b.end.y - 20), "%d" % int(x / 40.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Color(0.2, 0.2, 0.3, 0.8))
		x += 400.0
