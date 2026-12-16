class_name InputRouter
extends Node
## 把本机的键盘 / 手柄输入分配给各只青蛙，写进它们的 FrogInput。
##
## 默认分配：
##   键盘1（WASD 移动/瞄准，J 或 空格 跳，K 能力）→ 绿爸；数字键 1~4 切换控制哪只
##   键盘2（方向键，小键盘1 或 . 跳，小键盘2 或 / 能力）→ 粉妈；数字键 7 8 9 0 切换
##   手柄 n（左摇杆/十字键，A 跳，X / B / RB 能力）→ 第 n 只青蛙
## 多个设备指向同一只青蛙时输入合并，方便一个人调试。
## 联机期：远端玩家的输入不经过这里，由网络层直接 apply 到对应青蛙。

const STICK_DEADZONE := 0.25

const KB_LAYOUTS := {
	"kb1": {
		"left": [KEY_A], "right": [KEY_D], "up": [KEY_W], "down": [KEY_S],
		"jump": [KEY_J, KEY_SPACE], "ability": [KEY_K],
	},
	"kb2": {
		"left": [KEY_LEFT], "right": [KEY_RIGHT], "up": [KEY_UP], "down": [KEY_DOWN],
		"jump": [KEY_KP_1, KEY_PERIOD], "ability": [KEY_KP_2, KEY_SLASH],
	},
}
const KB1_SELECT := [KEY_1, KEY_2, KEY_3, KEY_4]
const KB2_SELECT := [KEY_7, KEY_8, KEY_9, KEY_0]
const PAD_ABILITY := [JOY_BUTTON_X, JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER]

signal assignment_changed

var frog_count := 4
var kb_target := {"kb1": 0, "kb2": 1}
var enabled := true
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
	_pads.sort()
	assignment_changed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var i := KB1_SELECT.find(k.physical_keycode)
	if i >= 0 and i < frog_count:
		kb_target["kb1"] = i
		assignment_changed.emit()
		get_viewport().set_input_as_handled()
		return
	i = KB2_SELECT.find(k.physical_keycode)
	if i >= 0 and i < frog_count:
		kb_target["kb2"] = i
		assignment_changed.emit()
		get_viewport().set_input_as_handled()


## 每个物理帧开头调用一次：给每只青蛙写入本帧输入
func poll(frogs: Array) -> void:
	for idx in frogs.size():
		var frog: Frog = frogs[idx]
		if not enabled:
			frog.input.clear()
			frog.input.connected = false
			continue
		var move := Vector2.ZERO
		var jump := false
		var ability := false
		var connected := false
		for slot: String in kb_target:
			if kb_target[slot] != idx:
				continue
			connected = true
			var m := Vector2(
				Input.get_axis(slot + "_left", slot + "_right"),
				Input.get_axis(slot + "_up", slot + "_down"))
			if m.length() > move.length():
				move = m
			jump = jump or Input.is_action_pressed(slot + "_jump")
			ability = ability or Input.is_action_pressed(slot + "_ability")
		if idx < _pads.size():
			var dev := _pads[idx]
			connected = true
			var m := _pad_move(dev)
			if m.length() > move.length():
				move = m
			jump = jump or Input.is_joy_button_pressed(dev, JOY_BUTTON_A)
			for b: int in PAD_ABILITY:
				ability = ability or Input.is_joy_button_pressed(dev, b as JoyButton)
		frog.input.connected = connected
		frog.input.apply(move, jump, ability)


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
	if kb_target["kb1"] == idx:
		out.append("键盘1")
	if kb_target["kb2"] == idx:
		out.append("键盘2")
	if idx < _pads.size():
		out.append("手柄%d" % (idx + 1))
	return out
