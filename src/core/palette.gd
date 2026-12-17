class_name Palette
## 全局配色 / 字体 ——「像素森林」v3
##
## 参考 PICO PARK 的风格规律（只借规律，不搬它的角色、关卡、素材）：
##  ① 大面积留白：背景是一种很浅的纯色，什么都不画
##  ② 地形只用一种饱和色，不描边、不加纹理（每个世界换一种色：森林 = 叶绿）
##  ③ 角色：矢量“麻薯圆团”青蛙（《青蛙找蛋-角色设计参考-20261217》），粉彩身体 + #22303C 统一描边，
##     靠配饰区分；造型参数（贝塞尔点列、部件位置）也在这里，见下面「四只青蛙」一段
##  ④ 机关用少数强调色，开关和它控制的门同色
##  ⑤ 地形 / 机关 / 字是像素块风格（对齐 2 单位格子）；画面按窗口分辨率渲染（canvas_items 拉伸），
##     所以矢量青蛙是清晰的
## 调色只改这里。

# ───────── 世界：森林 ─────────
const BG := Color("f6fbf0")
const TERRAIN := Color("59bb69")
const TERRAIN_DARK := Color("3c9450")
const SLIPPERY := Color("a7bdd3")           # 光滑石头：舌头粘不住
const SLIPPERY_SHINE := Color("dbe7f2")
const PLATFORM := Color("d9a066")           # 会动的木板（和地形不同色，一眼看出它会动）
const PLATFORM_DARK := Color("a8723f")

# ───────── 四只青蛙（矢量麻薯团，《青蛙找蛋-角色设计参考-20261217》）─────────
# 配色 / 描边 / 尺寸 / 部件位置全部在这里；改造型只改这一段，不动画法代码。
# 设计单位：96x96 画布，脚底中心为原点，y 向上（FrogArt 负责换成屏幕坐标）。
const FROG_BODY := [Color("8fe3a8"), Color("ffb3c7"), Color("5fc4f0"), Color("c4a6e8")]
const FROG_LINE := [Color("2f7a4b"), Color("b04f6e"), Color("1f6e99"), Color("6a4e9e")]   # 名字等文字用
const FROG_OUTLINE := Color("22303c")
const FROG_BELLY := Color("fff3d6")
const FROG_CHEEK := Color("ff9ebb")
const FROG_PUPIL := Color("1a1a22")
const FROG_TONGUE := Color("f78fb3")
const FROG_MOUTH_IN := Color("4a2432")
const FROG_SHADOW := Color(0.13, 0.19, 0.24, 0.13)
const FROG_SIZE := [1.06, 1.0, 1.0, 0.9]          # 绿爸大一号，紫老二 0.9 倍
const FROG_UNIT := 0.68                            # 游戏里 1 个设计单位 = 0.68 世界单位（≈64px 高）
const FROG_STROKE_PX := 1.0                        # 描边屏幕宽度 = 1.0 + 1.33 × (每设计单位的像素数)
const FROG_STROKE_PER_UNIT := 1.33                 # 定版图（3px/单位）= 5px（设计文档的“粗细 5”），游戏里（0.68px/单位）≈ 1.9px
const FROG_LEAF := Color("6fd26a")
const FROG_SCARF := Color("f58a2a")
const FROG_SCARF_DARK := Color("d66d14")
const FROG_FLOWER := Color("ffc93c")
const FROG_FLOWER_CORE := Color("ff9a2e")
const FROG_GOGGLE_FRAME := Color("2a5d9f")
const FROG_GOGGLE_LENS := Color("bfe8f7")
const FROG_GOGGLE_RIM := Color("f58a2a")
const FROG_STAR := Color("ffd23c")

