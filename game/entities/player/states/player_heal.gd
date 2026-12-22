extends PlayerState

var _timer: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_timer = player.config.heal_duration
	player.velocity.x = 0.0


func physics_update(delta: float) -> void:
	# 吟唱期间可随时用弹反或冲刺中断保命
	if player.parry_buffer_timer > 0.0:
		player.parry_buffer_timer = 0.0
		state_machine.transition_to("Parry")
		return
	if player.dash_buffer_timer > 0.0 and player.can_dash():
		player.dash_buffer_timer = 0.0
		state_machine.transition_to("Dash")
		return

	_timer -= delta
	player.apply_gravity(delta)
	player.perform_move_and_slide()

	if _timer <= 0.0:
		player.add_energy(-player.config.heal_energy_cost)
		player.hp = mini(player.config.max_hp, player.hp + player.config.heal_amount)
		EventBus.player_hp_changed.emit(player.hp, player.config.max_hp)
		AudioManager.play("heal", 0.03, 0.0)
		EventBus.combat_feedback.emit("+%d HP" % player.config.heal_amount, Color(0.45, 0.96, 0.68), player.global_position + Vector2(0, -100))
		state_machine.transition_to("Idle")
