class_name FrogSprite
extends RefCounted
## 青蛙像素小人（程序生成，不用任何贴图素材）。
## 1 个美术像素 = 2 个世界单位；镜头固定 0.5 倍，所以在 640x360 的基准画面上正好是 1 个像素。
##
## 造型：扁扁的身体 + 头顶两颗眼鼓包 + 两只小脚。浅色身体 + 同色系深一档的 1 像素描边 + 黑豆眼。
## 挤压 / 鼓气 / 张嘴 / 眨眼 / 看向，都按参数重新生成一张像素图并缓存（静止时零开销）。
## 配饰很小，只为认出一家人：绿爸红领结、粉妈小白花、蓝老大红头带、紫老二小芽。

const PX := 2.0
const W := 60
const H := 56
const FOOT := 48                     # 脚底边所在的行（这一行本身不画，脚画在它上面）

const BODY_W := [26.0, 24.0, 24.0, 20.0]
const BODY_H := [13.0, 12.0, 12.0, 10.0]
const EYE_R := [4.6, 4.4, 4.4, 4.4]

const RED := Color("ff5a5f")
const RED_DARK := Color("c23b48")
const WHITE := Color("ffffff")
const YELLOW := Color("ffcf3a")
const SPROUT := Color("6fd45f")
const SPROUT_DARK := Color("3b8f3f")

var kind := 0
var _cache := {}
var _order: Array[String] = []


func _init(k := 0) -> void:
	kind = k


# ───────────────────────── 几何（像素坐标，y 向下） ─────────────────────────

static func geo(k: int, sx: float, sy: float, puff: float) -> Dictionary:
	var balloon: float = puff if k == 3 else 0.0
	var cheek: float = puff if k != 3 else 0.0
	var bw: float = float(BODY_W[k]) * 0.5 * sx * (1.0 + 0.26 * cheek)
	var bh: float = float(BODY_H[k]) * 0.5 * sy * (1.0 + 0.06 * cheek)
	if balloon > 0.0:
		var rr: float = float(BODY_W[k]) * 0.64
		bw = lerpf(bw, rr, balloon)
		bh = lerpf(bh, rr, balloon)
	var foot_h: float = roundf(2.0 * (1.0 - balloon))
	var cx: float = W * 0.5
	var cy: float = float(FOOT) - foot_h - bh
	var er: float = float(EYE_R[k]) * clampf((sx + sy) * 0.5, 0.85, 1.15)
	var ex: float = minf(bw * 0.5, bw - er * 0.6) * (1.0 - 0.15 * balloon)
	var ey: float = cy - bh + 0.5 + balloon * er * 1.1
	return {"bw": bw, "bh": bh, "cx": cx, "cy": cy, "er": er, "ex": ex, "ey": ey,
		"foot_h": foot_h, "balloon": balloon}


## 像素行 → 青蛙本地坐标的 y（脚底那一行 = 碰撞盒底）
static func row_to_local_y(row: float) -> float:
	return (row - FOOT) * PX + Frog.RADIUS_Y


## 头顶（眼鼓包顶）的本地 y
static func top_local_y(k: int, squash: Vector2, puff: float) -> float:
	var g := geo(k, squash.x, squash.y, puff)
	var top: float = minf(float(g.ey) - float(g.er), float(g.cy) - float(g.bh))
	return row_to_local_y(top)


## 嘴的本地坐标（舌头从这里出来）
static func mouth_local(k: int, squash: Vector2, puff: float, facing: float) -> Vector2:
	var g := geo(k, squash.x, squash.y, puff)
	var mx: float = float(g.cx) + facing * (float(g.bw) * 0.32 + 1.0)
	var my: float = float(g.cy) + 1.0
	return Vector2((mx - W * 0.5) * PX, row_to_local_y(my))


## 贴图在青蛙本地坐标里的位置和大小
static func local_rect() -> Rect2:
	return Rect2(Vector2(-W * 0.5 * PX, Frog.RADIUS_Y - FOOT * PX), Vector2(W, H) * PX)


# ───────────────────────── 生成 + 缓存 ─────────────────────────

