class_name Palette
## 全局配色与描边规范（扁平萌系）。
## 规范三原则：① 统一描边（同一个 OUTLINE + OUTLINE_W，角色/世界/背景都用）
## ② 明度拉开（背景浅而淡 → 中景 → 前景深而艳；同一材质还分 底/暗/亮 三档）
## ③ 不要全是圆（世界用带描边的矩形/折线剪影）。
##
## 注意：用户说要换成“我给的新色值”，但消息里没有附具体色值，这里是按诊断
## （描边统一 + 明度拉开 + 前景比背景更深更艳）配的一套；拿到确切 hex 直接替换即可。

# —— 统一描边 ——
const OUTLINE := Color("231d2b")       # 近黑，拉满对比
const OUTLINE_W := 4.0
const OUTLINE_W_THIN := 3.0
const OUTLINE_W_BG := 2.5              # 背景用更细的同色描边

const WHITE := Color("ffffff")
const INK := Color("231d2b")
const MOUTH_INNER := Color("b83a55")
const TONGUE := Color("ff6f8a")
const SHADOW := Color(0.14, 0.12, 0.2, 0.22)
const CHEEK := Color(1.0, 0.46, 0.52, 0.33)

# —— 四只青蛙：身体（中明度）/ 肚皮（高明度，和身体拉开）——
const FROG_BODY := [Color("58c04a"), Color("ff82b4"), Color("37a6e6"), Color("9566e8")]
const FROG_BELLY := [Color("d7f3b8"), Color("ffd9ea"), Color("cbebff"), Color("e4d6ff")]
const FROG_NAMES := ["绿爸", "粉妈", "蓝老大", "紫老二"]
const FROG_ABILITY := ["长按：蓄力吐舌头", "长按：蓄力远跳 / 当蹦床", "按一下：吞 / 再按：吐", "长按：吸气变气球"]

# —— 背景（高明度、低饱和，往后退）——
const FOREST_SKY := Color("bfe6f0")          # 兼容旧名
const FOREST_FAR := Color("c3e3b0")          # 兼容旧名
const FOREST_SKY_TOP := Color("7fc7ef")
const FOREST_SKY_BOT := Color("d8f0e6")
const FOREST_HILL_FAR := Color("c3e3b0")     # 远山：最浅
const FOREST_HILL_MID := Color("9ed48a")     # 中景
const FOREST_HILL_NEAR := Color("74bd60")    # 近景：三档里最深
const FOREST_TREE := Color("57a84c")
const FOREST_TREE_DARK := Color("3f8a39")
const SUN := Color("ffe98f")
const CLOUD := Color("f4fbff")

# —— 前景世界（更深更艳，统一描边）——
const FOREST_GROUND := Color("a06a3c")       # 泥土
const FOREST_GRASS := Color("6cc24a")        # 草（明显比远山的绿更深更艳）
const FOREST_WOOD := Color("c48a4a")
const FOREST_STONE := Color("8e9bac")        # 光滑石头（冷灰蓝）
const FOREST_LOG := Color("9c6a3f")
const DOOR := Color("f0a23a")
const SWITCH_OFF := Color("f3c23c")
const SWITCH_ON := Color("7fd05f")
const THORN := Color("b14e66")
const EGG := Color("eafcff")
const EGG_CORE := Color("35507a")
const BALL := Color("ef5a4a")
const SIGN_BG := Color("fff4dc")

static var _font: Font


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
