@tool
class_name Player
extends CharacterBody2D

## Dark Knight 玩家控制器：整合 3C 物理手感、输入缓冲、顶角修正、精准弹反与程序化骑士白盒表现

const BODY_WIDTH: float = 38.0
const BODY_HEIGHT: float = 92.0

@export var config: PlayerConfig

# 节点引用
@onready var state_machine: StateMachine = $StateMachine
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var sword_hitbox: Hitbox = $SwordHitbox
@onready var sword_shape: CollisionShape2D = $SwordHitbox/CollisionShape2D

# 运行时属性
var hp: int = 100
var energy: float = 40.0
var facing_dir: int = 1

# 能力解锁开关（支持 Debug HUD 实时切换体验类恶魔城能力锁！）
var abilities: Dictionary = {
	"dash": true,
	"wall_jump": true,
	"double_jump": true
}

# 3C 辅助计时器
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var attack_buffer_timer: float = 0.0
var parry_buffer_timer: float = 0.0
var dash_buffer_timer: float = 0.0

var dash_cooldown_timer: float = 0.0
var air_jumps_remaining: int = 0
var wall_jump_lock_timer: float = 0.0
var drop_through_timer: float = 0.0
var invuln_timer: float = 0.0

# 战斗连段与弹反状态
var combo_step: int = 0
var combo_reset_timer: float = 0.0
var riposte_ready_timer: float = 0.0
var parry_phase: String = "none" # "none" | "perfect" | "guard" | "recovery"

# 视觉与动画辅助
var visual_slash_timer: float = 0.0
var visual_slash_duration: float = 0.14
var visual_slash_style: int = 0 # 0/1/2 连段, 3 反击金斩, 4 处决红斩
var visual_flash_timer: float = 0.0
var squash_scale: Vector2 = Vector2.ONE
var body_lean: float = 0.0
var anim_time: float = 0.0
var run_cycle: float = 0.0
var _last_step_half: int = 0
var _max_fall_vy: float = 0.0
var _was_on_floor: bool = false
var _cape_points: Array[Vector2] = []
var _afterimage_timer: float = 0.0
var _wall_spark_timer: float = 0.0

var vfx_layer: CombatVFX = null


func _ready() -> void:
	if Engine.is_editor_hint():
		_init_cape()
		queue_redraw()
		return
	if config == null:
		config = PlayerConfig.new()
	hp = config.max_hp
	energy = 45.0
	_init_cape()

	sword_hitbox.hit_connected.connect(_on_sword_hit_connected)
	state_machine.transitioned.connect(_on_state_transitioned)
	EventBus.ability_toggled.connect(_on_ability_toggled)

	EventBus.player_hp_changed.emit(hp, config.max_hp)
	EventBus.player_energy_changed.emit(energy, config.max_energy)


func _init_cape() -> void:
	_cape_points.clear()
	for i in 5:
		_cape_points.append(global_position + Vector2(-facing_dir * i * 10.0, -72.0 + i * 14.0))


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event.is_action_pressed("jump"):
		jump_buffer_timer = config.jump_buffer_time
	if event.is_action_pressed("attack"):
		attack_buffer_timer = config.attack_buffer_time
	if event.is_action_pressed("parry"):
		parry_buffer_timer = config.parry_buffer_time
	if event.is_action_pressed("dash"):
		dash_buffer_timer = config.dash_buffer_time


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	# 递减所有缓冲与冷却计时器
	coyote_timer = maxf(0.0, coyote_timer - delta)
	jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
	attack_buffer_timer = maxf(0.0, attack_buffer_timer - delta)
	parry_buffer_timer = maxf(0.0, parry_buffer_timer - delta)
	dash_buffer_timer = maxf(0.0, dash_buffer_timer - delta)
	dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)
	wall_jump_lock_timer = maxf(0.0, wall_jump_lock_timer - delta)
	riposte_ready_timer = maxf(0.0, riposte_ready_timer - delta)
	visual_slash_timer = maxf(0.0, visual_slash_timer - delta)
	visual_flash_timer = maxf(0.0, visual_flash_timer - delta)

	if combo_reset_timer > 0.0:
		combo_reset_timer = maxf(0.0, combo_reset_timer - delta)
		if combo_reset_timer <= 0.0:
			combo_step = 0

	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
		hurtbox.invulnerable = invuln_timer > 0.0

	if drop_through_timer > 0.0:
		drop_through_timer = maxf(0.0, drop_through_timer - delta)
		if drop_through_timer <= 0.0:
			set_collision_mask_value(2, true)

	# 落地刷新土狼时间、二段跳次数，并按坠落速度触发挤压拉伸与冲击烟尘
	if is_on_floor():
		if not _was_on_floor:
			var impact_ratio: float = clampf(_max_fall_vy / 920.0, 0.25, 1.0)
			trigger_squash(Vector2(1.0 + 0.30 * impact_ratio, 1.0 - 0.26 * impact_ratio))
			if _max_fall_vy > 720.0:
				AudioManager.play("land_heavy", 0.06, -1.0)
				EventBus.camera_shake_requested.emit(4.2, 0.10, Vector2.DOWN)
			else:
				AudioManager.play("land", 0.08, -4.0)
			if vfx_layer != null:
				vfx_layer.spawn_dust_puff(global_position, Vector2(-0.9, -0.25), int(3 + impact_ratio * 4), 125.0 + impact_ratio * 80.0)
				vfx_layer.spawn_dust_puff(global_position, Vector2(0.9, -0.25), int(3 + impact_ratio * 4), 125.0 + impact_ratio * 80.0)
			_max_fall_vy = 0.0
		coyote_timer = config.coyote_time
		air_jumps_remaining = 1 if has_ability("double_jump") else 0
	else:
		_max_fall_vy = maxf(_max_fall_vy, velocity.y)
	_was_on_floor = is_on_floor()

	_update_procedural_anim(delta)
	_update_cape(delta)
	queue_redraw()


