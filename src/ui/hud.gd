class_name Hud
extends CanvasLayer
## 代码绘制的 HUD。原则：画面留给游戏，UI 小而清楚。
##  - 左下：四只蛙的竖排小卡（迷你头像 + 名字 + 控制设备 + 能力状态）
##  - 右上：「F1 操作说明」小按钮；按 F1 弹出操作卡
##  - 开场：关卡标题卡，几秒后淡出
##  - 拔河：顶部绳子条（两端头像、绳结随比分移动、节拍圈、判定字）
##  - 过关：大横幅

var frogs: Array[Frog] = []
var router: InputRouter
var hint := ""
var title := "森林 · 原型试炼"
var subtitle := "四蛙合作，把蛋找回来！"
var _draw_node: Control
var banner := ""
var _banner_t := 0.0
var _t := 0.0
var _help := false
var _icons: Array[FrogArt] = []
var _icon_happy := false


func setup(frog_list: Array[Frog], input_router: InputRouter) -> void:
	frogs = frog_list
	router = input_router
	layer = 10
	for f in frogs:
		_icons.append(FrogArt.new(f.kind))
	_draw_node = Control.new()
	_draw_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_node.draw.connect(_draw_hud)
	add_child(_draw_node)
	set_process(true)
	set_process_unhandled_key_input(true)


func _process(delta: float) -> void:
	_t += delta
	if banner != "":
		_banner_t += delta
	_draw_node.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_F1:
		_help = not _help


func show_banner(text: String) -> void:
	banner = text
	_banner_t = 0.0
	_icon_happy = true


func _active_tug() -> TugContest:
	for f in frogs:
		if f.ability is TongueAbility and (f.ability as TongueAbility).tug != null:
			return (f.ability as TongueAbility).tug
	return null


func _draw_hud() -> void:
	var ci := _draw_node
	var vp := _draw_node.size
	_draw_cards(ci, vp)
	_draw_help_button(ci, vp)
	var tug := _active_tug()
	if tug and not tug.finished:
		_draw_tug(ci, tug, vp)
	if _t < 4.5 and banner == "":
		_draw_title(ci, vp)
	if _help:
		_draw_help(ci, vp)
	if banner != "":
		_draw_banner(ci, vp)


# ───────── 通用面板 ─────────

func _panel(ci: Control, rect: Rect2, fill := Palette.UI_PANEL, radius := 14.0, edge_w := 3.0) -> void:
	var shadow := DrawUtil.rrect_points(Rect2(rect.position + Vector2(0, 4), rect.size), radius, 6)
	DrawUtil.poly(ci, shadow, Color(0.15, 0.1, 0.2, 0.22))
	var pts := DrawUtil.rrect_points(rect, radius, 6)
	DrawUtil.outline_fill(ci, pts, edge_w)
	DrawUtil.fill(ci, pts, fill)


