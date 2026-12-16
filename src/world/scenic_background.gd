class_name ScenicBackground
extends CanvasLayer
## 森林世界的多层视差背景（屏幕空间，画在世界后面）。
##
## 层次（远 → 近）：渐变天空 + 太阳光晕/光束 → 云 → 远山 → 中景树线 + 雾 → 近景树林。
## 背景一律【不描边】，靠大气透视（越远越浅、越偏蓝、对比越低）拉开纵深，
## 把粗描边留给可玩层（青蛙、地块、机关），玩家一眼分清能碰的和不能碰的。
##
## 性能：每层的内容只在 _ready 画一次，之后每帧只改节点的 position/scale（视差）。
## horizon_world = 关卡地面顶的世界 y（Level 设置），用来把地平线贴在地面后面。

class BgLayer extends Node2D:
	var painter: Callable
	func _draw() -> void:
		painter.call(self)


const PAD := 1700.0

var horizon_world := 560.0
var level_right := 5000.0

var _sky: Control
var _rays: Node2D
var _motes: Control
var _layers: Array[Dictionary] = []
var _clouds: Array[Dictionary] = []
var _t := 0.0


func _ready() -> void:
	layer = -10
	_sky = Control.new()
	_sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.draw.connect(_draw_sky)
	_sky.resized.connect(_sky.queue_redraw)
	add_child(_sky)

	_rays = BgLayer.new()
	_rays.painter = _paint_rays
	add_child(_rays)

	# 云：一个“几乎不动”的层，云朵各自漂移
	var cloud_layer := _add_layer(0.03, 0.18, -40.0, Callable())
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in 9:
		var cn := BgLayer.new()
		var sc := rng.randf_range(0.7, 1.35)
		var bumps := _cloud_bumps(rng, sc)
		cn.painter = func(ci: CanvasItem) -> void: _paint_cloud(ci, bumps)
		cloud_layer.add_child(cn)
		_clouds.append({
			"node": cn, "x": rng.randf_range(-900.0, 1600.0),
			"y": rng.randf_range(-310.0, -150.0), "v": rng.randf_range(5.0, 13.0),
		})

	_add_layer(0.07, 0.3, -6.0, _paint_far)
	_add_layer(0.2, 0.5, 8.0, _paint_mid)
	_add_layer(0.4, 0.72, 24.0, _paint_near)

	_motes = Control.new()
	_motes.set_anchors_preset(Control.PRESET_FULL_RECT)
	_motes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_motes.draw.connect(_draw_motes)
	add_child(_motes)
	set_process(true)


func _add_layer(p: float, vf: float, bias: float, painter: Callable) -> Node2D:
	var n := BgLayer.new()
	if painter.is_valid():
		n.painter = painter
	else:
		n.painter = func(_ci: CanvasItem) -> void: pass
	add_child(n)
	_layers.append({"node": n, "p": p, "vf": vf, "bias": bias})
	return n


func _process(delta: float) -> void:
	_t += delta
	var vp := get_viewport().get_visible_rect().size
	var cam := get_viewport().get_camera_2d()
	var z: float = cam.zoom.y if cam else 1.0
	var cx: float = cam.global_position.x if cam else 0.0
	var cy: float = cam.global_position.y if cam else horizon_world
	var ground_screen: float = vp.y * 0.5 + (horizon_world - cy) * z
	for L in _layers:
		var p: float = L.p
		var s := lerpf(1.0, z, p * 1.6) * 1.0
		var n: Node2D = L.node
		n.scale = Vector2(s, s)
		var hy := vp.y * 0.5 + (ground_screen - vp.y * 0.5) * float(L.vf) + float(L.bias) * s
		n.position = Vector2(vp.x * 0.5 - cx * p * s, hy)
	for c in _clouds:
		c.x += float(c.v) * delta
		var span := level_right * 0.03 + PAD * 2.0
		if c.x > level_right * 0.03 + PAD:
			c.x -= span
		(c.node as Node2D).position = Vector2(float(c.x), float(c.y))
	_rays.position = Vector2(vp.x * 0.82, vp.y * 0.17)
	_rays.rotation = _t * 0.03
	_motes.queue_redraw()


# ───────────────────────── 天空 / 太阳 ─────────────────────────

