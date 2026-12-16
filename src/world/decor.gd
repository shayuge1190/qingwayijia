@tool
class_name Decor
extends Node2D
## 关卡装饰（无碰撞，只画一次）：树、灌木、蘑菇、石头、花丛、草丛。
## 原点 = 贴地点（底部中心）。中景装饰（树）用“同色系深色描边”，比可玩物件的深梅色描边柔和，
## 一眼能看出是背景、不能碰；地面小物件（蘑菇、石头）用可玩层的统一描边。

enum Kind { TREE, BUSH, MUSHROOM, ROCK, FLOWERS, GRASS }

@export var kind := Kind.TREE
@export var scale_factor := 1.0
@export var seed := 1


static func make(k: Kind, pos: Vector2, sc := 1.0, s := 1) -> Decor:
	var d := Decor.new()
	d.kind = k
	d.scale_factor = sc
	d.seed = s
	d.position = pos
	return d


func _ready() -> void:
	z_index = -2 if kind == Kind.TREE else -1
	queue_redraw()


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	match kind:
		Kind.TREE: _tree(rng, scale_factor)
		Kind.BUSH: _bush(rng, scale_factor)
		Kind.MUSHROOM: _mushrooms(rng, scale_factor)
		Kind.ROCK: _rock(rng, scale_factor)
		Kind.FLOWERS: _flowers(rng, scale_factor)
		Kind.GRASS: _grass(rng, scale_factor)


func _tree(rng: RandomNumberGenerator, s: float) -> void:
	var h := rng.randf_range(230.0, 290.0) * s
	var r := rng.randf_range(90.0, 112.0) * s
	var tw := 24.0 * s
	# 中景：同色系描边（比可玩层的深梅色浅），让树往后退
	var edge := Palette.LEAF_DARK.darkened(0.12)
	var bark_edge := Palette.TRUNK_DARK.darkened(0.1)
	# 树干（下宽上窄，带根）
	var trunk := PackedVector2Array([
		Vector2(-tw * 0.45, -h * 0.62), Vector2(tw * 0.45, -h * 0.62),
		Vector2(tw * 0.6, -h * 0.2), Vector2(tw * 1.25, 4), Vector2(-tw * 1.25, 4), Vector2(-tw * 0.6, -h * 0.2)])
	DrawUtil.outline_fill(self, trunk, 3.0, bark_edge)
	DrawUtil.fill_bands(self, trunk, [[-h * 0.62, Palette.TRUNK], [4.0, Palette.TRUNK_DARK]])
	draw_line(Vector2(-tw * 0.18, -h * 0.58), Vector2(-tw * 0.32, -h * 0.08), Palette.with_alpha(Color.WHITE, 0.18), 3.0, true)
	draw_line(Vector2(tw * 0.15, -h * 0.4), Vector2(tw * 0.25, -h * 0.05), Palette.with_alpha(bark_edge, 0.5), 2.0, true)
	# 树冠：后层暗、主层渐变、前层亮团
	var cy := -h
	var crowns := [
		[Vector2(-r * 0.55, cy + r * 0.25), Vector2(r * 0.62, r * 0.5)],
		[Vector2(r * 0.6, cy + r * 0.2), Vector2(r * 0.6, r * 0.52)],
		[Vector2(0, cy - r * 0.15), Vector2(r * 0.85, r * 0.72)],
	]
	var crown := PackedVector2Array()
	for i in crowns.size():
		var b := DrawUtil.blob_points(crowns[i][0], crowns[i][1], seed * 7 + i, 0.08, 5, 40)
		crown = b if crown.is_empty() else FrogArt._union(crown, b)
	DrawUtil.outline_fill(self, crown, 2.5, edge)
	DrawUtil.fill_bands(self, crown, [[cy - r * 0.9, Palette.LEAF_LIGHT.lightened(0.06)], [cy + r * 0.2, Palette.LEAF.lightened(0.04)], [cy + r * 0.75, Palette.LEAF_DARK]])
	# 树冠里的明暗团块（不用线条，避免看起来像表情）
	var under := DrawUtil.blob_points(Vector2(r * 0.1, cy + r * 0.42), Vector2(r * 0.8, r * 0.3), seed * 17, 0.1, 5, 32)
	for u: PackedVector2Array in Geometry2D.intersect_polygons(under, crown):
		DrawUtil.poly(self, u, Palette.with_alpha(Palette.LEAF_DARK, 0.45))
	for i in 4:
		var lp := Vector2(rng.randf_range(-r * 0.55, r * 0.4), cy + rng.randf_range(-r * 0.6, 0.0))
		var lb := DrawUtil.blob_points(lp, Vector2(r * 0.24, r * 0.17), seed * 13 + i, 0.12, 4, 24)
		for l: PackedVector2Array in Geometry2D.intersect_polygons(lb, crown):
			DrawUtil.poly(self, l, Palette.with_alpha(Palette.LEAF_LIGHT.lightened(0.2), 0.7))


