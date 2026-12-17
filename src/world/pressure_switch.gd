@tool
class_name PressureSwitch
extends Area2D
## 重量开关：有足够重量压在上面就触发。原点 = 贴地点（底部中心）。
##  required   需要的重量（1 只蛙 = 1）
##  latching   触发后是否保持（true=一次性机关，false=松开即复位）
##  accept_frog/accept_prop  青蛙 / 道具是否计入重量
## 像素风：深灰底座 + 和门同色的按钮；按下后按钮压扁；要几只就在底座上画几个小方点。

signal changed(pressed: bool)

@export var required := 1
@export var latching := false
@export var accept_frog := true
@export var accept_prop := true
@export var width := 72.0
@export var color := Palette.KEY_RED
@export var color_dark := Palette.KEY_RED_DARK

var pressed := false
var weight := 0
var _shape: CollisionShape2D
var _press := 0.0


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
	var before := _press
	_press = move_toward(_press, 1.0 if (pressed or w > 0) else 0.0, delta * 10.0)
	if changed_w or not is_equal_approx(before, _press):
		queue_redraw()


func _set_pressed(v: bool) -> void:
	pressed = v
	Sfx.play("good" if v else "beat", 1.1 if v else 0.8)
	changed.emit(v)
	queue_redraw()


func _draw() -> void:
	var w := width
	# 底座：3 像素高
	Px.rrect(self, Rect2(Vector2(-w * 0.5, -6), Vector2(w, 6)), Palette.SWITCH_BASE, 1)
	# 按钮：没按 4 像素高，按下 1 像素
	var bh := roundf(lerpf(4.0, 1.0, _press)) * Px.U
	var bw := w * 0.62
	Px.rrect(self, Rect2(Vector2(-bw * 0.5, -6 - bh), Vector2(bw, bh + Px.U)), color, 1 if bh > Px.U * 2.0 else 0)
	if bh > Px.U * 2.0:
		Px.rect(self, Rect2(Vector2(-bw * 0.5 + Px.U * 2.0, -6 - bh + Px.U), Vector2(Px.U * 2.0, Px.U)), Palette.with_alpha(Color.WHITE, 0.7))
	# 要几只：底座上的小方点（压上去的亮起来）
	if required > 1:
		var gap := Px.U * 3.0
		var x0 := -gap * (required - 1) * 0.5 - Px.U * 0.5
		for i in required:
			var on := i < weight or pressed
			Px.dot(self, Vector2(x0 + i * gap, -4), Palette.WHITE if on else Palette.SWITCH_BASE.darkened(0.35))
