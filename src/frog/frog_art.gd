class_name FrogArt
extends RefCounted
## 青蛙角色美术（矢量色块，按《青蛙找蛋-角色设计参考-20261217》）。
##
## 四只蛙同一套“麻薯圆团”身体：轮廓是 Palette.FROG_BODY_PATH 里的三次贝塞尔点列
## （右半边 5 段，镜像成闭合多边形），不是椭圆公式。靠粉彩色 + 配饰区分。
## 所有动作都靠 Pose 参数变形同一套形状（squash / inflate / mouth_open / tongue_len /
## blink / cheek_puff / look / walk / arms_up / lift），不为单个动作另画身体。
## 持续表情一律睁大眼；只有 blink 是眼皮下盖的短暂一帧。
##
## 坐标：设计单位（96x96 画布，脚底中心为原点，y 向上），draw() 时换成画布坐标。
## 绘制层级（从后到前）：投影 → 脚、手臂 → 身体 → 肚皮、腮红 → 眼睛 → 嘴 → 配饰（围巾压在肚皮上沿）

enum Mouth { SMILE, CAT, GRIN, POUT }

## 每只蛙的默认表情：嘴型 / 默认张嘴 / 默认鼓腮 / 眼皮（盖住瞳孔的比例）
const DEFAULTS := [
	{"mouth": Mouth.SMILE, "open": 0.0, "cheek": 0.0, "lid": 0.0},   # 绿爸
	{"mouth": Mouth.CAT, "open": 0.0, "cheek": 0.0, "lid": 0.0},     # 粉妈
	{"mouth": Mouth.GRIN, "open": 0.0, "cheek": 0.0, "lid": 0.0},    # 蓝老大：嘴默认更大
	# 紫老二：腮帮更鼓 + 小小的“3”字嘟嘴。原定版的半睁眼（死鱼眼）按 2026-12-17 反馈去掉，平时也是大圆眼
	{"mouth": Mouth.POUT, "open": 0.0, "cheek": 0.45, "lid": 0.0},
]


class Pose:
	var squash := Vector2.ONE       # x 压宽 / y 压扁（粉妈蓄力到 1.4 / 0.5）
	var inflate := 0.0              # 0 → 1：变气球（身体 1.4 倍、近正圆、脚离地）
	var mouth_open := 0.0           # 0 小嘴 → 1 大张嘴（嘴占身体下半，身体鼓 1.1 倍）
	var tongue_len := 0.0           # 舌头长度（设计单位，0 = 不伸）
	var tongue_angle := 0.0         # 舌头方向（弧度，0 = 朝前）
	var blink := 0.0                # 眨眼（1 = 眼皮全盖下）
	var cheek_puff := -1.0          # 鼓腮；< 0 用角色默认
	var look := Vector2.ZERO        # 瞳孔看向（-1..1，y 向上为正）
	var facing := 1.0               # 1 朝右 / -1 朝左（配饰、瞳孔跟着镜像）
	var happy := 0.0                # 开心：嘴张成小半圆
	var walk := 0.0                 # 走路相位（弧度）
	var walk_amt := 0.0             # 走路幅度 0..1
	var arms_up := 0.0              # 举手 0..1
	var lift := 0.0                 # 身体离地高度（设计单位）
	var lean := 0.0                 # 身体绕脚底往前倾（弧度，正 = 朝面向的方向）
	var hop := 0.0                  # 空中：+1 往上蹿（腿往下蹬直）/ -1 往下落（腿张开准备落地）
	var wind := 0.0                 # 围巾被风吹起 0..1
	var time := 0.0                 # 秒；气球时脚悬空晃动用
	var shadow := true


var kind := 0
## 验收用：a > 0 时四只蛙都用这个身体色（检查“不看颜色只看配饰能不能分清”）
var body_override := Color(0, 0, 0, 0)

# draw() 期间的变换参数
var _o := Vector2.ZERO
var _s := 1.0
var _sx := 1.0
var _sy := 1.0
var _f := 1.0
var _lift := 0.0
var _lean := 0.0
var _stroke := 2.0
var _px := 1.0                    # 1 个屏幕像素是多少画布单位


func _init(k := 0) -> void:
	kind = k


## 设计坐标 → 画布坐标：压扁 → 绕脚底前倾 → 朝向镜像 → 离地 → 缩放
func _t(p: Vector2) -> Vector2:
	var q := Vector2(p.x * _sx, p.y * _sy)
	if _lean != 0.0:
		q = q.rotated(-_lean)
	return _o + Vector2(q.x * _f, -(q.y + _lift)) * _s


## 五官细节的线宽：按设计单位跟着青蛙缩放（小尺寸时不会糊成一团），但不细于描边的 min_mult 倍
func _w(units: float, min_mult: float) -> float:
	return maxf(units * _s, _stroke * min_mult)


func _body_col() -> Color:
	return body_override if body_override.a > 0.0 else Palette.FROG_BODY[kind]