func texture(squash: Vector2, puff: float, mouth: float, look: Vector2i, blink: bool, happy: bool, facing: int) -> ImageTexture:
	var sx := snappedf(squash.x, 0.04)
	var sy := snappedf(squash.y, 0.04)
	var pf := snappedf(clampf(puff, 0.0, 1.0), 0.1)
	var mo := 0 if mouth < 0.2 else (1 if mouth < 0.7 else 2)
	var f := 1 if facing >= 0 else -1
	var key := "%.2f|%.2f|%.1f|%d|%d|%d|%d|%d|%d" % [sx, sy, pf, mo, look.x, look.y, int(blink), int(happy), f]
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
	var bw: float = g.bw
	var bh: float = g.bh
	var cx: float = g.cx
	var cy: float = g.cy
	var er: float = g.er
	var ex: float = g.ex
	var ey: float = g.ey
	var foot_h: int = int(g.foot_h)
	var body_c: Color = Palette.FROG_BODY[k]
	var line_c: Color = Palette.FROG_LINE[k]
	var belly_c: Color = Palette.FROG_BELLY[k]

	# 1) 形状掩码：0 空 / 1 身体 / 2 眼包 / 3 脚 / 4 伸出轮廓的配饰
	var mask := PackedByteArray()
	mask.resize(W * H)
	var fxo: float = bw * 0.55
	var fhw := 3.0 * clampf(sx, 0.8, 1.4)
	var lx: float = cx - ex
	var rx: float = cx + ex
	var er2: float = er * er
	for y in H:
		for x in W:
			var px := float(x) + 0.5
			var py := float(y) + 0.5
			var v := 0
			var dx := absf(px - cx) / bw
			var dy := (py - cy) / bh
			var pe := 2.4 if dy < 0.0 else 3.6
			if pow(dx, pe) + pow(absf(dy), pe) <= 1.0:
				v = 1
			elif (px - lx) * (px - lx) + (py - ey) * (py - ey) <= er2 or (px - rx) * (px - rx) + (py - ey) * (py - ey) <= er2:
				v = 2
			elif foot_h > 0 and y >= FOOT - foot_h - 1 and y < FOOT and (absf(px - (cx - fxo)) <= fhw or absf(px - (cx + fxo)) <= fhw):
				v = 3
			mask[y * W + x] = v

	# 2) 配饰（先登记像素；伸出身体外的标成 4，让描边也包住它）
	var acc := {}
	_accessory(acc, k, g, facing, mask)
	for p: Vector2i in acc:
		if p.x >= 0 and p.y >= 0 and p.x < W and p.y < H and mask[p.y * W + p.x] == 0:
			mask[p.y * W + p.x] = 4

	# 3) 上色：填充 + 1 像素描边
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in H:
		for x in W:
			var m := mask[y * W + x]
			if m != 0:
				img.set_pixel(x, y, body_c)
			elif _touches(mask, x, y):
				img.set_pixel(x, y, line_c)

	# 4) 肚皮（身体下半，离描边留 1 像素）
	var bcx: float = cx + facing * 1.0
	var bcy: float = cy + bh * 0.45
	var brx: float = bw * 0.56
	var bry: float = bh * 0.58
	for y in range(maxi(0, int(cy)), FOOT):
		for x in W:
			if mask[y * W + x] != 1 or _edge(mask, x, y):
				continue
			var ddx := (float(x) + 0.5 - bcx) / brx
			var ddy := (float(y) + 0.5 - bcy) / bry
			if ddx * ddx + ddy * ddy <= 1.0:
				img.set_pixel(x, y, belly_c)

	# 5) 高光：左上一颗亮像素
	var hl := Vector2i(int(cx - bw * 0.6), int(cy - bh * 0.35))
	if _in(hl) and mask[hl.y * W + hl.x] == 1 and not _edge(mask, hl.x, hl.y):
		img.set_pixel(hl.x, hl.y, body_c.lightened(0.45))

	# 6) 眼睛：黑豆眼（眨眼 = 一条线，开心 = ^ ^）
	var pw := 2
	var ph := 3
	for s: int in [-1, 1]:
		var ecx: float = cx + s * ex + facing * 0.8 + look.x
		var ecy: float = ey + 0.6 + look.y
		var x0 := int(floor(ecx - pw * 0.5 + 0.5))
		var y0 := int(floor(ecy - ph * 0.5 + 0.5))
		if happy:
			_px(img, x0 - 1, y0 + 1, Palette.EYE)
			_px(img, x0, y0, Palette.EYE)
			_px(img, x0 + 1, y0, Palette.EYE)
			_px(img, x0 + 2, y0 + 1, Palette.EYE)
		elif blink:
			for i in range(-1, pw + 1):
				_px(img, x0 + i, y0 + ph - 1, Palette.EYE)
		else:
			for yy in ph:
				for xx in pw:
					_px(img, x0 + xx, y0 + yy, Palette.EYE)
			if k == 3:
				_px(img, x0, y0, WHITE)     # 紫老二眼睛里多一点高光，显得更奶

	# 7) 嘴：脸中间偏朝向 1 像素，一个小小的 ‿
	var mx: float = cx + facing * 1.5
	var my := int(round(cy + 0.5))
	if mo == 0:
		var m0 := int(round(mx)) - 2
		if puff > 0.4 and k == 2:
			# 蓝老大含着东西：嘴抿成一条短线
			_px(img, m0 + 1, my, line_c)
			_px(img, m0 + 2, my, line_c)
		else:
			_px(img, m0, my - 1, line_c)
			_px(img, m0 + 1, my, line_c)
			_px(img, m0 + 2, my, line_c)
			_px(img, m0 + 3, my - 1, line_c)
	else:
		var mw := 4 if mo == 1 else 6
		var mh := 2 if mo == 1 else 4
		var m0 := int(round(mx - mw * 0.5))
		for yy in mh:
			for xx in mw:
				var c := Palette.MOUTH
				if yy == mh - 1 and xx > 0 and xx < mw - 1:
					c = Palette.TONGUE
				_px(img, m0 + xx, my - 1 + yy, c)

	# 8) 配饰最后画
	for p: Vector2i in acc:
		_px(img, p.x, p.y, acc[p])
	return img


