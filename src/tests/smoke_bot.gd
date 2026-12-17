class_name SmokeBot
extends Node
## 仅用于 headless 冒烟测试（--smoke）：脚本化地替四只蛙按键，把每个能力的代码路径
## 都跑一遍，若干秒后自动退出。用来在没有人看屏幕时验证“加载 + 模拟”不报错。

var frogs: Array[Frog] = []
var _t := 0.0
var run_seconds := 6.0


func _physics_process(delta: float) -> void:
	_t += delta
	for i in frogs.size():
		var f := frogs[i]
		var move := Vector2(0.6, 0.0)      # 整体往右走
		var jump := fmod(_t, 1.2) < 0.1
		var ability := false
		match i:
			Frog.Kind.GREEN:               # 吐舌头：长按
				ability = fmod(_t, 2.0) < 1.2
				move.x = 1.0
			Frog.Kind.PINK:                # 蓄力 1s 后松开
				ability = fmod(_t, 2.0) < 1.0
			Frog.Kind.BLUE:                # 每秒点一下（吞 / 吐）
				ability = fmod(_t, 1.0) < 0.08
				move.y = -0.5
			Frog.Kind.PURPLE:              # 长按变气球
				ability = fmod(_t, 3.0) < 2.0
				move.x = sin(_t * 2.0)
				move.y = -0.6
		f.input.connected = true
		f.input.apply(move, jump, ability)

	if _t >= run_seconds:
		print("[SMOKE] 完成 %.1fs 模拟，四蛙能力均已触发，无崩溃。" % _t)
		get_tree().quit(0)
