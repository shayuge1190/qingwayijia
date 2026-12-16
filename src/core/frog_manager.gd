class_name FrogManager
extends Node2D
## 统一驱动所有青蛙的物理。关键职责：
##  1. 每帧喂输入（本地 InputRouter；联机期换成房主收到的输入）
##  2. 处理“叠罗汉 / 被载体带着走”——载体先动，乘客跟上（蛙之间不靠引擎碰撞）
##  3. 维护每只蛙的 riders 列表（蹦床/气球载重要用）
##
## 蛙之间不做移动碰撞，所以“站在谁头上”完全由这里判定，绝不会互相顶死。

const SEAT_X := Frog.RADIUS_X * 0.95     # 头顶可站宽度（半宽）
const SEAT_TOL_UP := 10.0
const SEAT_TOL_DOWN := 18.0

var frogs: Array[Frog] = []
var router: InputRouter
var _support := {}                       # frog -> 它脚下踩着的另一只 frog（或 null）


func setup(frog_list: Array[Frog], input_router: InputRouter) -> void:
	frogs = frog_list
	router = input_router
	for f in frogs:
		_support[f] = null


func _physics_process(delta: float) -> void:
	if frogs.is_empty():
		return
	if router:
		router.poll(frogs)

	# 1) 用上一帧的支撑关系，算出每只蛙头上站了谁
	var riders := {}
	for f in frogs:
		riders[f] = []
	for f in frogs:
		var carrier: Frog = _support.get(f)
		if carrier != null and is_instance_valid(carrier):
			(riders[carrier] as Array).append(f)
	for f in frogs:
		f.set_meta("riders", riders[f])

	# 2) 载体先动：按支撑链拓扑排序
	var order := _carry_order()

	# 3) 依次移动；乘客先吃掉载体这帧的位移
	var moved := {}
	for f in order:
		var carrier: Frog = _support.get(f)
		if carrier != null and moved.has(carrier):
			f.carry_delta += moved[carrier]
		moved[f] = f.tick(delta)

	# 4) 移动完重新判定支撑，并把乘客吸附到载体头顶
	_reseat()


## 没有载体（或载体非蛙）的先走，其乘客后走
func _carry_order() -> Array[Frog]:
	var result: Array[Frog] = []
	var pending := frogs.duplicate()
	var guard := pending.size() * pending.size() + 4
	while not pending.is_empty() and guard > 0:
		guard -= 1
		for i in range(pending.size() - 1, -1, -1):
			var f: Frog = pending[i]
			var carrier: Frog = _support.get(f)
			if carrier == null or not is_instance_valid(carrier) or not pending.has(carrier):
				result.append(f)
				pending.remove_at(i)
	# 万一有环，剩下的直接补上
	for f in pending:
		result.append(f)
	return result


## 判断每只蛙是否正站在另一只蛙头上；是则吸附、清掉下坠速度、标记可起跳
func _reseat() -> void:
	for f in frogs:
		if not f.active:
			_support[f] = null
			continue
		if f.on_floor_cached:          # 站在真实地面
			_support[f] = null
			continue
		var best: Frog
		var best_head := INF
		var feet := f.global_position.y + Frog.RADIUS_Y
		for other in frogs:
			if other == f or not other.active:
				continue
			var head_y := other.head_point().y
			var dx: float = absf(f.global_position.x - other.global_position.x)
			if dx > SEAT_X + Frog.RADIUS_X * 0.2:
				continue
			if feet >= head_y - SEAT_TOL_UP and feet <= head_y + SEAT_TOL_DOWN and f.velocity.y >= -20.0:
				if head_y < best_head:
					best_head = head_y
					best = other
		if best:
			f.global_position.y = best.head_point().y - Frog.RADIUS_Y
			if f.velocity.y > 0.0:
				f.velocity.y = 0.0
			f.on_floor_cached = true
			_support[f] = best
		else:
			_support[f] = null


## 全体活跃青蛙的包围盒（镜头用）
func active_bounds() -> Rect2:
	var rect := Rect2()
	var first := true
	for f in frogs:
		if not f.active:
			continue
		var p := f.global_position
		if first:
			rect = Rect2(p, Vector2.ZERO)
			first = false
		else:
			rect = rect.expand(p)
	return rect
