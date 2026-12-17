class_name Ability
extends Node2D
## 能力组件基类。每只青蛙挂一个。
## 青蛙在 tick 里调用 ability.tick(delta)，能力通过 frog.input 读输入、改青蛙状态。
## 能力相关的额外绘制（舌头、气球外形）在能力自己的 _draw 里做。

var frog: Frog


func setup(owner_frog: Frog) -> void:
	frog = owner_frog
	z_index = 1
	_on_setup()


func _on_setup() -> void:
	pass


## 每物理帧调用；在 frog 自己移动之前执行（能力可改 frog.velocity / 状态）
func tick(_delta: float) -> void:
	pass


## frog 移动之后调用（需要用到最终位置的收尾，如舌头锚点、角力判定）
func post_move(_delta: float) -> void:
	pass


## HUD 底部提示这只蛙现在能干什么 / 正在干什么
func status_text() -> String:
	return ""


func is_busy() -> bool:
	return false


## 青蛙被钉住（frozen）时还要不要继续 tick（只有正在主持拔河的舌头需要）
func runs_when_frozen() -> bool:
	return false
