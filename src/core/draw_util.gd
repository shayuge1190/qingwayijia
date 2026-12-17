class_name DrawUtil
## 代码绘制工具箱：所有角色、场景、UI 都用这些画出来，不用贴图。
##
## 画质要点：
##  - 兼容渲染器（GLES3）没有 2D MSAA，多边形边缘会锯齿 → 所有填充都沿边描一圈
##    同色抗锯齿细线（feather）把边“羽化”掉。
##  - 渐变：draw_polygon 的逐顶点颜色对线性渐变是精确的；径向渐变/软阴影用三角扇网格。
##  - 有机形状：云（圆的上包络）、团块（扰动半径）、平滑曲线（Catmull-Rom）。

const ELLIPSE_SEGMENTS := 64
const FEATHER := 1.25


# ───────────────────────── 基础形状点集 ─────────────────────────

static func ellipse_points(center: Vector2, radii: Vector2, segments := ELLIPSE_SEGMENTS) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(segments)
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts[i] = center + Vector2(cos(a) * radii.x, sin(a) * radii.y)
	return pts


static func _arc_into(pts: PackedVector2Array, center: Vector2, r: float, a0: float, a1: float, seg: int) -> void:
	for i in range(seg + 1):
		var a: float = lerpf(a0, a1, float(i) / float(seg))
		pts.append(center + Vector2(cos(a), sin(a)) * r)


## 圆角矩形轮廓点（顺时针）
static func rrect_points(rect: Rect2, radius: float, seg := 6) -> PackedVector2Array:
	var rr: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	if rr <= 0.5:
		return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	_arc_into(pts, rect.position + Vector2(rr, rr), rr, PI, PI * 1.5, seg)
	_arc_into(pts, Vector2(rect.end.x - rr, rect.position.y + rr), rr, PI * 1.5, TAU, seg)
	_arc_into(pts, rect.end - Vector2(rr, rr), rr, 0.0, PI * 0.5, seg)
	_arc_into(pts, Vector2(rect.position.x + rr, rect.end.y - rr), rr, PI * 0.5, PI, seg)
	return pts


## 扰动圆：做灌木、树冠、石头这类“不规则但圆润”的团块
static func blob_points(center: Vector2, radii: Vector2, seed: int, amp := 0.12, lobes := 5, seg := 48) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var ph: Array[float] = []
	var w: Array[float] = []
	for k in 3:
		ph.append(rng.randf() * TAU)
		w.append(rng.randf_range(0.4, 1.0))
	var pts := PackedVector2Array()
	for i in seg:
		var a := TAU * float(i) / float(seg)
		var r := 1.0 + amp * (w[0] * sin(lobes * a + ph[0]) + w[1] * 0.5 * sin((lobes + 2) * a + ph[1]) + w[2] * 0.3 * sin(3.0 * a + ph[2]))
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y) * r)
	return pts


## 蓬松云 / 树丛：一排圆的“上包络” + 平底。bumps: [[x偏移, 半径], ...]（相对 base 中心）
static func puff_points(base: Vector2, bumps: Array, step := 4.0) -> PackedVector2Array:
	var x0 := INF
	var x1 := -INF
	for b: Array in bumps:
		x0 = minf(x0, float(b[0]) - float(b[1]))
		x1 = maxf(x1, float(b[0]) + float(b[1]))
	var top := PackedVector2Array()
	var x := x0
	while x <= x1 + 0.01:
		var y := 0.0
		for b: Array in bumps:
			var dx := x - float(b[0])
			var r := float(b[1])
			if absf(dx) <= r:
				y = minf(y, -sqrt(r * r - dx * dx))
		top.append(base + Vector2(x, y))
		x += step
	top.append(base + Vector2(x1, 0.0))
	top.append(base + Vector2(x0, 0.0))
	return top


## Catmull-Rom 平滑（开放曲线）
static func smooth(points: PackedVector2Array, sub := 6) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var out := PackedVector2Array()
	for i in range(points.size() - 1):
		var p0 := points[maxi(i - 1, 0)]
		var p1 := points[i]
		var p2 := points[i + 1]
		var p3 := points[mini(i + 2, points.size() - 1)]
		for s in sub:
			var t := float(s) / float(sub)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(points[points.size() - 1])
	return out


## 二次贝塞尔采样（舌头、藤蔓）
static func qbezier(a: Vector2, c: Vector2, b: Vector2, n := 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n + 1):
		var t := float(i) / float(n)
		pts.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
	return pts


