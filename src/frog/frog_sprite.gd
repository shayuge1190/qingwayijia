class_name FrogSprite
extends RefCounted
## 青蛙像素小人（程序生成，不用任何贴图素材）。
## 1 个美术像素 = 2 个世界单位；镜头固定 0.5 倍，所以在 640x360 的基准画面上正好是 1 个像素。
##
## 造型：圆圆的身体（宽:高 ≈ 3:2，底部稍平，坐得稳）+ 坐在头顶的两颗大白眼球（完整描边、
## 3x3 大黑瞳孔、左上一颗高光）+ U 形笑嘴 + 嘴角两侧腮红 + 两只圆脚。纯平涂：本色 + 深色描边。
## 挤压 / 鼓气 / 张嘴 / 眨眼 / 看向，都按参数重新生成一张像素图并缓存（静止时零开销）。
## 配饰很小，只为认出一家人：绿爸红领结、粉妈头顶小黄花、蓝老大红围巾、紫老二头顶小芽。
## style 变量保留了另外两种上色方案（浅肚皮 / 肚皮 + 暗面），画廊 --gallery-styles 并排对比。

const PX := 2.0
const W := 60
const H := 56
const FOOT := 48                     # 脚底边所在的行（这一行本身不画）

# 体型（像素）：身体半宽 / 半高、眼球半径（含描边）
const BODY_RX := [11.6, 11.0, 11.0, 9.4]
const BODY_RY := [8.6, 8.2, 8.2, 7.2]
const EYE_R := [4.7, 4.5, 4.5, 4.5]

## 0 = 纯平涂（默认，最干净） / 1 = 平涂 + 浅肚皮 / 2 = 肚皮 + 底边一圈暗面（画廊对比用）
static var style := 0

const EYE_WHITE := Color("ffffff")
const EYE_SHADE := Color("d6e0ee")
const RED := Color("ff5a5f")
const RED_DARK := Color("b8323f")
const FLOWER := Color("ffffff")
const YELLOW := Color("ffcf3a")
const SPROUT := Color("6fd45f")
const SPROUT_DARK := Color("2f7d3a")

var kind := 0
var _cache := {}
var _order: Array[String] = []


func _init(k := 0) -> void:
	kind = k


# ───────────────────────── 几何（像素坐标，y 向下） ─────────────────────────

static func geo(k: int, sx: float, sy: float, puff: float) -> Dictionary:
	var balloon: float = puff if k == 3 else 0.0
	var cheek: float = puff if k != 3 else 0.0
	var rx: float = float(BODY_RX[k]) * sx * (1.0 + 0.28 * cheek)
	var ry: float = float(BODY_RY[k]) * sy * (1.0 + 0.06 * cheek)
	if balloon > 0.0:
		# 气球：变成一个明显更大的正圆
		var rr: float = float(BODY_RX[k]) * 1.3
		rx = lerpf(rx, rr, balloon)
		ry = lerpf(ry, rr, balloon)
	var foot_h: float = roundf(1.0 * (1.0 - balloon))
	var cx: float = W * 0.5
	var cy: float = float(FOOT) - foot_h - ry
	var er: float = float(EYE_R[k]) * clampf(sqrt(sx * sy), 0.88, 1.08)
	var ex: float = minf(rx * (0.54 if k == 3 else 0.52), rx + 0.6 - er)
	# 眼球坐在头顶上：圆心略高于头顶线，头顶那条线从两只眼球下半截后面穿过
	var ey: float = lerpf(cy - ry - 0.4, cy - ry * 0.55, balloon)
	var my: float = cy + ry * lerpf(0.22, 0.12, balloon)
	return {"rx": rx, "ry": ry, "cx": cx, "cy": cy, "er": er, "ex": ex, "ey": ey, "my": my,
		"foot_h": foot_h, "balloon": balloon}


static func row_to_local_y(row: float) -> float:
	return (row - FOOT) * PX + Frog.RADIUS_Y


## 头顶（眼球顶）的本地 y —— 叠罗汉时上面的蛙踩在这里
static func top_local_y(k: int, squash: Vector2, puff: float) -> float:
	var g := geo(k, squash.x, squash.y, puff)
	var top: float = minf(float(g.ey) - float(g.er), float(g.cy) - float(g.ry))
	return row_to_local_y(top)


