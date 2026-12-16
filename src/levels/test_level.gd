extends Level
## 原型测试关（森林世界风格）。一条路从左到右，分五段，每段逼着一只蛙当主角，
## 同时留出互相坑/互相救的空间。目的：验证四个能力好不好玩。

const GY := 560.0           # 地面顶部
const FLOOR_H := 170.0


func build() -> void:
	ground_y = GY
	level_bounds = Rect2(-300, -1400, 5300, 2400)

	# 出生点：四蛙挤在起点
	spawn_points = [
		Vector2(120, GY - 40), Vector2(190, GY - 40),
		Vector2(260, GY - 40), Vector2(330, GY - 40),
	]

	# —— 连续地面（中间在“绿蛙峡谷”处断开）——
	add_floor(-300, 2060, GY, Palette.FOREST_GRASS, FLOOR_H)
	add_floor(2400, 5000, GY, Palette.FOREST_GRASS, FLOOR_H)

	add_sign(Vector2(170, GY - 10),
		"青蛙找蛋 · 原型",
		"WASD/方向键 移动 · J/. 跳 · K// 能力")

	_warmup()
	_purple_gate()
	_green_canyon()
	_pink_wall()
	_blue_slot()
	_finish()


# 1) 热身：一个小土包，随便跳一下
func _warmup() -> void:
	add_box(Vector2(700, GY - 64), Vector2(40, 64), Palette.FOREST_WOOD)
	add_sign(Vector2(540, GY - 10), "热身：跳过小土包")


# 2) 紫蛙：高台上的开关，飞上去（或被粉蛙弹上去）才按得到；开关开门放行
func _purple_gate() -> void:
	# 高台（320 高，普通跳够不到）
	add_box(Vector2(1180, GY - 300), Vector2(130, 300), Palette.FOREST_STONE, false)
	var sw := add_switch(Vector2(1245, GY - 300), 1, true)
	add_sign(Vector2(1000, GY - 10), "紫：长按变气球\n飞上高台踩开关")
	# 开关开的门（挡住前路）
	add_door(Vector2(1540, GY - 90), Vector2(44, 180), [sw])


# 3) 绿蛙：一道带刺的宽峡谷，跳不过去。远处有可粘的木梁 → 吐舌头荡过去；
#    过去的蛙再对同伴吐舌头拔河，把人一个个拽过来
func _green_canyon() -> void:
	add_node(_hazard(Vector2(2060, GY + 80), Vector2(340, 30)))
	add_sign(Vector2(1900, GY - 10), "绿：吐舌头粘木梁荡过去\n再粘同伴拔河拉过来")
	# 近侧一块光滑石头（提示：粘不住）
	add_box(Vector2(1980, GY - 70), Vector2(60, 70), Palette.FOREST_STONE, false)
	add_sign(Vector2(2010, GY - 90), "石头滑，粘不住")
	# 峡谷上方可粘的木梁（舌头抓这里）
	add_box(Vector2(2250, GY - 250), Vector2(190, 28), Palette.FOREST_LOG, true)


# 4) 粉蛙：一堵高墙挡路，蓄力当蹦床把队友弹上墙头，或自己远跳翻过去
func _pink_wall() -> void:
	add_box(Vector2(2900, GY - 240), Vector2(80, 240), Palette.FOREST_WOOD)
	add_sign(Vector2(2720, GY - 10), "粉：长按蓄力当蹦床\n把队友弹上墙头")


# 5) 蓝蛙：墙上只有一条窄缝，只有球塞得进。吞球、瞄准、喷进缝里砸中后面的开关
func _blue_slot() -> void:
	add_ball(Vector2(3250, GY - 40))
	add_sign(Vector2(3120, GY - 10), "蓝：吞下球\n瞄准喷进墙缝砸开关")
	# 带缝的墙：上半 + 下半，中间留 60px 横缝
	add_box(Vector2(3420, GY - 420), Vector2(60, 200), Palette.FOREST_STONE, false)  # 上
	add_box(Vector2(3420, GY - 160), Vector2(60, 160), Palette.FOREST_STONE, false)  # 下
	# 缝后面的接球台 + 只认球的开关
	add_box(Vector2(3480, GY - 150), Vector2(150, 16), Palette.FOREST_LOG)
	var sw := add_switch(Vector2(3560, GY - 166), 1, true, false, true)   # 只认道具
	add_door(Vector2(3760, GY - 90), Vector2(44, 180), [sw])


# 终点：蛋在小台子上
func _finish() -> void:
	add_box(Vector2(4360, GY - 60), Vector2(90, 60), Palette.FOREST_WOOD)
	add_egg(Vector2(4405, GY - 84))
	add_sign(Vector2(4405, GY - 150), "青蛙蛋！\n碰到就过关")


func _hazard(center: Vector2, size: Vector2) -> Hazard:
	var h := Hazard.new()
	h.size = size
	h.position = center
	return h