# ───────────────────────── 填充（全部抗锯齿） ─────────────────────────

static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var loop := pts.duplicate()
	loop.append(pts[0])
	return loop


static var debug_polys := false


## 多边形能否三角化（自交 / 退化的多边形会让 draw_polygon 报错，直接跳过）
static func _ok(pts: PackedVector2Array) -> bool:
	if pts.size() < 3:
		return false
	if Geometry2D.triangulate_polygon(pts).is_empty():
		if debug_polys:
			push_warning("DrawUtil: skip degenerate polygon (%d pts)" % pts.size())
			print_stack()
		return false
	return true


## 纯色填充（不羽化，半透明叠层用）
static func poly(ci: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	if _ok(pts):
		ci.draw_colored_polygon(pts, color)


## 纯色填充 + 同色羽化边
static func fill(ci: CanvasItem, pts: PackedVector2Array, color: Color, feather := FEATHER) -> void:
	if not _ok(pts):
		return
	ci.draw_colored_polygon(pts, color)
	if feather > 0.0 and color.a >= 0.99:
		ci.draw_polyline(_closed(pts), color, feather, true)


## 竖直线性渐变填充（top→bottom 对应 y0→y1；对任意多边形都精确）
static func fill_vgrad(ci: CanvasItem, pts: PackedVector2Array, top: Color, bottom: Color,
		y0: float, y1: float, feather := FEATHER) -> void:
	if not _ok(pts):
		return
	var cols := PackedColorArray()
	cols.resize(pts.size())
	var span := maxf(0.001, y1 - y0)
	for i in pts.size():
		cols[i] = top.lerp(bottom, clampf((pts[i].y - y0) / span, 0.0, 1.0))
	ci.draw_polygon(pts, cols)
	if feather > 0.0 and top.a >= 0.99 and bottom.a >= 0.99:
		var lc := cols.duplicate()
		lc.append(cols[0])
		ci.draw_polyline_colors(_closed(pts), lc, feather, true)


## 任意多边形的多段竖直渐变：stops = [[y, Color], ...]（世界/本地绝对 y，升序）。
## 按色标把多边形横切成若干条带，每条带内颜色对 y 线性 → 顶点插值精确，不会被拉长。
static func fill_bands(ci: CanvasItem, poly: PackedVector2Array, stops: Array, feather := FEATHER) -> void:
	if poly.size() < 3 or stops.is_empty():
		return
	var minx := INF
	var maxx := -INF
	var miny := INF
	var maxy := -INF
	for p in poly:
		minx = minf(minx, p.x)
		maxx = maxf(maxx, p.x)
		miny = minf(miny, p.y)
		maxy = maxf(maxy, p.y)
	var cuts: Array[float] = [miny - 1.0]
	for s: Array in stops:
		var y: float = s[0]
		if y > miny and y < maxy:
			cuts.append(y)
	cuts.append(maxy + 1.0)
	for i in range(cuts.size() - 1):
		var band := PackedVector2Array([
			Vector2(minx - 1, cuts[i]), Vector2(maxx + 1, cuts[i]),
			Vector2(maxx + 1, cuts[i + 1]), Vector2(minx - 1, cuts[i + 1])])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(poly, band):
			if not _ok(part):
				continue
			var cols := PackedColorArray()
			for p in part:
				cols.append(color_at(stops, p.y))
			ci.draw_polygon(part, cols)
	if feather > 0.0:
		var lc := PackedColorArray()
		for p in poly:
			lc.append(color_at(stops, p.y))
		lc.append(lc[0])
		ci.draw_polyline_colors(_closed(poly), lc, feather, true)


## 分段线性取色（两端夹住）
static func color_at(stops: Array, y: float) -> Color:
	if y <= float(stops[0][0]):
		return stops[0][1]
	for i in range(stops.size() - 1):
		var ya: float = stops[i][0]
		var yb: float = stops[i + 1][0]
		if y <= yb:
			return (stops[i][1] as Color).lerp(stops[i + 1][1], clampf((y - ya) / maxf(0.001, yb - ya), 0.0, 1.0))
	return stops[stops.size() - 1][1]


## 外扩描边：把多边形外扩 w 后填描边色（比 polyline 描边更干净，转角圆润）
static func outline_fill(ci: CanvasItem, poly: PackedVector2Array, w := Palette.OUTLINE_W, color := Palette.OUTLINE) -> void:
	fill(ci, grow(poly, w), color)


## 外扩多边形（取最大的那块）
static func grow(poly: PackedVector2Array, w: float) -> PackedVector2Array:
	var grown := Geometry2D.offset_polygon(poly, w, Geometry2D.JOIN_ROUND)
	var best := poly
	var best_a := -1.0
	for g: PackedVector2Array in grown:
		var a := 0.0
		for i in g.size():
			var p := g[i]
			var q := g[(i + 1) % g.size()]
			a += p.x * q.y - q.x * p.y
		if absf(a) > best_a:
			best_a = absf(a)
			best = g
	return best


## 矩形多段竖直渐变：stops = [[t, Color], ...]，t 为 0..1（精确分段，不受三角化影响）
static func rect_vgrad(ci: CanvasItem, rect: Rect2, stops: Array) -> void:
	for i in range(stops.size() - 1):
		var ta: float = stops[i][0]
		var tb: float = stops[i + 1][0]
		var ya := rect.position.y + rect.size.y * ta
		var yb := rect.position.y + rect.size.y * tb
		var ca: Color = stops[i][1]
		var cb: Color = stops[i + 1][1]
		ci.draw_polygon(PackedVector2Array([
			Vector2(rect.position.x, ya), Vector2(rect.end.x, ya),
			Vector2(rect.end.x, yb), Vector2(rect.position.x, yb)]),
			PackedColorArray([ca, ca, cb, cb]))


## 描边（闭合，抗锯齿）
static func stroke(ci: CanvasItem, pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2 or width <= 0.0:
		return
	ci.draw_polyline(_closed(pts), color, width, true)


## 填充 + 描边一步到位（世界物件统一走这个；描边色由材质决定）
static func stroked_shape(ci: CanvasItem, points: PackedVector2Array, fill_color: Color,
		outline := Palette.OUTLINE, width := Palette.OUTLINE_W) -> void:
	if points.size() < 3:
		return
	fill(ci, points, fill_color)
	stroke(ci, points, outline, width)


static func stroked_rrect(ci: CanvasItem, rect: Rect2, fill_color: Color, radius := 10.0,
		outline := Palette.OUTLINE, width := Palette.OUTLINE_W) -> void:
	stroked_shape(ci, rrect_points(rect, radius), fill_color, outline, width)


static func stroked_ellipse(ci: CanvasItem, center: Vector2, radii: Vector2, fill_color: Color,
		outline := Palette.OUTLINE, width := Palette.OUTLINE_W) -> void:
	stroked_shape(ci, ellipse_points(center, radii), fill_color, outline, width)


static func stroked_circle(ci: CanvasItem, center: Vector2, r: float, fill_color: Color,
		outline := Palette.OUTLINE, width := Palette.OUTLINE_W) -> void:
	stroked_shape(ci, ellipse_points(center, Vector2(r, r)), fill_color, outline, width)


## 旧接口保留：椭圆（width<=0 时不描边）
static func ellipse(ci: CanvasItem, center: Vector2, radii: Vector2, fill_color: Color,
		outline := Palette.OUTLINE, width := Palette.OUTLINE_W) -> void:
	var pts := ellipse_points(center, radii)
	fill(ci, pts, fill_color)
	if width > 0.0 and outline.a > 0.0:
		stroke(ci, pts, outline, width)


static func circle(ci: CanvasItem, center: Vector2, radius: float, fill_color: Color,
		outline := Palette.OUTLINE, width := Palette.OUTLINE_W) -> void:
	ellipse(ci, center, Vector2(radius, radius), fill_color, outline, width)


static func rounded_rect(ci: CanvasItem, rect: Rect2, fill_color: Color, radius := 8,
		outline := Palette.OUTLINE, width := int(Palette.OUTLINE_W)) -> void:
	var pts := rrect_points(rect, float(radius))
	if fill_color.a > 0.0:
		fill(ci, pts, fill_color)
	if width > 0 and outline.a > 0.0:
		stroke(ci, pts, outline, float(width))


# ───────────────────────── 径向渐变 / 软阴影（三角扇网格） ─────────────────────────

## 椭圆径向渐变：中心 inner → 边缘 outer
static func radial(ci: CanvasItem, center: Vector2, radii: Vector2, inner: Color, outer: Color, seg := 40) -> void:
	var pts := PackedVector2Array([center])
	var cols := PackedColorArray([inner])
	var idx := PackedInt32Array()
	for i in seg:
		var a := TAU * float(i) / float(seg)
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
		cols.append(outer)
	for i in seg:
		idx.append_array([0, 1 + i, 1 + (i + 1) % seg])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)


## 环形渐变（暗角、光晕外圈）：内圈 inner_col → 外圈 outer_col
static func ring(ci: CanvasItem, center: Vector2, r_in: Vector2, r_out: Vector2,
		inner_col: Color, outer_col: Color, seg := 48) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in seg:
		var a := TAU * float(i) / float(seg)
		var d := Vector2(cos(a), sin(a))
		pts.append(center + d * r_in)
		pts.append(center + d * r_out)
		cols.append(inner_col)
		cols.append(outer_col)
	for i in seg:
		var a0 := i * 2
		var b0 := ((i + 1) % seg) * 2
		idx.append_array([a0, a0 + 1, b0 + 1, a0, b0 + 1, b0])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)


