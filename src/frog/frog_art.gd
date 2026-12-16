class_name FrogArt
extends RefCounted
## 青蛙角色美术（纯代码矢量绘制）。游戏里的蛙和 HUD 头像共用这一套。
##
## 造型：经典萌系青蛙 —— 饺子形身体 + 头顶两颗高高鼓起的大眼睛 + 两只带三趾的蹼脚。
## 画法：
##  1. 身体 + 眼鼓包 + 蹼脚 → 布尔并集成一个剪影 → 外扩一圈画统一描边（任何形变下线宽不变）
##  2. 剪影整体竖直渐变（头顶亮、脚底暗），无接缝
##  3. 身体右下暗面、左上高光、肚皮
##  4. 大眼睛（眼白渐变 + 大瞳孔 + 双高光）、腮红、嘴
##  5. 配饰：绿爸草帽 / 粉妈小花+睫毛 / 蓝老大红头巾 / 紫老二小芽
## 几何按参数缓存（小 LRU），静止时零开销。

const RX := 25.0
const RY := 21.0

const SIZE := [1.05, 1.0, 1.0, 0.92]       # 视觉体型（碰撞不变）
const EYE_TOP := 11.0                        # 眼鼓包高出身体顶部多少（叠罗汉落脚点要用）

var kind := 0
var _cache := {}
var _order: Array[String] = []


func _init(k := 0) -> void:
	kind = k


# ───────────────────────── 几何 ─────────────────────────

## 饺子形身体：上窄下宽、底部更平
static func body_points(c: Vector2, rx: float, ry: float, seg := 60) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in seg:
		var a := TAU * float(i) / float(seg)
		var cs := cos(a)
		var sn := sin(a)
		var x: float
		var y: float
		if sn > 0.0:
			var n := 2.6
			x = signf(cs) * pow(absf(cs), 2.0 / n) * rx
			y = pow(sn, 2.0 / n) * ry
		else:
			x = cs * rx * (1.0 + 0.1 * sn)          # 顶部收窄
			y = sn * ry
		pts.append(c + Vector2(x, y))
	return pts


static func _largest(polys: Array) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_a := -1.0
	for p: PackedVector2Array in polys:
		var a := absf(_area(p))
		if a > best_a:
			best_a = a
			best = p
	return best


static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