func _draw_sky() -> void:
	var s := _sky.size
	DrawUtil.rect_vgrad(_sky, Rect2(Vector2.ZERO, s), [
		[0.0, Palette.SKY_TOP], [0.5, Palette.SKY_MID], [0.82, Palette.SKY_HORIZON], [1.0, Palette.SKY_HORIZON]])
	var sun := Vector2(s.x * 0.82, s.y * 0.17)
	DrawUtil.radial(_sky, sun, Vector2(330, 330), Color(1.0, 0.95, 0.75, 0.42), Color(1.0, 0.95, 0.75, 0.0), 48)
	DrawUtil.radial(_sky, sun, Vector2(120, 120), Color(1.0, 0.97, 0.85, 0.7), Color(1.0, 0.95, 0.75, 0.0), 40)
	_sky.draw_circle(sun, 44.0, Palette.SUN_CORE, true, -1.0, true)


func _paint_rays(ci: CanvasItem) -> void:
	for i in 12:
		var a := TAU * float(i) / 12.0
		var w := 0.07 if i % 2 == 0 else 0.045
		var len := 520.0 if i % 2 == 0 else 380.0
		var pts := PackedVector2Array([
			Vector2.ZERO,
			Vector2(cos(a - w), sin(a - w)) * len,
			Vector2(cos(a + w), sin(a + w)) * len])
		ci.draw_polygon(pts, PackedColorArray([
			Color(1, 0.97, 0.82, 0.16), Color(1, 0.97, 0.82, 0.0), Color(1, 0.97, 0.82, 0.0)]))


func _draw_motes() -> void:
	var s := _motes.size
	for i in 26:
		var sp := 6.0 + float(i % 5) * 3.0
		var x := fposmod(i * 157.0 + sin(_t * 0.4 + i) * 40.0, s.x)
		var y := s.y - fposmod(i * 89.0 + _t * sp, s.y + 40.0)
		var a := 0.25 + 0.2 * sin(_t * 1.7 + i * 1.3)
		_motes.draw_circle(Vector2(x, y), 1.6 + float(i % 3) * 0.8, Color(1.0, 0.98, 0.8, a), true, -1.0, true)


# ───────────────────────── 云 ─────────────────────────

func _cloud_bumps(rng: RandomNumberGenerator, sc: float) -> Array:
	var bumps: Array = []
	var n := rng.randi_range(4, 6)
	var x := 0.0
	for i in n:
		var mid_w := 1.0 - absf(float(i) - float(n - 1) * 0.5) / float(n)
		var r := (rng.randf_range(16.0, 22.0) + 20.0 * mid_w) * sc
		bumps.append([x, r])
		x += r * rng.randf_range(0.85, 1.15)
	var shift := x * 0.5
	for b: Array in bumps:
		b[0] = float(b[0]) - shift
	return bumps


func _paint_cloud(ci: CanvasItem, bumps: Array) -> void:
	var under := DrawUtil.puff_points(Vector2(0, 8), bumps, 5.0)
	DrawUtil.fill(ci, under, Palette.CLOUD_SHADE)
	var shrunk: Array = []
	for b: Array in bumps:
		shrunk.append([float(b[0]), float(b[1]) * 0.94])
	var top := DrawUtil.puff_points(Vector2(0, 2), shrunk, 5.0)
	DrawUtil.fill(ci, top, Palette.CLOUD)


# ───────────────────────── 远山 / 中景 / 近景 ─────────────────────────

func _span(p: float) -> Vector2:
	return Vector2(-PAD - 300.0, level_right * p + PAD + 600.0)


func _paint_far(ci: CanvasItem) -> void:
	var sp := _span(0.07)
	# 两层山：更远的偏蓝更浅，近一点的稍深
	for layer_i in 2:
		var pts := PackedVector2Array()
		var x := sp.x
		var base_h := 170.0 if layer_i == 0 else 110.0
		var ph := 1.7 * layer_i
		while x <= sp.y:
			var h := base_h + 70.0 * sin(x * 0.0019 + ph) + 38.0 * sin(x * 0.0052 + 0.4 + ph) + 14.0 * sin(x * 0.013 + ph)
			pts.append(Vector2(x, -h))
			x += 16.0
		pts.append(Vector2(sp.y, 900))
		pts.append(Vector2(sp.x, 900))
		var col_top := Palette.BG_FAR.lightened(0.18) if layer_i == 0 else Palette.BG_FAR
		DrawUtil.fill_vgrad(ci, pts, col_top, Palette.BG_FAR_FOG, -280.0, 30.0, 0.0)