func has_ability(ability_name: String) -> bool:
	return bool(abilities.get(ability_name, false))


func get_move_input_x() -> float:
	if wall_jump_lock_timer > 0.0:
		return 0.0
	return Input.get_axis("move_left", "move_right")


func set_facing(dir: int) -> void:
	if dir != 0 and dir != facing_dir:
		facing_dir = dir
		sword_hitbox.scale.x = float(facing_dir)


func apply_horizontal_movement(delta: float, input_x: float, speed_mult: float = 1.0) -> void:
	var target_speed: float = input_x * config.move_speed * speed_mult
	if not is_on_floor() and absf(velocity.y) < config.apex_velocity_threshold:
		target_speed *= config.apex_speed_bonus

	var accel_time: float
	if is_on_floor():
		accel_time = config.ground_accel_time if absf(input_x) > 0.01 else config.ground_decel_time
	else:
		accel_time = config.air_accel_time if absf(input_x) > 0.01 else config.air_decel_time

	var rate: float = config.move_speed / maxf(accel_time, 0.005)
	velocity.x = move_toward(velocity.x, target_speed, rate * delta)

	if absf(input_x) > 0.05 and wall_jump_lock_timer <= 0.0:
		set_facing(1 if input_x > 0.0 else -1)


func apply_gravity(delta: float, mult: float = 1.0) -> void:
	var grav: float = config.gravity_rise if velocity.y < 0.0 else config.gravity_fall
	if absf(velocity.y) < config.apex_velocity_threshold:
		grav *= config.apex_gravity_multiplier
	velocity.y = minf(velocity.y + grav * mult * delta, config.max_fall_speed)


func perform_move_and_slide() -> void:
	# 上升时执行顶角修正，避免极限跳跃擦碰天花板边角卡死
	if velocity.y < 0.0:
		_try_corner_correction()
	move_and_slide()


func _try_corner_correction() -> void:
	var space := get_world_2d().direct_space_state
	var probe_y: float = global_position.y - BODY_HEIGHT - 4.0
	var half_w: float = BODY_WIDTH * 0.5
	var cc: float = config.corner_correction_px

	# 仅检测 Layer 1 (WorldSolid)
	var left_outer := _ray_hit_solid(space, Vector2(global_position.x - half_w + 1.0, global_position.y - BODY_HEIGHT + 4.0), Vector2(global_position.x - half_w + 1.0, probe_y))
	var left_inner := _ray_hit_solid(space, Vector2(global_position.x - half_w + cc, global_position.y - BODY_HEIGHT + 4.0), Vector2(global_position.x - half_w + cc, probe_y))
	var right_outer := _ray_hit_solid(space, Vector2(global_position.x + half_w - 1.0, global_position.y - BODY_HEIGHT + 4.0), Vector2(global_position.x + half_w - 1.0, probe_y))
	var right_inner := _ray_hit_solid(space, Vector2(global_position.x + half_w - cc, global_position.y - BODY_HEIGHT + 4.0), Vector2(global_position.x + half_w - cc, probe_y))

	if left_outer and not left_inner and not right_outer:
		global_position.x += cc * 0.65
	elif right_outer and not right_inner and not left_outer:
		global_position.x -= cc * 0.65


func _ray_hit_solid(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, 1)
	query.exclude = [get_rid()]
	return not space.intersect_ray(query).is_empty()


func can_dash() -> bool:
	return has_ability("dash") and dash_cooldown_timer <= 0.0


