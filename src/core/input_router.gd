class_name InputRouter
extends Node
## 把本机的键盘 / 手柄输入分配给各只青蛙，写进它们的 FrogInput。
##
## 场上永远是四只蛙；人少的时候每个人控制一只，按「换蛙」切到现在没人控制的那只
## （《失落的维京人》《三位一体》的做法）。没人控制的蛙原地待着，可以当垫脚石 / 压着开关；
## 落得太远会自己跟上来（FrogManager）。
##
## 设备：
##   键盘1：WASD 移动/瞄准，J 或 空格 跳，K 能力，Q 换蛙；数字键 1~4 直接选蛙
##   键盘2：方向键，小键盘1 或 . 跳，小键盘2 或 / 能力，小键盘3 或 , 换蛙；数字键 7 8 9 0 直接选蛙
##   手柄：左摇杆/十字键，A 跳，X / B / RB 能力，Y / LB 换蛙
## 一个设备第一次有输入时才算“加入”：自动分到一只还没人控制的蛙。
## 多个设备指向同一只青蛙时输入合并，方便一个人调试。
## 联机期：远端玩家的输入不经过这里，由网络层直接 apply 到对应青蛙。

const STICK_DEADZONE := 0.25

const KB_LAYOUTS := {
	"kb1": {
		"left": [KEY_A], "right": [KEY_D], "up": [KEY_W], "down": [KEY_S],
		"jump": [KEY_J, KEY_SPACE], "ability": [KEY_K], "swap": [KEY_Q],
	},
	"kb2": {
		"left": [KEY_LEFT], "right": [KEY_RIGHT], "up": [KEY_UP], "down": [KEY_DOWN],
		"jump": [KEY_KP_1, KEY_PERIOD], "ability": [KEY_KP_2, KEY_SLASH], "swap": [KEY_KP_3, KEY_COMMA],
	},
}
const KB1_SELECT := [KEY_1, KEY_2, KEY_3, KEY_4]
const KB2_SELECT := [KEY_7, KEY_8, KEY_9, KEY_0]
const PAD_ABILITY := [JOY_BUTTON_X, JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER]
const PAD_SWAP := [JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER]

signal assignment_changed

var frog_count := 4
var enabled := true
## 设备 → 控制第几只蛙。设备名："kb1" / "kb2" / "pad<id>"
var targets := {"kb1": 0, "kb2": 1}
var _seen := {}                      # 设备 → 已经加入（有过输入）
var _swap_prev := {}
var _pads: Array[int] = []


func _ready() -> void:
	_ensure_actions()
	_refresh_pads()
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: _refresh_pads())


## 键盘动作在代码里注册：如果项目设置里已经定义了同名动作，就尊重用户的改键
func _ensure_actions() -> void:
	for slot: String in KB_LAYOUTS:
		var layout: Dictionary = KB_LAYOUTS[slot]
		for act: String in layout:
			var action := "%s_%s" % [slot, act]
			if InputMap.has_action(action):
				continue
			InputMap.add_action(action, 0.5)
			for key: int in layout[act]:
				var ev := InputEventKey.new()
				ev.physical_keycode = key as Key
				InputMap.action_add_event(action, ev)


func _refresh_pads() -> void:
	_pads.clear()
	for d in Input.get_connected_joypads():
		_pads.append(d)
		var dev := "pad%d" % d
		if not targets.has(dev):
			targets[dev] = mini(_pads.size() - 1, frog_count - 1)
	_pads.sort()
	assignment_changed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var i := KB1_SELECT.find(k.physical_keycode)
	if i >= 0 and i < frog_count:
		_set_target("kb1", i)
		get_viewport().set_input_as_handled()
		return
	i = KB2_SELECT.find(k.physical_keycode)
	if i >= 0 and i < frog_count:
		_set_target("kb2", i)
		get_viewport().set_input_as_handled()


func _set_target(dev: String, idx: int) -> void:
	targets[dev] = idx
	_seen[dev] = true
	assignment_changed.emit()


