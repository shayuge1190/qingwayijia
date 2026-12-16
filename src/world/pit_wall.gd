class_name PitWall
extends Node2D
## 峡谷的后壁（纯装饰、无碰撞）：在两段地面之间画一面往下越来越暗的泥土崖壁，
## 让坑看起来是深谷，而不是透出背景的“空洞”。画在地块后面（z = -3）。

var rect := Rect2()


static func make(r: Rect2) -> PitWall:
	var p := PitWall.new()
	p.rect = r
	p.z_index = -3
	return p


func _draw() -> void:
	DrawUtil.rect_vgrad(self, rect, [
		[0.0, Palette.DIRT.darkened(0.25)], [0.45, Palette.DIRT_DEEP.darkened(0.2)], [1.0, Palette.DIRT_DEEP.darkened(0.55)]])
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	# 崖壁上的横向岩层 + 几块深色石头 + 垂下来的根须
	for i in 4:
		var y := rect.position.y + 30.0 + i * 36.0
		var pts := PackedVector2Array()
		var x := rect.position.x
		while x <= rect.end.x:
			pts.append(Vector2(x, y + sin(x * 0.03 + i * 1.7) * 5.0))
			x += 14.0
		draw_polyline(pts, Palette.with_alpha(Color(0.12, 0.07, 0.06), 0.25), 4.0, true)
	for i in 7:
		var p := Vector2(rng.randf_range(rect.position.x + 20, rect.end.x - 20), rng.randf_range(rect.position.y + 30, rect.end.y - 30))
		var w := rng.randf_range(7.0, 13.0)
		DrawUtil.poly(self, DrawUtil.blob_points(p, Vector2(w, w * 0.7), rng.randi(), 0.1, 3, 16), Palette.with_alpha(Color(0.15, 0.09, 0.08), 0.35))
	for i in 5:
		var x0 := rng.randf_range(rect.position.x + 30, rect.end.x - 30)
		var root := PackedVector2Array()
		var y0 := rect.position.y + 8.0
		var x1 := x0
		for k in 7:
			root.append(Vector2(x1, y0))
			y0 += rng.randf_range(10.0, 16.0)
			x1 += rng.randf_range(-6.0, 6.0)
		draw_polyline(DrawUtil.smooth(root, 4), Palette.with_alpha(Color(0.2, 0.13, 0.08), 0.6), 2.4, true)
