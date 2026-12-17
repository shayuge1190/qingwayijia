class_name CoopCamera
extends Camera2D
## 合作镜头（像素版）：固定 0.5 倍 —— 1 个屏幕像素正好 = 2 个世界单位，像素图不会糊、不会抖。
## 跟着整队走，青蛙放在画面偏下；不缩放。整队散得太开时，由 FrogManager 像屏幕边一样挡住。

const ZOOM := 0.5
const FOLLOW_SPEED := 6.0
const FROG_SCREEN_Y := 0.68

var manager: FrogManager
var level_bounds := Rect2(0, 0, 4000, 1200)
var _pos := Vector2.ZERO
var _snapped := false


func setup(mgr: FrogManager, bounds: Rect2) -> void:
	manager = mgr
	level_bounds = bounds
	position_smoothing_enabled = false
	zoom = Vector2(ZOOM, ZOOM)
	make_current()


func _process(delta: float) -> void:
	if manager == null:
		return
	zoom = Vector2(ZOOM, ZOOM)
	var vp := get_viewport_rect().size
	var half := vp * 0.5 / zoom
	var center := manager.active_bounds().get_center()
	center.y += vp.y * (0.5 - FROG_SCREEN_Y) / zoom.y
	center.x = clampf(center.x, level_bounds.position.x + half.x, level_bounds.end.x - half.x)
	center.y = clampf(center.y, level_bounds.position.y + half.y, level_bounds.end.y - half.y)
	if _snapped:
		_pos = _pos.lerp(center, 1.0 - exp(-FOLLOW_SPEED * delta))
	else:
		_pos = center
		_snapped = true
	# 对齐到 2 个世界单位（= 1 个屏幕像素），整屏像素不会半格抖动
	global_position = (_pos / 2.0).round() * 2.0


## 立刻对准（截图机位切换时用）
func snap() -> void:
	_snapped = false


## 当前画面看得到的世界范围
func visible_rect() -> Rect2:
	var size := get_viewport_rect().size / zoom
	return Rect2(global_position - size * 0.5, size)
