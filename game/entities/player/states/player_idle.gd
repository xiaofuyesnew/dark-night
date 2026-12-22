extends PlayerState


func enter(_msg: Dictionary = {}) -> void:
	player.parry_phase = "none"


func physics_update(delta: float) -> void:
	if player.try_consume_common_transitions():
		return

	var input_x: float = player.get_move_input_x()
	player.apply_horizontal_movement(delta, input_x)
	player.apply_gravity(delta)
	player.perform_move_and_slide()

	if not player.is_on_floor():
		state_machine.transition_to("Fall")
		return
	if absf(input_x) > 0.05:
		state_machine.transition_to("Run")