## 嘴的本地坐标（舌头从这里出来）
static func mouth_local(k: int, squash: Vector2, puff: float, facing: float) -> Vector2:
	var g := geo(k, squash.x, squash.y, puff)
	var mx: float = float(g.cx) + facing * 2.0
	return Vector2((mx - W * 0.5) * PX, row_to_local_y(float(g.my)))


static func local_rect() -> Rect2:
	return Rect2(Vector2(-W * 0.5 * PX, Frog.RADIUS_Y - FOOT * PX), Vector2(W, H) * PX)


# ───────────────────────── 生成 + 缓存 ─────────────────────────

func texture(squash: Vector2, puff: float, mouth: float, look: Vector2i, blink: bool, happy: bool, facing: int) -> ImageTexture:
	var sx := snappedf(squash.x, 0.04)
	var sy := snappedf(squash.y, 0.04)
	var pf := snappedf(clampf(puff, 0.0, 1.0), 0.1)
	var mo := 0 if mouth < 0.2 else (1 if mouth < 0.7 else 2)
	var f := 1 if facing >= 0 else -1
	var key := "%d|%.2f|%.2f|%.1f|%d|%d|%d|%d|%d|%d" % [style, sx, sy, pf, mo, look.x, look.y, int(blink), int(happy), f]
	if _cache.has(key):
		return _cache[key]
	var tex := ImageTexture.create_from_image(render(sx, sy, pf, mo, look, blink, happy, f))
	_cache[key] = tex
	_order.append(key)
	if _order.size() > 64:
		_cache.erase(_order.pop_front())
	return tex


