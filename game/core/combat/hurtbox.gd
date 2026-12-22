class_name Hurtbox
extends Area2D

## 受击判定区：由宿主监听 incoming_hit 或直接调用宿主的 take_hit(damage, hitbox)

signal hit_received(damage: DamageData, hitbox: Hitbox, result: String)

var invulnerable: bool = false


func _ready() -> void:
	monitoring = false
	monitorable = true


func receive_hit(damage: DamageData, hitbox: Hitbox) -> String:
	if invulnerable:
		return "invulnerable"
	var host: Node = get_parent()
	var result: String = "hit"
	if host != null and host.has_method("handle_incoming_hit"):
		result = str(host.call("handle_incoming_hit", damage, hitbox))
	hit_received.emit(damage, hitbox, result)
	return result
