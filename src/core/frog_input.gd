class_name FrogInput
extends RefCounted
## 一只青蛙在某一物理帧的输入快照。
##
## 青蛙只读这个对象，绝不直接读 Input —— 联机期房主把客户端发来的
## (move, jump_held, ability_held) 原样喂进 apply()，本地和联机走同一套逻辑。

var move := Vector2.ZERO        ## x: 左右 -1..1；y: 上 -1 / 下 +1（瞄准用）
var jump_held := false
var ability_held := false
var jump_pressed := false       ## 本帧刚按下（由 held 的变化推出来）
var ability_pressed := false
var ability_released := false
var connected := false          ## 有没有设备在控制这只青蛙


func apply(new_move: Vector2, jump: bool, ability: bool) -> void:
	jump_pressed = jump and not jump_held
	ability_pressed = ability and not ability_held
	ability_released = ability_held and not ability
	jump_held = jump
	ability_held = ability
	move = new_move.limit_length(1.0)


func clear() -> void:
	apply(Vector2.ZERO, false, false)


## 瞄准方向：有方向输入就用输入，否则用 fallback（一般是面朝方向）
func aim_or(fallback: Vector2) -> Vector2:
	if move.length() > 0.35:
		return move.normalized()
	return fallback.normalized()
