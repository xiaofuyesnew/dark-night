extends PlayerState


func physics_update(delta: float) -> void:
	if player.try_consume_common_transitions():
		return

	var input_x: float = player.get_move_input_x()
	player.apply_horizontal_movement(delta, input_x)
	player.apply_gravity(delta)
	player.perform_move_and_slide()

	if player.is_on_floor():
		state_machine.transition_to("Idle" if absf(input_x) < 0.05 else "Run")
		return

	# 贴墙且朝墙方向推摇杆 -> 进入蹬墙滑行
	if player.has_ability("wall_jump") and player.velocity.y > 0.0:
		var wall_nx: int = player.get_wall_normal_x()
		if wall_nx != 0 and input_x * float(wall_nx) < -0.15:
			state_machine.transition_to("WallSlide", {"wall_normal_x": wall_nx})