func _tp(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size():
		out[i] = _t(pts[i])
	return out


## 这个 CanvasItem 上 1 个画布单位是几个屏幕像素（含镜头缩放和窗口拉伸），描边按它定粗细
static func screen_scale_of(ci: CanvasItem) -> float:
	var vp := ci.get_viewport()
	if vp == null:
		return 1.0
	var xf := ci.get_global_transform_with_canvas()
	if vp is Window:
		xf = vp.get_screen_transform() * xf            # 根窗口：再乘上窗口拉伸
	return clampf(absf(xf.get_scale().x), 0.1, 16.0)


## 舌头根（嘴里）的画布坐标：游戏里舌头的射线就从这里出发，和画出来的舌头对齐
func mouth_point(origin: Vector2, unit: float, pose: Pose) -> Vector2:
	_setup(origin, unit, pose, 1.0)
	var L := _layout(clampf(pose.inflate, 0.0, 1.0))
	return _t((L.mouth_c as Vector2) + Vector2(1.5, -3.0))


## 头顶（眼包最高处）的画布坐标：叠罗汉时上面的蛙踩在这里
func top_point(origin: Vector2, unit: float, pose: Pose) -> Vector2:
	_setup(origin, unit, pose, 1.0)
	var inflate := clampf(pose.inflate, 0.0, 1.0)
	var top := 0.0
	for p in _body_points(inflate, 0.0, 6):
		top = maxf(top, p.y)
	return _t(Vector2(0.0, top))


func _setup(origin: Vector2, unit: float, pose: Pose, screen_scale: float) -> void:
	var mo := clampf(pose.mouth_open, 0.0, 1.0)
	var bob := sin(pose.walk * 2.0) * 1.6 * pose.walk_amt
	_o = origin
	_s = unit * float(Palette.FROG_SIZE[kind])
	_f = 1.0 if pose.facing >= 0.0 else -1.0
	var puff := 1.0 + 0.1 * mo                          # 大张嘴时身体鼓 1.1 倍
	_sx = pose.squash.x * puff
	_sy = pose.squash.y * puff
	_lift = pose.lift + maxf(0.0, bob)
	_lean = pose.lean
	_stroke = (Palette.FROG_STROKE_PX + Palette.FROG_STROKE_PER_UNIT * _s * screen_scale) / screen_scale
	_px = 1.0 / screen_scale


## 画一只青蛙。origin = 脚底中心（画布坐标）；unit = 每个设计单位多少画布单位；
## screen_scale = 每画布单位多少屏幕像素（描边按屏幕像素定粗细）
func draw(ci: CanvasItem, origin: Vector2, unit: float, pose: Pose, screen_scale := 1.0) -> void:
	var d: Dictionary = DEFAULTS[kind]
	var inflate := clampf(pose.inflate, 0.0, 1.0)
	var mo := clampf(pose.mouth_open, 0.0, 1.0)
	var cheek: float = pose.cheek_puff if pose.cheek_puff >= 0.0 else float(d.cheek)
	_setup(origin, unit, pose, screen_scale)
	var L := _layout(inflate)

	# 1) 投影（永远贴地，不跟着离地）
	if pose.shadow:
		var sh_scale := 1.0 / (1.0 + pose.lift * 0.02)
		var sh := _ellipse_pts(Vector2(0, 0), Vector2(34, 4.5) * sh_scale * Vector2(pose.squash.x, 1.0), 32)
		var shp := PackedVector2Array()
		for p in sh:
			shp.append(_o + Vector2(p.x, -p.y) * _s)
		ci.draw_colored_polygon(shp, Palette.FROG_SHADOW)

	var body_c := _body_col()

	# 2) 脚、手臂（在身体后面）
	_draw_feet(ci, L, pose, inflate, body_c)
	_draw_arms(ci, L, pose, inflate, mo, body_c)

	# 3) 身体
	var body := _tp(_body_points(inflate, cheek))
	ci.draw_colored_polygon(body, body_c)

	# 4) 肚皮（裁在身体里）、腮红
	var belly := _tp(_ellipse_pts(L.belly_c, L.belly_r, 40))
	for part: PackedVector2Array in Geometry2D.intersect_polygons(belly, body):
		_fill(ci, part, Palette.FROG_BELLY)
	_stroke_loop(ci, body, _stroke)
	var cr: Vector2 = L.cheek_r * (1.0 + 0.35 * cheek)
	for sxs: float in [-1.0, 1.0]:
		var cc: Vector2 = Vector2(L.cheek_c.x * sxs * (1.0 + 0.08 * cheek), L.cheek_c.y)
		_fill(ci, _tp(_ellipse_pts(cc, cr, 24)), Palette.FROG_CHEEK)

	# 5) 眼睛（持续表情永远睁大；眨眼只是眼皮下盖）。紫老二平时半睁，一做动作 / 开心就睁大
	var lid := float(d.lid) * (1.0 - maxf(inflate, clampf(pose.happy, 0.0, 1.0)))
	_draw_eyes(ci, L, pose, lid, mo)

	# 6) 嘴 / 舌头
	_draw_mouth(ci, L, pose, int(d.mouth), mo, cheek)

	# 7) 配饰
	match kind:
		0:
			_draw_scarf(ci, body, inflate, pose.wind)
			_draw_sprout(ci, L)
		1:
			_draw_flower(ci, L)
		2:
			_draw_goggles(ci, L, body)
		3:
			_draw_star(ci, L)

	# 8) 伸出来的舌头在最上层
	if pose.tongue_len > 0.5:
		_draw_tongue(ci, L, pose)


# ───────────────────────── 形状 ─────────────────────────

## 部件布局：站姿和充气满之间插值
static func _layout(inflate: float) -> Dictionary:
	var a: Dictionary = Palette.FROG_LAYOUT
	var b: Dictionary = Palette.FROG_LAYOUT_FULL
	var out := {}
	for k: String in a:
		var va: Variant = a[k]
		var vb: Variant = b[k]
		if va is Vector2:
			out[k] = (va as Vector2).lerp(vb, inflate)
		else:
			out[k] = lerpf(float(va), float(vb), inflate)
	return out


static func _cubic(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return p0 * (u * u * u) + p1 * (3.0 * u * u * t) + p2 * (3.0 * u * t * t) + p3 * (t * t * t)


## 身体轮廓：贝塞尔点列（站姿 ↔ 充气插值）+ 鼓腮外扩，镜像成闭合多边形
static func _body_points(inflate: float, cheek: float, per_seg := 12) -> PackedVector2Array:
	var right := PackedVector2Array()
	var segs: int = Palette.FROG_BODY_PATH.size()
	for si in segs:
		var a: Array = Palette.FROG_BODY_PATH[si]
		var b: Array = Palette.FROG_BODY_PATH_FULL[si]
		var c: Array[Vector2] = []
		for j in 4:
			c.append((a[j] as Vector2).lerp(b[j], inflate))
		for i in per_seg:
			right.append(_cubic(c[0], c[1], c[2], c[3], float(i) / float(per_seg)))
	var last: Array = Palette.FROG_BODY_PATH[segs - 1]
	var last_b: Array = Palette.FROG_BODY_PATH_FULL[segs - 1]
	right.append((last[3] as Vector2).lerp(last_b[3], inflate))
	# 鼓腮：腮帮高度附近的轮廓往外推（充气时身体本来就是圆的，不再额外鼓）
	cheek *= 1.0 - inflate
	if cheek > 0.0:
		var cy: float = lerpf(float((Palette.FROG_LAYOUT.cheek_c as Vector2).y), float((Palette.FROG_LAYOUT_FULL.cheek_c as Vector2).y), inflate)
		for i in right.size():
			var w := exp(-pow((right[i].y - cy) / 11.0, 2.0))
			right[i].x *= 1.0 + 0.15 * cheek * w
	var pts := PackedVector2Array(right)
	for i in range(right.size() - 2, 0, -1):
		pts.append(Vector2(-right[i].x, right[i].y))
	return pts


static func _ellipse_pts(c: Vector2, r: Vector2, n := 32, rot := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y).rotated(rot))
	return pts


## 水滴形（手臂）：root 是贴着身体的尖头，dir 指向圆头
static func _teardrop(root: Vector2, dir: Vector2, length: float, width: float) -> PackedVector2Array:
	var n := dir.normalized()
	var side := Vector2(-n.y, n.x)
	var tip := root + n * length
	var pts := PackedVector2Array()
	var half := width * 0.5
	var steps := 10
	for i in steps + 1:
		var t := float(i) / steps
		pts.append(_cubic(root, root + n * length * 0.35 + side * half * 0.9, tip + side * half * 1.05, tip + n * half * 0.9, t))
	for i in range(1, steps):
		var t := float(i) / steps
		pts.append(_cubic(tip + n * half * 0.9, tip - side * half * 1.05, root + n * length * 0.35 - side * half * 0.9, root, t))
	return pts


## 由粗到细的一笔（睫毛）：pts 是画布坐标的中线
func _taper(ci: CanvasItem, pts: PackedVector2Array, w0: float, w1: float, c := Palette.FROG_OUTLINE) -> void:
	var n := pts.size()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in n:
		var d := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var off := Vector2(-d.y, d.x) * lerpf(w0, w1, float(i) / float(n - 1)) * 0.5
		left.append(pts[i] + off)
		right.append(pts[i] - off)
	right.reverse()
	var poly := left + right
	ci.draw_colored_polygon(poly, c)
	_stroke_loop(ci, poly, _px, c)                        # 抗锯齿的边
	ci.draw_circle(pts[n - 1], w1 * 0.5, c, true, -1.0, true)


## 圆头粗线（眉毛、嘴线）
func _round_line(ci: CanvasItem, pts: PackedVector2Array, w: float, c := Palette.FROG_OUTLINE) -> void:
	ci.draw_polyline(pts, c, w, true)
	ci.draw_circle(pts[0], w * 0.5, c, true, -1.0, true)
	ci.draw_circle(pts[pts.size() - 1], w * 0.5, c, true, -1.0, true)


## 不描边的色块（肚皮、腮红、瞳孔、高光、舌面）：沿边再画 1 像素同色抗锯齿线，
## 因为兼容渲染器的 2D 不支持 MSAA，多边形边缘本身是锯齿的
func _fill(ci: CanvasItem, pts: PackedVector2Array, c: Color) -> void:
	if pts.size() < 3:
		return
	ci.draw_colored_polygon(pts, c)
	_stroke_loop(ci, pts, _px, c)


func _stroke_loop(ci: CanvasItem, pts: PackedVector2Array, w: float, c := Palette.FROG_OUTLINE) -> void:
	if pts.size() < 2:
		return
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, c, w, true)


