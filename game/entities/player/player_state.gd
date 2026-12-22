class_name PlayerState
extends State

## 玩家状态专用基类（强类型持有 Player 引用）

var player: Player = null


func _ready() -> void:
	var sm: Node = get_parent()
	if sm != null and sm.get_parent() is Player:
		player = sm.get_parent() as Player