static func _union(a: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array:
	var r := Geometry2D.merge_polygons(a, b)
	return _largest(r) if r.size() > 0 else a


static func _shift(p: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var out := p.duplicate()
	for i in out.size():
		out[i] += d
	return out


## 一只蹼脚：脚掌 + 三个圆脚趾
static func _foot(center: Vector2, half: Vector2, side: float) -> PackedVector2Array:
	var f := DrawUtil.ellipse_points(center, half, 24)
	for t in 3:
		var a := lerpf(0.15, 1.05, float(t) / 2.0) * PI * 0.5
		var dir := Vector2(cos(a) * side, sin(a) * 0.55)
		var tc := center + Vector2(dir.x * half.x * 0.95, half.y * 0.35 + dir.y * half.y)
		f = _union(f, DrawUtil.ellipse_points(tc, Vector2(half.y * 0.55, half.y * 0.5), 16))
	return f


func _build(sx: float, sy: float, puff: float, mouth: float) -> Dictionary:
	var size: float = SIZE[kind]
	var balloon := puff if kind == Frog.Kind.PURPLE else 0.0
	var rx := RX * size * sx
	var ry := RY * size * sy
	if kind == Frog.Kind.PURPLE:
		rx *= 1.0 + 0.32 * puff
		ry *= 1.0 + 0.62 * puff
	else:
		rx *= 1.0 + 0.24 * puff
		ry *= 1.0 + 0.08 * puff
	var feet_y := RY
	var c := Vector2(0, feet_y - ry)
	var es := sqrt(sx * sy)

	var er := RX * size * 0.47 * es * (1.08 if kind == Frog.Kind.PURPLE else 1.0)
	var ex := rx * (0.5 - 0.08 * balloon)
	var ey := c.y - ry * (0.88 - 0.1 * balloon)

	var body := body_points(c, rx, ry)
	var eye_l := DrawUtil.ellipse_points(Vector2(-ex, ey), Vector2(er, er), 40)
	var eye_r := DrawUtil.ellipse_points(Vector2(ex, ey), Vector2(er, er), 40)
	var head := _union(_union(body, eye_l), eye_r)

	var fh := Vector2(RX * size * 0.3 * sx, RY * size * 0.17) * (1.0 - 0.45 * balloon)
	var fc := Vector2(rx * 0.6, feet_y - fh.y * 0.95 - balloon * 3.0)
	var foot_l := _foot(Vector2(-fc.x, fc.y), fh, -1.0)
	var foot_r := _foot(Vector2(fc.x, fc.y), fh, 1.0)
	var sil := _union(_union(head, foot_l), foot_r)
	var outline_poly := _largest(Geometry2D.offset_polygon(sil, Palette.OUTLINE_W * size, Geometry2D.JOIN_ROUND))

	var shade := Geometry2D.clip_polygons(body, _shift(body, Vector2(-0.14 * rx, -0.18 * ry)))
	var belly_c := c + Vector2(0, ry * 0.42)
	var belly := Geometry2D.intersect_polygons(
		DrawUtil.ellipse_points(belly_c, Vector2(rx * 0.58, ry * 0.52), 40), body)

	var mouth_y := c.y - ry * 0.02
	var mouth_poly := PackedVector2Array()
	var tongue_poly: Array = []
	if mouth > 0.05:
		var mw := rx * (0.34 + 0.1 * mouth)
		var mh := ry * (0.16 + 0.34 * mouth)
		for i in range(19):
			var t := PI * float(i) / 18.0
			mouth_poly.append(Vector2(cos(t) * mw, mouth_y + sin(t) * mh))
		tongue_poly = Geometry2D.intersect_polygons(
			DrawUtil.ellipse_points(Vector2(0, mouth_y + mh * 0.95), Vector2(mw * 0.68, mh * 0.58), 24), mouth_poly)

	return {
		"rx": rx, "ry": ry, "c": c, "size": size, "es": es, "balloon": balloon,
		"ex": ex, "ey": ey, "er": er, "fc": fc, "fh": fh,
		"sil": sil, "outline": outline_poly, "head": head, "body": body,
		"eye_l": eye_l, "eye_r": eye_r,
		"shade": shade, "belly": belly, "belly_c": belly_c,
		"mouth_y": mouth_y, "mouth_poly": mouth_poly, "tongue": tongue_poly,
		"y_top": ey - er, "y_bot": feet_y,
	}


func _get_geo(sx: float, sy: float, puff: float, mouth: float) -> Dictionary:
	var key := "%.3f|%.3f|%.2f|%.2f" % [snappedf(sx, 0.004), snappedf(sy, 0.004), snappedf(puff, 0.02), snappedf(mouth, 0.05)]
	if _cache.has(key):
		return _cache[key]
	var g := _build(snappedf(sx, 0.004), snappedf(sy, 0.004), snappedf(puff, 0.02), snappedf(mouth, 0.05))
	_cache[key] = g
	_order.append(key)
	if _order.size() > 40:
		_cache.erase(_order.pop_front())
	return g


# ───────────────────────── 绘制 ─────────────────────────

## 画一只青蛙。原点 = 碰撞盒中心，地面在 y=+RY。
## look: 瞳孔看向（-1..1）；blink: 0 睁 → 1 闭；happy: 弯弯笑眼（HUD / 过关）
func draw(ci: CanvasItem, squash: Vector2, puff: float, mouth: float, look: Vector2,
		blink: float, ground_shadow := true, happy := false) -> void:
	var g := _get_geo(squash.x, squash.y, puff, mouth)
	var k := kind
	var top: Color = Palette.FROG_TOP[k]
	var mid: Color = Palette.FROG_BODY[k]
	var bot: Color = Palette.FROG_BOTTOM[k]
	var rx: float = g.rx
	var ry: float = g.ry
	var c: Vector2 = g.c

	if ground_shadow:
		DrawUtil.soft_shadow(ci, Vector2(0, RY + 1.5), Vector2(RX * g.size * 1.1, 6.5), 0.34)

	_draw_back_accessory(ci, g)

	# 1) 统一描边 2) 剪影渐变（顶色只占眼鼓包上缘一点点，避免眼睛一圈发白像戴眼镜）
	DrawUtil.fill(ci, g.outline, Palette.OUTLINE)
	DrawUtil.fill_bands(ci, g.sil, [[g.y_top, top], [g.ey, mid.lerp(top, 0.35)], [c.y + ry * 0.2, mid], [g.y_bot, bot]], 0.0)
	# 3) 暗面 + 肚皮 + 高光
	for p: PackedVector2Array in g.shade:
		DrawUtil.poly(ci, p, Palette.with_alpha(bot, 0.5))
	for p: PackedVector2Array in g.belly:
		DrawUtil.fill_vgrad(ci, p, Palette.FROG_BELLY[k], Palette.FROG_BELLY_SHADE[k], g.belly_c.y - ry * 0.5, RY, 0.0)
	_draw_mid_accessory(ci, g)
	var hl := DrawUtil.ellipse_points(c + Vector2(-rx * 0.5, -ry * 0.28), Vector2(rx * 0.13, ry * 0.08), 18)
	DrawUtil.poly(ci, hl, Palette.with_alpha(Color.WHITE, 0.4))
	# 4) 蹼脚趾缝
	var fc: Vector2 = g.fc
	var fh: Vector2 = g.fh
	for s: float in [-1.0, 1.0]:
		for t: float in [0.15, 0.55]:
			var x := s * (fc.x + fh.x * t)
			ci.draw_line(Vector2(x, fc.y + fh.y * 0.1), Vector2(x + s * 1.5, fc.y + fh.y * 0.95), Palette.with_alpha(Palette.OUTLINE, 0.35), 1.5, true)
	# 5) 眼睛
	_draw_eyes(ci, g, look, blink, happy)
	# 6) 腮红 + 鼻孔
	for s: float in [-1.0, 1.0]:
		DrawUtil.radial(ci, Vector2(s * rx * 0.62, c.y + ry * 0.02), Vector2(rx * 0.17, ry * 0.11) * (1.0 + 0.4 * puff),
			Palette.CHEEK, Palette.with_alpha(Palette.CHEEK, 0.0), 24)
		ci.draw_circle(Vector2(s * rx * 0.09, c.y - ry * 0.3), 1.2 * g.size, Palette.with_alpha(Palette.OUTLINE, 0.5), true, -1.0, true)
	# 7) 嘴
	_draw_mouth(ci, g, mouth, puff)
	# 8) 头顶配饰
	_draw_top_accessory(ci, g)
	if g.balloon > 0.05:
		var b: float = g.balloon
		var bh := DrawUtil.ellipse_points(c + Vector2(-rx * 0.46, -ry * 0.1), Vector2(rx * 0.1, ry * 0.2) * b, 18)
		DrawUtil.poly(ci, bh, Palette.with_alpha(Color.WHITE, 0.35 * b))


func _draw_eyes(ci: CanvasItem, g: Dictionary, look: Vector2, blink: float, happy: bool) -> void:
	var ex: float = g.ex
	var ey: float = g.ey
	var er: float = g.er
	var wr := er * 0.74
	var baby: bool = kind == Frog.Kind.PURPLE
	var pr: float = wr * (0.62 if baby else 0.55)
	for s: float in [-1.0, 1.0]:
		var wc := Vector2(s * ex, ey + er * 0.13)
		if happy or blink > 0.8:
			var arc := PackedVector2Array()
			for i in range(13):
				var t := PI * (0.12 + 0.76 * float(i) / 12.0)
				var yy := -sin(t) * wr * 0.42 if happy else sin(t) * wr * 0.2
				arc.append(wc + Vector2(cos(t) * wr * 0.7, yy + wr * 0.1))
			ci.draw_polyline(arc, Palette.INK, 2.6 * g.size, true)
			continue
		var wpts := DrawUtil.ellipse_points(wc, Vector2(wr, wr * (1.0 - 0.9 * blink)), 36)
		DrawUtil.fill_vgrad(ci, wpts, Color.WHITE, Color("e6ecf6"), wc.y - wr, wc.y + wr)
		DrawUtil.stroke(ci, wpts, Palette.with_alpha(Palette.FROG_BOTTOM[kind].darkened(0.35), 0.8), 1.6)
		if blink > 0.5:
			continue
		# 瞳孔：看向 look，略微下沉（显得乖）
		var lk := look.limit_length(1.0) * (wr - pr) * 0.8 + Vector2(0, wr * 0.06)
		var pc := wc + lk
		var ppts := DrawUtil.ellipse_points(pc, Vector2(pr, pr * 1.05), 32)
		DrawUtil.fill_vgrad(ci, ppts, Color("2a1d33"), Color("543a6e"), pc.y - pr, pc.y + pr)
		ci.draw_circle(pc + Vector2(-pr * 0.32, -pr * 0.36), pr * 0.4, Color.WHITE, true, -1.0, true)
		ci.draw_circle(pc + Vector2(pr * 0.38, pr * 0.32), pr * 0.17, Palette.with_alpha(Color.WHITE, 0.9), true, -1.0, true)
		if kind == Frog.Kind.PINK:
			for i in 3:
				var a := -PI * (0.6 + 0.13 * i) if s < 0 else -PI * (0.4 - 0.13 * i)
				var d := Vector2(cos(a), sin(a))
				ci.draw_line(wc + d * er * 0.98, wc + d * er * 1.32, Palette.INK, 2.0, true)


func _draw_mouth(ci: CanvasItem, g: Dictionary, mouth: float, puff: float) -> void:
	var rx: float = g.rx
	var ry: float = g.ry
	var my: float = g.mouth_y
	if mouth > 0.05:
		var mp: PackedVector2Array = g.mouth_poly
		DrawUtil.fill_vgrad(ci, mp, Color("7a2040"), Palette.MOUTH_INNER, my, my + ry * 0.5)
		for tp: PackedVector2Array in g.tongue:
			DrawUtil.poly(ci, tp, Palette.TONGUE)
		DrawUtil.stroke(ci, mp, Palette.INK, 2.4 * g.size)
		return
	if puff > 0.4 and kind == Frog.Kind.BLUE:
		DrawUtil.stroked_circle(ci, Vector2(0, my + ry * 0.06), rx * 0.075, Palette.MOUTH_INNER, Palette.INK, 2.0)
		return
	var w := rx * 0.36
	var pts := PackedVector2Array()
	for i in range(17):
		var t := float(i) / 16.0
		pts.append(Vector2(lerpf(-w, w, t), my + sin(t * PI) * ry * 0.15))
	ci.draw_polyline(pts, Palette.INK, 2.6 * g.size, true)
	for p in [pts[0], pts[pts.size() - 1]]:
		ci.draw_circle(p, 1.3 * g.size, Palette.INK, true, -1.0, true)


## 身后：蓝老大头巾的飘带
func _draw_back_accessory(ci: CanvasItem, g: Dictionary) -> void:
	if kind != Frog.Kind.BLUE:
		return
	var rx: float = g.rx
	var ky: float = g.ey + g.er * 0.35
	var kx: float = g.ex + g.er * 0.55
	var t := Time.get_ticks_msec() / 1000.0
	for i in 2:
		var w := sin(t * 6.0 + i * 1.3) * 2.5
		var tail := PackedVector2Array([
			Vector2(kx - 2, ky - 3), Vector2(kx + rx * 0.5, ky - 8 + i * 9 + w),
			Vector2(kx + rx * 0.62, ky - 3 + i * 9 + w), Vector2(kx + rx * 0.44, ky + 1 + i * 9 + w * 0.5), Vector2(kx - 2, ky + 4)])
		DrawUtil.fill(ci, Geometry2D.offset_polygon(tail, Palette.OUTLINE_W_THIN, Geometry2D.JOIN_ROUND)[0], Palette.OUTLINE)
		DrawUtil.fill_vgrad(ci, tail, Color("ff6a5c"), Color("d93d4a"), ky - 8, ky + 12)


## 身体上、眼睛下：蓝老大头巾横在两眼之间的额头
func _draw_mid_accessory(ci: CanvasItem, g: Dictionary) -> void:
	if kind != Frog.Kind.BLUE:
		return
	var rx: float = g.rx
	var ey: float = g.ey
	var er: float = g.er
	var y0 := ey + er * 0.1
	var h := er * 0.5
	var band := Geometry2D.intersect_polygons(g.head, PackedVector2Array([
		Vector2(-rx * 2, y0), Vector2(rx * 2, y0), Vector2(rx * 2, y0 + h), Vector2(-rx * 2, y0 + h)]))
	for bp: PackedVector2Array in band:
		DrawUtil.fill_vgrad(ci, bp, Color("ff6a5c"), Color("d93d4a"), y0, y0 + h)
		ci.draw_line(Vector2(-rx, y0 + h * 0.35), Vector2(rx, y0 + h * 0.35), Palette.with_alpha(Color.WHITE, 0.35), 1.5, true)
	# 眼睛重新盖上来，让头巾看起来绕在眼睛后面
	var top: Color = Palette.FROG_TOP[kind]
	var bot: Color = Palette.FROG_BOTTOM[kind]
	for ep: PackedVector2Array in [g.eye_l, g.eye_r]:
		DrawUtil.fill_vgrad(ci, ep, top, bot, g.y_top, g.y_bot, 0.0)
	# 头巾上下沿线
	for bp: PackedVector2Array in band:
		DrawUtil.stroke(ci, bp, Palette.with_alpha(Palette.OUTLINE, 0.0), 0.0)
	var kx: float = g.ex + er * 0.55
	var ky := ey + er * 0.35
	DrawUtil.stroked_circle(ci, Vector2(kx, ky), er * 0.28, Color("ff6a5c"), Palette.OUTLINE, Palette.OUTLINE_W_THIN)


## 头顶：绿爸草帽 / 粉妈小花 / 紫老二小芽
func _draw_top_accessory(ci: CanvasItem, g: Dictionary) -> void:
	var rx: float = g.rx
	var ey: float = g.ey
	var er: float = g.er
	var ow := Palette.OUTLINE_W_THIN
	match kind:
		Frog.Kind.GREEN:
			var base := Vector2(0, ey - er * 0.72)
			var rot := -0.12
			var brim := _rot(DrawUtil.ellipse_points(Vector2.ZERO, Vector2(rx * 0.46, er * 0.2), 32), base, rot)
			var crown := PackedVector2Array()
			for i in range(21):
				var t := PI + PI * float(i) / 20.0
				crown.append(Vector2(cos(t) * rx * 0.27, sin(t) * er * 0.62 - er * 0.04))
			crown = _rot(crown, base, rot)
			DrawUtil.stroked_shape(ci, brim, Color("f4cf6e"), Palette.OUTLINE, ow)
			DrawUtil.fill(ci, crown, Color("f7d97f"))
			var band := Geometry2D.intersect_polygons(crown, _rot(PackedVector2Array([
				Vector2(-rx, -er * 0.3), Vector2(rx, -er * 0.3), Vector2(rx, -er * 0.04), Vector2(-rx, -er * 0.04)]), base, rot))
			for bp: PackedVector2Array in band:
				DrawUtil.poly(ci, bp, Color("e2584f"))
			DrawUtil.stroke(ci, crown, Palette.OUTLINE, ow)
			ci.draw_line(base + Vector2(-rx * 0.2, -er * 0.38).rotated(rot), base + Vector2(rx * 0.1, -er * 0.5).rotated(rot), Palette.with_alpha(Color.WHITE, 0.55), 1.5, true)
		Frog.Kind.PINK:
			var fc := Vector2(-g.ex - er * 0.15, ey - er * 0.9)
			var pr := er * 0.33
			for i in 5:
				var a := TAU * float(i) / 5.0 - PI * 0.5
				DrawUtil.stroked_circle(ci, fc + Vector2(cos(a), sin(a)) * pr * 1.05, pr * 0.78, Palette.FLOWER_WHITE, Palette.OUTLINE, 2.0)
			DrawUtil.stroked_circle(ci, fc, pr * 0.62, Palette.FLOWER_YELLOW, Palette.OUTLINE, 2.0)
			ci.draw_circle(fc + Vector2(-pr * 0.2, -pr * 0.2), pr * 0.2, Palette.with_alpha(Color.WHITE, 0.8), true, -1.0, true)
		Frog.Kind.PURPLE:
			var base := Vector2(0, ey - er * 0.55)
			var tip := base + Vector2(1.0, -er * 0.75)
			ci.draw_line(base, tip, Palette.OUTLINE, 4.2, true)
			ci.draw_line(base, tip, Palette.LEAF, 2.2, true)
			for s: float in [-1.0, 1.0]:
				var lc := tip + Vector2(s * er * 0.42, er * 0.02)
				var leaf := _leaf(lc, Vector2(er * 0.44, er * 0.24), -s * 0.4)
				DrawUtil.fill_vgrad(ci, leaf, Palette.LEAF_LIGHT, Palette.LEAF, lc.y - er * 0.24, lc.y + er * 0.24)
				DrawUtil.stroke(ci, leaf, Palette.OUTLINE, 2.0)


static func _rot(pts: PackedVector2Array, origin: Vector2, a: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(origin + p.rotated(a))
	return out


static func _leaf(center: Vector2, half: Vector2, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(20):
		var t := TAU * float(i) / 20.0
		var p := Vector2(cos(t) * half.x, sin(t) * half.y * (1.0 - 0.6 * cos(t) * cos(t)))
		pts.append(center + p.rotated(rot))
	return pts


## 画面上青蛙的最高点（眼鼓包顶）相对原点的 y（负数）。叠罗汉时上面的蛙踩在这里，和画面一致。
static func top_y(k: int, squash: Vector2, puff: float) -> float:
	var size: float = SIZE[k]
	var balloon := puff if k == Frog.Kind.PURPLE else 0.0
	var ry := RY * size * squash.y * (1.0 + (0.62 if k == Frog.Kind.PURPLE else 0.08) * puff)
	var rx := RX * size * squash.x * (1.0 + (0.32 if k == Frog.Kind.PURPLE else 0.24) * puff)
	var c_y := RY - ry
	var es := sqrt(squash.x * squash.y)
	var er := RX * size * 0.47 * es * (1.08 if k == Frog.Kind.PURPLE else 1.0)
	var ey := c_y - ry * (0.88 - 0.1 * balloon)
	return minf(ey - er, c_y - ry) + rx * 0.0


## HUD 用：缩放画整只蛙，居中到 center，宽约 w
func draw_icon(ci: CanvasItem, center: Vector2, w: float, happy := false) -> void:
	var s := w / (RX * 2.4)
	ci.draw_set_transform(center + Vector2(0, RY * 0.15 * s), 0.0, Vector2(s, s))
	draw(ci, Vector2.ONE, 0.0, 0.0, Vector2(0.15, 0.1), 0.0, false, happy)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
