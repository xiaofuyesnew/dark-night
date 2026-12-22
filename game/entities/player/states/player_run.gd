extends PlayerState

var _last_dir: int = 0


func enter(_msg: Dictionary = {}) -> void:
	_last_dir = player.facing_dir
	player.trigger_squash(Vector2(1.12, 0.90))
	if player.vfx_layer != null:
		player.vfx_layer.spawn_dust_puff(player.global_position, Vector2(-float(player.facing_dir), -0.3), 4, 115.0)


func physics_update(delta: float) -> void:
	if player.try_consume_common_transitions():
		return

	var input_x: float = player.get_move_input_x()
	# 急停折返转向时脚下激起明显的急刹烟尘
	if absf(input_x) > 0.2:
		var want_dir: int = 1 if input_x > 0.0 else -1
		if _last_dir != 0 and want_dir != _last_dir and absf(player.velocity.x) > 180.0:
			player.trigger_squash(Vector2(1.14, 0.88))
			if player.vfx_layer != null:
				player.vfx_layer.spawn_dust_puff(player.global_position, Vector2(float(_last_dir), -0.35), 5, 130.0)
		_last_dir = want_dir

	player.apply_horizontal_movement(delta, input_x)
	player.apply_gravity(delta)
	player.perform_move_and_slide()

	if not player.is_on_floor():
		state_machine.transition_to("Fall")
		return
	if absf(input_x) <= 0.05 and absf(player.velocity.x) < 12.0:
		state_machine.transition_to("Idle")
