extends PlayerState

var _wall_normal_x: int = 1


func enter(msg: Dictionary = {}) -> void:
	_wall_normal_x = int(msg.get("wall_normal_x", player.get_wall_normal_x()))
	if _wall_normal_x != 0:
		player.set_facing(-_wall_normal_x)


func physics_update(delta: float) -> void:
	# 优先检查蹬墙跳
	if player.jump_buffer_timer > 0.0:
		player.jump_buffer_timer = 0.0
		state_machine.transition_to("Jump", {
			"is_wall_jump": true,
			"wall_normal_x": _wall_normal_x
		})
		return

	if player.dash_buffer_timer > 0.0 and player.can_dash():
		player.dash_buffer_timer = 0.0
		player.set_facing(_wall_normal_x)
		state_machine.transition_to("Dash")
		return

	var input_x: float = player.get_move_input_x()
	# 朝墙方向施加极小吸附力保持 is_on_wall() 稳定
	player.velocity.x = -float(_wall_normal_x) * 45.0
	player.velocity.y = minf(player.velocity.y + player.config.gravity_fall * 0.45 * delta, player.config.wall_slide_speed)
	player.perform_move_and_slide()
	player.spawn_wall_slide_sparks(delta, _wall_normal_x)

	if player.is_on_floor():
		state_machine.transition_to("Idle")
		return

	var current_nx: int = player.get_wall_normal_x()
	if current_nx == 0 or input_x * float(_wall_normal_x) > 0.25:
		state_machine.transition_to("Fall")