## 柔和接触阴影
static func soft_shadow(ci: CanvasItem, center: Vector2, radii: Vector2, alpha := 0.28) -> void:
	radial(ci, center, radii, Color(0.1, 0.08, 0.16, alpha), Color(0.1, 0.08, 0.16, 0.0), 32)


# ───────────────────────── 线条 / 装饰 ─────────────────────────

## 带描边的粗线（舌头、绳子）
static func thick_line(ci: CanvasItem, a: Vector2, b: Vector2, color: Color, width: float,
		outline := Palette.OUTLINE, outline_w := Palette.OUTLINE_W_THIN) -> void:
	ci.draw_line(a, b, outline, width + outline_w * 2.0, true)
	ci.draw_circle(a, width * 0.5 + outline_w, outline, true, -1.0, true)
	ci.draw_circle(b, width * 0.5 + outline_w, outline, true, -1.0, true)
	ci.draw_line(a, b, color, width, true)
	ci.draw_circle(a, width * 0.5, color, true, -1.0, true)
	ci.draw_circle(b, width * 0.5, color, true, -1.0, true)


## 带描边的粗折线（平滑曲线用）
static func thick_polyline(ci: CanvasItem, pts: PackedVector2Array, color: Color, width: float,
		outline := Palette.OUTLINE, outline_w := Palette.OUTLINE_W_THIN) -> void:
	if pts.size() < 2:
		return
	ci.draw_polyline(pts, outline, width + outline_w * 2.0, true)
	ci.draw_circle(pts[0], width * 0.5 + outline_w, outline, true, -1.0, true)
	ci.draw_circle(pts[pts.size() - 1], width * 0.5 + outline_w, outline, true, -1.0, true)
	ci.draw_polyline(pts, color, width, true)
	ci.draw_circle(pts[0], width * 0.5, color, true, -1.0, true)
	ci.draw_circle(pts[pts.size() - 1], width * 0.5, color, true, -1.0, true)