func _bush(rng: RandomNumberGenerator, s: float) -> void:
	var w := rng.randf_range(60.0, 90.0) * s
	var bumps: Array = []
	var n := 4
	for i in n:
		var t := float(i) / float(n - 1)
		var mid := 1.0 - absf(t - 0.5) * 1.2
		bumps.append([lerpf(-w * 0.5, w * 0.5, t), (16.0 + 16.0 * mid) * s * rng.randf_range(0.9, 1.1)])
	var body := DrawUtil.puff_points(Vector2(0, 2), bumps, 4.0)
	DrawUtil.outline_fill(self, body, 3.0, Palette.OUTLINE)
	DrawUtil.fill_bands(self, body, [[-36.0 * s, Palette.LEAF_LIGHT], [2.0, Palette.LEAF_DARK]])
	for i in 3:
		var lb := DrawUtil.blob_points(Vector2(rng.randf_range(-w * 0.35, w * 0.25), -rng.randf_range(14.0, 24.0) * s), Vector2(9, 6) * s, seed + i, 0.1, 3, 18)
		DrawUtil.fill(self, lb, Palette.with_alpha(Palette.LEAF_LIGHT.lightened(0.18), 0.8))
	if rng.randf() < 0.7:
		for i in rng.randi_range(2, 4):
			var bp := Vector2(rng.randf_range(-w * 0.35, w * 0.35), -rng.randf_range(6.0, 20.0) * s)
			DrawUtil.stroked_circle(self, bp, 3.4 * s, Palette.MUSHROOM, Palette.OUTLINE, 1.6)
			draw_circle(bp + Vector2(-1, -1) * s, 1.1 * s, Palette.with_alpha(Color.WHITE, 0.7), true, -1.0, true)


func _mushrooms(rng: RandomNumberGenerator, s: float) -> void:
	for i in rng.randi_range(1, 3):
		var x := (i * 18.0 - 12.0) * s + rng.randf_range(-4.0, 4.0)
		var hs := s * (1.0 if i == 0 else rng.randf_range(0.6, 0.8))
		var stem := DrawUtil.rrect_points(Rect2(Vector2(x - 5 * hs, -16 * hs), Vector2(10 * hs, 17 * hs)), 4.0 * hs, 4)
		DrawUtil.stroked_shape(self, stem, Palette.STEM, Palette.OUTLINE, 2.2)
		var cap := PackedVector2Array()
		for k in range(21):
			var t := PI + PI * float(k) / 20.0
			cap.append(Vector2(x + cos(t) * 15.0 * hs, -14.0 * hs + sin(t) * 12.0 * hs))
		cap.append(Vector2(x + 15.0 * hs, -12.0 * hs))
		cap.append(Vector2(x - 15.0 * hs, -12.0 * hs))
		DrawUtil.outline_fill(self, cap, 2.4)
		DrawUtil.fill_bands(self, cap, [[-26.0 * hs, Palette.MUSHROOM.lightened(0.12)], [-12.0 * hs, Palette.MUSHROOM.darkened(0.12)]])
		for d in [Vector2(-6, -19), Vector2(4, -22), Vector2(8, -16)]:
			draw_circle(Vector2(x, 0) + d * hs, 2.4 * hs, Palette.MUSHROOM_DOT, true, -1.0, true)


