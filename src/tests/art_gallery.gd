extends Node2D
## 美术验收画廊（像素版）：四只青蛙按整数倍放大，展示平常的样子和各能力姿态。
## 带 --shot-dir=... 运行会自动截图（2 倍放大保存）并退出。

var _out := ""
var _frames := 0
var _sprites: Array[FrogSprite] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-dir="):
			_out = a.substr("--shot-dir=".length())
	for i in 4:
		_sprites.append(FrogSprite.new(i))
	RenderingServer.set_default_clear_color(Palette.BG)


func _process(_delta: float) -> void:
	queue_redraw()
	_frames += 1
	if _out != "" and _frames == 8:
		_shoot()


func _shoot() -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_out)
	var img := get_viewport().get_texture().get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(_out + "/gallery.png")
	print("[SHOT] saved gallery ", img.get_size())
	get_tree().quit(0)


func _frog(kind: int, foot: Vector2, scale: int, sq := Vector2.ONE, puff := 0.0, mouth := 0.0,
		blink := false, happy := false, label := "") -> void:
	var tex := _sprites[kind].texture(sq, puff, mouth, Vector2i(0, 0), blink, happy, 1)
	var size := Vector2(FrogSprite.W, FrogSprite.H) * scale
	var pos := foot - Vector2(size.x * 0.5, FrogSprite.FOOT * scale)
	draw_texture_rect(tex, Rect2(pos.round(), size), false)
	if label != "":
		draw_string(Palette.font(), (foot + Vector2(-60, 20)).round(), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Palette.INK)


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Palette.BG)
	# 两条地面
	for gy: float in [150.0, 312.0]:
		draw_rect(Rect2(0, gy, vp.x, 4), Palette.TERRAIN)
	for i in 4:
		_frog(i, Vector2(90 + i * 152, 150), 3, Vector2.ONE, 0.0, 0.0, false, false, "")
		draw_string(Palette.font(), Vector2(30 + i * 152, 172), Palette.FROG_NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Palette.FROG_LINE[i])
	_frog(1, Vector2(60, 312), 2, Vector2(1.38, 0.68), 0.0, 0.0, false, false, "粉妈 蓄力")
	_frog(2, Vector2(160, 312), 2, Vector2.ONE, 1.0, 0.0, false, false, "蓝老大 含着")
	_frog(3, Vector2(262, 312), 2, Vector2.ONE, 1.0, 0.0, false, false, "紫老二 气球")
	_frog(0, Vector2(364, 312), 2, Vector2.ONE, 0.0, 1.0, false, false, "绿爸 张嘴")
	_frog(1, Vector2(466, 312), 2, Vector2.ONE, 0.0, 0.0, true, false, "眨眼")
	_frog(2, Vector2(568, 312), 2, Vector2.ONE, 0.0, 0.0, false, true, "开心")