## 填色 + 描边（画布坐标的点）
func _shape(ci: CanvasItem, pts: PackedVector2Array, fill: Color, w := -1.0) -> void:
	if pts.size() < 3:
		return
	ci.draw_colored_polygon(pts, fill)
	_stroke_loop(ci, pts, _stroke if w < 0.0 else w)


func _circle(ci: CanvasItem, c: Vector2, r: float, fill: Color, w := -1.0, n := 32) -> void:
	_shape(ci, _tp(_ellipse_pts(c, Vector2(r, r), n)), fill, w)


# ───────────────────────── 脚、手臂 ─────────────────────────

func _draw_feet(ci: CanvasItem, L: Dictionary, pose: Pose, inflate: float, body_c: Color) -> void:
	var fc: Vector2 = L.foot_c
	var fr: Vector2 = L.foot_r
	# 压扁时脚往两边撇开（脚本身只压一点，不然看不见）；充气离地时脚吊在身体下面，左右交替晃
	var splay := clampf((pose.squash.x - 1.0) / 0.4, 0.0, 1.0)
	var keep := Vector2(pow(pose.squash.x, -0.5), pow(pose.squash.y, -0.6))
	# 跳在空中像青蛙蹬腿：往上蹿时两只脚并拢往下伸、脚尖朝下；往下落时脚往两边张开准备落地
	var rise := clampf(pose.hop, 0.0, 1.0)
	var fall := clampf(-pose.hop, 0.0, 1.0)
	for sxs: float in [-1.0, 1.0]:
		var step := sin(pose.walk + (0.0 if sxs > 0.0 else PI)) * pose.walk_amt
		var swing := sin(pose.time * 5.0 + sxs * 1.3) * inflate
		var spread := (1.0 + 0.65 * splay) * (1.0 - 0.06 * rise + 0.22 * fall)
		var c := Vector2(fc.x * sxs * spread + swing * 2.0,
			fc.y + maxf(0.0, step) * 3.0 - absf(swing) * 1.5 - 4.0 * rise - 1.5 * fall)
		var rot := -0.28 * sxs - 0.35 * splay * sxs + swing * 0.35   # 脚尖外八字
		rot += (-0.55 * rise + 0.25 * fall) * sxs
		_shape(ci, _tp(_ellipse_pts(c, fr * keep, 28, rot)), body_c)