func try_consume_common_transitions() -> bool:
	# 优先级：弹反 > 冲刺 > 攻击/处决 > 治疗 > 跳跃/下穿
	if parry_buffer_timer > 0.0:
		parry_buffer_timer = 0.0
		state_machine.transition_to("Parry")
		return true

	if dash_buffer_timer > 0.0 and can_dash():
		dash_buffer_timer = 0.0
		state_machine.transition_to("Dash")
		return true

	if attack_buffer_timer > 0.0:
		attack_buffer_timer = 0.0
		var staggered: EnemyBase = find_executable_enemy()
		if staggered != null:
			_execute_enemy(staggered)
			return true
		state_machine.transition_to("Attack")
		return true

	if is_on_floor() and Input.is_action_just_pressed("heal") and hp < config.max_hp and energy >= config.heal_energy_cost:
		state_machine.transition_to("Heal")
		return true

	if jump_buffer_timer > 0.0:
		# 下 + 跳 穿透单向平台
		if is_on_floor() and Input.is_action_pressed("move_down") and _is_standing_on_oneway():
			jump_buffer_timer = 0.0
			drop_through_timer = 0.18
			set_collision_mask_value(2, false)
			global_position.y += 4.0
			state_machine.transition_to("Fall")
			return true

		if coyote_timer > 0.0:
			jump_buffer_timer = 0.0
			coyote_timer = 0.0
			state_machine.transition_to("Jump", {"is_double": false})
			return true
		elif air_jumps_remaining > 0:
			jump_buffer_timer = 0.0
			air_jumps_remaining -= 1
			state_machine.transition_to("Jump", {"is_double": true})
			return true

	return false


func _is_standing_on_oneway() -> bool:
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -4), global_position + Vector2(0, 10), 2)
	q.exclude = [get_rid()]
	return not space.intersect_ray(q).is_empty()


func get_wall_normal_x() -> int:
	if not is_on_wall():
		return 0
	var n: Vector2 = get_wall_normal()
	if absf(n.x) > 0.7:
		return 1 if n.x > 0.0 else -1
	return 0


func add_energy(amount: float) -> void:
	energy = clampf(energy + amount, 0.0, config.max_energy)
	EventBus.player_energy_changed.emit(energy, config.max_energy)


func restore_full() -> void:
	hp = config.max_hp
	energy = config.max_energy
	invuln_timer = 0.0
	hurtbox.invulnerable = false
	parry_phase = "none"
	velocity = Vector2.ZERO
	EventBus.player_hp_changed.emit(hp, config.max_hp)
	EventBus.player_energy_changed.emit(energy, config.max_energy)
	if state_machine.get_current_state_name() == "Dead":
		state_machine.transition_to("Idle")
		EventBus.player_respawned.emit()


func find_executable_enemy() -> EnemyBase:
	var nearest: EnemyBase = null
	var min_dist: float = 148.0
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyBase:
			var enemy := node as EnemyBase
			if enemy.is_staggered and not enemy.is_dead:
				var d: float = global_position.distance_to(enemy.global_position)
				if d < min_dist:
					min_dist = d
					nearest = enemy
	return nearest


func _execute_enemy(enemy: EnemyBase) -> void:
	# 瞬间贴近并触发高额处决重斩
	var side: int = -1 if global_position.x < enemy.global_position.x else 1
	set_facing(-side)
	global_position.x = enemy.global_position.x + side * 66.0
	velocity = Vector2.ZERO
	invuln_timer = 0.45
	hurtbox.invulnerable = true

	var dmg := DamageData.new()
	dmg.amount = config.execution_damage
	dmg.posture_damage = 0.0
	dmg.knockback = Vector2(facing_dir * 420.0, -180.0)
	dmg.hitstop_sec = 0.13
	dmg.is_execution = true
	dmg.source_node = self
	dmg.source_position = global_position
	dmg.hit_direction = facing_dir

	enemy.receive_execution(dmg)
	add_energy(35.0)
	visual_slash_style = 4
	visual_slash_duration = 0.24
	visual_slash_timer = 0.24
	AudioManager.play("execute", 0.04, 2.0)
	EventBus.hitstop_requested.emit(0.13, 0.03)
	EventBus.camera_shake_requested.emit(16.0, 0.26, Vector2(facing_dir, 0.2))
	EventBus.enemy_executed.emit(enemy, enemy.global_position + Vector2(0, -48))
	state_machine.transition_to("Idle")


