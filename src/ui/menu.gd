class_name Menu
extends CanvasLayer
## 选关界面（代码绘制，粗描边圆角按钮）：选人数（2 / 3 / 4 人变体）+ 森林 10 关 + 原型试炼。
## 方向键 / WASD / 十字键 移动，回车 / 空格 / J / A 确定；数字键 2 3 4 直接选人数。

signal chosen(level_id: String)

const FS := 12
const COLS := 5

var _draw_node: Control
var _focus := 3                      # 0..2 = 人数，3.. = 关卡
var _items: Array[Dictionary] = []
var _arts: Array[FrogArt] = []
var _t := 0.0
var _pad_prev := {}


func _ready() -> void:
	layer = 5
	for k in 4:
		_arts.append(FrogArt.new(k))
	for n in [2, 3, 4]:
		_items.append({"kind": "players", "n": n})
	for id: String in LevelData.ids():
		_items.append({"kind": "level", "id": id})
	_focus = 3 + maxi(0, LevelData.ids().find(GameConfig.level_id))
	var bg := ColorRect.new()
	bg.color = Palette.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_draw_node = Control.new()
	_draw_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_node.draw.connect(_draw_menu)
	add_child(_draw_node)


func _process(delta: float) -> void:
	_t += delta
	_poll_pads()
	_draw_node.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_LEFT, KEY_A:
			_move(-1, 0)
		KEY_RIGHT, KEY_D:
			_move(1, 0)
		KEY_UP, KEY_W:
			_move(0, -1)
		KEY_DOWN, KEY_S:
			_move(0, 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
			_confirm()
		KEY_2, KEY_3, KEY_4:
			GameConfig.player_count = {KEY_2: 2, KEY_3: 3, KEY_4: 4}[k.physical_keycode]
			Sfx.play("beat", 1.4)


func _poll_pads() -> void:
	for dev in Input.get_connected_joypads():
		var now := {
			"l": Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT) or Input.get_joy_axis(dev, JOY_AXIS_LEFT_X) < -0.6,
			"r": Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT) or Input.get_joy_axis(dev, JOY_AXIS_LEFT_X) > 0.6,
			"u": Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP) or Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y) < -0.6,
			"d": Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN) or Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y) > 0.6,
			"a": Input.is_joy_button_pressed(dev, JOY_BUTTON_A),
		}
		var prev: Dictionary = _pad_prev.get(dev, {})
		if now.l and not prev.get("l", false):
			_move(-1, 0)
		if now.r and not prev.get("r", false):
			_move(1, 0)
		if now.u and not prev.get("u", false):
			_move(0, -1)
		if now.d and not prev.get("d", false):
			_move(0, 1)
		if now.a and not prev.get("a", false):
			_confirm()
		_pad_prev[dev] = now


## 网格：第 0 行 = 三个人数按钮；第 1 行起每行 5 关
func _cell(i: int) -> Vector2i:
	if i < 3:
		return Vector2i(i, 0)
	return Vector2i((i - 3) % COLS, 1 + (i - 3) / COLS)


func _index(c: Vector2i) -> int:
	if c.y <= 0:
		return clampi(c.x, 0, 2)
	return clampi(3 + (c.y - 1) * COLS + c.x, 3, _items.size() - 1)


func _move(dx: int, dy: int) -> void:
	var c := _cell(_focus)
	if dy != 0:
		var rows := 1 + int(ceil(float(_items.size() - 3) / COLS))
		var ny := clampi(c.y + dy, 0, rows - 1)
		var nx := c.x if ny > 0 else clampi(c.x * 3 / COLS, 0, 2)
		if c.y == 0 and ny > 0:
			nx = clampi(c.x * 2, 0, COLS - 1)
		_focus = _index(Vector2i(nx, ny))
	else:
		_focus = clampi(_focus + dx, 0, _items.size() - 1)
	Sfx.play("beat", 1.2)


func _confirm() -> void:
	var it: Dictionary = _items[_focus]
	if it.kind == "players":
		GameConfig.player_count = int(it.n)
		Sfx.play("good", 1.2)
		_focus = 3 + maxi(0, LevelData.ids().find(GameConfig.level_id))
	else:
		Sfx.play("perfect", 1.0)
		chosen.emit(String(it.id))


# ───────── 画 ─────────

