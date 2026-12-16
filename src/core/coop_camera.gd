class_name CoopCamera
extends Camera2D
## 跟随全体活跃青蛙的质心，并自动缩放把大家都框进画面；限制在关卡范围内。

const MARGIN := Vector2(320, 240)
const MIN_ZOOM := 0.55
const MAX_ZOOM := 1.35
const FOLLOW_SPEED := 6.0
const ZOOM_SPEED := 4.0

var manager: FrogManager
var level_bounds := Rect2(0, 0, 4000, 1200)


func setup(mgr: FrogManager, bounds: Rect2) -> void:
	manager = mgr
	level_bounds = bounds
	position_smoothing_enabled = false
	make_current()


func _process(delta: float) -> void:
	if manager == null:
		return
	var b := manager.active_bounds()
	var center := b.get_center()
	var span := b.size + MARGIN * 2.0
	var vp := get_viewport_rect().size
	var want_zoom: float = clampf(minf(vp.x / span.x, vp.y / span.y), MIN_ZOOM, MAX_ZOOM)

	zoom = zoom.lerp(Vector2(want_zoom, want_zoom), 1.0 - exp(-ZOOM_SPEED * delta))
	var half := vp * 0.5 / zoom
	center.x = clampf(center.x, level_bounds.position.x + half.x, level_bounds.end.x - half.x)
	center.y = clampf(center.y, level_bounds.position.y + half.y, level_bounds.end.y - half.y)
	global_position = global_position.lerp(center, 1.0 - exp(-FOLLOW_SPEED * delta))