func render(sx: float, sy: float, puff: float, mo: int, look: Vector2i, blink: bool, happy: bool, facing: int) -> Image:
	var k := kind
	var g := geo(k, sx, sy, puff)
	var rx: float = g.rx
	var ry: float = g.ry
	var cx: float = g.cx
	var cy: float = g.cy
	var er: float = g.er
	var ex: float = g.ex
	var ey: float = g.ey
	var balloon: float = g.balloon
	var f := float(facing)
	var use_belly := style != 0
	var use_shade := style == 2

	var c_line: Color = Palette.FROG_LINE[k]
	var c_shade: Color = Palette.FROG_SHADE[k]
	var c_base: Color = Palette.FROG_BODY[k]
	var c_light: Color = Palette.FROG_LIGHT[k]
	var c_belly: Color = Palette.FROG_BELLY[k]

	var n := W * H
	var body := PackedByteArray()
	body.resize(n)
	var eyes := PackedByteArray()
	eyes.resize(n)
	var cols := PackedColorArray()
	cols.resize(n)
	cols.fill(Color(0, 0, 0, 0))

	var e1 := Vector2(cx - ex + f * 0.8, ey)
	var e2 := Vector2(cx + ex + f * 0.8, ey)
	var er2 := er * er
	var foot_r := Vector2(3.2, 2.3) * (1.0 - 0.55 * balloon)
	var foot_x: float = rx * 0.56
	var foot_y: float = float(FOOT) - foot_r.y + 0.2

	# 1) 形状：身体（含脚、后腿）/ 眼球
	for y in H:
		for x in W:
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var i := y * W + x
			if _in_body(p, cx, cy, rx, ry, balloon):
				body[i] = 1
			elif y < FOOT and balloon < 0.95 and (_in_ell(p, Vector2(cx - foot_x, foot_y), foot_r) or _in_ell(p, Vector2(cx + foot_x, foot_y), foot_r)):
				body[i] = 1
			if (p - e1).length_squared() <= er2:
				eyes[i] = 1
			elif (p - e2).length_squared() <= er2:
				eyes[i] = 2

	# 2) 身体上色：本色 → 浅肚皮（嘴下面一小块） → 底边一圈暗面（style 2）
	var belly_c := Vector2(cx + f * 0.5, cy + ry * 0.66)
	var belly_r := Vector2(rx * 0.46, ry * 0.36)
	for y in H:
		for x in W:
			var i := y * W + x
			if body[i] == 0 and eyes[i] == 0:
				continue
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var c := c_base
			if body[i] == 1:
				if use_belly and _in_ell(p, belly_c, belly_r):
					c = c_belly
				if use_shade and not _in_body(p + Vector2(0.0, 1.6), cx, cy, rx, ry, balloon) and p.y > cy:
					c = c_shade
			cols[i] = c

	# 3) 整体剪影描边（剪影内侧一圈 = 描边色，细且不会糊成两层）
	for y in H:
		for x in W:
			var i := y * W + x
			if (body[i] != 0 or eyes[i] != 0) and _border(body, eyes, x, y):
				cols[i] = c_line

	# 4) 眼球后面的配饰（帽子 / 花 / 小芽）
	_back_accessory(cols, body, eyes, k, g, f, c_line)

	# 5) 眼球：完整描边 + 眼白（右下一点阴影）+ 大瞳孔 + 高光；眨眼 / 开心时闭眼
	for which in [1, 2]:
		var ec: Vector2 = e1 if which == 1 else e2
		for y in range(maxi(0, int(ec.y - er) - 1), mini(H, int(ec.y + er) + 2)):
			for x in range(maxi(0, int(ec.x - er) - 1), mini(W, int(ec.x + er) + 2)):
				var i := y * W + x
				if eyes[i] != which:
					continue
				if _eye_border(eyes, x, y, which):
					cols[i] = c_line
				elif blink or happy:
					cols[i] = c_base
				else:
					cols[i] = EYE_WHITE
		# 瞳孔：3x3，居中稍偏下、往朝向偏一点
		var px := int(floor(ec.x - 1.5 + f * 0.6 + look.x + 0.5))
		var py := int(floor(ec.y - 1.5 + 0.6 + look.y + 0.5))
		if happy:
			for d: Vector2i in [Vector2i(-2, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0), Vector2i(2, 1)]:
				_put(cols, int(round(ec.x)) + d.x, int(round(ec.y + 0.3)) + d.y, Palette.EYE)
		elif blink:
			for xx in range(int(round(ec.x - er + 1.6)), int(round(ec.x + er - 1.6)) + 1):
				_put(cols, xx, int(round(ec.y + 0.4)), c_line)
		else:
			for yy in 3:
				for xx in 3:
					_put(cols, px + xx, py + yy, Palette.EYE)
			_put(cols, px, py, EYE_WHITE)       # 高光固定在左上（光从左上来）

	# 6) 嘴 + 腮红
	var my := int(round(float(g.my)))
	var mxc: float = cx + f * 2.0
	var mw := clampi(int(round(rx * 0.72)), 5, 9)
	if balloon > 0.5 or (k == 2 and puff > 0.4):
		mw = 4
	var m0 := int(round(mxc - mw * 0.5))
	if mo == 0:
		# 笑嘴：U 形，宽嘴两角往上翘两格；含着东西时只是一条短线
		for i in mw:
			var d := mini(i, mw - 1 - i)
			var yy := my - 1 + mini(d, 2) if mw >= 6 else my
			if mw >= 6 and d >= 2:
				yy = my + 1
			_put(cols, m0 + i, yy, c_line)
	else:
		# 张嘴：上唇一条线 + 一行深红嘴里（中间粉舌头）+ 收窄的下唇；大张嘴多一行深红
		var ow := mw
		var o0 := int(round(mxc - ow * 0.5))
		for i in ow:
			_put(cols, o0 + i, my - 1, c_line)
		var rows := 1 if mo == 1 else 2
		for r in rows:
			for i in ow:
				var c := Palette.MOUTH
				if i == 0 or i == ow - 1:
					c = c_line
				elif r == rows - 1 and i >= 2 and i <= ow - 3:
					c = Palette.TONGUE
				_put(cols, o0 + i, my + r, c)
		for i in range(1, ow - 1):
			_put(cols, o0 + i, my + rows, c_line)
	# 腮红：嘴角外面各 2 像素
	var cheek_c: Color = Palette.FROG_CHEEK[k]
	_put(cols, m0 - 3, my - 1, cheek_c)
	_put(cols, m0 - 2, my - 1, cheek_c)
	_put(cols, m0 + mw + 1, my - 1, cheek_c)
	_put(cols, m0 + mw + 2, my - 1, cheek_c)

	# 7) 身体前面的配饰：绿爸红领结 / 蓝老大红围巾
	if k == 2 and balloon < 0.5 and puff < 0.4:
		# 围巾系在嘴下面（青蛙没脖子，就系在“下巴”这一圈），两行：亮红 + 暗红
		var row := my + 2
		for y in [row, row + 1]:
			for x in W:
				var i: int = y * W + x
				if body[i] == 1 and not _border(body, eyes, x, y):
					cols[i] = RED if y == row else RED_DARK
		# 围巾的结在身后那一侧，搭出身体外 2 像素
		var back := -int(f)
		var edge_x := int(round(cx + back * (rx - 0.5)))
		for d: Vector2i in [Vector2i(back, 0), Vector2i(back * 2, 1), Vector2i(back, 1), Vector2i(back * 2, 2)]:
			_put(cols, edge_x + d.x, row + d.y, RED if d.y == 0 else RED_DARK)
	if k == 0 and balloon < 0.5:
		var bx := int(round(cx + f * 1.0)) - 2
		var by := my + (3 if mo < 2 else 4)
		var bow := ["XX.XX", "XXOXX", "XX.XX"]
		for r in bow.size():
			var row: String = bow[r]
			for c in row.length():
				if row[c] == "X":
					_put(cols, bx + c, by + r, RED)
				elif row[c] == "O":
					_put(cols, bx + c, by + r, RED_DARK)

	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			var c: Color = cols[y * W + x]
			if c.a > 0.0:
				img.set_pixel(x, y, c)
	return img