## 配饰像素：绿爸红领结 / 粉妈小白花 / 蓝老大红头带 / 紫老二小芽
func _accessory(acc: Dictionary, k: int, g: Dictionary, facing: int, mask: PackedByteArray) -> void:
	var cx: float = g.cx
	var cy: float = g.cy
	var bw: float = g.bw
	var bh: float = g.bh
	match k:
		0:
			var bx := int(round(cx + facing * 1.0)) - 2
			var by := int(round(cy + bh * 0.2)) + 1
			var bow := ["XX.XX", "XXOXX", "XX.XX"]
			for r in bow.size():
				var row: String = bow[r]
				for c in row.length():
					if row[c] == "X":
						acc[Vector2i(bx + c, by + r)] = RED
					elif row[c] == "O":
						acc[Vector2i(bx + c, by + r)] = RED_DARK
		1:
			# 小白花别在后面那只眼包的外上角（伸出轮廓，会被描边包住）
			var ex: float = g.ex
			var ey: float = g.ey
			var er: float = g.er
			var fc := Vector2i(int(round(cx - facing * (ex + er * 0.55))), int(round(ey - er * 0.75)))
			for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				acc[fc + d] = WHITE
			acc[fc] = YELLOW
		2:
			# 红色小鸭舌帽：扣在两只眼包中间的头顶，帽檐朝前
			var top := int(round(cy - bh))
			var x0 := int(round(cx)) - 3
			for i in 6:
				acc[Vector2i(x0 + i, top - 1)] = RED
			for i in range(1, 5):
				acc[Vector2i(x0 + i, top - 2)] = RED
			acc[Vector2i(x0 + 2, top - 3)] = RED_DARK
			# 帽檐
			var vx := x0 + 6 if facing > 0 else x0 - 3
			for i in 3:
				acc[Vector2i(vx + i, top - 1)] = RED_DARK
		3:
			var sx0 := int(round(cx))
			var top := int(round(cy - bh)) - 1
			acc[Vector2i(sx0, top)] = SPROUT_DARK
			acc[Vector2i(sx0, top - 1)] = SPROUT_DARK
			acc[Vector2i(sx0 - 1, top - 2)] = SPROUT
			acc[Vector2i(sx0 - 2, top - 2)] = SPROUT
			acc[Vector2i(sx0 + 1, top - 2)] = SPROUT
			acc[Vector2i(sx0 + 2, top - 3)] = SPROUT


static func _in(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < W and p.y < H


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, c)


## 空像素是否贴着形状（4 邻域）→ 画描边
static func _touches(mask: PackedByteArray, x: int, y: int) -> bool:
	if x > 0 and mask[y * W + x - 1] != 0:
		return true
	if x < W - 1 and mask[y * W + x + 1] != 0:
		return true
	if y > 0 and mask[(y - 1) * W + x] != 0:
		return true
	if y < H - 1 and mask[(y + 1) * W + x] != 0:
		return true
	return false


## 形状像素是否在边缘（4 邻域有空像素）
static func _edge(mask: PackedByteArray, x: int, y: int) -> bool:
	if x == 0 or y == 0 or x == W - 1 or y == H - 1:
		return true
	return mask[y * W + x - 1] == 0 or mask[y * W + x + 1] == 0 or mask[(y - 1) * W + x] == 0 or mask[(y + 1) * W + x] == 0
