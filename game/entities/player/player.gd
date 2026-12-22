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
var _was_on_floor: bool = false
var _cape_points: Array[Vector2] = []
var _afterimage_timer: float = 0.0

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

	# 落地刷新土狼时间与二段跳次数
	if is_on_floor():
		if not _was_on_floor:
			AudioManager.play("land", 0.08, -4.0)
		coyote_timer = config.coyote_time
		air_jumps_remaining = 1 if has_ability("double_jump") else 0
	_was_on_floor = is_on_floor()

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


func spawn_dash_afterimage(delta: float) -> void:
	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = 0.032
		if vfx_layer != null:
			vfx_layer.spawn_afterimage(global_position, Vector2(BODY_WIDTH, BODY_HEIGHT), Color(0.55, 0.72, 1.0, 0.9))


func _update_cape(delta: float) -> void:
	if _cape_points.is_empty():
		return
	var anchor: Vector2 = global_position + Vector2(-facing_dir * 8.0, -72.0)
	_cape_points[0] = anchor
	var wind := Vector2(-facing_dir * (110.0 + absf(velocity.x) * 0.25), 95.0 - velocity.y * 0.12)
	for i in range(1, _cape_points.size()):
		var prev: Vector2 = _cape_points[i - 1]
		var target: Vector2 = prev + wind.normalized() * 16.0
		_cape_points[i] = _cape_points[i].lerp(target, clampf(delta * 18.0, 0.0, 1.0))
		var diff: Vector2 = _cape_points[i] - prev
		if diff.length() > 18.0:
			_cape_points[i] = prev + diff.normalized() * 18.0


func _draw() -> void:
	if _cape_points.is_empty():
		_init_cape()
	# 无敌闪烁
	var blink_alpha: float = 1.0
	if invuln_timer > 0.0 and int(Time.get_ticks_msec() / 55) % 2 == 0:
		blink_alpha = 0.42

	# 1. 飘动暗红骑士披风
	if _cape_points.size() >= 2:
		var poly := PackedVector2Array()
		for i in _cape_points.size():
			var p: Vector2 = to_local(_cape_points[i])
			poly.append(p + Vector2(0, -6.0 - i * 1.5))
		for i in range(_cape_points.size() - 1, -1, -1):
			var p: Vector2 = to_local(_cape_points[i])
			poly.append(p + Vector2(0, 8.0 + i * 2.2))
		draw_colored_polygon(poly, Color(0.56, 0.12, 0.18, 0.92 * blink_alpha))

	# 2. 暗黑骑士主体剪影（铠甲躯干 + 锐角头盔 + 发光眼缝）
	var body_col: Color = Color(1.0, 1.0, 1.0, 1.0) if visual_flash_timer > 0.0 else Color(0.16, 0.19, 0.26, blink_alpha)
	var trim_col := Color(0.72, 0.78, 0.88, blink_alpha)
	var state_name: String = state_machine.get_current_state_name() if state_machine != null else ""

	# 腿部与躯干
	draw_rect(Rect2(-16, -68, 32, 68), body_col)
	draw_rect(Rect2(-16, -68, 32, 68), trim_col, false, 2.0)

	# 肩甲
	draw_colored_polygon(PackedVector2Array([
		Vector2(-22, -66), Vector2(22, -66), Vector2(18, -52), Vector2(-18, -52)
	]), Color(0.24, 0.28, 0.38, blink_alpha))

	# 哥特尖角头盔
	draw_colored_polygon(PackedVector2Array([
		Vector2(-15, -68), Vector2(-14, -92), Vector2(-4, -98),
		Vector2(6, -98), Vector2(15, -90), Vector2(15, -68)
	]), body_col)
	# 发光骑士眼缝（反击就绪时发金光，平时发冷银光）
	var eye_col: Color = Color(1.0, 0.85, 0.3) if riposte_ready_timer > 0.0 else Color(0.75, 0.92, 1.0)
	draw_line(Vector2(facing_dir * 2.0, -82.0), Vector2(facing_dir * 12.0, -80.0), eye_col, 3.5)

	# 3. 手持暗黑长剑（未挥砍时垂持/架起）
	if visual_slash_timer <= 0.0:
		if parry_phase == "perfect" or parry_phase == "guard":
			# 举剑横挡架势
			var blade_col: Color = Color(1.0, 0.92, 0.45) if parry_phase == "perfect" else Color(0.62, 0.82, 1.0)
			draw_line(Vector2(facing_dir * 22.0, -78.0), Vector2(facing_dir * 22.0, -24.0), blade_col, 5.5)
			var arc_col: Color = Color(1.0, 0.88, 0.35, 0.85) if parry_phase == "perfect" else Color(0.5, 0.75, 1.0, 0.55)
			var start_a: float = -0.95 if facing_dir > 0 else PI - 0.95
			draw_arc(Vector2(facing_dir * 10.0, -52.0), 42.0, start_a, start_a + 1.9, 18, arc_col, 4.5 if parry_phase == "perfect" else 2.5)
		else:
			var hilt := Vector2(facing_dir * 10.0, -46.0)
			var tip := Vector2(facing_dir * 38.0, -22.0 if state_name != "Run" else -36.0)
			draw_line(hilt, tip, Color(0.82, 0.86, 0.94, blink_alpha), 4.0)

	# 4. 锋利刀光弧线
	if visual_slash_timer > 0.0:
		var frac: float = visual_slash_timer / maxf(visual_slash_duration, 0.001)
		var slash_col: Color
		var radius: float = 84.0
		match visual_slash_style:
			3:
				slash_col = Color(1.0, 0.86, 0.32, frac)
				radius = 104.0
			4:
				slash_col = Color(1.0, 0.22, 0.25, frac)
				radius = 120.0
			2:
				slash_col = Color(0.85, 0.94, 1.0, frac)
				radius = 96.0
			_:
				slash_col = Color(0.92, 0.95, 1.0, frac)

		var center := Vector2(facing_dir * 22.0, -50.0)
		var a0: float = -1.25 if facing_dir > 0 else PI - 1.25
		var a1: float = 1.05 if facing_dir > 0 else PI + 1.05
		draw_arc(center, radius, a0, a1, 20, slash_col, 14.0 * frac)
		draw_arc(center, radius - 14.0, a0 + 0.15, a1 - 0.15, 16, Color(1.0, 1.0, 1.0, frac * 0.75), 5.0 * frac)

	# 5. 治疗吟唱光环
	if state_name == "Heal":
		draw_arc(Vector2(0, -46), 44.0, 0.0, TAU, 24, Color(0.45, 0.95, 0.68, 0.85), 3.0)
