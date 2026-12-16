extends Level
## 原型测试关（森林世界）。一条路从左到右，分五段，每段逼一只蛙当主角，
## 同时留出互相坑 / 互相救的空间。目的：验证四个能力好不好玩。

const GY := 560.0           # 地面顶
const DEEP := 760.0         # 地块往下延伸的厚度（镜头永远看不到地块底）
const PIT_L := 2060.0
const PIT_R := 2400.0


func build() -> void:
	ground_y = GY
	level_bounds = Rect2(-300, -900, 5000, GY + 150.0 + 900.0)

	spawn_points = [
		Vector2(150, GY - 40), Vector2(220, GY - 40),
		Vector2(290, GY - 40), Vector2(360, GY - 40),
	]

	add_floor(-300, PIT_L, GY, Palette.GRASS, DEEP)
	add_floor(PIT_R, 4700, GY, Palette.GRASS, DEEP)

	_scenery()
	_warmup()
	_purple_gate()
	_green_canyon()
	_pink_wall()
	_blue_slot()
	_finish()


# 0) 装饰：树、灌木、花、蘑菇、石头（无碰撞）
func _scenery() -> void:
	var trees := [-120.0, 520.0, 980.0, 1720.0, 2620.0, 3180.0, 3980.0, 4560.0]
	for i in trees.size():
		add_node(Decor.make(Decor.Kind.TREE, Vector2(trees[i], GY + 4.0), 0.9 + 0.2 * float(i % 3), 11 + i))
	var bushes := [40.0, 430.0, 860.0, 1380.0, 1830.0, 2560.0, 3060.0, 3660.0, 4120.0, 4640.0]
	for i in bushes.size():
		add_node(Decor.make(Decor.Kind.BUSH, Vector2(bushes[i], GY + 2.0), 0.85 + 0.25 * float(i % 2), 31 + i))
	for p in [Vector2(590, GY), Vector2(1450, GY), Vector2(2700, GY), Vector2(4250, GY)]:
		add_node(Decor.make(Decor.Kind.MUSHROOM, p + Vector2(0, 2), 1.0, int(p.x)))
	for p in [Vector2(300, GY), Vector2(1080, GY), Vector2(1660, GY), Vector2(2480, GY), Vector2(3340, GY), Vector2(4500, GY)]:
		add_node(Decor.make(Decor.Kind.FLOWERS, p + Vector2(0, 2), 1.0, int(p.x) + 3))
	for p in [Vector2(760, GY), Vector2(1920, GY), Vector2(3550, GY), Vector2(4300, GY)]:
		add_node(Decor.make(Decor.Kind.ROCK, p + Vector2(0, 3), 1.0, int(p.x) + 5))
	for p in [Vector2(120, GY), Vector2(1270, GY), Vector2(2780, GY), Vector2(3880, GY)]:
		add_node(Decor.make(Decor.Kind.GRASS, p + Vector2(0, 2), 1.0, int(p.x) + 9))


# 1) 热身：一个小木箱，跳上去
func _warmup() -> void:
	add_box(Vector2(680, GY - 64), Vector2(64, 64), Palette.WOOD)
	add_sign(Vector2(470, GY), "按 F1 看操作", "先跳上木箱热热身")


# 2) 紫蛙：高台上的开关，飞上去（或被粉妈弹上去）才踩得到；开关开门放行
func _purple_gate() -> void:
	add_box(Vector2(1180, GY - 300), Vector2(130, 300), Palette.STONE, false)
	var sw := add_switch(Vector2(1245, GY - 300), 1, true)
	add_sign(Vector2(1010, GY), "变气球飞上高台", "踩开关开门", Frog.Kind.PURPLE)
	add_door(Vector2(1540, GY - 90), Vector2(44, 180), [sw])


# 3) 绿蛙：一道带刺的宽峡谷，跳不过去。上方有可粘的木梁 → 吐舌头荡过去；
#    过去的蛙再对同伴吐舌头拔河，把人一个个拽过来
func _green_canyon() -> void:
	add_node(PitWall.make(Rect2(PIT_L - 20.0, GY - 4.0, PIT_R - PIT_L + 40.0, 180.0)))
	add_box(Vector2(PIT_L, GY + 150.0), Vector2(PIT_R - PIT_L, DEEP - 150.0), Palette.GRASS, true).decorate = false
	var h := Hazard.new()
	h.size = Vector2(PIT_R - PIT_L - 8.0, 34.0)
	h.respawn_point = Vector2(1940, GY - 40)
	add_node(h, Vector2((PIT_L + PIT_R) * 0.5, GY + 132.0))
	add_sign(Vector2(1830, GY), "舌头粘木梁荡过去", "再拔河把队友拽过来", Frog.Kind.GREEN)
	add_box(Vector2(1980, GY - 70), Vector2(60, 70), Palette.STONE, false)
	add_box(Vector2(2140, GY - 250), Vector2(190, 28), Palette.BARK, true)


# 4) 粉蛙：一堵高墙挡路，蓄力当蹦床把队友弹上墙头，或自己远跳翻过去
func _pink_wall() -> void:
	add_box(Vector2(2900, GY - 240), Vector2(84, 240), Palette.WOOD)
	add_sign(Vector2(2730, GY), "蓄力当蹦床", "把队友弹上墙头", Frog.Kind.PINK)


# 5) 蓝蛙：墙上只有一条窄缝，只有球塞得进。吞球、瞄准、喷进缝里砸中后面的开关
func _blue_slot() -> void:
	add_ball(Vector2(3250, GY - 40))
	add_sign(Vector2(3120, GY), "吞下果子", "瞄准喷进墙缝砸开关", Frog.Kind.BLUE)
	add_box(Vector2(3420, GY - 420), Vector2(60, 200), Palette.STONE, false)
	add_box(Vector2(3420, GY - 160), Vector2(60, 160), Palette.STONE, false)
	add_box(Vector2(3480, GY - 152), Vector2(160, 22), Palette.BARK)
	var sw := add_switch(Vector2(3560, GY - 152), 1, true, false, true)
	add_door(Vector2(3760, GY - 90), Vector2(44, 180), [sw])


# 终点：蛋在木箱台子上
func _finish() -> void:
	add_box(Vector2(4360, GY - 60), Vector2(90, 60), Palette.WOOD)
	add_egg(Vector2(4405, GY - 92))
	add_sign(Vector2(4210, GY), "找到蛋啦", "碰一下就过关")
