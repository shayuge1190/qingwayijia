class_name CoopCamera
extends Camera2D
## 合作镜头：框住全体活跃青蛙，自动缩放。
## 构图：青蛙放在画面偏下（约 62% 高度），上方留天空和平台空间；
## 画面底边最多看到地面以下 level_bounds.end.y 处，不会露出大片泥土或背景。

const MARGIN := Vector2(300, 190)
const MIN_ZOOM := 0.6
const MAX_ZOOM := 1.3
const FOLLOW_SPEED := 5.0
const ZOOM_SPEED := 3.0
const FROG_SCREEN_Y := 0.62

var manager: FrogManager
var level_bounds := Rect2(0, 0, 4000, 1200)
var _snapped := false


func setup(mgr: FrogManager, bounds: Rect2) -> void:
	manager = mgr
	level_bounds = bounds
	position_smoothing_enabled = false
	make_current()


func _process(delta: float) -> void:
	if manager == null:
		return
	var b := manager.active_bounds()
	var vp := get_viewport_rect().size
	var span := b.size + MARGIN * 2.0
	var want_zoom: float = clampf(minf(vp.x / span.x, vp.y / span.y), MIN_ZOOM, MAX_ZOOM)
	var zt := 1.0 if not _snapped else 1.0 - exp(-ZOOM_SPEED * delta)
	zoom = zoom.lerp(Vector2(want_zoom, want_zoom), zt)

	var half := vp * 0.5 / zoom
	var center := b.get_center()
	center.y += vp.y * (0.5 - FROG_SCREEN_Y) / zoom.y
	center.x = clampf(center.x, level_bounds.position.x + half.x, level_bounds.end.x - half.x)
	center.y = clampf(center.y, level_bounds.position.y + half.y, level_bounds.end.y - half.y)
	var ft := 1.0 if not _snapped else 1.0 - exp(-FOLLOW_SPEED * delta)
	global_position = global_position.lerp(center, ft)
	_snapped = true


## 立刻对准（重生、截图机位切换时用）
func snap() -> void:
	_snapped = false
