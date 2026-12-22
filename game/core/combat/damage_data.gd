class_name DamageData
extends Resource

## 统一伤害与战斗判定数据包（支撑普通攻击、弹反削韧、红光不可格挡技与处决）

@export var amount: int = 20
@export var posture_damage: float = 25.0
@export var knockback: Vector2 = Vector2(260.0, -90.0)
@export var hitstop_sec: float = 0.045
@export var parryable: bool = true
@export var is_unblockable: bool = false
@export var is_riposte: bool = false
@export var is_execution: bool = false

# 运行时填充字段（不序列化）
var source_node: Node = null
var source_position: Vector2 = Vector2.ZERO
var hit_direction: int = 1


func make_copy() -> DamageData:
	var copy := DamageData.new()
	copy.amount = amount
	copy.posture_damage = posture_damage
	copy.knockback = knockback
	copy.hitstop_sec = hitstop_sec
	copy.parryable = parryable
	copy.is_unblockable = is_unblockable
	copy.is_riposte = is_riposte
	copy.is_execution = is_execution
	copy.source_node = source_node
	copy.source_position = source_position
	copy.hit_direction = hit_direction
	return copy
