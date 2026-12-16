@tool
class_name SignPost
extends Node2D
## 木牌提示（代码绘制）。原点 = 立柱贴地点。
## 牌子架高到青蛙头顶以上，青蛙从下面走过不会挡住字；字少、短，只点出这一段考谁。
## frog_kind >= 0 时牌子左侧画那只蛙的小头像，表示“这段的主角”。

@export var text := "": set = _set_text
@export_multiline var sub := ""
@export var frog_kind := -1
@export var post_h := 70.0

var _icon: FrogArt


func _set_text(v: String) -> void:
	text = v
	queue_redraw()


func _ready() -> void:
	z_index = -1
	if frog_kind >= 0:
		_icon = FrogArt.new(frog_kind)
	queue_redraw()


func _draw() -> void:
	var font := Palette.font()
	var fs := 20
	var ss := 14
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if sub != "":
		tw = maxf(tw, font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x)
	var icon_w := 40.0 if frog_kind >= 0 else 0.0
	var w := tw + 34.0 + icon_w
	var h := 40.0 + (20.0 if sub != "" else 0.0)
	var board := Rect2(Vector2(-w * 0.5, -post_h - h), Vector2(w, h))
	# 立柱（两根）
	for sx: float in [-1.0, 1.0]:
		var px := sx * (w * 0.5 - 16.0)
		var post := DrawUtil.rrect_points(Rect2(Vector2(px - 4.5, -post_h - 6), Vector2(9, post_h + 8)), 3.0, 3)
		DrawUtil.outline_fill(self, post, 2.5)
		DrawUtil.fill_bands(self, post, [[-post_h, Palette.SIGN], [0.0, Palette.SIGN_DARK]])
	# 牌子：两块横木板拼成
	var pts := DrawUtil.rrect_points(board, 8.0, 5)
	DrawUtil.outline_fill(self, pts, 3.0)
	DrawUtil.fill_bands(self, pts, [[board.position.y, Palette.SIGN.lightened(0.12)], [board.end.y, Palette.SIGN.darkened(0.08)]])
	var seam_y := board.position.y + h * 0.5
	draw_line(Vector2(board.position.x + 4, seam_y), Vector2(board.end.x - 4, seam_y), Palette.with_alpha(Palette.SIGN_DARK, 0.55), 1.6, true)
	draw_line(Vector2(board.position.x + 8, board.position.y + 3.5), Vector2(board.end.x - 8, board.position.y + 3.5), Palette.with_alpha(Color.WHITE, 0.4), 1.8, true)
	for c in [board.position + Vector2(8, 8), Vector2(board.end.x - 8, board.position.y + 8)]:
		draw_circle(c, 2.0, Palette.with_alpha(Palette.OUTLINE, 0.7), true, -1.0, true)
	# 头像
	var tx := board.position.x + 17.0 + icon_w
	if _icon:
		_icon.draw_icon(self, Vector2(board.position.x + 16.0 + icon_w * 0.5, board.get_center().y + 2.0), 36.0)
	# 字
	var ink := Palette.OUTLINE
	if sub == "":
		draw_string(font, Vector2(tx, board.get_center().y + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	else:
		draw_string(font, Vector2(tx, board.position.y + 25.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		draw_string(font, Vector2(tx, board.position.y + 47.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Palette.with_alpha(ink, 0.75))