func handle_incoming_hit(damage: DamageData, _hitbox: Hitbox) -> String:
	if state_machine.get_current_state_name() == "Dead":
		return "ignored"
	if invuln_timer > 0.0:
		return "invulnerable"

	var impact_pos: Vector2 = global_position + Vector2(facing_dir * 26.0, -52.0)

	# 1. 红光不可格挡技：无视普通防御与常规弹反，必须靠冲刺无敌帧或跳跃闪避！
	if damage.is_unblockable:
		EventBus.combat_feedback.emit("红光技不可格挡! [Shift冲刺闪避]", Color(1.0, 0.28, 0.28), global_position + Vector2(0, -108))
		_apply_damage(damage)
		return "unblockable_hit"

	# 2. 完美弹反窗口
	if parry_phase == "perfect" and damage.parryable:
		# 自动转向攻击源方向
		if damage.source_position != Vector2.ZERO:
			set_facing(1 if damage.source_position.x >= global_position.x else -1)
		add_energy(config.parry_energy_gain)
		riposte_ready_timer = config.riposte_ready_window
		parry_phase = "none"
		velocity.x = -facing_dir * 110.0

		AudioManager.play("parry", 0.05, 2.0)
		EventBus.hitstop_requested.emit(0.095, 0.03)
		EventBus.camera_shake_requested.emit(11.0, 0.18, Vector2(-facing_dir, 0.0))
		EventBus.parry_landed.emit(impact_pos, damage.source_node)

		if damage.source_node != null and damage.source_node.has_method("on_parried"):
			damage.source_node.call("on_parried", config.parry_posture_inflict, self)

		# 完美弹反瞬间取消后摇，立刻回到可行动态以支持秒接连弹或反击！
		state_machine.transition_to("Idle" if is_on_floor() else "Fall")
		return "parried"

	# 3. 普通防御容错窗口
	if parry_phase == "guard":
		var reduced: int = maxi(1, int(roundf(float(damage.amount) * (1.0 - config.guard_damage_reduction))))
		hp = maxi(1, hp - reduced) # 普通防御不致死，给动作博弈留一线生机
		EventBus.player_hp_changed.emit(hp, config.max_hp)
		velocity.x = -facing_dir * 260.0
		AudioManager.play("guard", 0.06, 0.0)
		EventBus.hitstop_requested.emit(0.045, 0.08)
		EventBus.camera_shake_requested.emit(5.5, 0.12, Vector2(-facing_dir, 0.0))
		EventBus.guard_landed.emit(impact_pos, damage.source_node)
		invuln_timer = 0.24
		hurtbox.invulnerable = true
		return "guarded"

	# 4. 正常受击
	_apply_damage(damage)
	return "hit"


func _apply_damage(damage: DamageData) -> void:
	hp = maxi(0, hp - damage.amount)
	EventBus.player_hp_changed.emit(hp, config.max_hp)
	visual_flash_timer = 0.14
	AudioManager.play("hurt", 0.06, 1.0)
	EventBus.hitstop_requested.emit(0.065, 0.05)
	EventBus.camera_shake_requested.emit(10.0, 0.22, Vector2(damage.hit_direction, 0.2))

	if hp <= 0:
		state_machine.transition_to("Dead")
		EventBus.player_died.emit()
		return

	invuln_timer = config.hurt_invuln_time
	hurtbox.invulnerable = true
	var kb_dir: int = damage.hit_direction if damage.hit_direction != 0 else -facing_dir
	state_machine.transition_to("Hurt", {
		"knockback": Vector2(kb_dir * absf(damage.knockback.x), damage.knockback.y)
	})


func _on_sword_hit_connected(target_hurtbox: Hurtbox, result: String) -> void:
	if result != "hit":
		return
	var target: Node = target_hurtbox.get_parent()
	add_energy(10.0)
	var is_riposte: bool = sword_hitbox.damage_data.is_riposte
	AudioManager.play("hit", 0.08, 1.0 if is_riposte else 0.0)
	EventBus.hitstop_requested.emit(sword_hitbox.damage_data.hitstop_sec, 0.05)
	EventBus.camera_shake_requested.emit(8.0 if is_riposte else 4.5, 0.12, Vector2(facing_dir, 0.0))
	var hit_pos: Vector2 = target_hurtbox.global_position if target_hurtbox is Node2D else global_position
	EventBus.attack_hit.emit(hit_pos, target, sword_hitbox.damage_data.amount, is_riposte)


func _on_state_transitioned(_old_name: String, new_name: String) -> void:
	EventBus.player_state_changed.emit(new_name)


func _on_ability_toggled(ability_name: String, enabled: bool) -> void:
	abilities[ability_name] = enabled


func trigger_squash(target_scale: Vector2) -> void:
	squash_scale = target_scale


func spawn_dash_afterimage(delta: float) -> void:
	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = 0.028
		if vfx_layer != null:
			vfx_layer.spawn_knight_afterimage(global_position, facing_dir, body_lean, squash_scale, Color(0.55, 0.78, 1.0, 0.92))


func spawn_wall_slide_sparks(delta: float, wall_normal_x: int) -> void:
	_wall_spark_timer -= delta
	if _wall_spark_timer <= 0.0:
		_wall_spark_timer = 0.075
		if vfx_layer != null:
			var wall_x: float = -float(wall_normal_x) * (BODY_WIDTH * 0.5 + 2.0)
			vfx_layer.spawn_wall_spark(global_position + Vector2(wall_x, -54.0), wall_normal_x, 2)


