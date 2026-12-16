@tool
class_name PressureSwitch
extends Area2D
## 重量开关：有足够重量压在上面就触发。原点 = 贴地点（底部中心）。
##  required   需要的重量（1 只蛙 = 1）
##  latching   触发后是否保持（true=一次性机关，false=松开即复位）
##  accept_frog/accept_prop  青蛙 / 道具是否计入重量
## 外观：石座 + 金色大按钮；按下后按钮压平变绿、冒星星；底座上的小圆点显示“要几只 / 现在几只”。

signal changed(pressed: bool)

@export var required := 1
@export var latching := false
@export var accept_frog := true
@export var accept_prop := true
@export var width := 86.0

var pressed := false
var weight := 0
var _shape: CollisionShape2D
var _press := 0.0
var _flash := 0.0


func _ready() -> void:
	collision_layer = Layers.TRIGGERS
	collision_mask = Layers.FROGS | Layers.PROPS
	monitoring = true
	if _shape == null:
		_shape = CollisionShape2D.new()
		add_child(_shape)
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, 20)
	_shape.shape = rect
	_shape.position = Vector2(0, -10)
	set_physics_process(not Engine.is_editor_hint())


func _physics_process(delta: float) -> void:
	var w := 0
	for b in get_overlapping_bodies():
		if b is Frog:
			if accept_frog and (b as Frog).active:
				w += 1
		elif (b as Node).is_in_group("props"):
			if accept_prop:
				w += 1
	var changed_w := w != weight
	weight = w
	var now := w >= required
	if now and not pressed:
		_set_pressed(true)
	elif not now and pressed and not latching:
		_set_pressed(false)
	var target := 1.0 if (pressed or w > 0) else 0.0
	var before := _press
	_press = move_toward(_press, target, delta * 8.0)
	_flash = maxf(0.0, _flash - delta)
	if changed_w or not is_equal_approx(before, _press) or _flash > 0.0:
		queue_redraw()


func _set_pressed(v: bool) -> void:
	pressed = v
	if v:
		_flash = 0.6
	Sfx.play("good" if v else "beat", 1.1 if v else 0.8)
	changed.emit(v)
	queue_redraw()


func _draw() -> void:
	var w := width
	# 石座
	var base := DrawUtil.rrect_points(Rect2(Vector2(-w * 0.5, -12), Vector2(w, 14)), 6.0, 4)
	DrawUtil.outline_fill(self, base)
	DrawUtil.fill_bands(self, base, [[-12.0, Palette.STONE_LIGHT], [2.0, Palette.STONE_DARK]])
	# 按钮（金色圆顶）：按下时压低压平
	var bh := lerpf(13.0, 4.0, _press)
	var bw := w * 0.36
	var cy := -12.0
	var dome := PackedVector2Array()
	for i in range(25):
		var t := PI + PI * float(i) / 24.0
		dome.append(Vector2(cos(t) * bw, cy + sin(t) * bh))
	var col_a := Palette.GOLD.lerp(Palette.SWITCH_ON, 1.0 if pressed else 0.0)
	var col_b := Palette.GOLD_DARK.lerp(Palette.SWITCH_ON.darkened(0.25), 1.0 if pressed else 0.0)
	DrawUtil.outline_fill(self, dome)
	DrawUtil.fill_bands(self, dome, [[cy - bh, col_a.lightened(0.2)], [cy, col_b]])
	draw_line(Vector2(-bw * 0.45, cy - bh * 0.62), Vector2(-bw * 0.05, cy - bh * 0.86), Palette.with_alpha(Color.WHITE, 0.6), 2.0, true)
	# 需要几只：底座上的小圆点（亮 = 已压上）
	if required > 1:
		var gap := 11.0
		var x0 := -gap * (required - 1) * 0.5
		for i in required:
			var on := i < weight or pressed
			DrawUtil.stroked_circle(self, Vector2(x0 + i * gap, -4.5), 3.2, Palette.SWITCH_ON if on else Palette.STONE_DARK.darkened(0.2), Palette.OUTLINE, 1.4)
	# 触发闪光
	if _flash > 0.0:
		var k := 1.0 - _flash / 0.6
		for i in 5:
			var a := -PI * (0.15 + 0.7 * float(i) / 4.0)
			var p := Vector2(cos(a), sin(a)) * (16.0 + 22.0 * k) + Vector2(0, cy - bh)
			DrawUtil.sparkle(self, p, 5.0 * (1.0 - k) + 1.0, Palette.with_alpha(Color("fff6c4"), 1.0 - k))