func _text(ci: Control, pos: Vector2, s: String, color := Palette.INK, size := FS,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	ci.draw_string(Palette.font(), pos.round(), s, align, width, size, color)


## 粗描边圆角按钮：2 像素深色描边 + 底下 2 像素阴影；选中时填强调色、往上抬 1 像素
func _button(ci: Control, r: Rect2, label: String, focused: bool, selected := false, sub := "") -> void:
	var lift := -1.0 if focused else 0.0
	var rr := Rect2(r.position + Vector2(0, lift), r.size)
	Px_rr(ci, Rect2(r.position + Vector2(0, 2), r.size), Color(0.15, 0.1, 0.2, 0.22), 3)
	Px_rr(ci, rr, Palette.UI_LINE, 3)
	var fill := Palette.UI_ACCENT if focused else (Color("fff1cf") if selected else Color.WHITE)
	Px_rr(ci, rr.grow(-2), fill, 2)
	var ty := rr.position.y + rr.size.y * 0.5 + (4.0 if sub == "" else -1.0)
	_text(ci, Vector2(rr.position.x, ty), label, Palette.INK, FS, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
	if sub != "":
		_text(ci, Vector2(rr.position.x, ty + 13), sub, Palette.INK_SOFT, FS, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)


## 屏幕坐标的台阶圆角矩形（1 单位 = 1 像素）
static func Px_rr(ci: Control, r: Rect2, c: Color, corner: int) -> void:
	var s := Rect2(r.position.round(), r.size.round())
	for i in corner:
		var inset := corner - i
		ci.draw_rect(Rect2(s.position.x + inset, s.position.y + i, s.size.x - inset * 2, 1), c)
		ci.draw_rect(Rect2(s.position.x + inset, s.end.y - 1 - i, s.size.x - inset * 2, 1), c)
	ci.draw_rect(Rect2(s.position.x, s.position.y + corner, s.size.x, s.size.y - corner * 2), c)


func _draw_menu() -> void:
	var ci := _draw_node
	var vp := ci.size
	var cx := vp.x * 0.5
	# 标题 + 四只蛙
	_text(ci, Vector2(0, 40), "青蛙找蛋", Palette.TERRAIN_DARK, 36, HORIZONTAL_ALIGNMENT_CENTER, vp.x)
	_text(ci, Vector2(0, 58), "第 1 世界 · 森林", Palette.INK_SOFT, FS, HORIZONTAL_ALIGNMENT_CENTER, vp.x)
	var ss := FrogArt.screen_scale_of(ci)
	var frog_x := [cx - 250.0, cx - 214.0, cx + 214.0, cx + 250.0]
	for k in 4:
		var p := FrogArt.Pose.new()
		p.look = Vector2(0.3 if k < 2 else -0.3, 0.2)
		p.facing = 1.0 if k < 2 else -1.0
		p.lift = absf(sin(_t * 3.0 + k * 0.9)) * 4.0
		p.shadow = true
		_arts[k].draw(ci, Vector2(frog_x[k], 62), 0.3, p, ss)

	# 人数
	_text(ci, Vector2(cx - 150, 92), "几个人玩？（机关会按人数调整）", Palette.INK, FS)
	for i in 3:
		var n := i + 2
		var r := Rect2(Vector2(cx - 150 + i * 104, 100), Vector2(92, 26))
		_button(ci, r, "%d 人" % n, _focus == i, GameConfig.player_count == n)

	# 关卡
	_text(ci, Vector2(cx - 270, 148), "选关（%d 人难度）" % GameConfig.player_count, Palette.INK, FS)
	var ids := LevelData.ids()
	for j in ids.size():
		var d := LevelData.find(ids[j])
		var c := _cell(3 + j)
		var r := Rect2(Vector2(cx - 270 + c.x * 110, 156 + (c.y - 1) * 50), Vector2(100, 42))
		var label := String(d.get("tag", ids[j]))
		_button(ci, r, label, _focus == 3 + j, false, String(d.get("short", "")))

	# 说明
	var tip := "方向键 / WASD 选择    回车 / J / A 确定    数字键 2 3 4 选人数"
	_text(ci, Vector2(0, vp.y - 34), tip, Palette.INK_SOFT, FS, HORIZONTAL_ALIGNMENT_CENTER, vp.x)
	_text(ci, Vector2(0, vp.y - 16), "人比蛙少时：Q / 小键盘3 / 手柄Y 换到没人控制的蛙", Palette.INK_SOFT, FS, HORIZONTAL_ALIGNMENT_CENTER, vp.x)
