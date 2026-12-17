extends Node
## 角色定版对照图（矢量 FrogArt）。
## 按《青蛙找蛋-角色定版参考图》的 1024x768 版式摆放：上排站姿、下排动作，方便和参考图并排看。
## 先在 2 倍分辨率的 SubViewport 里画，再缩小保存（超采样抗锯齿）。
##   --sheet=stand    四蛙站姿（参考图上排的版式，浅灰竖线 = 参考图上排四只蛙的左右范围）
##   --sheet=actions  上排站姿 + 下排四个动作（参考图下排）；加宽到 1280，舌头和气球不和邻居叠
##   --sheet=states   其余参数状态：眨眼 / 开心 / 走路 / 鼓腮 / 过渡帧 / 舌头方向 / 朝左
##   --sheet=small    游戏里的真实像素大小（不超采样）：彩色一行 + 同色去色一行（只靠配饰能不能分清）
## 带 --shot-dir=DIR 运行：保存 DIR/frog_<sheet>.png 后退出。

const REF_SIZE := Vector2i(1024, 768)
const SS := 2                     # 超采样倍数
const UNIT := 3.0                 # 对照图：每设计单位 3 像素
const TOP_BASE := 355.0           # 参考图上排脚底线
const ACT_SIZE := Vector2i(1280, 768)   # 动作对照图：加宽，舌头和气球不和邻居叠在一起
const ACT_COLS := [130.0, 470.0, 800.0, 1110.0]
const ACT_TOP_BASE := 290.0       # 动作对照图：上排站姿
const ACT_BOTTOM_BASE := 718.0    # 动作对照图：下排动作
const COLS := [135.0, 400.0, 650.0, 890.0]
## 参考图上排四只蛙的左右范围（看图记录的近似值），画成浅灰竖线辅助对照
const REF_SPAN := [Vector2(18, 255), Vector2(290, 520), Vector2(530, 770), Vector2(795, 985)]

## small：两种游戏缩放。0.68 = 1280x720 窗口；0.87 ≈ 青蛙 64px 高（验收标准）
const SMALL_UNITS := [0.68, 0.87]
const SMALL_SIZE := Vector2i(400, 392)

var _out := ""
var _sheet := "stand"
var _ss := SS
var _frames := 0
var _vp: SubViewport
var _canvas: Node2D
var _arts: Array[FrogArt] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-dir="):
			_out = a.substr("--shot-dir=".length())
		elif a.begins_with("--sheet="):
			_sheet = a.substr("--sheet=".length())
	for i in 4:
		_arts.append(FrogArt.new(i))
	var size := REF_SIZE * SS
	if _sheet == "actions" or _sheet == "states":
		size = ACT_SIZE * SS
	if _sheet == "small":
		_ss = 1                   # 游戏里不做超采样：按真实像素画
		size = SMALL_SIZE
	_vp = SubViewport.new()
	_vp.size = size
	_vp.disable_3d = true
	_vp.transparent_bg = false
	_vp.snap_2d_transforms_to_pixel = false
	_vp.snap_2d_vertices_to_pixel = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_canvas = Node2D.new()
	_canvas.scale = Vector2(_ss, _ss)
	_canvas.draw.connect(_on_draw)
	_vp.add_child(_canvas)


func _process(_delta: float) -> void:
	_canvas.queue_redraw()
	_frames += 1
	if _out != "" and _frames == 6:
		_shoot()


func _shoot() -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_out)
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var tag := _sheet
	if _sheet == "small":
		img.save_png(_out + "/frog_%s_1x.png" % tag)
		img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	else:
		img.resize(img.get_width() / SS, img.get_height() / SS, Image.INTERPOLATE_LANCZOS)
	img.save_png(_out + "/frog_%s.png" % tag)
	print("[SHOT] frog sheet '", _sheet, "' ", img.get_size())
	get_tree().quit(0)


# ───────────────────────── 画 ─────────────────────────

func _on_draw() -> void:
	var c := _canvas
	var area := Vector2(_vp.size) / float(_ss)
	c.draw_rect(Rect2(Vector2.ZERO, area), Color.WHITE)
	match _sheet:
		"small":
			_draw_small(c)
		"actions":
			# 气球比站姿高很多：上排往上挪、下排往下挪，免得叠在一起
			_draw_stand_row(c, ACT_TOP_BASE, false)
			_draw_action_row(c, ACT_BOTTOM_BASE)
		"states":
			_draw_states(c)
		_:
			_draw_stand_row(c, TOP_BASE, true)