# 身体右半边：5 段三次贝塞尔 [起点, 控制1, 控制2, 终点]，从底部中心逆时针到头顶中间凹处，左半边镜像
# 麻薯团：底部略平、最宽处偏下（y≈27，宽 76），往上连续收窄；眼包是和眼睛同心的圆弧，顶上中间下凹
const FROG_BODY_PATH := [
	[Vector2(0, 4.5), Vector2(7, 4.2), Vector2(13, 4.4), Vector2(19, 5.3)],         # 略平的底
	[Vector2(19, 5.3), Vector2(30, 7.0), Vector2(37.8, 15), Vector2(38, 27)],      # 圆的下角，鼓到最宽
	[Vector2(38, 27), Vector2(38.2, 38), Vector2(35.2, 47), Vector2(34, 53.5)],    # 往上收
	[Vector2(34, 53.5), Vector2(32.5, 62), Vector2(28.5, 75.5), Vector2(18, 75.5)],  # 绕着眼睛的眼包
	[Vector2(18, 75.5), Vector2(10.5, 75.5), Vector2(5.5, 69.5), Vector2(0, 69.5)],  # 两个眼包中间的凹
]
# 充气时的身体：近正圆（宽 105 ≈ 76×1.4，高 99），眼包只剩一点点浅凹。inflate=1 时用这一套，中间按 inflate 插值。
# 5 段和站姿一一对应；控制点按圆弧的贝塞尔近似（k = 4/3·tan(Δ/4)）取，各段首尾切线连续
const FROG_BODY_PATH_FULL := [
	[Vector2(0.0, 8.0), Vector2(7.4, 8.0), Vector2(14.6, 9.5), Vector2(21.4, 12.3)],
	[Vector2(21.4, 12.3), Vector2(39.1, 19.8), Vector2(51.0, 36.1), Vector2(52.4, 54.5)],
	[Vector2(52.4, 54.5), Vector2(53.3, 66.8), Vector2(49.4, 79.0), Vector2(41.4, 88.8)],
	[Vector2(41.4, 88.8), Vector2(34.2, 97.6), Vector2(24.1, 103.8), Vector2(12.7, 106.5)],
	[Vector2(12.7, 106.5), Vector2(8.5, 107.5), Vector2(4.0, 106.8), Vector2(0.0, 106.8)],
]
# 部件布局（站姿 / 充气满）：位置都是设计单位
const FROG_LAYOUT := {
	"eye_c": Vector2(18, 56), "eye_r": 12.0, "pupil_r": 7.0,
	"belly_c": Vector2(0, 20.5), "belly_r": Vector2(22, 18),
	"cheek_c": Vector2(27.5, 44), "cheek_r": Vector2(7, 4),
	"mouth_c": Vector2(0, 44.5), "mouth_w": 16.0,
	"arm_p": Vector2(34, 30), "arm_len": 16.0,
	"foot_c": Vector2(18.5, 4.4), "foot_r": Vector2(9, 4.4),
	"top": Vector2(0, 69.5), "bump": Vector2(18, 75.5),
}
const FROG_LAYOUT_FULL := {
	"eye_c": Vector2(18, 84), "eye_r": 12.0, "pupil_r": 7.0,
	"belly_c": Vector2(0, 40), "belly_r": Vector2(24, 20),
	"cheek_c": Vector2(32, 70), "cheek_r": Vector2(8, 5),
	"mouth_c": Vector2(0, 72), "mouth_w": 12.0,
	"arm_p": Vector2(46, 52), "arm_len": 14.0,
	"foot_c": Vector2(15, 4), "foot_r": Vector2(7.5, 4.2),
	"top": Vector2(0, 106.8), "bump": Vector2(16, 105.5),
}
const FROG_NAMES := ["绿爸", "粉妈", "蓝老大", "紫老二"]
const FROG_ABILITY := ["舌头", "蓄力跳", "吞吐", "气球"]
const TONGUE := Color("f78fb3")             # 舌头瞄准虚点（和舌头同色）
const TONGUE_TIP := Color("e2709a")

# ───────── 机关 ─────────
const KEY_RED := Color("ff6b6b")
const KEY_RED_DARK := Color("c84a50")
const KEY_AMBER := Color("ffb43c")
const KEY_AMBER_DARK := Color("c7801c")
const KEY_BLUE := Color("4b6fd6")           # 第三种开关色（深蓝，和光滑石头的灰蓝、蓝老大的天蓝都分得开）
const KEY_BLUE_DARK := Color("324c9e")
const SWITCH_BASE := Color("6e6a7c")
const THORN := Color("8b3c64")
const THORN_TIP := Color("d0628f")
const EGG := Color("ffffff")
const EGG_LINE := Color("8ea68e")
const EGG_SPOT := Color("8bd879")
const BALL := Color("ff6b6b")
const BALL_LINE := Color("c84a50")
const LEAF := Color("59bb69")
const LEAF_DARK := Color("3c9450")
const DUST := Color("e9efe2")

# ───────── UI ─────────
const INK := Color("3a3443")
const INK_SOFT := Color("8a8395")
const UI_PANEL := Color(1, 1, 1, 0.94)
const UI_LINE := Color("3a3443")
const UI_ACCENT := Color("ffb43c")

# 通用（DrawUtil 等工具用）
const OUTLINE := Color("3a3443")
const OUTLINE_W := 2.0
const OUTLINE_W_THIN := 2.0
const WHITE := Color("ffffff")

# 兼容旧代码：地块按颜色选材质（全部映射到地形色 / 光滑石头）
const FOREST_GROUND := TERRAIN
const FOREST_GRASS := TERRAIN
const FOREST_WOOD := TERRAIN
const FOREST_LOG := TERRAIN
const FOREST_STONE := SLIPPERY
const GRASS := TERRAIN
const WOOD := TERRAIN
const BARK := TERRAIN
const STONE := SLIPPERY

const FONT_PATH := "res://assets/fonts/fusion-pixel-12px-proportional-zh_hans.otf.woff2"
const FONT_SIZE := 12                      # 像素字体的原生字号（只用 12 / 24 / 36）

static var _font: Font


## 像素字体：Fusion Pixel 12px 简中（SIL OFL 1.1，见 assets/fonts/）。缺字回退系统字体。
static func font() -> Font:
	if _font == null:
		var fb := SystemFont.new()
		fb.font_names = PackedStringArray([
			"Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])
		fb.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		var f: Font = null
		if ResourceLoader.exists(FONT_PATH):
			f = load(FONT_PATH)
		if f is FontFile:
			var ff := (f as FontFile).duplicate() as FontFile
			ff.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			ff.hinting = TextServer.HINTING_NONE
			ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			ff.generate_mipmaps = false
			ff.fallbacks = [fb]
			_font = ff
		else:
			_font = fb
	return _font


static func frog_color(kind: int) -> Color:
	return FROG_BODY[kind]


static func darker(c: Color, amount := 0.25) -> Color:
	return c.darkened(amount)


static func lighter(c: Color, amount := 0.2) -> Color:
	return c.lightened(amount)


static func with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)
