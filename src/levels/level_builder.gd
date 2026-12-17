class_name LevelBuilder
extends RefCounted
## 统一的关卡生成器：把一关的数据定义（LevelData 里的字典）实例化成节点，不逐关手摆场景。
##
## 坐标：默认用“格”（1 格 = 40 世界单位），x 往右、y 往上，y = 0 是地面顶。
##       数据里写 "unit": 1 时直接用世界单位（y 仍然是离地面往上量）。
## 人数变体：任何字段都可以写成 {"p2": a, "p3": b, "p4": c}，按本局人数取值（缺的取最近的一档）；
##           任何部件都可以加 "for": [3, 4] 表示只在 3、4 人局出现。
##
## 部件（"t"）：
##   box       x y w h [slip]                 实心地块；slip = 光滑石头（舌头粘不住）
##   post      x [y] [h]                      细木桩（舌头粘它飞过去）
##   pit       x to [depth] [spikes]          坑底（地面 floor 里要留出这段空）
##   spikes    x to [y]                       一排尖刺（碰到回最近的集合点）
##   switch    id x [y] [need] [latch] [frogs] [props] [key] [w]
##   door      x [y] [h] [w] open:[id..] [key] [any]
##   gate      x open:[id..] [key] [h] [top]  门 + 门上面一直到顶的墙（门关着谁都翻不过去）
##   ledge     x w h [y] [slip] [sw:{开关字段}] 台子（可带一个开关在台面正中）
##   tunnel    x [w] [gap] [top] [slip]       墙脚只留一条矮缝：果子滚得过去，青蛙钻不过去
##   hole      x w d [ball]                   地上的小坑（地面 floor 里要留出这段空）
##   stairs    x n [step_w] [step_h] [dir]    一段台阶
##   platform  x y w [h] to:[dx,dy] [time] [mode] [by:[id..]]   会动的平台
##   ball      x [y]                          果子（能推、能被蓝老大吞吐）
##   checkpoint x [y]                         集合点（复活点挪到这里，落在后面没人控制的蛙跟上来）
##   hint      x y text [sub] [frog]          提示字
##   egg       x [y]                          终点的蛋
## 关卡字段：id name sub spawn:[x,y] floor:[[x0,x1]..] parts:[..] [unit] [top] [checks]

const T := 40.0
const GROUND := 560.0
const DEEP := 900.0

var level: Level
var players := 4
var unit := T
var switches := {}
var _pending_doors: Array = []
var _pending_platforms: Array = []
var _min_x := INF
var _max_x := -INF
var _max_top := 0.0
var _floor_min := INF
var _floor_max := -INF


func _init(lv: Level) -> void:
	level = lv


func build(d: Dictionary, p: int) -> void:
	players = clampi(p, 2, 4)
	unit = float(d.get("unit", T))
	level.ground_y = GROUND
	level.title = String(d.get("name", ""))
	level.subtitle = String(d.get("sub", ""))
	var parts: Array = []
	for part: Dictionary in d.get("parts", []):
		if _active(part):
			parts.append(part)
	# 地面：一整段（或几段），坑 / 小坑自动在地面上挖掉
	var cuts: Array = []
	for part: Dictionary in parts:
		if String(part.get("t", "")) in ["pit", "hole", "pocket"]:
			var x0 := _f(part, "x")
			var x1 := _f(part, "to") if part.has("to") else x0 + _f(part, "w", 2)
			cuts.append([x0, x1])
	var spans: Variant = _v(d.get("floor", []))
	if spans is Array and not (spans as Array).is_empty() and not ((spans as Array)[0] is Array):
		spans = [spans]
	for span: Array in spans:
		for seg: Array in _subtract(float(span[0]), float(span[1]), cuts):
			_floor(float(seg[0]), float(seg[1]))
	for part: Dictionary in parts:
		_make(part)
	for pd: Array in _pending_doors:
		_wire(pd[0], pd[1], pd[2])
		(pd[0] as Node).set_meta("open_ids", pd[1])
	for pp: Array in _pending_platforms:
		(pp[0] as MovingPlatform).watch(_find_switches(pp[1]))
		(pp[0] as Node).set_meta("open_ids", pp[1])
	for id: String in switches:
		(switches[id] as Node).set_meta("id", id)
	level.switch_ids = switches
	# 出生点：四只蛙并排
	var sp: Array = _v(d.get("spawn", [2, 0]))
	level.spawn_points.clear()
	for i in 4:
		level.spawn_points.append(_w(float(sp[0]) + i * 1.6 * T / unit, float(sp[1])) + Vector2(0, -Frog.RADIUS_Y - 1.0))
	# 镜头范围：左右到地面两头为止（看不到地面外面的空白），往上留到最高的东西再高一些
	var top_y := GROUND - maxf(_max_top * unit + 260.0, float(_v(d.get("top", 14))) * T)
	var left := _floor_min if _floor_min < INF else _min_x - 320.0
	var right := _floor_max if _floor_max > -INF else _max_x + 320.0
	level.level_bounds = Rect2(left, top_y, right - left, GROUND + 170.0 - top_y)


