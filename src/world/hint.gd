@tool
class_name Hint
extends Node2D
## 关卡里的提示（像素字，不用木牌）：可选这一段主角的小青蛙像 + 一两行短字。
## 原点 = 文字块的中心底边。颜色用地形的深色，和地形是一套，不抢画面。

@export var text := "": set = _set_text
@export var sub := ""
@export var frog_kind := -1

var _sprite: FrogSprite


func _set_text(v: String) -> void:
	text = v
	queue_redraw()


func _ready() -> void:
	z_index = -1
	if frog_kind >= 0:
		_sprite = FrogSprite.new(frog_kind)
	queue_redraw()


func _draw() -> void:
	var line_h := 32.0
	var lines := 1 if sub == "" else 2
	var tw := maxf(Px.text_width(text), Px.text_width(sub) if sub != "" else 0.0)
	var icon_w := 0.0
	if _sprite:
		icon_w = 56.0
	var total := icon_w + tw
	var x0 := -total * 0.5
	var y_top := -line_h * lines
	if _sprite:
		var tex := _sprite.texture(Vector2.ONE, 0.0, 0.0, Vector2i(1, 0), false, false, 1)
		var r := FrogSprite.local_rect()
		# 让小青蛙的脚踩在文字块底边
		draw_texture_rect(tex, Rect2(Vector2(x0 - 34.0, -Frog.RADIUS_Y) + r.position + Vector2(r.size.x * 0.5, 0), r.size), false)
	var tx := x0 + icon_w
	Px.text(self, Vector2(tx, y_top + 24.0), text, Palette.TERRAIN_DARK)
	if sub != "":
		Px.text(self, Vector2(tx, y_top + 24.0 + line_h), sub, Palette.with_alpha(Palette.TERRAIN_DARK, 0.7))