func _label(c: CanvasItem, pos: Vector2, text: String, color := Color("5a6470"), size := 24) -> void:
	c.draw_string(Palette.font(), pos + Vector2(-120, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 240, size, color)


func _guides(c: CanvasItem, base: float) -> void:
	var g := Color(0.75, 0.78, 0.82, 0.6)
	c.draw_line(Vector2(0, base), Vector2(REF_SIZE.x, base), g, 1.0)
	for span: Vector2 in REF_SPAN:
		c.draw_line(Vector2(span.x, base - 300), Vector2(span.x, base + 6), g, 1.0)
		c.draw_line(Vector2(span.y, base - 300), Vector2(span.y, base + 6), g, 1.0)


func _draw_stand_row(c: CanvasItem, base: float, guides: bool) -> void:
	var cols: Array = COLS if guides else ACT_COLS
	if guides:
		_guides(c, base)
	else:
		c.draw_line(Vector2(0, base), Vector2(ACT_SIZE.x, base), Color(0.75, 0.78, 0.82, 0.6), 1.0)
	for k in 4:
		_arts[k].draw(c, Vector2(cols[k], base), UNIT, FrogArt.Pose.new(), 1.0)
		_label(c, Vector2(cols[k], base + 40), "%s 站姿" % Palette.FROG_NAMES[k], Palette.FROG_LINE[k])


func _draw_action_row(c: CanvasItem, base: float) -> void:
	c.draw_line(Vector2(0, base), Vector2(ACT_SIZE.x, base), Color(0.75, 0.78, 0.82, 0.6), 1.0)
	for k in 4:
		_arts[k].draw(c, Vector2(ACT_COLS[k], base), UNIT, action_pose(k), 1.0)
		_label(c, Vector2(ACT_COLS[k], base + 40), ACTION_NAMES[k], Palette.FROG_LINE[k])


const ACTION_NAMES := ["绿爸 伸舌头", "粉妈 蓄力", "蓝老大 吞吐", "紫老二 气球"]


## 参考图下排的四个动作：全部是同一套形状的参数
static func action_pose(k: int) -> FrogArt.Pose:
	var p := FrogArt.Pose.new()
	match k:
		0:  # 绿爸：身体前倾，舌头往右伸长（圆头 + 粘点），围巾被带得飘起来
			p.lean = 0.16
			p.tongue_len = 64.0
			p.tongue_angle = 0.05
			p.look = Vector2(1, 0)
			p.wind = 1.0
		1:  # 粉妈：蓄力压扁到 1.4 / 0.5，睁大眼往上看，腿撇开
			p.squash = Vector2(1.4, 0.5)
			p.look = Vector2(0, 1)
		2:  # 蓝老大：嘴张到最大（占满下半身，身体鼓 1.1 倍），举手
			p.mouth_open = 1.0
			p.arms_up = 1.0
		3:  # 紫老二：充气成球飘起来，脚悬空晃，影子留在地上
			p.inflate = 1.0
			p.lift = 16.0
			p.time = 0.35
	return p


## 其余参数状态：眨眼 / 开心 / 走路 / 鼓腮 / 中间过渡 / 舌头方向 / 朝左。比例尺是对照图的 0.62 倍
func _draw_states(c: CanvasItem) -> void:
	var u := UNIT * 0.62
	var cells: Array = []
	var p: FrogArt.Pose
	# 第一行：眨眼、开心、走路两帧、鼓腮
	p = FrogArt.Pose.new(); p.blink = 1.0; cells.append([1, p, "眨眼（只这一帧）"])
	p = FrogArt.Pose.new(); p.blink = 1.0; cells.append([3, p, "紫 眨眼"])
	p = FrogArt.Pose.new(); p.happy = 1.0; p.lift = 7.0; cells.append([3, p, "紫 开心（小跳）"])
	p = FrogArt.Pose.new(); p.happy = 1.0; p.lift = 7.0; cells.append([0, p, "绿 开心"])
	p = FrogArt.Pose.new(); p.walk = 0.9; p.walk_amt = 1.0; cells.append([2, p, "走路 A"])
	p = FrogArt.Pose.new(); p.walk = 0.9 + PI; p.walk_amt = 1.0; cells.append([2, p, "走路 B"])
	p = FrogArt.Pose.new(); p.cheek_puff = 1.0; cells.append([1, p, "鼓腮 1.0"])
	# 第二行：中间过渡
	p = FrogArt.Pose.new(); p.squash = Vector2(1.2, 0.75); p.look = Vector2(0, 1); cells.append([1, p, "蓄力 1.2/0.75"])
	p = FrogArt.Pose.new(); p.mouth_open = 0.5; cells.append([2, p, "张嘴 0.5"])
	p = FrogArt.Pose.new(); p.inflate = 0.33; p.lift = 2.0; cells.append([3, p, "充气 0.33"])
	p = FrogArt.Pose.new(); p.inflate = 0.66; p.lift = 6.0; cells.append([3, p, "充气 0.66"])
	p = FrogArt.Pose.new(); p.tongue_len = 46.0; p.tongue_angle = PI * 0.5; p.look = Vector2(0, 1); cells.append([0, p, "舌头 朝上"])
	p = FrogArt.Pose.new(); p.tongue_len = 52.0; p.tongue_angle = PI * 0.25; p.look = Vector2(0.7, 0.7); cells.append([0, p, "舌头 斜上"])
	p = FrogArt.Pose.new(); p.facing = -1.0; p.look = Vector2(-1, 0); cells.append([0, p, "朝左"])
	# 第三行：跳起来（青蛙蹬腿，不扇手）
	p = FrogArt.Pose.new(); p.hop = 1.0; p.lift = 18.0; p.squash = Vector2(0.94, 1.08); p.shadow = false; cells.append([0, p, "起跳 往上蹿"])
	p = FrogArt.Pose.new(); p.hop = 0.0; p.lift = 30.0; p.shadow = false; cells.append([1, p, "跳到最高"])
	p = FrogArt.Pose.new(); p.hop = -1.0; p.lift = 18.0; p.squash = Vector2(1.04, 0.95); p.shadow = false; cells.append([2, p, "往下落 张腿"])
	p = FrogArt.Pose.new(); p.hop = 1.0; p.lift = 18.0; p.squash = Vector2(0.94, 1.08); p.shadow = false; cells.append([3, p, "紫 起跳"])
	p = FrogArt.Pose.new(); cells.append([3, p, "紫 站姿（新）"])
	p = FrogArt.Pose.new(); p.walk = 0.9; p.walk_amt = 1.0; cells.append([3, p, "紫 走路"])
	p = FrogArt.Pose.new(); p.happy = 1.0; cells.append([3, p, "紫 开心"])
	var per_row := 7
	for i in cells.size():
		var cell: Array = cells[i]
		var col := i % per_row
		var row := i / per_row
		var base := Vector2(95 + col * 182, 215 + row * 250)
		c.draw_line(base + Vector2(-80, 0), base + Vector2(80, 0), Color(0.75, 0.78, 0.82, 0.6), 1.0)
		_arts[int(cell[0])].draw(c, base, u, cell[1], 1.0)
		_label(c, base + Vector2(0, 34), String(cell[2]), Color("5a6470"), 12)


## 游戏内尺寸：每种缩放一行彩色 + 一行“同色身体”（不看颜色只看配饰）
func _draw_small(c: CanvasItem) -> void:
	var y := 8.0
	for u: float in SMALL_UNITS:
		for grey_row in 2:
			var base := y + 96.0 * u * 1.15
			for k in 4:
				var art := _arts[k]
				art.body_override = Color("c9ccd1") if grey_row == 1 else Color(0, 0, 0, 0)
				art.draw(c, Vector2(52 + k * 98, base), u, FrogArt.Pose.new(), 1.0)
				art.body_override = Color(0, 0, 0, 0)
			y = base + 6.0
	c.draw_string(Palette.font(), Vector2(4, SMALL_SIZE.y - 6), "上两行 0.68px/单位（1280x720）  下两行 0.87px/单位（约64px高）", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("5a6470"))
