class_name ScenicBackground
extends CanvasLayer
## 背景：一种很浅的纯色，什么都不画（参考 PICO PARK 的大面积留白，让角色和地形最显眼）。
## 每个世界换一种底色；以后要加远景，也只用比底色深一点点的大色块。

var horizon_world := 560.0
var level_right := 5000.0
var color := Palette.BG

var _rect: ColorRect


func _ready() -> void:
	layer = -10
	_rect = ColorRect.new()
	_rect.color = color
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