func _rock(rng: RandomNumberGenerator, s: float) -> void:
	var w := rng.randf_range(20.0, 30.0) * s
	var hgt := w * rng.randf_range(0.55, 0.75)
	var pts := DrawUtil.blob_points(Vector2(0, -hgt * 0.5), Vector2(w, hgt * 0.62), seed, 0.08, 3, 28)
	var flat := Geometry2D.intersect_polygons(pts, PackedVector2Array([Vector2(-w * 2, -hgt * 2), Vector2(w * 2, -hgt * 2), Vector2(w * 2, 2), Vector2(-w * 2, 2)]))
	for p: PackedVector2Array in flat:
		DrawUtil.outline_fill(self, p, 2.6)
		DrawUtil.fill_bands(self, p, [[-hgt, Palette.STONE_LIGHT], [2.0, Palette.STONE_DARK]])
		draw_line(Vector2(-w * 0.45, -hgt * 0.7), Vector2(-w * 0.05, -hgt * 0.92), Palette.with_alpha(Color.WHITE, 0.45), 2.0, true)
		var moss := Geometry2D.intersect_polygons(DrawUtil.ellipse_points(Vector2(w * 0.15, -hgt * 0.95), Vector2(w * 0.5, hgt * 0.25), 20), p)
		for m: PackedVector2Array in moss:
			DrawUtil.fill(self, m, Palette.MOSS)


func _flowers(rng: RandomNumberGenerator, s: float) -> void:
	var cols := [Palette.FLOWER_PINK, Palette.FLOWER_WHITE, Palette.FLOWER_YELLOW, Palette.FLOWER_BLUE]
	for i in rng.randi_range(3, 5):
		var x := rng.randf_range(-22.0, 22.0) * s
		var hh := rng.randf_range(12.0, 22.0) * s
		var head := Vector2(x + rng.randf_range(-3, 3), -hh)
		draw_line(Vector2(x, 2), head, Palette.OUTLINE, 3.2, true)
		draw_line(Vector2(x, 2), head, Palette.GRASS_DARK, 1.6, true)
		var leaf := FrogArt._leaf(Vector2(x + 4 * s, -hh * 0.4), Vector2(5, 2.5) * s, -0.5)
		DrawUtil.stroked_shape(self, leaf, Palette.GRASS, Palette.OUTLINE, 1.4)
		var pc: Color = cols[rng.randi() % cols.size()]
		for k in 5:
			var a := TAU * float(k) / 5.0 + rng.randf()
			DrawUtil.stroked_circle(self, head + Vector2(cos(a), sin(a)) * 3.6 * s, 3.0 * s, pc, Palette.OUTLINE, 1.4)
		draw_circle(head, 2.4 * s, Palette.FLOWER_YELLOW if pc != Palette.FLOWER_YELLOW else Palette.FLOWER_WHITE, true, -1.0, true)


func _grass(rng: RandomNumberGenerator, s: float) -> void:
	for i in rng.randi_range(5, 8):
		var x := rng.randf_range(-18.0, 18.0) * s
		var hh := rng.randf_range(14.0, 26.0) * s
		var lean := rng.randf_range(-6.0, 6.0) * s
		var blade := PackedVector2Array([Vector2(x - 3 * s, 2), Vector2(x + lean, -hh), Vector2(x + 3 * s, 2)])
		DrawUtil.fill(self, DrawUtil.grow(blade, 1.4), Palette.OUTLINE, 0.6)
		DrawUtil.fill_vgrad(self, blade, Palette.GRASS_TOP, Palette.GRASS_DARK, -hh, 2.0, 0.6)