func _update_procedural_anim(delta: float) -> void:
	anim_time += delta
	# 挤压拉伸弹簧快速柔和回弹至 (1, 1)
	squash_scale = squash_scale.lerp(Vector2.ONE, 1.0 - exp(-15.0 * delta))

	var state_name: String = state_machine.get_current_state_name() if state_machine != null else "Idle"
	var target_lean: float = 0.0

	match state_name:
		"Run":
			var speed_ratio: float = clampf(absf(velocity.x) / maxf(config.move_speed, 1.0), 0.25, 1.25)
			target_lean = float(facing_dir) * 0.21 * speed_ratio
			run_cycle += delta * (13.5 * speed_ratio)
			var step_half: int = int(floor(run_cycle / PI))
			if step_half != _last_step_half:
				_last_step_half = step_half
				AudioManager.play("footstep", 0.14, -9.0)
				if vfx_layer != null:
					vfx_layer.spawn_dust_puff(global_position + Vector2(-facing_dir * 6.0, 0.0), Vector2(-float(facing_dir) * 0.85, -0.35), 3, 85.0)
		"Dash":
			target_lean = float(facing_dir) * 0.38
		"Jump":
			target_lean = float(facing_dir) * (0.06 if absf(velocity.x) > 40.0 else -0.05)
		"Fall":
			target_lean = float(facing_dir) * clampf(velocity.x / 1800.0, -0.14, 0.14)
		"WallSlide":
			target_lean = -float(facing_dir) * 0.12
		"Attack":
			target_lean = float(facing_dir) * 0.24
		"Parry":
			target_lean = -float(facing_dir) * 0.10
		"Hurt":
			target_lean = -float(facing_dir) * 0.28
		"Heal":
			target_lean = float(facing_dir) * 0.08
		_:
			# Idle 状态平滑复位步态周期
			run_cycle = 0.0
			_last_step_half = 0

	body_lean = lerpf(body_lean, target_lean, 1.0 - exp(-16.0 * delta))


func _update_cape(delta: float) -> void:
	if _cape_points.is_empty():
		return
	var anchor: Vector2 = global_position + Vector2(-facing_dir * 8.0, -72.0)
	_cape_points[0] = anchor
	# 跑步水平翻飞，下落时气流把披风剧烈向上吹卷，起跳时被向下拽拉
	var wind_x: float = -facing_dir * (95.0 + absf(velocity.x) * 0.42)
	var wind_y: float = 115.0 - velocity.y * 0.36
	if is_on_floor() and absf(velocity.x) < 20.0:
		wind_x += sin(anim_time * 2.4) * 18.0
	var wind := Vector2(wind_x, wind_y)
	var wind_dir: Vector2 = wind.normalized() if wind.length_squared() > 1.0 else Vector2(-facing_dir, 1.0).normalized()
	for i in range(1, _cape_points.size()):
		var prev: Vector2 = _cape_points[i - 1]
		var flutter: float = sin(anim_time * 11.0 - float(i) * 1.1) * (3.5 if absf(velocity.x) > 40.0 or not is_on_floor() else 1.2)
		var target: Vector2 = prev + wind_dir * 16.5 + Vector2(0.0, flutter)
		_cape_points[i] = _cape_points[i].lerp(target, clampf(delta * 20.0, 0.0, 1.0))
		var diff: Vector2 = _cape_points[i] - prev
		if diff.length() > 18.5:
			_cape_points[i] = prev + diff.normalized() * 18.5


func _draw_leg(hip: Vector2, foot: Vector2, knee_bend_dir: float, thigh_col: Color, shin_col: Color, trim_col: Color) -> void:
	var mid: Vector2 = (hip + foot) * 0.5
	var dist: float = hip.distance_to(foot)
	var bend: float = clampf(16.0 - dist * 0.28, 3.0, 12.0)
	var knee: Vector2 = mid + Vector2(knee_bend_dir * bend, -2.0)
	draw_line(hip, knee, thigh_col, 9.0)
	draw_line(knee, foot, shin_col, 8.0)
	draw_line(knee, foot, trim_col, 2.0)
	# 尖头骑士战靴
	draw_line(foot, foot + Vector2(float(facing_dir) * 8.0, 0.0), shin_col, 6.0)


