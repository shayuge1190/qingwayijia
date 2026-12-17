class_name Palette
## 全局配色 / 字体 ——「像素森林」v3
##
## 参考 PICO PARK 的风格规律（只借规律，不搬它的角色、关卡、素材）：
##  ① 大面积留白：背景是一种很浅的纯色，什么都不画
##  ② 地形只用一种饱和色，不描边、不加纹理（每个世界换一种色：森林 = 叶绿）
##  ③ 角色小而亮：浅色身体 + 同色系深一档的 1 像素描边 + 黑豆眼
##  ④ 机关用少数强调色，开关和它控制的门同色
##  ⑤ 全部像素化：640x360 基准画面整数放大，最近邻采样
## 调色只改这里。

# ───────── 世界：森林 ─────────
const BG := Color("f6fbf0")
const TERRAIN := Color("59bb69")
const TERRAIN_DARK := Color("3c9450")
const SLIPPERY := Color("a7bdd3")           # 光滑石头：舌头粘不住
const SLIPPERY_SHINE := Color("dbe7f2")

# ───────── 四只青蛙：身体 / 描边 / 肚皮 ─────────
const FROG_BODY := [Color("9ee88b"), Color("ffabd6"), Color("8fcbff"), Color("c8a7ff")]
const FROG_LINE := [Color("4e9b45"), Color("c25f97"), Color("3d7fc2"), Color("7b58c4")]
const FROG_BELLY := [Color("e2fad2"), Color("ffe1f0"), Color("dcefff"), Color("efe4ff")]
const FROG_NAMES := ["绿爸", "粉妈", "蓝老大", "紫老二"]
const FROG_ABILITY := ["舌头", "蓄力跳", "吞吐", "气球"]
const EYE := Color("1f1a26")
const MOUTH := Color("a8324f")
const TONGUE := Color("ff6f9f")
const TONGUE_TIP := Color("ff4a86")

# ───────── 机关 ─────────
const KEY_RED := Color("ff6b6b")
const KEY_RED_DARK := Color("c84a50")
const KEY_AMBER := Color("ffb43c")
const KEY_AMBER_DARK := Color("c7801c")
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
