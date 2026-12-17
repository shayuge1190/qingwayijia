extends Level
## 原型测试关（森林世界）。一条路从左到右，分五段，每段逼一只蛙当主角，
## 同时留出互相坑 / 互相救的空间。目的：验证四个能力好不好玩。
## 像素风：地形一种颜色；光滑石头是浅灰蓝；开关和它开的门同色（红 / 橙）。

const GY := 560.0           # 地面顶
const DEEP := 760.0         # 地块往下的厚度（镜头看不到地块底）
const PIT_L := 2060.0
const PIT_R := 2400.0
const HINT_Y := GY - 250.0


func build() -> void:
	ground_y = GY
	level_bounds = Rect2(-300, -900, 5000, GY + 170.0 + 900.0)

	spawn_points = [
		Vector2(150, GY - 40), Vector2(220, GY - 40),
		Vector2(290, GY - 40), Vector2(360, GY - 40),
	]

	add_floor(-300, PIT_L, GY, Palette.TERRAIN, DEEP)
	add_floor(PIT_R, 4700, GY, Palette.TERRAIN, DEEP)

	_warmup()
	_purple_gate()
	_green_canyon()
	_pink_wall()
	_blue_slot()
	_finish()


# 1) 热身：一个小台子，跳上去
func _warmup() -> void:
	add_box(Vector2(680, GY - 64), Vector2(64, 64), Palette.TERRAIN)
	add_hint(Vector2(420, HINT_Y), "按 F1 看操作")


# 2) 紫蛙：光滑的高石台，舌头粘不住、跳不上去 → 变气球飘上去（或被粉妈弹上去）踩红按钮开红门
func _purple_gate() -> void:
	add_box(Vector2(1180, GY - 300), Vector2(130, 300), Palette.SLIPPERY, false)
	var sw := add_switch(Vector2(1245, GY - 300), 1, true, true, true, 0)
	add_hint(Vector2(1000, HINT_Y), "变气球飘上石台", "踩红按钮开红门", Frog.Kind.PURPLE)
	add_door(Vector2(1540, GY - 90), Vector2(44, 180), [sw], 0)


# 3) 绿蛙：一道带刺的峡谷，跳不过去。对岸有根木桩 →
#    舌头粘住木桩“嗖”地拉过去；过去以后再粘队友拔河，把队友拽过来
func _green_canyon() -> void:
	add_box(Vector2(PIT_L, GY + 150.0), Vector2(PIT_R - PIT_L, DEEP - 150.0), Palette.TERRAIN)
	var h := Hazard.new()
	h.size = Vector2(PIT_R - PIT_L - 8.0, 34.0)
	h.respawn_point = Vector2(1960, GY - 40)
	add_node(h, Vector2((PIT_L + PIT_R) * 0.5, GY + 133.0))
	add_box(Vector2(2440, GY - 80), Vector2(28, 80), Palette.TERRAIN)
	add_hint(Vector2(1830, HINT_Y), "舌头粘对岸木桩飞过去", "再粘住队友拔河拽过来", Frog.Kind.GREEN)


# 4) 粉蛙：一堵高墙，蓄力当蹦床把队友弹上墙头，或自己远跳翻过去
func _pink_wall() -> void:
	add_box(Vector2(2900, GY - 240), Vector2(84, 240), Palette.TERRAIN)
	add_hint(Vector2(2700, HINT_Y), "蓄力当蹦床", "把队友弹上墙头", Frog.Kind.PINK)


# 5) 蓝蛙：光滑石墙上只有一条窄缝，只有果子塞得进 → 吞下果子，对准墙缝吐过去砸橙按钮
func _blue_slot() -> void:
	add_ball(Vector2(3250, GY - 40))
	add_hint(Vector2(3130, HINT_Y), "吞下果子", "对准墙缝吐过去", Frog.Kind.BLUE)
	add_box(Vector2(3420, GY - 420), Vector2(60, 200), Palette.SLIPPERY, false)
	add_box(Vector2(3420, GY - 160), Vector2(60, 160), Palette.SLIPPERY, false)
	add_box(Vector2(3480, GY - 152), Vector2(160, 22), Palette.TERRAIN)
	var sw := add_switch(Vector2(3560, GY - 152), 1, true, false, true, 1)
	add_door(Vector2(3760, GY - 90), Vector2(44, 180), [sw], 1)


# 终点：蛋在小台子上
func _finish() -> void:
	add_box(Vector2(4360, GY - 60), Vector2(90, 60), Palette.TERRAIN)
	add_egg(Vector2(4405, GY - 88))
	add_hint(Vector2(4405, HINT_Y + 60.0), "碰到蛋就过关")