func _draw_arms(ci: CanvasItem, L: Dictionary, pose: Pose, inflate: float, mo: float, body_c: Color) -> void:
	var ap: Vector2 = L.arm_p
	var length: float = L.arm_len
	for sxs: float in [-1.0, 1.0]:
		# 走路时手只轻轻前后摆一点（正面看是很小的上下晃），不能像鸟扇翅膀
		var swing := sin(pose.walk + (PI if sxs > 0.0 else 0.0)) * 0.12 * pose.walk_amt
		# 举手只在大张嘴吞吐时（参考图下排蓝老大）或 arms_up 指定时；跳起来手不动
		var up := clampf(pose.arms_up + smoothstep(0.5, 1.0, mo), 0.0, 1.0)
		# 默认手臂垂在身体两侧、手尖略往外；空中往身上收一点
		var ang := lerpf(-1.22 - 0.12 * absf(pose.hop), 1.05, up) + swing + inflate * 0.35
		var dir := Vector2(cos(ang) * sxs, sin(ang))
		var root := Vector2((ap.x + 2.0 * up) * sxs - dir.x * 3.0, ap.y + 3.0 * up)
		_shape(ci, _tp(_teardrop(root, dir, length * (1.0 + 0.25 * up), 9.0)), body_c)


# ───────────────────────── 眼睛 ─────────────────────────

