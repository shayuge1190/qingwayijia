class_name Hud
extends CanvasLayer
## 像素风 HUD（画在 640x360 基准画面上，1 单位 = 1 像素，字号只用 12 / 24）。
## 原则：画面留给游戏，界面小而清楚。
##  - 左下：四只蛙竖排的小头像 + 名字 + 现在的能力状态
##  - 右上：「F1 操作说明」；按 F1 弹出操作卡
##  - 开场：关卡标题，几秒后收起
##  - 拔河：顶部的节拍条（两端头像、绳结随比分移动、节拍框收紧到拍点）
##  - 过关：横幅 + 四只开心的蛙

const FS := 12

var frogs: Array[Frog] = []
var router: InputRouter
var title := "森林 · 原型试炼"
var subtitle := "四只蛙一起，把蛋找回来"
var has_next := true
var banner := ""
var _draw_node: Control
var _banner_t := 0.0
var _t := 0.0
var _help := false
var _arts: Array[FrogArt] = []


func setup(frog_list: Array[Frog], input_router: InputRouter) -> void:
	frogs = frog_list
	router = input_router
	layer = 10
	for f in frogs:
		_arts.append(FrogArt.new(f.kind))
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


func _active_tug() -> TugContest:
	for f in frogs:
		if f.ability is TongueAbility and (f.ability as TongueAbility).tug != null:
			return (f.ability as TongueAbility).tug
	return null


func _draw_hud() -> void:
	var ci := _draw_node
	var vp := _draw_node.size
	_draw_players(ci, vp)
	_draw_help_button(ci, vp)
	var tug := _active_tug()
	if tug and tug.phase == TugContest.Phase.PLAY:
		_draw_tug(ci, tug, vp)
	elif _t < 4.0 and banner == "":
		_draw_title(ci, vp)
	if _help:
		_draw_help(ci, vp)
	if banner != "":
		_draw_banner(ci, vp)


# ───────── 像素小工具（屏幕坐标，1 单位 = 1 像素） ─────────

func _rr(ci: Control, r: Rect2, c: Color, corner := 1) -> void:
	var s := Rect2(r.position.round(), r.size.round())
	if corner <= 0:
		ci.draw_rect(s, c)
		return
	ci.draw_rect(Rect2(s.position.x + corner, s.position.y, s.size.x - corner * 2, s.size.y), c)
	ci.draw_rect(Rect2(s.position.x, s.position.y + corner, s.size.x, s.size.y - corner * 2), c)
	if corner >= 2:
		ci.draw_rect(Rect2(s.position.x + 1, s.position.y + 1, s.size.x - 2, s.size.y - 2), c)


## 面板：1 像素描边 + 白底 + 下方 2 像素阴影
func _panel(ci: Control, r: Rect2, fill := Palette.UI_PANEL) -> void:
	_rr(ci, Rect2(r.position + Vector2(0, 2), r.size), Color(0.15, 0.1, 0.2, 0.18), 2)
	_rr(ci, r, Palette.UI_LINE, 2)
	_rr(ci, r.grow(-1), fill, 1)


