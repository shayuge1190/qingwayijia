@tool
class_name Egg
extends Area2D
## 关卡终点的青蛙蛋：一颗躺在草窝里、透明果冻一样的大蛙卵，里面蜷着一只小蝌蚪。
## 原点 = 蛋的中心。任意一只蛙碰到就过关。

signal reached(by: Frog)

@export var radius := 24.0
var _got := false
var _t := 0.0


func _ready() -> void:
	collision_layer = Layers.TRIGGERS
	collision_mask = Layers.FROGS
	var s := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = radius + 6.0
	s.shape = c
	add_child(s)
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body)
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _on_body(b: Node) -> void:
	if _got or not (b is Frog) or not (b as Frog).active:
		return
	_got = true
	Sfx.play("win", 1.0)
	reached.emit(b)


func _draw() -> void:
	var r := radius
	var bob := sin(_t * 2.2) * 3.0
	var glow := 0.5 + 0.5 * sin(_t * 3.0)
	var nest_y := r * 0.78
	# 光晕
	DrawUtil.radial(self, Vector2(0, bob), Vector2(r * 2.6, r * 2.6), Color(1.0, 0.97, 0.7, 0.32 + 0.15 * glow), Color(1.0, 0.97, 0.7, 0.0), 40)
	# 草窝（后半圈）
	_nest(nest_y, true)
	# 蛋：外层果冻
	var c := Vector2(0, bob)
	var shell := DrawUtil.ellipse_points(c, Vector2(r * 0.86, r), 48)
	DrawUtil.outline_fill(self, shell)
	DrawUtil.fill_bands(self, shell, [[c.y - r, Color("ffffff")], [c.y + r * 0.2, Palette.EGG], [c.y + r, Palette.EGG_SHADE]])
	# 里面的小蝌蚪（随时间轻轻转动）
	var ang := sin(_t * 1.6) * 0.35
	var core := c + Vector2(0, r * 0.08)
	var tail := PackedVector2Array()
	for i in range(9):
		var t := float(i) / 8.0
		tail.append(core + Vector2(r * 0.18 + t * r * 0.36, sin(t * 3.0 + _t * 6.0) * r * 0.08 * t).rotated(ang))
	draw_polyline(tail, Palette.with_alpha(Palette.EGG_CORE.darkened(0.15), 0.9), 3.0, true)
	DrawUtil.stroked_circle(self, core, r * 0.26, Palette.EGG_CORE, Palette.with_alpha(Palette.OUTLINE, 0.8), 2.0)
	draw_circle(core + Vector2(-r * 0.08, -r * 0.06).rotated(ang), r * 0.06, Palette.OUTLINE, true, -1.0, true)
	draw_circle(core + Vector2(r * 0.07, -r * 0.06).rotated(ang), r * 0.06, Palette.OUTLINE, true, -1.0, true)
	# 高光
	var hl := DrawUtil.ellipse_points(c + Vector2(-r * 0.36, -r * 0.42), Vector2(r * 0.16, r * 0.26), 20)
	DrawUtil.poly(self, hl, Palette.with_alpha(Color.WHITE, 0.85))
	draw_circle(c + Vector2(r * 0.4, r * 0.38), r * 0.07, Palette.with_alpha(Color.WHITE, 0.7), true, -1.0, true)
	# 草窝（前半圈）
	_nest(nest_y, false)
	# 星星
	for i in 3:
		var ph := _t * 1.4 + i * 2.1
		var k := fposmod(ph, 2.0) / 2.0
		var p := Vector2(cos(ph * 0.7 + i) * r * 1.4, -r * 0.4 - k * r * 1.2)
		DrawUtil.sparkle(self, p, 6.0 * sin(k * PI), Palette.with_alpha(Color("fff3b0"), sin(k * PI)))


func _nest(y: float, back: bool) -> void:
	var r := radius
	var w := r * 1.35
	var h := r * 0.5
	if back:
		var pts := DrawUtil.ellipse_points(Vector2(0, y - h * 0.15), Vector2(w, h * 0.7), 32)
		DrawUtil.outline_fill(self, pts, 2.5)
		DrawUtil.fill(self, pts, Palette.WOOD_DARK)
		return
	var bowl := PackedVector2Array()
	for i in range(25):
		var t := PI * float(i) / 24.0
		bowl.append(Vector2(cos(t) * w, y + sin(t) * h))
	DrawUtil.outline_fill(self, bowl, 2.8)
	DrawUtil.fill_bands(self, bowl, [[y, Palette.WOOD_LIGHT], [y + h, Palette.WOOD_DARK]])
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 7:
		var a := rng.randf_range(0.1, PI - 0.1)
		var b := a + rng.randf_range(0.5, 1.0)
		var pa := Vector2(cos(a) * w * 0.95, y + sin(a) * h * 0.6)
		var pb := Vector2(cos(minf(b, PI)) * w * 0.9, y + sin(minf(b, PI)) * h * 0.85)
		draw_line(pa, pb, Palette.with_alpha(Palette.BARK_DARK, 0.8), 2.0, true)
	draw_line(Vector2(-w * 0.9, y + 2), Vector2(w * 0.9, y + 2), Palette.with_alpha(Color.WHITE, 0.3), 2.0, true)
