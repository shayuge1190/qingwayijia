class_name Px
## 像素风绘图小工具。坐标用世界单位：2 个世界单位 = 1 个像素（镜头固定 0.5 倍）。
## 全部不抗锯齿、对齐到 2 的倍数，画出来就是干净的像素块。

const U := 2.0


static func snap(v: Vector2) -> Vector2:
	return (v / U).round() * U


static func srect(r: Rect2) -> Rect2:
	var p := snap(r.position)
	var e := snap(r.end)
	return Rect2(p, e - p)


static func rect(ci: CanvasItem, r: Rect2, c: Color) -> void:
	ci.draw_rect(srect(r), c)


## 台阶式圆角矩形：corner = 角上切掉几个像素（0 / 1 / 2）
static func rrect(ci: CanvasItem, r: Rect2, c: Color, corner := 2) -> void:
	var s := srect(r)
	var k := corner * U
	if corner <= 0 or s.size.x < k * 2.0 + U or s.size.y < k * 2.0 + U:
		ci.draw_rect(s, c)
		return
	ci.draw_rect(Rect2(s.position.x + k, s.position.y, s.size.x - k * 2.0, s.size.y), c)
	ci.draw_rect(Rect2(s.position.x, s.position.y + k, k, s.size.y - k * 2.0), c)
	ci.draw_rect(Rect2(s.end.x - k, s.position.y + k, k, s.size.y - k * 2.0), c)
	if corner >= 2:
		ci.draw_rect(Rect2(s.position.x + U, s.position.y + U, U, s.size.y - U * 2.0), c)
		ci.draw_rect(Rect2(s.end.x - U * 2.0, s.position.y + U, U, s.size.y - U * 2.0), c)


## 带 1 像素描边的圆角矩形
static func box(ci: CanvasItem, r: Rect2, fill: Color, line: Color, corner := 1) -> void:
	rrect(ci, r, line, corner + 1)
	rrect(ci, srect(r).grow(-U), fill, corner)


## 像素圆（逐行画）
static func circle(ci: CanvasItem, center: Vector2, radius: float, c: Color) -> void:
	var cc := snap(center)
	var rp := radius / U
	var rows := int(ceil(rp))
	for i in range(-rows, rows):
		var yc := (float(i) + 0.5)
		var w2 := rp * rp - yc * yc
		if w2 <= 0.0:
			continue
		var half := roundf(sqrt(w2))
		if half <= 0.0:
			continue
		ci.draw_rect(Rect2(cc.x - half * U, cc.y + i * U, half * 2.0 * U, U), c)


## 像素椭圆（逐行画）
static func ellipse(ci: CanvasItem, center: Vector2, radii: Vector2, c: Color) -> void:
	var cc := snap(center)
	var ry := radii.y / U
	var rx := radii.x / U
	var rows := int(ceil(ry))
	for i in range(-rows, rows):
		var yc := (float(i) + 0.5) / ry
		var w2 := 1.0 - yc * yc
		if w2 <= 0.0:
			continue
		var half := roundf(rx * sqrt(w2))
		if half <= 0.0:
			continue
		ci.draw_rect(Rect2(cc.x - half * U, cc.y + i * U, half * 2.0 * U, U), c)


## 一个像素点（世界坐标对齐到格子）
static func dot(ci: CanvasItem, p: Vector2, c: Color, size_px := 1) -> void:
	ci.draw_rect(Rect2(snap(p), Vector2(size_px, size_px) * U), c)


## 像素线（不抗锯齿，宽 w 像素）
static func line(ci: CanvasItem, a: Vector2, b: Vector2, c: Color, w_px := 1) -> void:
	ci.draw_line(snap(a), snap(b), c, w_px * U, false)


## 文字（像素字体）。size_px = 像素字号（12 的整数倍才清晰）；坐标是世界单位
static func text(ci: CanvasItem, pos: Vector2, s: String, c: Color, size_px := 12,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	ci.draw_string(Palette.font(), snap(pos), s, align, width, int(size_px * U), c)


static func text_width(s: String, size_px := 12) -> float:
	return Palette.font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size_px * U)).x
