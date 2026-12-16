extends Node2D
## 美术验收画廊：把四只青蛙按 2.6 倍放大，并排展示 idle 和各能力姿态。
## 带 --shot-dir=... 运行会自动截图并退出；不带参数就是一个可以直接看的场景。

const SCALE := 2.6

var _items: Array[Dictionary] = []
var _arts := {}
var _t := 0.0
var _out := ""
var _frames := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-dir="):
			_out = a.substr("--shot-dir=".length())
	var row1 := 250.0
	var row2 := 560.0
	for i in 4:
		_items.append({"kind": i, "pos": Vector2(170 + i * 315, row1), "sq": Vector2.ONE, "puff": 0.0, "mouth": 0.0, "blink": 0.0, "label": Palette.FROG_NAMES[i]})
	_items.append({"kind": 1, "pos": Vector2(130, row2), "sq": Vector2(1.36, 0.7), "puff": 0.0, "mouth": 0.0, "blink": 0.0, "label": "粉妈 蓄力"})
	_items.append({"kind": 2, "pos": Vector2(385, row2), "sq": Vector2.ONE, "puff": 1.0, "mouth": 0.0, "blink": 0.0, "label": "蓝老大 含着"})
	_items.append({"kind": 3, "pos": Vector2(650, row2 - 20), "sq": Vector2.ONE, "puff": 1.0, "mouth": 0.0, "blink": 0.0, "label": "紫老二 气球"})
	_items.append({"kind": 0, "pos": Vector2(905, row2), "sq": Vector2.ONE, "puff": 0.0, "mouth": 1.0, "blink": 0.0, "label": "绿爸 张嘴"})
	_items.append({"kind": 1, "pos": Vector2(1150, row2), "sq": Vector2.ONE, "puff": 0.0, "mouth": 0.0, "blink": 1.0, "label": "眨眼"})
	for it in _items:
		_arts[it] = FrogArt.new(it.kind)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	_frames += 1
	if _out != "" and _frames == 12:
		_shoot()


func _shoot() -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_out)
	var img := get_viewport().get_texture().get_image()
	img.save_png(_out + "/gallery.png")
	print("[SHOT] saved gallery ", img.get_size())
	get_tree().quit(0)


func _draw() -> void:
	var vp := get_viewport_rect().size
	DrawUtil.rect_vgrad(self, Rect2(Vector2.ZERO, vp), [[0.0, Color("cdeaf6")], [1.0, Color("f3f7ea")]])
	for it in _items:
		var p: Vector2 = it.pos
		# 草地小圆台
		DrawUtil.radial(self, p + Vector2(0, Frog.RADIUS_Y * SCALE + 6), Vector2(120, 20), Color(0.47, 0.75, 0.36, 0.5), Color(0.47, 0.75, 0.36, 0.0))
		draw_set_transform(p, 0.0, Vector2(SCALE, SCALE))
		var look := Vector2(0.35, 0.15)
		(_arts[it] as FrogArt).draw(self, it.sq, it.puff, it.mouth, look, it.blink)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		DrawUtil.label(self, p + Vector2(0, Frog.RADIUS_Y * SCALE + 40), it.label, 22, Palette.INK, Color(1, 1, 1, 0.9), 6)