# ───────────────────────── 数据工具 ─────────────────────────

## 人数变体取值
func _v(v: Variant) -> Variant:
	if v is Dictionary:
		var dv := v as Dictionary
		if dv.has("p2") or dv.has("p3") or dv.has("p4"):
			for k: int in [players, players - 1, players + 1, players - 2, players + 2]:
				var key := "p%d" % k
				if dv.has(key):
					return dv[key]
	return v


func _f(part: Dictionary, key: String, def := 0.0) -> float:
	return float(_v(part.get(key, def)))


func _active(part: Dictionary) -> bool:
	if part.has("for"):
		return players in (part["for"] as Array)
	return true


## [x0, x1] 减去若干段 [a, b]
static func _subtract(x0: float, x1: float, cuts: Array) -> Array:
	var segs: Array = [[x0, x1]]
	for c: Array in cuts:
		var a := float(c[0])
		var b := float(c[1])
		var next: Array = []
		for s: Array in segs:
			var s0 := float(s[0])
			var s1 := float(s[1])
			if b <= s0 or a >= s1:
				next.append(s)
				continue
			if a > s0:
				next.append([s0, a])
			if b < s1:
				next.append([b, s1])
		segs = next
	return segs


## 格坐标（x, 离地高度 y）→ 世界坐标
func _w(x: float, y: float) -> Vector2:
	return Vector2(x * unit, GROUND - y * unit)


func _track(x0: float, x1: float, top: float) -> void:
	_min_x = minf(_min_x, x0 * unit)
	_max_x = maxf(_max_x, x1 * unit)
	_max_top = maxf(_max_top, top)


# ───────────────────────── 部件 ─────────────────────────

