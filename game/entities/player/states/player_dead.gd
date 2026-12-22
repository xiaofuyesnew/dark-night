extends PlayerState

var _respawn_timer: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_respawn_timer = 1.6
	player.velocity = Vector2(-player.facing_dir * 160.0, -120.0)
	EventBus.combat_feedback.emit("YOU DIED — 即将于篝火重生", Color(0.95, 0.28, 0.3), player.global_position + Vector2(0, -110))


func physics_update(delta: float) -> void:
	_respawn_timer -= delta
	player.velocity.x = move_toward(player.velocity.x, 0.0, 600.0 * delta)
	player.apply_gravity(delta)
	player.perform_move_and_slide()

	if _respawn_timer <= 0.0:
		EventBus.room_reset_requested.emit()