## 这只蛙现在有没有被“别的已加入设备”控制
func _taken(idx: int, except: String) -> bool:
	for dev: String in targets:
		if dev != except and _seen.get(dev, false) and int(targets[dev]) == idx:
			return true
	return false


## 设备第一次有输入：如果它默认指向的蛙已经有人了，换到一只没人控制的
func _join(dev: String) -> void:
	_seen[dev] = true
	if _taken(int(targets.get(dev, 0)), dev):
		for i in frog_count:
			if not _taken(i, dev):
				targets[dev] = i
				break
	assignment_changed.emit()


## 换蛙：切到下一只没人控制的蛙
func swap(dev: String) -> void:
	var cur := int(targets.get(dev, 0))
	for step in range(1, frog_count + 1):
		var i := (cur + step) % frog_count
		if not _taken(i, dev):
			targets[dev] = i
			Sfx.play("beat", 1.6)
			assignment_changed.emit()
			return


## 每个物理帧开头调用一次：读设备、给每只青蛙写入本帧输入
func poll(frogs: Array) -> void:
	var states := {}
	if enabled:
		for slot: String in KB_LAYOUTS:
			states[slot] = _read_kb(slot)
		for dev_id in _pads:
			states["pad%d" % dev_id] = _read_pad(dev_id)
	for dev: String in states:
		var st: Array = states[dev]
		if not _seen.get(dev, false) and bool(st[3]):
			_join(dev)
		var sw := bool(st[4])
		if sw and not _swap_prev.get(dev, false) and _seen.get(dev, false):
			swap(dev)
		_swap_prev[dev] = sw
	for idx in frogs.size():
		var frog: Frog = frogs[idx]
		var move := Vector2.ZERO
		var jump := false
		var ability := false
		var connected := false
		for dev: String in states:
			if int(targets.get(dev, -1)) != idx or not _seen.get(dev, false):
				continue
			connected = true
			var st: Array = states[dev]
			var m: Vector2 = st[0]
			if m.length() > move.length():
				move = m
			jump = jump or bool(st[1])
			ability = ability or bool(st[2])
		frog.input.connected = connected
		frog.input.apply(move, jump, ability)


## [move, jump, ability, 有任何输入, 换蛙]
func _read_kb(slot: String) -> Array:
	var m := Vector2(Input.get_axis(slot + "_left", slot + "_right"), Input.get_axis(slot + "_up", slot + "_down"))
	var jump := Input.is_action_pressed(slot + "_jump")
	var ability := Input.is_action_pressed(slot + "_ability")
	var swp := Input.is_action_pressed(slot + "_swap")
	return [m, jump, ability, m.length() > 0.1 or jump or ability or swp, swp]


func _read_pad(dev: int) -> Array:
	var m := _pad_move(dev)
	var jump := Input.is_joy_button_pressed(dev, JOY_BUTTON_A)
	var ability := false
	for b: int in PAD_ABILITY:
		ability = ability or Input.is_joy_button_pressed(dev, b as JoyButton)
	var swp := false
	for b: int in PAD_SWAP:
		swp = swp or Input.is_joy_button_pressed(dev, b as JoyButton)
	return [m, jump, ability, m.length() > 0.3 or jump or ability or swp, swp]


func _pad_move(dev: int) -> Vector2:
	var stick := Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
	if stick.length() < STICK_DEADZONE:
		stick = Vector2.ZERO
	var dpad := Vector2(
		float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT)),
		float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP)))
	return dpad if dpad.length() > stick.length() else stick


## HUD 用：这只青蛙现在被哪些设备控制
func device_labels(idx: int) -> PackedStringArray:
	var out := PackedStringArray()
	var names := {"kb1": "键盘1", "kb2": "键盘2"}
	for dev: String in targets:
		if _seen.get(dev, false) and int(targets[dev]) == idx:
			out.append(names.get(dev, "手柄%d" % (_pads.find(int(dev.substr(3))) + 1)))
	return out