func _make(p: Dictionary) -> void:
	var t: String = p.get("t", "")
	match t:
		"box":
			_box(_f(p, "x"), _f(p, "y"), _f(p, "w", 1), _f(p, "h", 1), bool(_v(p.get("slip", false))))
		"post":
			var x := _f(p, "x")
			_box(x, _f(p, "y"), 0.7 * T / unit, _f(p, "h", 2.0 * T / unit), false)
		"pit":
			var x0 := _f(p, "x")
			var x1 := _f(p, "to")
			var depth := _f(p, "depth", 3.5 * T / unit)
			_box(x0, -depth - DEEP / unit, x1 - x0, DEEP / unit, false)
			if bool(_v(p.get("spikes", true))):
				_spikes(x0 + 0.1 * T / unit, x1 - 0.1 * T / unit, -depth)
		"spikes":
			_spikes(_f(p, "x"), _f(p, "to"), _f(p, "y"))
		"switch":
			_switch(p, _f(p, "x"), _f(p, "y"))
		"door":
			_door(p, _f(p, "x"), _f(p, "y"), _f(p, "h", 4.5 * T / unit), _f(p, "w", 1.1 * T / unit))
		"gate":
			# 门 + 门上面一直到顶的光滑石墙：门不开谁都过不去（舌头也粘不上去）
			var x := _f(p, "x")
			var y := _f(p, "y")
			var h := _f(p, "h", 4.5 * T / unit)
			var w := _f(p, "w", 1.1 * T / unit)
			_door(p, x, y, h, w)
			var top := _f(p, "top", 15.0 * T / unit)
			if top > y + h:
				_box(x - 0.2 * T / unit, y + h, w + 0.4 * T / unit, top - y - h, bool(_v(p.get("slip", true))))
		"bridge":
			# 坑底的木板：开关一按就升到地面高度，变成桥
			var x := _f(p, "x")
			var depth := _f(p, "depth", 3.5 * T / unit)
			# 平时藏在坑底的地块里（画在地块后面、不挡住尖刺），开关一按升到地面
			var hide := 0.7 * T / unit
			var bp := {"x": x, "y": -depth - hide, "w": _f(p, "w", 6), "h": 0.5 * T / unit,
				"to": [0, depth + hide - 0.5 * T / unit], "mode": String(_v(p.get("mode", "latch"))),
				"time": _f(p, "time", 1.2), "by": p.get("by", []), "z": -1}
			_platform(bp)
		"lift":
			# 电梯：按住开关往上走、松开回到底（mode 可改）
			var x := _f(p, "x")
			var y := _f(p, "y")
			var lp := {"x": x, "y": y, "w": _f(p, "w", 3.5), "h": 0.5 * T / unit,
				"to": [0, _f(p, "to", 6) - y - 0.5 * T / unit], "mode": String(_v(p.get("mode", "hold"))),
				"time": _f(p, "time", 2.5), "by": p.get("by", [])}
			_platform(lp)
		"ledge":
			var x := _f(p, "x")
			var y := _f(p, "y")
			var w := _f(p, "w", 3)
			var h := _f(p, "h", 3)
			_box(x, y, w, h, bool(_v(p.get("slip", false))))
			if p.has("sw"):
				_switch(p["sw"], x + w * 0.5, y + h)
		"tunnel":
			var x := _f(p, "x")
			var gap := _f(p, "gap", 0.95 * T / unit)
			_box(x, gap, _f(p, "w", 1.2 * T / unit), _f(p, "top", 15.0 * T / unit) - gap, bool(_v(p.get("slip", true))))
		"hole", "pocket":
			# 地上一个小坑：果子滚进去就出不来；pocket 坑底带一个开关（默认只认果子）
			var x := _f(p, "x")
			var w := _f(p, "w", 2)
			var d := _f(p, "d", 0.8)
			_box(x, -d - DEEP / unit, w, DEEP / unit, false)
			if p.has("sw"):
				var sw: Dictionary = (p["sw"] as Dictionary).duplicate()
				if not sw.has("frogs"):
					sw["frogs"] = false
				if not sw.has("w"):
					sw["w"] = maxf(1.0, w * unit / T - 0.3)
				_switch(sw, x + w * 0.5, -d)
			if bool(_v(p.get("ball", false))):
				_ball(x + w * 0.5, -d)
		"wall":
			_box(_f(p, "x"), _f(p, "y"), _f(p, "w", 1), _f(p, "h", 3), bool(_v(p.get("slip", false))))
		"slotwall":
			# 墙上开一条窄缝（gap_y 起，高 gap_h）：果子吐得过去，青蛙钻不过去
			var x := _f(p, "x")
			var w := _f(p, "w", 0.7)
			var gy := _f(p, "gap_y", 4)
			var gh := _f(p, "gap_h", 2.4)
			var slip := bool(_v(p.get("slip", true)))
			_box(x, 0.0, w, gy, slip)
			_box(x, gy + gh, w, _f(p, "top", 15.0 * T / unit) - gy - gh, slip)
		"stairs":
			var x := _f(p, "x")
			var n := int(_f(p, "n", 3))
			var sw := _f(p, "step_w", 2)
			var sh := _f(p, "step_h", 1)
			var dir := 1.0 if String(_v(p.get("dir", "up"))) == "up" else -1.0
			for i in n:
				var k := i if dir > 0.0 else n - 1 - i
				_box(x + i * sw, 0.0, sw, (k + 1) * sh, bool(_v(p.get("slip", false))))
		"platform":
			_platform(p)
		"ball":
			_ball(_f(p, "x"), _f(p, "y"), _f(p, "r", 17.0))
		"checkpoint":
			var cp := Checkpoint.new()
			level.world.add_child(cp)
			cp.global_position = _w(_f(p, "x"), _f(p, "y"))
			_track(_f(p, "x"), _f(p, "x"), 3)
		"hint":
			var h := Hint.new()
			h.text = String(_v(p.get("text", "")))
			h.sub = String(_v(p.get("sub", "")))
			h.frog_kind = int(_v(p.get("frog", -1)))
			level.world.add_child(h)
			h.global_position = _w(_f(p, "x"), _f(p, "y"))
		"egg":
			var e := Egg.new()
			level.world.add_child(e)
			e.global_position = _w(_f(p, "x"), _f(p, "y", 0.0)) + Vector2(0, -28.0)
			e.reached.connect(level.win)
			level.egg = e
			_track(_f(p, "x") - 2, _f(p, "x") + 2, 2)
		_:
			push_warning("LevelBuilder: 不认识的部件 %s" % t)


