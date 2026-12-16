class_name Hud
extends CanvasLayer
## 代码绘制的 HUD：四只蛙的状态卡、拔河节奏条、过关横幅、重开提示。

var frogs: Array[Frog] = []
var router: InputRouter
var _draw_node: Control
var banner := ""
var hint := "集齐蛙蛋！碰到终点的蛋即过关 · R 重开 · 数字键切换键盘控制的蛙"
var _t := 0.0


func setup(frog_list: Array[Frog], input_router: InputRouter) -> void:
	frogs = frog_list
	router = input_router
	layer = 10
	_draw_node = Control.new()
	_draw_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_node.draw.connect(_draw_hud)
	add_child(_draw_node)
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	_draw_node.queue_redraw()


func show_banner(text: String) -> void:
	banner = text


func _active_tug() -> TugContest:
	for f in frogs:
		if f.ability is TongueAbility and (f.ability as TongueAbility).tug != null:
			return (f.ability as TongueAbility).tug
	return null


func _draw_hud() -> void:
	var ci := _draw_node
	var vp := _draw_node.size
	# 顶部提示条
	DrawUtil.rounded_rect(ci, Rect2(vp.x * 0.5 - 360, 10, 720, 34), Color(1, 1, 1, 0.82), 10)
	DrawUtil.label(ci, Vector2(vp.x * 0.5, 20), hint, 16, Palette.INK, Color(1, 1, 1, 0.0), 0)

	# 左下角竖排小头像
	var card_w := 250.0
	var row_h := 44.0
	var n := frogs.size()
	var top := vp.y - 14.0 - n * row_h
	for i in n:
		_draw_card(ci, Vector2(14.0, top + i * row_h), card_w, i)

	# 拔河条
	var tug := _active_tug()
	if tug and not tug.finished:
		_draw_tug(ci, tug, vp)

	# 过关横幅
	if banner != "":
		var pulse := 1.0 + 0.04 * sin(_t * 4.0)
		DrawUtil.rounded_rect(ci, Rect2(vp.x * 0.5 - 300, vp.y * 0.32, 600, 120), Color(1, 1, 1, 0.92), 18)
		DrawUtil.label(ci, Vector2(vp.x * 0.5, vp.y * 0.32 + 48), banner, int(40 * pulse), Palette.FOREST_GRASS)
		DrawUtil.label(ci, Vector2(vp.x * 0.5, vp.y * 0.32 + 92), "按 R 重新开始", 20, Palette.INK, Color(1, 1, 1, 0.0), 0)


func _draw_card(ci: Control, pos: Vector2, w: float, idx: int) -> void:
	var f := frogs[idx]
	var connected := f.input.connected
	var bg := Color(1, 1, 1, 0.82 if connected else 0.45)
	DrawUtil.rounded_rect(ci, Rect2(pos, Vector2(w, 38)), bg, 10, Palette.FROG_BODY[idx], 3)
	# 小青蛙头像
	var hc := pos + Vector2(21, 19)
	DrawUtil.stroked_circle(ci, hc, 14, Palette.FROG_BODY[idx])
	DrawUtil.stroked_circle(ci, hc + Vector2(-5, -5), 5, Palette.WHITE, Palette.OUTLINE, 1.5)
	DrawUtil.stroked_circle(ci, hc + Vector2(6, -5), 5, Palette.WHITE, Palette.OUTLINE, 1.5)
	ci.draw_circle(hc + Vector2(-5, -5), 2.2, Palette.INK, true, -1.0, true)
	ci.draw_circle(hc + Vector2(6, -5), 2.2, Palette.INK, true, -1.0, true)
	# 名字 + 设备 / 能力状态（两行）
	var tx := pos.x + 40.0
	var tw := w - 46.0
	var devs := router.device_labels(idx) if router else PackedStringArray()
	var dev_txt := "、".join(devs) if devs.size() > 0 else "无设备"
	DrawUtil.label(ci, Vector2(tx + tw * 0.5, pos.y + 11), "%s · %s" % [Palette.FROG_NAMES[idx], dev_txt], 13, Palette.INK, Color(1, 1, 1, 0.0), 0, tw)
	var st := f.ability.status_text() if f.ability else ""
	DrawUtil.label(ci, Vector2(tx + tw * 0.5, pos.y + 27), st, 10, Palette.INK, Color(1, 1, 1, 0.0), 0, tw)


func _draw_tug(ci: Control, tug: TugContest, vp: Vector2) -> void:
	var s := tug.hud_state()
	var bw := 560.0
	var bx := vp.x * 0.5 - bw * 0.5
	var by := vp.y * 0.22
	DrawUtil.rounded_rect(ci, Rect2(bx - 16, by - 44, bw + 32, 96), Color(1, 1, 1, 0.9), 14)
	DrawUtil.label(ci, Vector2(vp.x * 0.5, by - 26), "拔河！跟着节拍按 跳", 18, Palette.INK, Color(1, 1, 1, 0.0), 0)
	# 条
	DrawUtil.rounded_rect(ci, Rect2(bx, by, bw, 24), Color(0.9, 0.9, 0.95, 1), 12)
	# 绳结位置
	var knot: float = bx + bw * (0.5 + 0.5 * float(s.offset))
	DrawUtil.rounded_rect(ci, Rect2(bx, by, knot - bx, 24), s.pull_color, 12)
	DrawUtil.rounded_rect(ci, Rect2(knot, by, bx + bw - knot, 24), s.targ_color, 12)
	ci.draw_circle(Vector2(knot, by + 12), 14, Palette.WHITE, true, -1.0, true)
	ci.draw_arc(Vector2(knot, by + 12), 14, 0, TAU, 20, Palette.OUTLINE, 3.0, true)
	# 两边判定闪字
	if s.pull_flash > 0.0:
		DrawUtil.label(ci, Vector2(bx + 50, by + 40), _judge_cn(s.pull_judge), 18, s.pull_color, Color(1, 1, 1, 0.0), 0)
	if s.targ_flash > 0.0:
		DrawUtil.label(ci, Vector2(bx + bw - 50, by + 40), _judge_cn(s.targ_judge), 18, s.targ_color, Color(1, 1, 1, 0.0), 0)
	# 倒计时
	DrawUtil.label(ci, Vector2(vp.x * 0.5, by + 40), "%.1f" % maxf(0.0, s.time_left), 16, Palette.INK, Color(1, 1, 1, 0.0), 0)


func _judge_cn(tag: String) -> String:
	match tag:
		"perfect": return "完美!"
		"good": return "不错"
		"miss": return "乱按"
		_: return ""
