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
const CATCH_X := 700.0                   # 没人控制的蛙落后多远（横向）就跟上来：大约出了屏幕
const CATCH_Y := 520.0

var frogs: Array[Frog] = []
var router: InputRouter
var max_spread := 1180.0                 # 整队最大横向间距（≈ 一屏宽 1280 减去两边留白）
var kill_y := INF                        # 低于这个 y 就算掉出关卡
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

	var prev := {}
	for f in frogs:
		prev[f] = f.global_position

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

	# 5) 蛙与蛙互相推开（并排时不能重叠/穿过；叠在一起的不横推）
	_separate_frogs()

	# 6) 人比蛙少时：没人控制、落得太远的蛙跟上来
	_catch_up()

	# 7) 整队不能散得比一屏还宽：往外走的蛙像撞到屏幕边一样停下
	_keep_on_screen(prev)

	# 8) 掉出关卡的蛙回复活点
	_kill_plane()


## 没人控制的蛙（人比蛙少）离最近的有人控制的蛙太远（出了屏幕）→ 一跳出现在它身边的实地上。
## 只在屏幕外才跟，屏幕里的解谜不会被“白送”；正在被吞、拔河、乘着别的蛙的不动。
func _catch_up() -> void:
	var leaders: Array[Frog] = []
	for f in frogs:
		if f.active and f.input.connected:
			leaders.append(f)
	if leaders.is_empty() or leaders.size() == frogs.size():
		return
	for f in frogs:
		if f.input.connected or not f.active or f.frozen or f.external_lock or _support.get(f) != null:
			continue
		var best: Frog
		var best_d := INF
		for l in leaders:
			var d := f.global_position.distance_to(l.global_position)
			if d < best_d:
				best_d = d
				best = l
		var off := best.global_position - f.global_position
		if absf(off.x) < CATCH_X and absf(off.y) < CATCH_Y:
			continue
		var base := best.last_ground if best.last_ground != Vector2.ZERO else best.global_position
		var side := -signf(off.x) if off.x != 0.0 else -1.0
		for k: float in [1.0, -1.0, 2.0, -2.0]:
			var p := base + Vector2(side * k * (Frog.RADIUS_X * 2.0 + 6.0), 0.0)
			if f.spot_is_safe(p):
				f.global_position = p
				f.velocity = Vector2.ZERO
				f.toss_time = 0.0
				Dust.spawn(f.get_parent(), p + Vector2(0, Frog.RADIUS_Y), 0.8)
				break


## 任何一只蛙都不能把整队的横向间距拉到 max_spread 以上
func _keep_on_screen(prev: Dictionary) -> void:
	for f in frogs:
		if not f.active or f.frozen:
			continue
		var omin := INF
		var omax := -INF
		for o in frogs:
			if o == f or not o.active:
				continue
			omin = minf(omin, o.global_position.x)
			omax = maxf(omax, o.global_position.x)
		if omin == INF:
			continue
		var lo := omax - max_spread
		var hi := omin + max_spread
		var px: float = (prev[f] as Vector2).x
		var x := f.global_position.x
		if x < lo and x < px:
			f.global_position.x = maxf(x, minf(px, lo))
			f.velocity.x = maxf(f.velocity.x, 0.0)
		elif x > hi and x > px:
			f.global_position.x = minf(x, maxf(px, hi))
			f.velocity.x = minf(f.velocity.x, 0.0)


func _kill_plane() -> void:
	for f in frogs:
		if f.active and not f.frozen and f.global_position.y > kill_y:
			f.global_position = f.get_meta("respawn", f.global_position)
			f.velocity = Vector2.ZERO
			f.toss_time = 0.0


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


## 并排的蛙互相推开，做出“青蛙碰撞”。用 move_and_collide 推，撞到墙会停，不会把蛙挤进墙里。
## 叠罗汉（一只踩在另一只头上）的那一对跳过，免得把下面的蛙横着推跑。
func _separate_frogs() -> void:
	var min_x := Frog.RADIUS_X * 2.0 - 8.0
	var min_y := Frog.RADIUS_Y * 1.5
	for i in frogs.size():
		for j in range(i + 1, frogs.size()):
			var a := frogs[i]
			var b := frogs[j]
			if not a.active or not b.active:
				continue
			if a.external_lock or b.external_lock:
				continue                       # 拔河/被吞时位置另有系统控制
			if _support.get(a) == b or _support.get(b) == a:
				continue                       # 正叠着，不横推
			var dx := b.global_position.x - a.global_position.x
			var dy := b.global_position.y - a.global_position.y
			if absf(dx) >= min_x or absf(dy) >= min_y:
				continue
			var overlap := min_x - absf(dx)
			if overlap <= 0.0:
				continue
			var dir := signf(dx)
			if dir == 0.0:
				dir = 1.0 if i < j else -1.0
			var push := overlap * 0.5 + 0.5
			a.move_and_collide(Vector2(-dir * push, 0.0))
			b.move_and_collide(Vector2(dir * push, 0.0))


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
