extends PlayerState


func enter(msg: Dictionary = {}) -> void:
	var is_double: bool = bool(msg.get("is_double", false))
	var is_wall_jump: bool = bool(msg.get("is_wall_jump", false))

	if is_wall_jump:
		var push_dir: int = int(msg.get("wall_normal_x", 1))
		player.velocity.x = float(push_dir) * player.config.wall_jump_velocity.x
		player.velocity.y = player.config.wall_jump_velocity.y
		player.set_facing(push_dir)
		player.wall_jump_lock_timer = player.config.wall_jump_lock_time
		AudioManager.play("jump", 0.08, 0.0)
	elif is_double:
		player.velocity.y = player.config.double_jump_velocity
		AudioManager.play("jump", 0.05, 1.0)
	else:
		player.velocity.y = player.config.jump_velocity
		AudioManager.play("jump", 0.06, -1.0)


func physics_update(delta: float) -> void:
	if player.try_consume_common_transitions():
		return

	# 可变跳跃高度：松开跳跃键立即截断上升速度
	if Input.is_action_just_released("jump") and player.velocity.y < 0.0:
		player.velocity.y *= player.config.jump_cut_multiplier

	var input_x: float = player.get_move_input_x()
	player.apply_horizontal_movement(delta, input_x)
	player.apply_gravity(delta)
	player.perform_move_and_slide()

	if player.is_on_floor():
		state_machine.transition_to("Idle" if absf(input_x) < 0.05 else "Run")
		return

	if player.velocity.y >= 0.0:
		state_machine.transition_to("Fall")