func _canopy(sp: Vector2, base_y: float, rmin: float, rmax: float, gap: Vector2, seed: int) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var bumps: Array = []
	var x := sp.x
	while x < sp.y:
		var r := rng.randf_range(rmin, rmax)
		bumps.append([x, r])
		x += rng.randf_range(gap.x, gap.y)
	var poly := DrawUtil.puff_points(Vector2(0, base_y), bumps, 6.0)
	poly.remove_at(poly.size() - 1)
	poly.remove_at(poly.size() - 1)
	poly.append(Vector2(sp.y, 900))
	poly.append(Vector2(sp.x, 900))
	return poly


func _paint_mid(ci: CanvasItem) -> void:
	var sp := _span(0.2)
	var back := _canopy(sp, -70.0, 36.0, 70.0, Vector2(40.0, 70.0), 11)
	DrawUtil.fill_vgrad(ci, back, Palette.BG_MID.lightened(0.12), Palette.BG_MID_FOG, -150.0, 40.0, 0.0)
	var front := _canopy(sp, -30.0, 30.0, 56.0, Vector2(34.0, 58.0), 12)
	DrawUtil.fill_vgrad(ci, front, Palette.BG_MID, Palette.BG_MID_FOG, -90.0, 50.0, 0.0)
	# 地平线雾带
	var haze := PackedVector2Array([Vector2(sp.x, -60), Vector2(sp.y, -60), Vector2(sp.y, 60), Vector2(sp.x, 60)])
	ci.draw_polygon(haze, PackedColorArray([
		Palette.with_alpha(Palette.HAZE, 0.0), Palette.with_alpha(Palette.HAZE, 0.0),
		Palette.HAZE, Palette.HAZE]))


func _paint_near(ci: CanvasItem) -> void:
	var sp := _span(0.4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	# 树：树干 + 两三团树冠（暗团在后、亮团在前），间距随机
	var x := sp.x
	var trees: Array[Dictionary] = []
	while x < sp.y:
		trees.append({"x": x, "h": rng.randf_range(120.0, 190.0), "r": rng.randf_range(54.0, 84.0), "seed": rng.randi()})
		x += rng.randf_range(150.0, 240.0)
	for t in trees:
		var tx: float = t.x
		var th: float = t.h
		var tr: float = t.r
		var tw := tr * 0.22
		DrawUtil.fill(ci, PackedVector2Array([
			Vector2(tx - tw * 0.5, -th * 0.55), Vector2(tx + tw * 0.5, -th * 0.55),
			Vector2(tx + tw * 0.7, 10), Vector2(tx - tw * 0.7, 10)]), Palette.BG_NEAR_DARK.darkened(0.08))
		var seed: int = t.seed
		var dark := DrawUtil.blob_points(Vector2(tx + tr * 0.12, -th + tr * 0.1), Vector2(tr, tr * 0.86), seed, 0.1, 5)
		DrawUtil.fill(ci, dark, Palette.BG_NEAR_DARK)
		var main := DrawUtil.blob_points(Vector2(tx - tr * 0.05, -th - tr * 0.05), Vector2(tr * 0.9, tr * 0.78), seed + 1, 0.1, 6)
		DrawUtil.fill_vgrad(ci, main, Palette.BG_NEAR.lightened(0.14), Palette.BG_NEAR, -th - tr, -th + tr * 0.6)
		var lite := DrawUtil.blob_points(Vector2(tx - tr * 0.3, -th - tr * 0.35), Vector2(tr * 0.38, tr * 0.3), seed + 2, 0.12, 4)
		DrawUtil.fill(ci, lite, Palette.with_alpha(Palette.BG_NEAR.lightened(0.28), 0.8))
	# 林下灌木带
	var under := _canopy(sp, -6.0, 22.0, 40.0, Vector2(26.0, 44.0), 44)
	DrawUtil.fill_vgrad(ci, under, Palette.BG_NEAR_DARK.lightened(0.06), Palette.BG_NEAR_DARK.darkened(0.12), -50.0, 30.0, 0.0)