func _text(ci: Control, pos: Vector2, s: String, size: int, color := Palette.INK, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	ci.draw_string(Palette.font(), pos, s, align, width, size, color)


func _text_outlined(ci: Control, pos: Vector2, s: String, size: int, color: Color, outline: Color, ow: int, align := HORIZONTAL_ALIGNMENT_CENTER, width := -1.0) -> void:
	ci.draw_string_outline(Palette.font(), pos, s, align, width, size, ow, outline)
	ci.draw_string(Palette.font(), pos, s, align, width, size, color)


# ───────── 左下角：玩家卡 ─────────

func _draw_cards(ci: Control, vp: Vector2) -> void:
	var w := 228.0
	var h := 48.0
	var gap := 8.0
	var n := frogs.size()
	var y := vp.y - 16.0 - n * h - (n - 1) * gap
	for i in n:
		_draw_card(ci, Rect2(Vector2(16.0, y), Vector2(w, h)), i)
		y += h + gap


func _draw_card(ci: Control, rect: Rect2, idx: int) -> void:
	var f := frogs[idx]
	var on := f.input.connected
	var col: Color = Palette.FROG_BODY[f.kind]
	_panel(ci, rect, Palette.UI_PANEL if on else Color(0.95, 0.94, 0.92, 0.78), 14.0, 3.0)
	# 左侧色条
	var bar := Geometry2D.intersect_polygons(DrawUtil.rrect_points(rect, 14.0, 6),
		PackedVector2Array([rect.position, rect.position + Vector2(52, 0), rect.position + Vector2(52, rect.size.y), rect.position + Vector2(0, rect.size.y)]))
	for b: PackedVector2Array in bar:
		DrawUtil.fill_bands(ci, b, [[rect.position.y, Palette.FROG_TOP[f.kind]], [rect.end.y, col]], 0.0)
	ci.draw_line(rect.position + Vector2(52, 3), rect.position + Vector2(52, rect.size.y - 3), Palette.with_alpha(Palette.OUTLINE, 0.9), 2.0, true)
	# 头像
	_icons[idx].draw_icon(ci, rect.position + Vector2(26, 25), 40.0, _icon_happy)
	# 名字 + 设备
	var devs := router.device_labels(idx) if router else PackedStringArray()
	var dev := "·".join(devs) if devs.size() > 0 else "未连接"
	_text(ci, rect.position + Vector2(62, 21), Palette.FROG_NAMES[f.kind], 17, Palette.INK)
	var nw := Palette.font().get_string_size(Palette.FROG_NAMES[f.kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var tag := Rect2(rect.position + Vector2(68 + nw, 6), Vector2(Palette.font().get_string_size(dev, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12, 18))
	DrawUtil.poly(ci, DrawUtil.rrect_points(tag, 9.0, 4), Palette.with_alpha(col, 0.25) if on else Color(0.8, 0.8, 0.8, 0.4))
	_text(ci, tag.position + Vector2(6, 13.5), dev, 12, Palette.INK_SOFT)
	# 能力状态
	var st := f.ability.status_text() if f.ability else ""
	_text(ci, rect.position + Vector2(62, 40), st, 13, Palette.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 70)


# ───────── 右上：帮助 ─────────

func _draw_help_button(ci: Control, vp: Vector2) -> void:
	var s := "F1 操作说明"
	var w := Palette.font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 26
	var r := Rect2(Vector2(vp.x - w - 16, 14), Vector2(w, 32))
	_panel(ci, r, Palette.UI_PANEL, 16.0, 2.5)
	_text(ci, r.position + Vector2(13, 21.5), s, 15, Palette.INK)


func _draw_help(ci: Control, vp: Vector2) -> void:
	var r := Rect2(Vector2(vp.x * 0.5 - 330, vp.y * 0.5 - 200), Vector2(660, 380))
	ci.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.1, 0.07, 0.15, 0.35))
	_panel(ci, r, Palette.UI_PANEL, 22.0, 3.5)
	_text_outlined(ci, Vector2(r.position.x, r.position.y + 50), "操作说明", 30, Palette.INK, Color.WHITE, 0, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var rows := [
		["键盘1", "WASD 移动/瞄准   J 或 空格 跳   K 能力"],
		["键盘2", "方向键 移动/瞄准   小键盘1 或 . 跳   小键盘2 或 / 能力"],
		["手柄", "左摇杆 移动/瞄准   A 跳   X / B / RB 能力"],
		["切换", "数字键 1~4 / 7~0：让键盘1 / 键盘2 去控制第几只蛙"],
		["其他", "R 重开   F2 / F4 切 2 人 / 4 人难度   F1 关闭本说明"],
	]
	var y := r.position.y + 100.0
	for row: Array in rows:
		var tag := Rect2(Vector2(r.position.x + 36, y - 18), Vector2(70, 26))
		DrawUtil.poly(ci, DrawUtil.rrect_points(tag, 13.0, 4), Palette.with_alpha(Palette.UI_ACCENT, 0.6))
		_text(ci, Vector2(tag.position.x, y), row[0], 15, Palette.INK, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x)
		_text(ci, Vector2(r.position.x + 124, y), row[1], 16, Palette.INK)
		y += 44.0
	var x := r.position.x + 60.0
	for i in frogs.size():
		_icons[i].draw_icon(ci, Vector2(x + 20, r.end.y - 52), 36.0)
		_text(ci, Vector2(x + 44, r.end.y - 44), "%s：%s" % [Palette.FROG_NAMES[i], Palette.FROG_ABILITY[i]], 14, Palette.INK_SOFT)
		x += 140.0


# ───────── 开场标题 ─────────

func _draw_title(ci: Control, vp: Vector2) -> void:
	var a := clampf(minf(_t / 0.4, (4.5 - _t) / 0.8), 0.0, 1.0)
	var drop := (1.0 - clampf(_t / 0.45, 0.0, 1.0)) * -30.0
	var r := Rect2(Vector2(vp.x * 0.5 - 220, 46 + drop), Vector2(440, 92))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var fill := Palette.with_alpha(Palette.UI_PANEL, 0.96 * a)
	var pts := DrawUtil.rrect_points(r, 22.0, 6)
	DrawUtil.poly(ci, DrawUtil.rrect_points(Rect2(r.position + Vector2(0, 5), r.size), 22.0, 6), Color(0.15, 0.1, 0.2, 0.22 * a))
	DrawUtil.fill(ci, DrawUtil.grow(pts, 3.5), Palette.with_alpha(Palette.OUTLINE, a))
	DrawUtil.fill(ci, pts, fill)
	_text_outlined(ci, Vector2(r.position.x, r.position.y + 44), title, 32, Palette.with_alpha(Palette.LEAF_DARK, a), Palette.with_alpha(Color.WHITE, a), 0, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_text(ci, Vector2(r.position.x, r.position.y + 74), subtitle, 16, Palette.with_alpha(Palette.INK_SOFT, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


# ───────── 拔河 ─────────

func _draw_tug(ci: Control, tug: TugContest, vp: Vector2) -> void:
	var s := tug.hud_state()
	var bw := 520.0
	var cx := vp.x * 0.5
	var y := 92.0
	var r := Rect2(Vector2(cx - bw * 0.5 - 70, y - 54), Vector2(bw + 140, 108))
	_panel(ci, r, Palette.UI_PANEL, 22.0, 3.5)
	_text(ci, Vector2(r.position.x, y - 24), "拔河！踩着节拍按「跳」", 18, Palette.INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	# 绳子
	var x0 := cx - bw * 0.5
	var x1 := cx + bw * 0.5
	var rope_y := y + 10.0
	var off: float = float(s.offset)
	var knot := cx + bw * 0.5 * off
	ci.draw_line(Vector2(x0, rope_y), Vector2(x1, rope_y), Palette.OUTLINE, 12.0, true)
	ci.draw_line(Vector2(x0, rope_y), Vector2(knot, rope_y), s.pull_color, 7.0, true)
	ci.draw_line(Vector2(knot, rope_y), Vector2(x1, rope_y), s.targ_color, 7.0, true)
	for i in range(1, 12):
		var x := lerpf(x0, x1, float(i) / 12.0)
		ci.draw_line(Vector2(x - 3, rope_y - 3), Vector2(x + 3, rope_y + 3), Palette.with_alpha(Color.WHITE, 0.35), 1.5, true)
	ci.draw_line(Vector2(cx, rope_y - 14), Vector2(cx, rope_y + 14), Palette.with_alpha(Palette.OUTLINE, 0.5), 2.0, true)
	# 节拍圈：越接近拍点越收紧
	var beat_k := fposmod(_t, TugContest.BEAT) / TugContest.BEAT
	var ring_r := lerpf(26.0, 13.0, beat_k)
	ci.draw_arc(Vector2(knot, rope_y), ring_r, 0.0, TAU, 32, Palette.with_alpha(Palette.UI_ACCENT, 0.9), 3.0, true)
	DrawUtil.stroked_circle(ci, Vector2(knot, rope_y), 11.0, Palette.UI_ACCENT, Palette.OUTLINE, 2.5)
	# 两端头像
	var pa := frogs.find(tug.puller)
	var ta := frogs.find(tug.target)
	if pa >= 0:
		_icons[pa].draw_icon(ci, Vector2(x0 - 34, rope_y), 46.0)
	if ta >= 0:
		_icons[ta].draw_icon(ci, Vector2(x1 + 34, rope_y), 46.0)
	# 判定字
	if float(s.pull_flash) > 0.0:
		_judge(ci, Vector2(x0 + 70, y + 40), String(s.pull_judge), float(s.pull_flash))
	if float(s.targ_flash) > 0.0:
		_judge(ci, Vector2(x1 - 70, y + 40), String(s.targ_judge), float(s.targ_flash))
	_text(ci, Vector2(cx - 40, y + 44), "%.1f 秒" % maxf(0.0, float(s.time_left)), 14, Palette.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 80)


func _judge(ci: Control, pos: Vector2, tag: String, flash: float) -> void:
	var txt := {"perfect": "完美！", "good": "不错", "miss": "乱按"}.get(tag, "") as String
	var col := {"perfect": Color("ff9f1c"), "good": Color("4caf50"), "miss": Color("9e9e9e")}.get(tag, Palette.INK) as Color
	var sc := 1.0 + flash * 1.2
	ci.draw_set_transform(pos, 0.0, Vector2(sc, sc))
	_text_outlined(ci, Vector2(-60, 0), txt, 20, col, Color.WHITE, 6, HORIZONTAL_ALIGNMENT_CENTER, 120)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ───────── 过关横幅 ─────────

func _draw_banner(ci: Control, vp: Vector2) -> void:
	# 不用嵌套变换（头像内部会重置变换），改为从上方弹落：只做位移动画
	var k := clampf(_banner_t / 0.45, 0.0, 1.0)
	var ease := 1.0 - pow(1.0 - k, 3.0)
	var bounce := sin(clampf((_banner_t - 0.3) / 0.35, 0.0, 1.0) * PI) * 10.0
	ci.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.1, 0.07, 0.15, 0.3 * k))
	var c := Vector2(vp.x * 0.5, lerpf(-160.0, vp.y * 0.4, ease) + bounce)
	var r := Rect2(c + Vector2(-280, -86), Vector2(560, 180))
	_panel(ci, r, Palette.UI_PANEL, 28.0, 4.0)
	# 丝带
	var rib := PackedVector2Array([
		c + Vector2(-310, -112), c + Vector2(310, -112), c + Vector2(288, -82),
		c + Vector2(310, -52), c + Vector2(-310, -52), c + Vector2(-288, -82)])
	DrawUtil.outline_fill(ci, rib, 3.5)
	DrawUtil.fill_bands(ci, rib, [[c.y - 112.0, Color("ffd65a")], [c.y - 52.0, Color("f5a623")]])
	_text(ci, Vector2(c.x - 300, c.y - 70), banner, 34, Palette.OUTLINE, HORIZONTAL_ALIGNMENT_CENTER, 600)
	# 四只蛙一起开心蹦
	for i in frogs.size():
		var hop := absf(sin(_banner_t * 5.0 + i * 0.9)) * 10.0
		_icons[i].draw_icon(ci, c + Vector2(-150 + i * 100, 8 - hop), 64.0, true)
	_text(ci, Vector2(c.x - 280, c.y + 76), "按 R 再玩一次", 18, Palette.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 560)
