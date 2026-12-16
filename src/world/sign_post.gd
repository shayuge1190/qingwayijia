@tool
class_name SignPost
extends Node2D
## 场景里的木牌提示文字（代码绘制）。原型期用来教学 / 标注每段考哪只蛙。

@export var text := "": set = _set_text
@export var width := 230.0
@export_multiline var sub := ""

func _set_text(v: String) -> void:
	text = v
	queue_redraw()


func _draw() -> void:
	var lines := text.split("\n")
	var h := 26.0 + lines.size() * 24.0 + (20.0 if sub != "" else 0.0)
	var rect := Rect2(-width * 0.5, -h, width, h)
	DrawUtil.rounded_rect(self, rect, Palette.SIGN_BG, 10)
	# 柱子
	draw_line(Vector2(0, 0), Vector2(0, 34), Palette.FOREST_WOOD, 10.0, true)
	draw_line(Vector2(0, 0), Vector2(0, 34), Palette.OUTLINE, 14.0, true)
	draw_line(Vector2(0, 0), Vector2(0, 34), Palette.FOREST_WOOD, 8.0, true)
	var y := rect.position.y + 24.0
	for i in lines.size():
		DrawUtil.label(self, Vector2(0, y - 12), lines[i], 19, Palette.INK, Color(1, 1, 1, 0.0), 0)
		y += 24.0
	if sub != "":
		DrawUtil.label(self, Vector2(0, y - 10), sub, 14, Palette.darker(Palette.INK, -0.1), Color(1, 1, 1, 0.0), 0)
