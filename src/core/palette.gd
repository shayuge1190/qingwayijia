class_name Palette
## 全局配色 / 描边 / 字体规范 ——「暖阳森林」v2
##
## 规则：
##  ① 可玩层（青蛙、地块、机关、UI）统一一种深梅色描边，粗细按层级分档
##  ② 背景层不描边，靠「大气透视」拉开纵深：越远越浅、越偏蓝、对比越低
##  ③ 每种材质都有 亮/中/暗 三档，用竖直渐变表现体积，而不是平涂
## 美术期调色只改这里。

# ───────── 描边 ─────────
const OUTLINE := Color("3b2a40")       # 深梅色（比纯黑柔和，和暖色调更搭）
const OUTLINE_W := 3.5                 # 可玩物件
const OUTLINE_W_THIN := 2.5            # 小部件 / UI
const OUTLINE_W_BG := 0.0              # 背景不描边（保留常量兼容旧代码）

const WHITE := Color("ffffff")
const INK := Color("3b2a40")
const INK_SOFT := Color("6b5872")
const MOUTH_INNER := Color("a8324f")
const TONGUE := Color("ff6f91")
const TONGUE_DARK := Color("e04d75")
const SHADOW := Color(0.16, 0.1, 0.22, 0.28)
const CHEEK := Color(1.0, 0.42, 0.52, 0.42)

# ───────── 四只青蛙：亮（头顶）/ 中 / 暗（脚底）/ 肚皮 ─────────
const FROG_TOP := [Color("9be064"), Color("ffb3d0"), Color("7fd0ff"), Color("c7a6ff")]
const FROG_BODY := [Color("6cc646"), Color("ff86b4"), Color("4fb0f2"), Color("a07af0")]
const FROG_BOTTOM := [Color("4a9e36"), Color("e85f92"), Color("3389d6"), Color("7d55d6")]
const FROG_BELLY := [Color("f1fbd8"), Color("fff1f6"), Color("e9f7ff"), Color("f4eeff")]
const FROG_BELLY_SHADE := [Color("d7efb0"), Color("ffd6e6"), Color("c9e9ff"), Color("e2d6ff")]
const FROG_NAMES := ["绿爸", "粉妈", "蓝老大", "紫老二"]
const FROG_ABILITY := ["舌头", "蓄力跳", "吞吐", "气球"]

# ───────── 背景（无描边，大气透视）─────────
const SKY_TOP := Color("6ec0ee")
const SKY_MID := Color("b5e3f3")
const SKY_HORIZON := Color("ffe7c2")
const SUN_CORE := Color("fffbe8")
const SUN_GLOW := Color(1.0, 0.93, 0.68, 0.55)
const CLOUD := Color("ffffff")
const CLOUD_SHADE := Color("dcefff")
const BG_FAR := Color("a9d6d3")        # 远山（偏蓝灰）
const BG_FAR_FOG := Color("d6ede3")
const BG_MID := Color("88c49a")        # 中景树林
const BG_MID_FOG := Color("b9ddc0")
const BG_NEAR := Color("62ab71")       # 近景树林
const BG_NEAR_DARK := Color("4f9460")
const HAZE := Color(1.0, 0.96, 0.88, 0.45)

# ───────── 可玩层材质 ─────────
const GRASS_TOP := Color("a6e06a")
const GRASS := Color("72c34a")
const GRASS_DARK := Color("4d9d3a")
const DIRT_TOP := Color("b9804f")
const DIRT := Color("9a6640")
const DIRT_DEEP := Color("6e4430")
const PEBBLE := Color("c99a6c")
const PEBBLE_DARK := Color("82543a")

const WOOD_LIGHT := Color("e8b77d")
const WOOD := Color("d39a5c")
const WOOD_DARK := Color("a86f3d")
const BARK := Color("8a5a36")
const BARK_DARK := Color("6a4229")
const RING := Color("f0cf98")

const STONE_LIGHT := Color("d3dbe6")
const STONE := Color("a7b3c3")
const STONE_DARK := Color("7f8ca0")
const MOSS := Color("7cbf55")

const LEAF := Color("5fb34a")
const LEAF_DARK := Color("3f8a39")
const LEAF_LIGHT := Color("8fd46a")
const TRUNK := Color("9b6a43")
const TRUNK_DARK := Color("75492e")
const FLOWER_PINK := Color("ff8fb8")
const FLOWER_YELLOW := Color("ffd65a")
const FLOWER_WHITE := Color("fffaf0")
const FLOWER_BLUE := Color("8fc8ff")
const MUSHROOM := Color("ef5f5a")
const MUSHROOM_DOT := Color("fff3e6")
const STEM := Color("fbe9d2")

const GATE := Color("c98a4e")
const GATE_DARK := Color("9a6236")
const GATE_METAL := Color("6f6a7d")
const GOLD := Color("ffcc4d")
const GOLD_DARK := Color("d99a1e")
const SWITCH_ON := Color("8ee06a")
const THORN := Color("8c3f5f")
const THORN_DARK := Color("5f2440")
const BRAMBLE := Color("4e7a3d")
const EGG := Color("eefbff")
const EGG_SHADE := Color("bfe6f5")
const EGG_CORE := Color("6cc646")
const BALL := Color("ef5a52")
const BALL_DARK := Color("c23d3e")
const SIGN := Color("e3b07a")
const SIGN_DARK := Color("b27c4b")

# 兼容旧常量名（地块按颜色选材质）
const FOREST_GROUND := DIRT
const FOREST_GRASS := GRASS
const FOREST_WOOD := WOOD
const FOREST_STONE := STONE
const FOREST_LOG := BARK
const DOOR := GATE
const SWITCH_OFF := GOLD
const SIGN_BG := SIGN
const SUN := SUN_CORE

# ───────── UI ─────────
const UI_PANEL := Color(1.0, 0.98, 0.94, 0.94)
const UI_PANEL_EDGE := Color("3b2a40")
const UI_ACCENT := Color("ffcc4d")

static var _font: Font
static var _font_bold: Font


## 随包开源字体：站酷快乐体 ZCOOL KuaiLe（SIL OFL 1.1，见 assets/fonts/OFL.txt）
## 缺字时回退系统字体。
static func font() -> Font:
	if _font == null:
		var fb := SystemFont.new()
		fb.font_names = PackedStringArray([
			"Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Hiragino Sans GB",
			"Noto Sans CJK SC", "Source Han Sans SC", "WenQuanYi Micro Hei", "sans-serif"])
		var f: Font = null
		if ResourceLoader.exists("res://assets/fonts/ZCOOLKuaiLe-Regular.ttf"):
			f = load("res://assets/fonts/ZCOOLKuaiLe-Regular.ttf")
		if f is FontFile:
			var ff := f as FontFile
			ff.fallbacks = [fb]
			ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			ff.hinting = TextServer.HINTING_LIGHT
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
