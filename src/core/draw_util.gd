class_name DrawUtil
## 代码绘制工具：所有角色、场景、UI 都用这些基本图形拼出来，不用贴图。

const ELLIPSE_SEGMENTS := 40

static var _box_cache := {}


static func ellipse_points(center: Vector2, radii: Vector2, segments := ELLIPSE_SEGMENTS) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(segments)
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts[i] = center + Vector2(cos(a) * radii.x, sin(a) * radii.y)
	return pts


## 带粗描边的椭圆
static func ellipse(ci: CanvasItem, center: Vector2, radii: Vector2, fill: Color,
		outline := Palette.OUTLINE, width := Palette.OUTLINE_W) -> void:
	var pts := ellipse_points(center, radii)
	ci.draw_colored_polygon(pts, fill)
	if width > 0.0:
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, outline, width, true)


static func circle(ci: CanvasItem, center: Vector2, radius: float, fill: Color,
		outline := Palette.OUTLINE, width := Palette.OUTLINE_W) -> void:
	ci.draw_circle(center, radius, fill, true, -1.0, true)
	if width > 0.0:
		ci.draw_arc(center, radius, 0.0, TAU, 32, outline, width, true)


## 圆角矩形（粗描边）。StyleBox 按参数缓存，避免每帧 new。
static func rounded_rect(ci: CanvasItem, rect: Rect2, fill: Color, radius := 8,
		outline := Palette.OUTLINE, width := int(Palette.OUTLINE_W)) -> void:
	var key := "%s|%d|%s|%d" % [fill.to_html(), radius, outline.to_html(), width]
	var sb: StyleBoxFlat = _box_cache.get(key)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = fill
		sb.set_corner_radius_all(radius)
		sb.set_border_width_all(width)
		sb.border_color = outline
		sb.anti_aliasing = true
		sb.corner_detail = 6
		_box_cache[key] = sb
	ci.draw_style_box(sb, rect)


## 带描边的粗线（舌头、绳子）
static func thick_line(ci: CanvasItem, a: Vector2, b: Vector2, color: Color, width: float,
		outline := Palette.OUTLINE, outline_w := Palette.OUTLINE_W_THIN) -> void:
	ci.draw_line(a, b, outline, width + outline_w * 2.0, true)
	ci.draw_circle(a, width * 0.5 + outline_w, outline, true, -1.0, true)
	ci.draw_circle(b, width * 0.5 + outline_w, outline, true, -1.0, true)
	ci.draw_line(a, b, color, width, true)
	ci.draw_circle(a, width * 0.5, color, true, -1.0, true)
	ci.draw_circle(b, width * 0.5, color, true, -1.0, true)


## 竖直渐变填充（天空用）
static func vgradient(ci: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	var pts := PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)])
	var cols := PackedColorArray([top, top, bottom, bottom])
	ci.draw_polygon(pts, cols)


## 一排三角刺（荆棘坑）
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
		ci.draw_colored_polygon(tri, color)
		var loop := tri.duplicate()
		loop.append(tri[0])
		ci.draw_polyline(loop, Palette.OUTLINE, Palette.OUTLINE_W_THIN, true)


## 描边文字（居中）
static func label(ci: CanvasItem, pos: Vector2, text: String, size := 18, color := Palette.INK,
		outline_color := Color(1, 1, 1, 0.9), outline := 6, width := -1.0) -> void:
	var font := Palette.font()
	var w := width if width > 0.0 else font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := pos - Vector2(w * 0.5, -size * 0.35)
	if outline > 0:
		ci.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, w, size, outline, outline_color)
	ci.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, w, size, color)
