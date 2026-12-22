extends PlayerState

var _timer: float = 0.0


func enter(msg: Dictionary = {}) -> void:
	_timer = 0.24
	var kb: Vector2 = msg.get("knockback", Vector2(-player.facing_dir * 260.0, -140.0))
	player.velocity = kb


func physics_update(delta: float) -> void:
	_timer -= delta
	player.velocity.x = move_toward(player.velocity.x, 0.0, 900.0 * delta)
	player.apply_gravity(delta)
	player.perform_move_and_slide()

	if _timer <= 0.0:
		if player.is_on_floor():
			state_machine.transition_to("Idle")
		else:
			state_machine.transition_to("Fall")