func _draw_eyes(ci: CanvasItem, L: Dictionary, pose: Pose, lid: float, mo: float) -> void:
	var ec: Vector2 = L.eye_c
	var er: float = float(L.eye_r) * clampf(sqrt(pose.squash.x * pose.squash.y), 0.92, 1.04)
	var pr: float = float(L.pupil_r) * er / float(L.eye_r)
	var look := pose.look.limit_length(1.0)
	# 持续表情（蓄力压扁 / 大张嘴 / 充气）：眼睛照样睁大，瞳孔往上移
	var effort := maxf(maxf(mo, clampf(pose.inflate, 0.0, 1.0)), clampf((1.0 - pose.squash.y) * 2.0, 0.0, 1.0))
	look.y = lerpf(look.y, 1.0, effort * 0.75)
	look = look.limit_length(1.0)
	var eye_scale := Vector2(1.0 / _sx, 1.0 / _sy)      # 眼睛不跟着压扁：保持正圆
	for sxs: float in [-1.0, 1.0]:
		var c := Vector2(ec.x * sxs, ec.y)
		var white := _round_pts(c, er, eye_scale, 36)
		_shape(ci, white, Color.WHITE)
		# 瞳孔：看向 + 略往朝向偏
		var pc := c + Vector2((look.x + 0.12) * (er - pr) * 0.75 * eye_scale.x, (look.y - 0.05) * (er - pr) * 0.8 * eye_scale.y)
		_fill(ci, _round_pts(pc, pr, eye_scale, 28), Palette.FROG_PUPIL)
		_fill(ci, _round_pts(pc + Vector2(-2.3 * eye_scale.x, 2.3 * eye_scale.y), 2.5, eye_scale, 16), Color.WHITE)
		_fill(ci, _round_pts(pc + Vector2(2.5 * eye_scale.x, -2.4 * eye_scale.y), 1.25, eye_scale, 12), Color.WHITE)
		# 眼皮：紫老二常态半睁（盖住瞳孔上三分之一），眨眼时整片盖下
		var cover := maxf(lid, pose.blink)
		if cover > 0.0:
			var lid_y := pc.y + pr * eye_scale.y - 2.0 * pr * eye_scale.y * cover
			if pose.blink > lid:
				lid_y = lerpf(lid_y, c.y - er * 0.55 * eye_scale.y, clampf((pose.blink - lid) / maxf(0.01, 1.0 - lid), 0.0, 1.0))
			_draw_lid(ci, c, er, eye_scale, lid_y)
		# 睫毛（粉妈）：眼睛外上沿三根短睫毛，根粗尖细、往外翘；最外面一根最长
		if kind == 1:
			for i in 3:
				var a := deg_to_rad(38.0 + 23.0 * i)
				var length := 6.2 - 1.3 * i
				var lash := PackedVector2Array()
				for j in 6:
					var t := float(j) / 5.0
					var r := er + 0.2 + t * length
					var aa := a - t * t * 0.32                # 末端往外翘
					lash.append(_t(c + Vector2(cos(aa) * sxs * r * eye_scale.x, sin(aa) * r * eye_scale.y)))
				_taper(ci, lash, _w(1.6, 0.6), _w(0.7, 0.3))
		# 粗眉毛（绿爸）：眼睛上方一道粗短弧，靠中间的一头压低
		if kind == 0:
			var inner := c + Vector2(-sxs * 6.0 * eye_scale.x, (er + 0.9) * eye_scale.y)
			var outer := c + Vector2(sxs * 5.0 * eye_scale.x, (er + 4.0) * eye_scale.y)
			var mid := (inner + outer) * 0.5 + Vector2(0, 1.1 * eye_scale.y)
			var brow := PackedVector2Array()
			for j in 9:
				var t := float(j) / 8.0
				brow.append(_t(inner.lerp(mid, t).lerp(mid.lerp(outer, t), t)))
			_round_line(ci, brow, _w(2.9, 1.0))


