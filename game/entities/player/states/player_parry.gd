extends PlayerState

## 精准弹反状态：
## 0.00s ~ perfect_parry_window : 完美弹反（免伤+大削韧+回能+立即取消后摇+开放反击斩）
## ~ + guard_window             : 普通防御（大幅减伤容错）
## ~ + parry_recovery_time      : 收招硬直（防止无脑狂按）

var _elapsed: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_elapsed = 0.0
	player.parry_phase = "perfect"
	var input_x: float = Input.get_axis("move_left", "move_right")
	if absf(input_x) > 0.15:
		player.set_facing(1 if input_x > 0.0 else -1)
	if player.is_on_floor():
		player.velocity.x *= 0.25
	player.trigger_squash(Vector2(1.14, 0.88))
	AudioManager.play("slash", 0.12, -6.0)


func exit() -> void:
	player.parry_phase = "none"


func physics_update(delta: float) -> void:
	_elapsed += delta
	var t_perfect: float = player.config.perfect_parry_window
	var t_guard_end: float = t_perfect + player.config.guard_window
	var t_total: float = t_guard_end + player.config.parry_recovery_time

	if _elapsed < t_perfect:
		player.parry_phase = "perfect"
	elif _elapsed < t_guard_end:
		player.parry_phase = "guard"
	else:
		player.parry_phase = "recovery"

	# 看到红光技时允许在防御期间立即用冲刺撤离！
	if player.dash_buffer_timer > 0.0 and player.can_dash():
		player.dash_buffer_timer = 0.0
		state_machine.transition_to("Dash")
		return

	if player.is_on_floor():
		player.velocity.x = move_toward(player.velocity.x, 0.0, 1800.0 * delta)
	else:
		player.apply_horizontal_movement(delta, player.get_move_input_x(), 0.45)
	player.apply_gravity(delta)
	player.perform_move_and_slide()

	if _elapsed >= t_total:
		if player.is_on_floor():
			var ix: float = player.get_move_input_x()
			state_machine.transition_to("Run" if absf(ix) > 0.05 else "Idle")
		else:
			state_machine.transition_to("Fall")