func _draw() -> void:
	if _cape_points.is_empty():
		_init_cape()
	var blink_alpha: float = 1.0
	if invuln_timer > 0.0 and int(Time.get_ticks_msec() / 55) % 2 == 0:
		blink_alpha = 0.42

	var state_name: String = state_machine.get_current_state_name() if state_machine != null else "Idle"
	var f: float = float(facing_dir)
	var is_apex: bool = not is_on_floor() and absf(velocity.y) < config.apex_velocity_threshold

	# 1. 飘动暗红骑士披风（逐段绘制流线披风条带，杜绝高速转向时的多边形自相交三角剖分报错）
	if _cape_points.size() >= 2:
		var cape_col := Color(0.58, 0.11, 0.18, 0.92 * blink_alpha)
		var cape_edge := Color(0.76, 0.20, 0.28, 0.85 * blink_alpha)
		for i in range(_cape_points.size() - 1):
			var p0: Vector2 = to_local(_cape_points[i])
			var p1: Vector2 = to_local(_cape_points[i + 1])
			var w: float = 14.0 + float(i) * 4.2
			draw_line(p0, p1, cape_col, w, true)
			draw_circle(p1, w * 0.48, cape_col)
			draw_line(p0 + Vector2(0.0, -w * 0.45), p1 + Vector2(0.0, -w * 0.45), cape_edge, 2.0, true)

	# 2. 应用以脚底 (0, 0) 为锚点的挤压拉伸变形，让起跳拉伸/落地压缩脚掌牢牢贴地
	draw_set_transform(Vector2.ZERO, 0.0, squash_scale)

	var body_col: Color = Color(1.0, 1.0, 1.0, 1.0) if visual_flash_timer > 0.0 else Color(0.16, 0.19, 0.27, blink_alpha)
	var back_limb_col := Color(0.10, 0.12, 0.18, blink_alpha)
	var front_shin_col := Color(0.32, 0.37, 0.49, blink_alpha)
	var trim_col := Color(0.76, 0.82, 0.92, blink_alpha)

	# 根据动作状态计算躯干上下律动 & 前后双脚位置
	var bob_y: float = 0.0
	var hip_y: float = -34.0
	var back_foot := Vector2(-f * 8.0, -2.0)
	var front_foot := Vector2(f * 9.0, -2.0)

	match state_name:
		"Idle":
			bob_y = sin(anim_time * 2.8) * 2.2
			back_foot = Vector2(-f * 8.0, -2.0)
			front_foot = Vector2(f * 10.0, -2.0)
		"Run":
			# 明显双倍频跑步上下颠簸 + 高辨识度前后大步交替！
			bob_y = -absf(sin(run_cycle)) * 6.0 + 1.5
			var f_swing: float = sin(run_cycle)
			var b_swing: float = sin(run_cycle + PI)
			front_foot = Vector2(f * f_swing * 21.0, minf(-2.0, cos(run_cycle) * 16.0 - 2.0))
			back_foot = Vector2(f * b_swing * 21.0, minf(-2.0, cos(run_cycle + PI) * 16.0 - 2.0))
		"Jump":
			if is_apex:
				bob_y = -4.0
				front_foot = Vector2(f * 10.0, -17.0)
				back_foot = Vector2(-f * 10.0, -14.0)
			else:
				# 起跳上升：前膝高抬、后腿蹬伸，剪影极其鲜明
				bob_y = -5.0
				front_foot = Vector2(f * 12.0, -25.0)
				back_foot = Vector2(-f * 12.0, -3.0)
		"Fall":
			if is_apex:
				bob_y = -3.0
				front_foot = Vector2(f * 10.0, -16.0)
				back_foot = Vector2(-f * 9.0, -14.0)
			else:
				# 急速下落：前腿下探准备着陆、后腿微屈上提
				bob_y = -2.0
				front_foot = Vector2(f * 11.0, -3.0)
				back_foot = Vector2(-f * 14.0, -19.0)
		"WallSlide":
			bob_y = 2.0
			front_foot = Vector2(f * 14.0, -22.0)
			back_foot = Vector2(f * 6.0, -6.0)
		"Dash":
			bob_y = 5.0
			front_foot = Vector2(f * 16.0, -14.0)
			back_foot = Vector2(-f * 26.0, -10.0)
		"Attack":
			bob_y = 2.0
			front_foot = Vector2(f * 17.0, -2.0)
			back_foot = Vector2(-f * 15.0, -2.0)
		"Parry":
			bob_y = 4.0
			front_foot = Vector2(f * 14.0, -2.0)
			back_foot = Vector2(-f * 14.0, -2.0)
		"Heal":
			bob_y = 8.0 + sin(anim_time * 6.0) * 1.5
			front_foot = Vector2(f * 10.0, -2.0)
			back_foot = Vector2(-f * 12.0, -2.0)
		"Hurt":
			bob_y = -2.0
			front_foot = Vector2(f * 10.0, -10.0)
			back_foot = Vector2(-f * 10.0, -6.0)

	var hip_origin := Vector2(sin(body_lean) * 10.0, hip_y + bob_y)

	# 2a. 先画后腿（暗色调）
	_draw_leg(hip_origin + Vector2(-f * 4.0, 0.0), back_foot, f, back_limb_col, Color(0.18, 0.21, 0.30, blink_alpha), Color(0.45, 0.5, 0.62, blink_alpha))

	# 2b. 上半身（应用躯干前倾/后仰旋转，锚点在髋部）
	var upper_xform := Transform2D(body_lean, hip_origin)
	var upper_pts := func(local_p: Vector2) -> Vector2:
		return upper_xform * local_p

	# 胸甲躯干（从髋部向上 36px）
	draw_colored_polygon(PackedVector2Array([
		upper_pts.call(Vector2(-13, 2)),
		upper_pts.call(Vector2(13, 2)),
		upper_pts.call(Vector2(16, -34)),
		upper_pts.call(Vector2(-16, -34))
	]), body_col)
	draw_polyline(PackedVector2Array([
		upper_pts.call(Vector2(-13, 2)),
		upper_pts.call(Vector2(13, 2)),
		upper_pts.call(Vector2(16, -34)),
		upper_pts.call(Vector2(-16, -34)),
		upper_pts.call(Vector2(-13, 2))
	]), trim_col, 2.0)

	# 腰带与银扣
	draw_line(upper_pts.call(Vector2(-13, -3)), upper_pts.call(Vector2(13, -3)), Color(0.55, 0.45, 0.32, blink_alpha), 4.0)

	# 护肩
	draw_colored_polygon(PackedVector2Array([
		upper_pts.call(Vector2(-21, -34)),
		upper_pts.call(Vector2(21, -34)),
		upper_pts.call(Vector2(17, -21)),
		upper_pts.call(Vector2(-17, -21))
	]), Color(0.26, 0.31, 0.43, blink_alpha))

	# 2c. 前腿（亮银护胫，与后腿形成一眼可见的奔跑/跳跃交错！）
	_draw_leg(hip_origin + Vector2(f * 4.0, 0.0), front_foot, f, body_col, front_shin_col, trim_col)

	# 2d. 哥特尖角头盔 + 随动作微晃的头缨 + 发光眼缝
	var head_offset := Vector2(0.0, -35.0)
	draw_colored_polygon(PackedVector2Array([
		upper_pts.call(head_offset + Vector2(-14, 0)),
		upper_pts.call(head_offset + Vector2(-13, -24)),
		upper_pts.call(head_offset + Vector2(-3, -30)),
		upper_pts.call(head_offset + Vector2(6, -30)),
		upper_pts.call(head_offset + Vector2(14, -22)),
		upper_pts.call(head_offset + Vector2(14, 0))
	]), body_col)
	draw_polyline(PackedVector2Array([
		upper_pts.call(head_offset + Vector2(-14, 0)),
		upper_pts.call(head_offset + Vector2(-13, -24)),
		upper_pts.call(head_offset + Vector2(-3, -30)),
		upper_pts.call(head_offset + Vector2(6, -30)),
		upper_pts.call(head_offset + Vector2(14, -22)),
		upper_pts.call(head_offset + Vector2(14, 0))
	]), trim_col, 1.8)

	# 头顶骑士冠角/红缨（跑步和跳跃时随风摆动，增强方向感）
	var plume_tip: Vector2 = upper_pts.call(head_offset + Vector2(-f * (16.0 + absf(velocity.x) * 0.025), -26.0 + clampf(velocity.y * 0.015, -10.0, 12.0)))
	draw_line(upper_pts.call(head_offset + Vector2(0.0, -29.0)), plume_tip, Color(0.86, 0.2, 0.26, blink_alpha), 4.0)

	# 发光骑士眼缝（反击就绪时耀眼金光，冲刺时电蓝光，平时冷银光）
	var eye_col: Color = Color(1.0, 0.86, 0.3) if riposte_ready_timer > 0.0 else (Color(0.55, 0.92, 1.0) if state_name == "Dash" else Color(0.78, 0.94, 1.0))
	draw_line(upper_pts.call(head_offset + Vector2(f * 2.0, -14.0)), upper_pts.call(head_offset + Vector2(f * 12.0, -12.0)), eye_col, 3.6)

	# 2e. 手臂与暗黑长剑（每个状态明显区分剑位！）
	if visual_slash_timer <= 0.0:
		if parry_phase == "perfect" or parry_phase == "guard":
			var blade_col: Color = Color(1.0, 0.92, 0.45) if parry_phase == "perfect" else Color(0.62, 0.82, 1.0)
			var p_top: Vector2 = upper_pts.call(Vector2(f * 24.0, -44.0))
			var p_bot: Vector2 = upper_pts.call(Vector2(f * 24.0, 10.0))
			draw_line(p_top, p_bot, blade_col, 5.5)
			var arc_col: Color = Color(1.0, 0.88, 0.35, 0.88) if parry_phase == "perfect" else Color(0.5, 0.75, 1.0, 0.58)
			var start_a: float = -0.95 if facing_dir > 0 else PI - 0.95
			draw_arc(upper_pts.call(Vector2(f * 10.0, -18.0)), 44.0, start_a, start_a + 1.9, 18, arc_col, 4.5 if parry_phase == "perfect" else 2.5)
		else:
			var shoulder: Vector2 = upper_xform * Vector2(f * 6.0, -24.0)
			var hand: Vector2 = upper_xform * Vector2(f * 12.0, -10.0)
			var tip: Vector2 = upper_xform * Vector2(f * 42.0, 12.0)
			match state_name:
				"Run":
					# 奔跑时向后拖剑，随脚步轻幅摆动
					var arm_sway: float = sin(run_cycle) * 5.0
					hand = upper_pts.call(Vector2(-f * 10.0 + f * arm_sway * 0.4, -10.0))
					tip = upper_pts.call(Vector2(-f * 50.0, -2.0 + arm_sway))
				"Dash":
					hand = upper_pts.call(Vector2(-f * 14.0, -12.0))
					tip = upper_pts.call(Vector2(-f * 62.0, -12.0))
				"Jump":
					# 腾空上升：斜举长剑护胸
					hand = upper_pts.call(Vector2(f * 14.0, -24.0))
					tip = upper_pts.call(Vector2(f * 40.0, -52.0))
				"Fall":
					# 下落：高举过肩随时准备下斩
					hand = upper_pts.call(Vector2(f * 10.0, -28.0))
					tip = upper_pts.call(Vector2(-f * 26.0, -58.0))
				"WallSlide":
					# 贴墙：单手前撑墙面，剑斜挂身后
					hand = upper_pts.call(Vector2(f * 16.0, -26.0))
					tip = upper_pts.call(Vector2(-f * 34.0, -6.0))
				"Heal":
					# 治疗：剑尖垂直插地祈祷
					hand = upper_pts.call(Vector2(f * 14.0, -16.0))
					tip = Vector2(hand.x, -2.0)
				_:
					# Idle：自然斜垂，随呼吸轻摆
					hand = upper_pts.call(Vector2(f * 12.0, -10.0))
					tip = upper_pts.call(Vector2(f * 42.0, 12.0 + sin(anim_time * 2.8) * 1.5))

			draw_line(shoulder, hand, front_shin_col, 6.0)
			draw_line(hand, tip, Color(0.86, 0.90, 0.98, blink_alpha), 4.2)
			# 剑格十字护手
			var sword_dir: Vector2 = (tip - hand).normalized()
			var perp := Vector2(-sword_dir.y, sword_dir.x) * 7.0
			draw_line(hand + sword_dir * 4.0 - perp, hand + sword_dir * 4.0 + perp, Color(0.92, 0.82, 0.56, blink_alpha), 3.0)

	# 3. 恢复单位变换绘制锐利刀光与治疗光环（不受挤压缩放影响）
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if visual_slash_timer > 0.0:
		var frac: float = visual_slash_timer / maxf(visual_slash_duration, 0.001)
		var slash_col: Color
		var radius: float = 86.0
		var a0: float = -1.25
		var a1: float = 1.05
		match visual_slash_style:
			0:
				# 第一斩：斜下劈
				slash_col = Color(0.92, 0.95, 1.0, frac)
				a0 = -1.35
				a1 = 0.85
			1:
				# 第二斩：反手上挑（明显青银光）
				slash_col = Color(0.72, 0.92, 1.0, frac)
				a0 = -0.75
				a1 = 1.35
			2:
				# 第三斩：重型大回旋横斩
				slash_col = Color(0.85, 0.94, 1.0, frac)
				radius = 102.0
				a0 = -1.45
				a1 = 1.25
			3:
				# 弹反金色反击斩
				slash_col = Color(1.0, 0.86, 0.32, frac)
				radius = 110.0
				a0 = -1.35
				a1 = 1.15
			4:
				# 处决黑红斩
				slash_col = Color(1.0, 0.22, 0.25, frac)
				radius = 124.0
				a0 = -1.55
				a1 = 1.35

		var center := Vector2(f * 22.0, -52.0)
		var start_ang: float = a0 if facing_dir > 0 else PI - a1
		var end_ang: float = a1 if facing_dir > 0 else PI - a0
		draw_arc(center, radius, start_ang, end_ang, 22, slash_col, 15.0 * frac)
		draw_arc(center, radius - 14.0, start_ang + 0.14, end_ang - 0.14, 16, Color(1.0, 1.0, 1.0, frac * 0.78), 5.0 * frac)
		if visual_slash_style == 3:
			draw_line(center, center + Vector2(f * 135.0, 0.0), Color(1.0, 0.95, 0.65, frac), 6.0 * frac)

	if state_name == "Heal":
		var heal_r: float = 42.0 + sin(anim_time * 9.0) * 4.0
		draw_arc(Vector2(0, -46), heal_r, 0.0, TAU, 24, Color(0.45, 0.95, 0.68, 0.85), 3.0)
