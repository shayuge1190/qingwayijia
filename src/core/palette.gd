class_name Palette
## 全局配色与描边规范（扁平萌系：粗描边、大色块）。
## 美术期统一在这里调色，不要在各脚本里写死颜色。

const OUTLINE := Color("2e2a3a")
const OUTLINE_W := 4.0          # 角色/机关描边粗细
const OUTLINE_W_THIN := 3.0     # 小部件描边粗细

const WHITE := Color("ffffff")
const INK := Color("2e2a3a")
const MOUTH_INNER := Color("c9405a")
const TONGUE := Color("ff5c7a")
const SHADOW := Color(0.18, 0.16, 0.23, 0.18)
const CHEEK := Color(1.0, 0.45, 0.5, 0.33)

# 四只青蛙：身体色 / 肚皮色
const FROG_BODY := [Color("6cc95a"), Color("ff8fb6"), Color("55aef0"), Color("a57bea")]
const FROG_BELLY := [Color("d3f5bf"), Color("ffd8e6"), Color("cfeaff"), Color("e5d8ff")]
const FROG_NAMES := ["绿爸", "粉妈", "蓝老大", "紫老二"]
const FROG_ABILITY := ["长按：伸舌头", "长按：蓄力远跳 / 当蹦床", "按一下：吞 / 再按：吐", "长按：吸气变气球"]

# 森林世界配色（每个世界一套，后续世界照这个结构加）
const FOREST_SKY := Color("dcf2e2")
const FOREST_FAR := Color("b9e0b4")
const FOREST_GROUND := Color("b98a5e")
const FOREST_GRASS := Color("7cc96a")
const FOREST_WOOD := Color("c9905a")
const FOREST_STONE := Color("9aa6b4")     # 舌头粘不住的石头
const FOREST_LOG := Color("a8744a")

# 背景（天空渐变 / 远近山丘 / 树 / 太阳 / 云）
const FOREST_SKY_TOP := Color("bfe6f0")
const FOREST_SKY_BOT := Color("eef8e2")
const FOREST_HILL_FAR := Color("a9d9a0")
const FOREST_HILL_NEAR := Color("86c777")
const FOREST_TREE := Color("5fb257")
const FOREST_TREE_DARK := Color("4c9a47")
const SUN := Color("fff0a8")
const CLOUD := Color("fbffff")
const DOOR := Color("f0a43a")
const SWITCH_OFF := Color("f6c945")
const SWITCH_ON := Color("8fd16a")
const THORN := Color("8a4b5c")
const EGG := Color("e9fbff")
const EGG_CORE := Color("3a3550")
const BALL := Color("ef6b5a")
const SIGN_BG := Color("fff7e6")

static var _font: Font


## 带中文回退的系统字体（原型期不打包字体文件；美术期换成随包的开源字体）
static func font() -> Font:
	if _font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray([
			"Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Hiragino Sans GB",
			"Noto Sans CJK SC", "Source Han Sans SC", "WenQuanYi Micro Hei", "sans-serif",
		])
		f.font_weight = 700
		_font = f
	return _font


static func frog_color(kind: int) -> Color:
	return FROG_BODY[kind]


static func darker(c: Color, amount := 0.25) -> Color:
	return c.darkened(amount)


static func lighter(c: Color, amount := 0.2) -> Color:
	return c.lightened(amount)