## 眼球后面的配饰：蓝老大的帽子、粉妈的花、紫老二的小芽（伸出轮廓的部分自带深色描边）
func _back_accessory(cols: PackedColorArray, body: PackedByteArray, eyes: PackedByteArray,
		k: int, g: Dictionary, f: float, c_line: Color) -> void:
	var cx: float = g.cx
	var cy: float = g.cy
	var ry: float = g.ry
	var er: float = g.er
	var ex: float = g.ex
	var ey: float = g.ey
	var pix := {}
	var edge := c_line
	match k:
		1:
			# 小黄花：插在两只眼球中间的头顶（花瓣黄、花心橙，外面一圈描边）
			var fc := Vector2i(int(round(cx + f * 0.8 - 0.5)), int(round(cy - ry)) - 2)
			for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				pix[fc + d] = YELLOW
			pix[fc] = Color("ff8a3d")
		3:
			if true:
				var sx0 := int(round(cx + f * 0.8))
				var top := int(round(minf(cy - ry, ey - er * 0.2))) - 1
				pix[Vector2i(sx0, top)] = SPROUT_DARK
				pix[Vector2i(sx0, top - 1)] = SPROUT_DARK
				pix[Vector2i(sx0 - 1, top - 2)] = SPROUT
				pix[Vector2i(sx0 - 2, top - 2)] = SPROUT
				pix[Vector2i(sx0 - 2, top - 3)] = SPROUT
				pix[Vector2i(sx0 + 1, top - 3)] = SPROUT
				pix[Vector2i(sx0 + 2, top - 3)] = SPROUT
				pix[Vector2i(sx0 + 2, top - 4)] = SPROUT
				edge = SPROUT_DARK
	if pix.is_empty():
		return
	# 先画配饰外面贴着空白的一圈描边，再画配饰本身
	for p: Vector2i in pix:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.x < 0 or q.y < 0 or q.x >= W or q.y >= H or pix.has(q):
				continue
			var qi := q.y * W + q.x
			if body[qi] == 0 and eyes[qi] == 0:
				cols[qi] = edge
	for p: Vector2i in pix:
		_put(cols, p.x, p.y, pix[p])


# ───────────────────────── 小工具 ─────────────────────────

## 身体：上半是椭圆，下半更平一点（坐得稳）；变气球时整个变成正圆
static func _in_body(p: Vector2, cx: float, cy: float, rx: float, ry: float, balloon := 0.0) -> bool:
	var dx := absf(p.x - cx) / rx
	var dy := (p.y - cy) / ry
	var e := 2.0 if dy < 0.0 else lerpf(2.7, 2.0, balloon)
	return pow(dx, e) + pow(absf(dy), e) <= 1.0


static func _in_ell(p: Vector2, c: Vector2, r: Vector2) -> bool:
	var d := (p - c) / r
	return d.x * d.x + d.y * d.y <= 1.0


## 剪影（身体 ∪ 眼球）的内侧边缘
static func _border(body: PackedByteArray, eyes: PackedByteArray, x: int, y: int) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var qx := x + d.x
		var qy := y + d.y
		if qx < 0 or qy < 0 or qx >= W or qy >= H:
			return true
		var qi := qy * W + qx
		if body[qi] == 0 and eyes[qi] == 0:
			return true
	return false


## 某只眼球圆的内侧边缘
static func _eye_border(eyes: PackedByteArray, x: int, y: int, which: int) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var qx := x + d.x
		var qy := y + d.y
		if qx < 0 or qy < 0 or qx >= W or qy >= H:
			return true
		if eyes[qy * W + qx] != which:
			return true
	return false


static func _put(cols: PackedColorArray, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		cols[y * W + x] = c
