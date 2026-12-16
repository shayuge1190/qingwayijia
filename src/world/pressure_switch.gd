@tool
class_name PressureSwitch
extends Area2D
## 重量开关：有足够重量压在上面就触发。
##  required   需要的重量（1 只蛙 = 1）
##  latching   触发后是否保持（true=一次性机关，false=松开即复位）
##  accept_frog/accept_prop  青蛙 / 道具是否计入重量

signal changed(pressed: bool)

@export var required := 1
@export var latching := false
@export var accept_frog := true
@export var accept_prop := true
@export var width := 86.0
@export var tint := Palette.SWITCH_OFF

var pressed := false
var weight := 0
var _shape: CollisionShape2D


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
	if not Engine.is_editor_hint():
		set_physics_process(true)


func _physics_process(_delta: float) -> void:
	var w := 0
	for b in get_overlapping_bodies():
		if b is Frog:
			if accept_frog and (b as Frog).active:
				w += 1
		elif (b as Node).is_in_group("props"):
			if accept_prop:
				w += 1
	weight = w
	var now := w >= required
	if now and not pressed:
		_set_pressed(true)
	elif not now and pressed and not latching:
		_set_pressed(false)


func _set_pressed(v: bool) -> void:
	pressed = v
	Sfx.play("good" if v else "beat", 1.1 if v else 0.8)
	changed.emit(v)
	queue_redraw()


func _draw() -> void:
	var w := width
	var base := Rect2(Vector2(-w * 0.5, -6), Vector2(w, 14))
	DrawUtil.rounded_rect(self, base, Palette.darker(tint, 0.35), 6)
	var plate_y := 2.0 if pressed else -10.0
	var plate := Rect2(Vector2(-w * 0.5 + 6, plate_y - 8), Vector2(w - 12, 12))
	DrawUtil.rounded_rect(self, plate, Palette.SWITCH_ON if pressed else tint, 5)
	var txt := "✓" if pressed else ("x%d" % required if required > 1 else "")
	if txt != "":
		DrawUtil.label(self, Vector2(0, -22), txt, 16, Palette.INK)
