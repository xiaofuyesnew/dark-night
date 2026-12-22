class_name SpikeHazard
extends Area2D

## 尖刺地形陷阱（验证 Hazard 碰撞层与玩家受击无敌帧）

@export var width: float = 160.0
@export var spike_height: float = 26.0
@export var damage_amount: int = 15


func _ready() -> void:
	collision_layer = 256 # Hazard
	collision_mask = 16   # PlayerHurtbox
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width - 8.0, spike_height)
	col.position = Vector2(width * 0.5, -spike_height * 0.5)
	col.shape = shape
	add_child(col)


func _on_area_entered(area: Area2D) -> void:
	if not (area is Hurtbox):
		return
	var dmg := DamageData.new()
	dmg.amount = damage_amount
	dmg.knockback = Vector2(0.0, -460.0)
	dmg.hitstop_sec = 0.05
	dmg.parryable = false
	dmg.is_unblockable = true
	dmg.source_node = self
	dmg.source_position = global_position + Vector2(width * 0.5, 0.0)
	dmg.hit_direction = 0
	(area as Hurtbox).receive_hit(dmg, null)


func _draw() -> void:
	var step: float = 20.0
	var count: int = maxi(1, int(width / step))
	for i in count:
		var x0: float = i * step
		draw_colored_polygon(PackedVector2Array([
			Vector2(x0, 0),
			Vector2(x0 + step * 0.5, -spike_height),
			Vector2(x0 + step, 0)
		]), Color(0.75, 0.22, 0.28))
		draw_line(Vector2(x0 + step * 0.5, -spike_height), Vector2(x0 + step, 0), Color(0.95, 0.62, 0.65), 1.5)