func _floor(x0: float, x1: float) -> void:
	_box(x0, -DEEP / unit, x1 - x0, DEEP / unit, false)
	_floor_min = minf(_floor_min, x0 * unit)
	_floor_max = maxf(_floor_max, x1 * unit)


func _box(x: float, y: float, w: float, h: float, slip: bool) -> Block:
	var b := Block.new()
	b.size = Vector2(w, h) * unit
	b.sticky = not slip
	b.color = Palette.SLIPPERY if slip else Palette.TERRAIN
	level.world.add_child(b)
	b.global_position = _w(x + w * 0.5, y + h * 0.5)
	_track(x, x + w, y + h)
	return b


func _spikes(x0: float, x1: float, y: float) -> void:
	var hz := Hazard.new()
	hz.size = Vector2((x1 - x0) * unit, 34.0)
	level.world.add_child(hz)
	hz.global_position = _w((x0 + x1) * 0.5, y) + Vector2(0, -17.0)


func _ball(x: float, y: float, r := 17.0) -> void:
	var b := Ball.new()
	b.radius = r
	level.world.add_child(b)
	b.global_position = _w(x, y) + Vector2(0, -b.radius - 1.0)
	b.set_meta("respawn", b.global_position)


func _switch(p: Dictionary, x: float, y: float) -> PressureSwitch:
	var s := PressureSwitch.new()
	s.required = int(_v(p.get("need", 1)))
	s.latching = bool(_v(p.get("latch", true)))
	s.accept_frog = bool(_v(p.get("frogs", true)))
	s.accept_prop = bool(_v(p.get("props", true)))
	s.width = float(_v(p.get("w", 1.8))) * T
	var key := int(_v(p.get("key", 0)))
	s.color = Level.KEY_COLORS[key][0]
	s.color_dark = Level.KEY_COLORS[key][1]
	level.world.add_child(s)
	s.global_position = _w(x, y)
	var id := String(p.get("id", ""))
	if id != "":
		switches[id] = s
	return s


func _door(p: Dictionary, x: float, y: float, h: float, w: float) -> void:
	var d := Door.new()
	d.size = Vector2(w, h) * unit
	var key := int(_v(p.get("key", 0)))
	d.color = Level.KEY_COLORS[key][0]
	d.color_dark = Level.KEY_COLORS[key][1]
	d.any = bool(_v(p.get("any", false)))
	d.linger = _f(p, "linger", 0.0)
	level.world.add_child(d)
	d.global_position = _w(x + w * 0.5, y + h * 0.5)
	_pending_doors.append([d, _v(p.get("open", [])), String(p.get("t", "door"))])
	_track(x, x + w, y + h)


func _platform(p: Dictionary) -> void:
	var mp := MovingPlatform.new()
	var w := _f(p, "w", 3)
	var h := _f(p, "h", 0.5)
	mp.size = Vector2(w, h) * unit
	var to_raw: Array = _v(p.get("to", [0, 0]))
	var to: Array = [float(_v(to_raw[0])), float(_v(to_raw[1]))]
	mp.travel = Vector2(float(to[0]), -float(to[1])) * unit
	mp.period = _f(p, "time", 3.0)
	mp.mode = String(_v(p.get("mode", "loop")))
	mp.z_index = int(p.get("z", 0))
	level.world.add_child(mp)
	var x := _f(p, "x")
	var y := _f(p, "y")
	mp.begin(_w(x + w * 0.5, y + h * 0.5))
	_track(minf(x, x + float(to[0])), maxf(x + w, x + w + float(to[0])), y + h + maxf(0.0, float(to[1])))
	if p.has("by"):
		_pending_platforms.append([mp, _v(p["by"])])


func _find_switches(ids: Variant) -> Array:
	var out: Array = []
	for id: Variant in (ids as Array):
		if switches.has(String(id)):
			out.append(switches[String(id)])
		else:
			push_warning("LevelBuilder: 找不到开关 %s" % id)
	return out


func _wire(d: Door, ids: Variant, _kind: String) -> void:
	d.watch(_find_switches(ids))