func _text(ci: Control, pos: Vector2, s: String, color := Palette.INK, size := FS,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	ci.draw_string(Palette.font(), pos.round(), s, align, width, size, color)


func _tw(s: String, size := FS) -> float:
	return Palette.font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## 青蛙小像：矢量 FrogArt 整只画进 28x20 的格子（scale 倍），脚踩格子底边
func _head(ci: Control, idx: int, pos: Vector2, scale := 1, happy := false) -> void:
	var p := FrogArt.Pose.new()
	p.shadow = false
	p.happy = 1.0 if happy else 0.0
	p.look = Vector2(0.35, 0.15)
	_arts[idx].draw(ci, pos + Vector2(14, 20) * scale, 0.22 * scale, p, FrogArt.screen_scale_of(ci))


# ───────── 左下：玩家列表 ─────────

func _draw_players(ci: Control, vp: Vector2) -> void:
	var n := frogs.size()
	var row_h := 20.0
	var w := 0.0
	var lines: Array[String] = []
	for i in n:
		var f := frogs[i]
		# 平时只写能力名，正在用能力时才写状态（蓄力 62% / 拔河！…），整块面板保持窄小
		var st: String = Palette.FROG_ABILITY[f.kind]
		if f.ability and f.ability.is_busy():
			st = f.ability.status_text()
		lines.append(st)
		w = maxf(w, 34.0 + _tw(Palette.FROG_NAMES[f.kind]) + 6.0 + _tw(st))
	var r := Rect2(Vector2(6, vp.y - 8 - n * row_h - 6), Vector2(w + 10, n * row_h + 6))
	_panel(ci, r)
	for i in n:
		var f := frogs[i]
		var y := r.position.y + 3 + i * row_h
		var a := 1.0 if f.input.connected else 0.55
		_head(ci, i, Vector2(r.position.x + 3, y))
		var name: String = Palette.FROG_NAMES[f.kind]
		_text(ci, Vector2(r.position.x + 36, y + 14), name, Palette.with_alpha(Palette.FROG_LINE[f.kind], a))
		_text(ci, Vector2(r.position.x + 36 + _tw(name) + 6, y + 14), lines[i], Palette.with_alpha(Palette.INK, 0.85 * a))


# ───────── 右上：帮助 ─────────

func _draw_help_button(ci: Control, vp: Vector2) -> void:
	var s := "F1 操作说明"
	var w := _tw(s) + 12
	var r := Rect2(Vector2(vp.x - w - 6, 6), Vector2(w, 18))
	_panel(ci, r)
	_text(ci, r.position + Vector2(6, 13), s, Palette.INK)


func _draw_help(ci: Control, vp: Vector2) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.1, 0.07, 0.15, 0.35))
	var r := Rect2(Vector2(vp.x * 0.5 - 200, vp.y * 0.5 - 118), Vector2(400, 236))
	_panel(ci, r)
	_text(ci, Vector2(r.position.x, r.position.y + 30), "操作说明", Palette.INK, 24, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var rows := [
		["键盘1", "WASD 移动/瞄准  J 或 空格 跳  K 能力"],
		["键盘2", "方向键 移动/瞄准  小键盘1 或 . 跳  小键盘2 或 / 能力"],
		["手柄", "左摇杆 移动/瞄准  A 跳  X / B / RB 能力"],
		["换蛙", "Q / 小键盘3 / 手柄Y：换到没人控制的蛙；1~4、7~0 直接选"],
		["其他", "R 重开  Esc 选关  F2/F3/F4 切 2/3/4 人难度  F1 关闭"],
	]
	var y := r.position.y + 52.0
	for row: Array in rows:
		var tag := Rect2(Vector2(r.position.x + 14, y - 11), Vector2(40, 15))
		_rr(ci, tag, Palette.with_alpha(Palette.UI_ACCENT, 0.7), 1)
		_text(ci, Vector2(tag.position.x, y), row[0], Palette.INK, FS, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x)
		_text(ci, Vector2(r.position.x + 62, y), row[1], Palette.INK)
		y += 24.0
	var x := r.position.x + 14.0
	for i in frogs.size():
		_head(ci, i, Vector2(x, r.end.y - 30))
		_text(ci, Vector2(x + 30, r.end.y - 17), Palette.FROG_ABILITY[frogs[i].kind], Palette.FROG_LINE[frogs[i].kind])
		x += 94.0


# ───────── 开场标题 ─────────

func _draw_title(ci: Control, vp: Vector2) -> void:
	var drop := int(clampf((0.3 - _t) / 0.3, 0.0, 1.0) * -40.0)
	if _t > 3.5:
		drop = int(-(_t - 3.5) / 0.5 * 60.0)
	var w := maxf(_tw(title, 24), _tw(subtitle)) + 40
	var r := Rect2(Vector2(vp.x * 0.5 - w * 0.5, 22 + drop), Vector2(w, 52))
	_panel(ci, r)
	_text(ci, Vector2(r.position.x, r.position.y + 26), title, Palette.TERRAIN_DARK, 24, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_text(ci, Vector2(r.position.x, r.position.y + 44), subtitle, Palette.INK_SOFT, FS, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


# ───────── 拔河 ─────────

func _draw_tug(ci: Control, tug: TugContest, vp: Vector2) -> void:
	var s := tug.hud_state()
	var bw := 220.0
	var cx := roundf(vp.x * 0.5)
	var r := Rect2(Vector2(cx - bw * 0.5 - 44, 10), Vector2(bw + 88, 62))
	_panel(ci, r)
	_text(ci, Vector2(r.position.x, r.position.y + 16), "拔河！踩着节拍按「跳」", Palette.INK, FS, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var y := r.position.y + 32.0
	var x0 := cx - bw * 0.5
	var x1 := cx + bw * 0.5
	var off: float = float(s.offset)
	var knot := roundf(cx + bw * 0.5 * off)
	var pk: int = s.pull_kind
	var tk: int = s.targ_kind
	# 绳子：左半边是吐舌头那只的颜色，右半边是被粘住那只的颜色
	ci.draw_rect(Rect2(x0, y - 2, bw, 5), Palette.UI_LINE)
	ci.draw_rect(Rect2(x0 + 1, y - 1, knot - x0 - 1, 3), Palette.FROG_BODY[pk])
	ci.draw_rect(Rect2(knot, y - 1, x1 - knot - 1, 3), Palette.FROG_BODY[tk])
	ci.draw_rect(Rect2(cx, y - 5, 1, 11), Palette.with_alpha(Palette.UI_LINE, 0.5))
	# 节拍框：越接近拍点越收紧，到拍点时最小
	var bk: float = float(s.beat_k)
	var near := minf(bk, 1.0 - bk)
	var half := roundf(4.0 + near * 18.0)
	ci.draw_rect(Rect2(knot - half, y - half, half * 2 + 1, half * 2 + 1), Palette.UI_ACCENT, false, 1.0)
	_rr(ci, Rect2(knot - 3, y - 3, 7, 7), Palette.UI_ACCENT, 1)
	# 两端头像
	var pi := _kind_index(pk)
	var ti := _kind_index(tk)
	if pi >= 0:
		_head(ci, pi, Vector2(x0 - 36, y - 9))
	if ti >= 0:
		_head(ci, ti, Vector2(x1 + 8, y - 9))
	if float(s.pull_flash) > 0.0:
		_judge(ci, Vector2(x0 + 30, y + 20), String(s.pull_judge))
	if float(s.targ_flash) > 0.0:
		_judge(ci, Vector2(x1 - 30, y + 20), String(s.targ_judge))
	_text(ci, Vector2(cx - 30, y + 20), "%.1f 秒" % maxf(0.0, float(s.time_left)), Palette.INK_SOFT, FS, HORIZONTAL_ALIGNMENT_CENTER, 60)


func _kind_index(k: int) -> int:
	for i in frogs.size():
		if frogs[i].kind == k:
			return i
	return -1


func _judge(ci: Control, pos: Vector2, tag: String) -> void:
	var txt := {"perfect": "完美！", "good": "不错", "miss": "乱按"}.get(tag, "") as String
	var col := {"perfect": Color("ff9a1f"), "good": Color("4caf50"), "miss": Color("9e9aa6")}.get(tag, Palette.INK) as Color
	_text(ci, pos - Vector2(30, 0), txt, col, FS, HORIZONTAL_ALIGNMENT_CENTER, 60)


# ───────── 过关横幅 ─────────

func _draw_banner(ci: Control, vp: Vector2) -> void:
	var k := clampf(_banner_t / 0.4, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	ci.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.1, 0.07, 0.15, 0.25 * k))
	var c := Vector2(roundf(vp.x * 0.5), roundf(lerpf(-80.0, vp.y * 0.42, e)))
	var r := Rect2(c + Vector2(-130, -54), Vector2(260, 108))
	_panel(ci, r)
	var rib := Rect2(c + Vector2(-146, -66), Vector2(292, 30))
	_rr(ci, rib, Palette.UI_LINE, 2)
	_rr(ci, rib.grow(-1), Palette.UI_ACCENT, 1)
	_text(ci, Vector2(rib.position.x, rib.position.y + 23), banner, Palette.UI_LINE, 24, HORIZONTAL_ALIGNMENT_CENTER, rib.size.x)
	for i in frogs.size():
		var hop := 2.0 if int(_banner_t * 6.0 + i) % 2 == 0 else 0.0
		_head(ci, i, c + Vector2(-122 + i * 62, -22 - hop), 2, true)
	var tip := "回车 / A 下一关    R 再玩一次    Esc 选关" if has_next else "R 再玩一次    Esc 回选关"
	_text(ci, Vector2(r.position.x, r.end.y - 10), tip, Palette.INK_SOFT, FS, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