## 设计坐标里的“正圆”（抵消压扁，屏幕上保持圆）
func _round_pts(c: Vector2, r: float, k: Vector2, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(_t(c + Vector2(cos(a) * r * k.x, sin(a) * r * k.y)))
	return pts


## 眼皮：盖住眼白 lid_y 以上的部分（身体色），下沿一条描边
func _draw_lid(ci: CanvasItem, c: Vector2, er: float, k: Vector2, lid_y: float) -> void:
	var circle := _round_pts(c, er - 0.4, k, 36)
	var top := _t(Vector2(c.x - er * 2.0, c.y + er * 2.0))
	var bot := _t(Vector2(c.x + er * 2.0, lid_y))
	var rect := PackedVector2Array([Vector2(minf(top.x, bot.x), top.y), Vector2(maxf(top.x, bot.x), top.y),
		Vector2(maxf(top.x, bot.x), bot.y), Vector2(minf(top.x, bot.x), bot.y)])
	for part: PackedVector2Array in Geometry2D.intersect_polygons(circle, rect):
		ci.draw_colored_polygon(part, _body_col())
	var half := sqrt(maxf(0.0, er * er - pow((lid_y - c.y) / k.y, 2.0))) * k.x
	if half > 0.5:
		var pts := PackedVector2Array()
		for i in 9:
			var t := float(i) / 8.0
			var x := lerpf(c.x - half, c.x + half, t)
			pts.append(_t(Vector2(x, lid_y - sin(t * PI) * 1.2 * k.y)))
		ci.draw_polyline(pts, Palette.FROG_OUTLINE, _stroke * 0.85, true)
	_stroke_loop(ci, _round_pts(c, er, k, 36), _stroke)


# ───────────────────────── 嘴、舌头 ─────────────────────────

func _draw_mouth(ci: CanvasItem, L: Dictionary, pose: Pose, mouth: int, mo: float, cheek: float) -> void:
	var mc: Vector2 = L.mouth_c
	var mw: float = L.mouth_w
	var lw := _stroke * 0.7                               # 嘴线 3.5 : 描边 5
	var k := Vector2(1.0 / _sx, 1.0 / _sy)                # 嘴型不跟着身体压扁
	var grin := 1.0 if mouth == Mouth.GRIN else 0.0
	var tongue_out := pose.tongue_len > 0.5
	var open := maxf(mo, maxf(maxf(pose.happy, grin), 1.0 if tongue_out else 0.0) * 0.3)
	var kiss := clampf(pose.inflate * 2.5 - 1.0, 0.0, 1.0)  # 充气时嘴变成“3”
	if cheek > 0.6 and mo < 0.05 and not tongue_out and kiss < 0.5:
		# 鼓着腮帮含东西：嘴抿成一小道
		var pts := PackedVector2Array()
		for i in 9:
			var t := float(i) / 8.0
			pts.append(_t(Vector2(lerpf(-4.5, 4.5, t) * k.x, mc.y - 0.6 - sin(t * PI) * 1.3 * k.y)))
		_round_line(ci, pts, lw)
	elif kiss > 0.5 and mo < 0.05:
		_draw_kiss(ci, mc, k, lw)
	elif open > 0.02:
		# 张嘴：上沿是微笑弧、下面半椭圆；深色口腔 + 粉色舌面。mo → 1 时嘴占满身体下半
		var w := lerpf(lerpf(14.0, 18.0, grin), 50.0, mo)
		var h := lerpf(lerpf(7.0, 8.5, grin), 33.0, mo)
		var top := lerpf(mc.y + 0.8, 41.0, mo)
		var lift := lerpf(1.0, 0.6, mo)                   # 嘴角往上翘
		var pts := PackedVector2Array()
		for i in 13:                                      # 上沿：左嘴角 → 右嘴角
			var x := lerpf(-0.5, 0.5, float(i) / 12.0)
			pts.append(Vector2(x * w, top + lift * 4.0 * x * x))
		for i in range(1, 24):                            # 下沿：右嘴角 → 底 → 左嘴角
			var a := PI * float(i) / 24.0
			pts.append(Vector2(cos(a) * w * 0.5, top + lift * cos(a) * cos(a) - (h + lift) * sin(a)))
		var poly := PackedVector2Array()
		for p in pts:
			poly.append(_t(Vector2(mc.x + p.x * k.x, mc.y + (p.y - mc.y) * k.y)))
		ci.draw_colored_polygon(poly, Palette.FROG_MOUTH_IN)
		var tc := Vector2(mc.x, mc.y + (top - h * 0.78 - mc.y) * k.y)
		var tongue := _tp(_ellipse_pts(tc, Vector2(w * 0.3 * k.x, h * 0.42 * k.y), 28))
		for part: PackedVector2Array in Geometry2D.intersect_polygons(tongue, poly):
			_fill(ci, part, Palette.FROG_TONGUE)
		_stroke_loop(ci, poly, lerpf(lw, _stroke, mo))
	else:
		var pts := PackedVector2Array()
		match mouth:
			Mouth.CAT:
				# ω 小猫嘴
				for i in 17:
					var t := float(i) / 16.0
					var x := lerpf(-mw * 0.5, mw * 0.5, t)
					var y := mc.y - absf(sin(t * TAU)) * 2.6
					pts.append(_t(Vector2(x * k.x, y)))
			Mouth.POUT:
				# 紫老二：小小的“3”字嘟嘴（参考图站姿），比充气时的小一号
				_draw_kiss(ci, mc + Vector2(0, 0.5), k, lw, 0.7)
				return
			_:
				# 小弧线笑
				for i in 13:
					var t := float(i) / 12.0
					var x := lerpf(-mw * 0.5, mw * 0.5, t)
					var y := mc.y - sin(t * PI) * 3.2
					pts.append(_t(Vector2(x * k.x, y)))
		_round_line(ci, pts, lw)


## 舌头（绿爸）：从嘴里伸出的粉色粗线 + 圆头 + 末端粘点，画在最上层。
## 方向按画面算（tongue_angle：0 = 朝面向的方向，正 = 往上），不跟着身体前倾/压扁转；
## 出嘴时先往下弯一点绕开眼睛和腮帮，再伸直到舌尖（越接近水平弯得越多）
func _draw_tongue(ci: CanvasItem, L: Dictionary, pose: Pose) -> void:
	var mc: Vector2 = L.mouth_c
	var a := _t(Vector2(mc.x + 1.5, mc.y - 3.0))
	var dir := Vector2(cos(pose.tongue_angle) * _f, -sin(pose.tongue_angle))
	var length := pose.tongue_len * _s
	var b := a + dir * length
	var d0 := dir.rotated(_f * 0.6 * absf(cos(pose.tongue_angle)))
	var c1 := a + d0 * minf(length * 0.4, 18.0 * _s)
	var c2 := b - dir * length * 0.45
	var pts := PackedVector2Array()
	for i in 17:
		pts.append(_cubic(a, c1, c2, b, float(i) / 16.0))
	var tw := 8.0 * _s
	var head := 6.0 * _s
	ci.draw_polyline(pts, Palette.FROG_OUTLINE, tw + _stroke, true)
	ci.draw_circle(b, head + _stroke * 0.5, Palette.FROG_OUTLINE, true, -1.0, true)
	ci.draw_polyline(pts, Palette.FROG_TONGUE, tw - _stroke, true)
	ci.draw_circle(b, head - _stroke * 0.5, Palette.FROG_TONGUE, true, -1.0, true)
	ci.draw_circle(a, (tw - _stroke) * 0.5, Palette.FROG_TONGUE, true, -1.0, true)
	# 舌面中线（浅一点），让它看着是软的
	var mid := PackedVector2Array()
	for i in range(2, 14):
		mid.append(pts[i] + Vector2(0, -tw * 0.12))
	ci.draw_polyline(mid, Palette.FROG_TONGUE.lightened(0.22), maxf(tw * 0.22, _px), true)
	# 粘点：舌尖上一颗亮一点的小圆 + 高光
	ci.draw_circle(b + dir * head * 0.12, head * 0.52, Palette.FROG_TONGUE.lightened(0.3), true, -1.0, true)
	ci.draw_circle(b + dir * head * 0.05 + Vector2(-0.35, -0.45) * head * 0.55, head * 0.2, Color(1, 1, 1, 0.9), true, -1.0, true)


## “3” 字嘟嘴（紫老二充气时）：两个朝前鼓的小弧
func _draw_kiss(ci: CanvasItem, mc: Vector2, k: Vector2, lw: float, size := 1.0) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0
		var y := lerpf(3.6, -3.6, t) * size
		var x := (absf(sin(t * TAU)) * 3.2 - 1.2) * size
		pts.append(_t(Vector2(mc.x + x * k.x, mc.y + y * k.y)))
	_round_line(ci, pts, lw)


# ───────────────────────── 配饰 ─────────────────────────

## 绿爸：橙色探险围巾（围一圈、右侧打结、垂一角），压在肚皮上沿
func _draw_scarf(ci: CanvasItem, body: PackedVector2Array, inflate: float, wind := 0.0) -> void:
	var y0 := lerpf(39.4, 61.0, inflate)                  # 围巾：上沿正好盖住肚皮上沿
	# 围一圈：从正面看是往下弯的带子（中间低、两边高），中间略宽
	var band := PackedVector2Array()
	for i in 21:
		var x := lerpf(-50.0, 50.0, float(i) / 20.0)
		band.append(Vector2(x, y0 + 5.0 - 5.2 * (1.0 - pow(x / 50.0, 2.0))))
	for i in range(20, -1, -1):
		var x := lerpf(-50.0, 50.0, float(i) / 20.0)
		band.append(Vector2(x, y0 - 4.0 - 6.8 * (1.0 - pow(x / 50.0, 2.0))))
	var grown := Geometry2D.offset_polygon(body, _stroke * 0.5 + 1.4 * _s, Geometry2D.JOIN_ROUND)
	var wrap: PackedVector2Array = grown[0] if grown.size() > 0 else body
	var knot := Vector2(27.0, y0 - 4.2)
	# 垂下来的一角（在结后面）：上窄下宽、左边内凹右边外鼓，斜着剪开的下摆；wind > 0 往后飘
	var sway := wind * 10.0
	var k0 := knot + Vector2(-3.0, -1.5)
	var k1 := knot + Vector2(3.5, -1.0)
	var b0 := knot + Vector2(-1.5 + sway * 1.5, -18.0 + sway * 0.45)
	var b1 := knot + Vector2(8.0 + sway * 1.6, -14.5 + sway * 0.8)
	var tail := _bez_loop([
		[k0, k0 + Vector2(1.8, -5.5), b0 + Vector2(-0.5, 5.0), b0],
		[b0, b0 + Vector2(3.0, 0.2), b1 + Vector2(-3.0, -1.6), b1],
		[b1, b1 + Vector2(0.2, 5.0), k1 + Vector2(2.6, -4.5), k1],
	])
	_shape(ci, _tp(tail), Palette.FROG_SCARF_DARK)
	ci.draw_polyline(_tp(PackedVector2Array([knot + Vector2(0.8, -3.0), knot.lerp(b0.lerp(b1, 0.55), 0.55) + Vector2(0.6, 0), b0.lerp(b1, 0.55) + Vector2(0, 1.8)])),
		Palette.FROG_OUTLINE.lerp(Palette.FROG_SCARF_DARK, 0.55), _w(0.75, 0.4), true)
	# 正面的带子
	for part: PackedVector2Array in Geometry2D.intersect_polygons(_tp(band), wrap):
		_shape(ci, part, Palette.FROG_SCARF)
	var crease := PackedVector2Array()
	for i in 11:
		var x := lerpf(-30.0, 18.0, float(i) / 10.0)
		crease.append(_t(Vector2(x, y0 + 1.6 - 5.8 * (1.0 - pow(x / 50.0, 2.0)))))
	ci.draw_polyline(crease, Palette.FROG_SCARF_DARK, _w(0.9, 0.45), true)
	# 另一角：从结往右翘出去的短尖角
	var tip := knot + Vector2(15.0 + sway * 0.8, 0.5 - sway * 0.3)
	var flap := _bez_loop([
		[knot + Vector2(1.0, 2.6), knot + Vector2(6.0, 5.0), tip + Vector2(-4.0, 3.0), tip],
		[tip, tip + Vector2(-3.0, -2.2), knot + Vector2(6.0, -3.8), knot + Vector2(1.0, -2.4)],
	])
	_shape(ci, _tp(flap), Palette.FROG_SCARF)
	# 结
	_shape(ci, _tp(_ellipse_pts(knot, Vector2(5.2, 4.6), 22, 0.3)), Palette.FROG_SCARF)


## 首尾相接的三次贝塞尔段 → 闭合点列
static func _bez_loop(segs: Array, per_seg := 10) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for s: Array in segs:
		for i in per_seg:
			pts.append(_cubic(s[0], s[1], s[2], s[3], float(i) / float(per_seg)))
	return pts


## 绿爸：头顶双叶芽苗
func _draw_sprout(ci: CanvasItem, L: Dictionary) -> void:
	var top: Vector2 = L.top
	var base := top + Vector2(0, -1.0)
	var tip := top + Vector2(0.8, 11.0)
	var stem := PackedVector2Array()
	for i in 7:
		var t := float(i) / 6.0
		stem.append(_t(base.lerp(tip, t) + Vector2(sin(t * PI) * 1.2, 0)))
	ci.draw_polyline(stem, Palette.FROG_OUTLINE, _stroke * 1.7, true)
	ci.draw_polyline(stem, Palette.FROG_LEAF.darkened(0.15), _stroke * 0.8, true)
	for sxs: float in [-1.0, 1.0]:
		var leaf_tip := tip + Vector2(17.0 * sxs, 6.0 if sxs > 0.0 else 3.5)
		var mid := (tip + leaf_tip) * 0.5
		var nrm := Vector2(-(leaf_tip - tip).y, (leaf_tip - tip).x).normalized() * sxs
		var pts := PackedVector2Array()
		for i in 11:
			var t := float(i) / 10.0
			pts.append(_cubic(tip, mid + nrm * 7.5 - (leaf_tip - tip) * 0.2, leaf_tip + nrm * 4.0, leaf_tip, t))
		for i in range(1, 10):
			var t := float(i) / 10.0
			pts.append(_cubic(leaf_tip, leaf_tip - nrm * 3.5, mid - nrm * 5.5 - (leaf_tip - tip) * 0.15, tip, t))
		_shape(ci, _tp(pts), Palette.FROG_LEAF)
		ci.draw_line(_t(tip.lerp(leaf_tip, 0.12)), _t(tip.lerp(leaf_tip, 0.75) + nrm * 0.8), Palette.FROG_LEAF.darkened(0.2), _w(0.8, 0.4), true)


## 粉妈：头顶右侧五瓣黄花（描边垫在下面，花瓣连成一整圈轮廓）
func _draw_flower(ci: CanvasItem, L: Dictionary) -> void:
	var bump: Vector2 = L.bump
	var c := bump + Vector2(3.5, 2.5)
	var pr := 4.6
	var dist := 4.9
	var inset := _stroke * 0.5 / _s                       # 描边一半宽（设计单位）
	# 先画一圈深色花瓣（连成整朵花的外轮廓），再画小一圈的黄花瓣；点列跟着身体一起压扁
	for i in 5:
		var a := TAU * float(i) / 5.0 + PI * 0.5
		var petal := _tp(_ellipse_pts(c + Vector2(cos(a), sin(a)) * dist, Vector2(pr, pr), 20))
		ci.draw_colored_polygon(petal, Palette.FROG_OUTLINE)
		_stroke_loop(ci, petal, _stroke)
	var ir := maxf(pr - inset, pr * 0.35)                 # 很小的时候描边比花瓣还粗，留一点黄色
	for i in 5:
		var a := TAU * float(i) / 5.0 + PI * 0.5
		_fill(ci, _tp(_ellipse_pts(c + Vector2(cos(a), sin(a)) * dist, Vector2(ir, ir), 20)), Palette.FROG_FLOWER)
	var core := _tp(_ellipse_pts(c, Vector2(3.0, 3.0), 18))
	ci.draw_colored_polygon(core, Palette.FROG_FLOWER_CORE)
	_stroke_loop(ci, core, _stroke * 0.55)


## 蓝老大：泳镜推到额头（深蓝镜框、浅蓝镜片、橙色边、头后一圈带子）
func _draw_goggles(ci: CanvasItem, L: Dictionary, body: PackedVector2Array) -> void:
	var top: Vector2 = L.top
	var y := top.y + 3.5
	var band := PackedVector2Array([Vector2(-44, y - 2.5), Vector2(44, y - 2.5), Vector2(44, y + 2.5), Vector2(-44, y + 2.5)])
	for part: PackedVector2Array in Geometry2D.intersect_polygons(_tp(band), body):
		_shape(ci, part, Palette.FROG_GOGGLE_FRAME)
	var lens_r := 9.2
	for sxs: float in [-1.0, 1.0]:
		var c := Vector2(13.5 * sxs, y + 2.5)
		_circle(ci, c, lens_r, Palette.FROG_GOGGLE_FRAME)
		_fill(ci, _tp(_ellipse_pts(c, Vector2(lens_r - 2.4, lens_r - 2.4), 28)), Palette.FROG_GOGGLE_RIM)
		_fill(ci, _tp(_ellipse_pts(c, Vector2(lens_r - 4.2, lens_r - 4.2), 28)), Palette.FROG_GOGGLE_LENS)
		var hl := PackedVector2Array()
		for i in 8:
			var a := lerpf(1.9, 2.9, float(i) / 7.0)
			hl.append(_t(c + Vector2(cos(a), sin(a)) * (lens_r - 6.2)))
		ci.draw_polyline(hl, Color(1, 1, 1, 0.9), _stroke * 0.65, true)
	ci.draw_line(_t(Vector2(-4.5, y + 3.5)), _t(Vector2(4.5, y + 3.5)), Palette.FROG_OUTLINE, _stroke * 1.6, true)


## 紫老二：右侧黄色星星发夹
func _draw_star(ci: CanvasItem, L: Dictionary) -> void:
	var bump: Vector2 = L.bump
	var c := bump + Vector2(7.0, -0.5)
	# 胖乎乎的圆角五角星：先取小一圈的星形，再往外扩成圆角
	var pts := PackedVector2Array()
	for i in 10:
		var a := PI * 0.5 + TAU * float(i) / 10.0 - 0.3
		var r := 7.0 if i % 2 == 0 else 3.3
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	var rounded := Geometry2D.offset_polygon(pts, 1.6, Geometry2D.JOIN_ROUND)
	_shape(ci, _tp(rounded[0] if rounded.size() > 0 else pts), Palette.FROG_STAR)
	ci.draw_circle(_t(c + Vector2(-1.8, 2.2)), 1.3 * _s, Color(1, 1, 1, 0.9), true, -1.0, true)
