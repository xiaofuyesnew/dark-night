extends PlayerState

var _elapsed: float = 0.0
var _duration: float = 0.24
var _hitbox_start: float = 0.045
var _hitbox_end: float = 0.14
var _hitbox_active: bool = false
var _is_riposte: bool = false
var _damage_data: DamageData = null


func enter(_msg: Dictionary = {}) -> void:
	_elapsed = 0.0
	_hitbox_active = false

	var input_x: float = Input.get_axis("move_left", "move_right")
	if absf(input_x) > 0.15:
		player.set_facing(1 if input_x > 0.0 else -1)

	_is_riposte = player.riposte_ready_timer > 0.0
	_damage_data = DamageData.new()
	_damage_data.source_node = player
	_damage_data.source_position = player.global_position
	_damage_data.hit_direction = player.facing_dir

	if _is_riposte:
		# 弹反后的金色反击斩：快出招、高伤害、高架势削减、前踏突进
		player.riposte_ready_timer = 0.0
		_duration = 0.24
		_hitbox_start = 0.03
		_hitbox_end = 0.15
		_damage_data.amount = player.config.riposte_damage
		_damage_data.posture_damage = player.config.riposte_posture_damage
		_damage_data.knockback = Vector2(player.facing_dir * 340.0, -110.0)
		_damage_data.hitstop_sec = 0.075
		_damage_data.is_riposte = true
		player.visual_slash_style = 3
		player.velocity.x = float(player.facing_dir) * 320.0
		AudioManager.play("slash_heavy", 0.04, 1.0)
	else:
		var step: int = clampi(player.combo_step, 0, 2)
		_duration = 0.22 if step < 2 else 0.30
		_hitbox_start = 0.045
		_hitbox_end = 0.135 if step < 2 else 0.18
		_damage_data.amount = player.config.attack_damage[step]
		_damage_data.posture_damage = player.config.attack_posture_damage[step]
		_damage_data.knockback = Vector2(player.facing_dir * (210.0 if step < 2 else 340.0), -80.0)
		_damage_data.hitstop_sec = 0.042 if step < 2 else 0.065
		player.visual_slash_style = step
		player.combo_step = (step + 1) % 3
		player.combo_reset_timer = player.config.combo_reset_time
		if player.is_on_floor():
			player.velocity.x = float(player.facing_dir) * (150.0 if step < 2 else 230.0)
		AudioManager.play("slash_heavy" if step == 2 else "slash", 0.08, 0.0)

	player.visual_slash_duration = _hitbox_end - _hitbox_start + 0.05
	player.visual_slash_timer = player.visual_slash_duration
	player.trigger_squash(Vector2(1.18, 0.88) if _is_riposte else Vector2(1.12, 0.92))


func exit() -> void:
	if _hitbox_active:
		player.sword_hitbox.deactivate()
		_hitbox_active = false


func physics_update(delta: float) -> void:
	_elapsed += delta

	# 精准弹反流核心爽感：挥剑后摇甚至前摇早期均可随时取消进入弹反（防御取消！）
	if player.parry_buffer_timer > 0.0 and _elapsed >= 0.04:
		player.parry_buffer_timer = 0.0
		state_machine.transition_to("Parry")
		return

	if player.dash_buffer_timer > 0.0 and player.can_dash() and _elapsed >= _hitbox_start:
		player.dash_buffer_timer = 0.0
		state_machine.transition_to("Dash")
		return

	if not _hitbox_active and _elapsed >= _hitbox_start and _elapsed < _hitbox_end:
		_hitbox_active = true
		_damage_data.source_position = player.global_position
		player.sword_hitbox.activate(_damage_data)
	elif _hitbox_active and _elapsed >= _hitbox_end:
		_hitbox_active = false
		player.sword_hitbox.deactivate()

	# 空中保留轻微水平操控，地面缓慢摩擦停步
	if player.is_on_floor():
		player.velocity.x = move_toward(player.velocity.x, 0.0, 1400.0 * delta)
	else:
		player.apply_horizontal_movement(delta, player.get_move_input_x(), 0.78)
	player.apply_gravity(delta)
	player.perform_move_and_slide()

	# 收招窗内支持预输入无缝衔接下一段连招
	if _elapsed >= _duration - 0.04 and player.attack_buffer_timer > 0.0:
		player.attack_buffer_timer = 0.0
		state_machine.transition_to("Attack")
		return

	if _elapsed >= _duration:
		if player.is_on_floor():
			var ix: float = player.get_move_input_x()
			state_machine.transition_to("Run" if absf(ix) > 0.05 else "Idle")
		else:
			state_machine.transition_to("Fall")