## 竖直渐变矩形（天空用）
static func vgradient(ci: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	rect_vgrad(ci, rect, [[0.0, top], [1.0, bottom]])


## 四角星闪光
static func sparkle(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	if r < 0.6 or color.a < 0.02:
		return
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0 - PI * 0.5
		var rr := r if i % 2 == 0 else r * 0.28
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	fill(ci, pts, color, 0.8)


## 一排弯刺（荆棘坑）
static func spikes(ci: CanvasItem, rect: Rect2, color: Color, spike_w := 20.0, spike_h := 18.0) -> void:
	var count := maxi(1, int(rect.size.x / spike_w))
	var w := rect.size.x / count
	for i in count:
		var x0 := rect.position.x + i * w
		var tri := PackedVector2Array([
			Vector2(x0, rect.position.y + spike_h),
			Vector2(x0 + w * 0.5, rect.position.y),
			Vector2(x0 + w, rect.position.y + spike_h),
		])
		stroked_shape(ci, tri, color, Palette.OUTLINE, Palette.OUTLINE_W_THIN)


## 描边文字（居中）。outline 为字描边像素宽
static func label(ci: CanvasItem, pos: Vector2, text: String, size := 18, color := Palette.INK,
		outline_color := Color(1, 1, 1, 0.9), outline := 6, width := -1.0) -> void:
	var font := Palette.font()
	var w := width if width > 0.0 else font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := pos - Vector2(w * 0.5, -size * 0.35)
	if outline > 0 and outline_color.a > 0.0:
		ci.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, w, size, outline, outline_color)
	ci.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, w, size, color)


## 左对齐文字
static func label_left(ci: CanvasItem, pos: Vector2, text: String, size := 16, color := Palette.INK,
		max_w := -1.0) -> void:
	var font := Palette.font()
	ci.draw_string(font, pos + Vector2(0, size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, max_w, size, color,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL)
