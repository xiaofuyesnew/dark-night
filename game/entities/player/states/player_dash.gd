extends PlayerState

var _timer: float = 0.0
var _dash_dir: int = 1


func enter(_msg: Dictionary = {}) -> void:
	_timer = player.config.dash_duration
	player.dash_cooldown_timer = player.config.dash_cooldown

	var input_x: float = Input.get_axis("move_left", "move_right")
	if absf(input_x) > 0.1:
		_dash_dir = 1 if input_x > 0.0 else -1
		player.set_facing(_dash_dir)
	else:
		_dash_dir = player.facing_dir

	player.velocity = Vector2(float(_dash_dir) * player.config.dash_speed, 0.0)
	# 冲刺期间给予短暂无敌帧，用于优雅闪避敌人的红光不可格挡技
	player.invuln_timer = maxf(player.invuln_timer, player.config.dash_duration + 0.03)
	player.hurtbox.invulnerable = true
	player.trigger_squash(Vector2(1.34, 0.76))
	if player.vfx_layer != null:
		player.vfx_layer.spawn_dust_puff(player.global_position + Vector2(0, -18), Vector2(-float(_dash_dir), -0.15), 7, 200.0, Color(0.62, 0.82, 1.0, 0.8))
	AudioManager.play("dash", 0.06, 0.0)


func physics_update(delta: float) -> void:
	_timer -= delta
	player.velocity.x = float(_dash_dir) * player.config.dash_speed
	player.velocity.y = 0.0
	player.perform_move_and_slide()
	player.spawn_dash_afterimage(delta)

	# 冲刺末段允许提前接弹反或攻击，保证高阶流畅度
	if _timer < 0.04 and player.parry_buffer_timer > 0.0:
		player.parry_buffer_timer = 0.0
		state_machine.transition_to("Parry")
		return

	if _timer <= 0.0:
		player.velocity.x *= 0.45
		if player.is_on_floor():
			var input_x: float = player.get_move_input_x()
			state_machine.transition_to("Run" if absf(input_x) > 0.05 else "Idle")
		else:
			state_machine.transition_to("Fall")
