@tool
class_name TrainingKnight
extends EnemyBase

## 持剑陪练骑士：专门用于验证精准弹反手感！
## 招式循环：
##   1) 节奏二连斩（金白闪光前摇 -> 完美弹反练习，连续弹反可迅速击破架势条！）
##   2) 红光重斩（鲜红星芒 + 警报音效 -> 不可格挡，迫使玩家用 Shift 冲刺或跳跃规避！）

@export var aggro_range: float = 520.0
@export var attack_range: float = 132.0
@export var move_speed: float = 195.0
@export var use_crimson_attacks: bool = true

@onready var weapon_hitbox: Hitbox = $WeaponHitbox

enum AIState { IDLE, CHASE, WINDUP, STRIKE, RECOVER, STAGGERED }

var _ai_state: AIState = AIState.IDLE
var _state_timer: float = 0.0
var _attack_pattern: int = 0 # 0: 二连斩第1击, 1: 二连斩第2击, 2: 红光重斩
var _combo_counter: int = 0
var _hitbox_on: bool = false
var _is_current_crimson: bool = false


func _ready() -> void:
	enemy_name = "誓约残兵骑士"
	max_hp = 150
	max_posture = 100.0
	super._ready()


func _on_reset_custom() -> void:
	_ai_state = AIState.IDLE
	_state_timer = 0.4
	_combo_counter = 0
	_is_current_crimson = false
	_set_hitbox(false)


func _on_enter_stagger_custom() -> void:
	_ai_state = AIState.STAGGERED
	_set_hitbox(false)
	_is_current_crimson = false


func _on_parried_custom() -> void:
	# 被弹反后若未破防，略微打断当前攻击帧（如果是二连斩第1击，短暂停顿后仍会出第2击考验连弹！）
	_set_hitbox(false)
	if not is_staggered:
		if _attack_pattern == 0:
			# 衔接节奏第二斩！
			_start_windup(1)
		else:
			_ai_state = AIState.RECOVER
			_state_timer = 0.65


func _on_death_custom() -> void:
	_set_hitbox(false)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	tick_common(delta)
	if is_dead:
		return

	velocity.y = minf(velocity.y + gravity * delta, 1100.0)
	var player := get_player()

	if is_staggered:
		_ai_state = AIState.STAGGERED
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		move_and_slide()
		queue_redraw()
		return
	elif _ai_state == AIState.STAGGERED:
		_ai_state = AIState.IDLE

	match _ai_state:
		AIState.IDLE:
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
			_state_timer -= delta
			if player != null and _state_timer <= 0.0:
				var dx: float = player.global_position.x - global_position.x
				var dy: float = absf(player.global_position.y - global_position.y)
				if absf(dx) < aggro_range and dy < 220.0:
					_ai_state = AIState.CHASE

		AIState.CHASE:
			if player == null:
				_ai_state = AIState.IDLE
			else:
				var dx: float = player.global_position.x - global_position.x
				var dy: float = absf(player.global_position.y - global_position.y)
				if absf(dx) > aggro_range * 1.35 or dy > 260.0:
					_ai_state = AIState.IDLE
				else:
					facing_dir = 1 if dx >= 0.0 else -1
					weapon_hitbox.scale.x = float(facing_dir)
					if absf(dx) <= attack_range:
						# 每两次普通二连斩后，穿插一次红光不可格挡重斩
						if use_crimson_attacks and _combo_counter >= 2:
							_combo_counter = 0
							_start_windup(2)
						else:
							_combo_counter += 1
							_start_windup(0)
					else:
						velocity.x = move_toward(velocity.x, float(facing_dir) * move_speed, 1100.0 * delta)

		AIState.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_start_strike()

		AIState.STRIKE:
			velocity.x = move_toward(velocity.x, 0.0, 1100.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_set_hitbox(false)
				if _attack_pattern == 0:
					_start_windup(1)
				else:
					_ai_state = AIState.RECOVER
					_state_timer = 0.85 if _is_current_crimson else 0.72
					_is_current_crimson = false

		AIState.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 1000.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_ai_state = AIState.CHASE

	move_and_slide()
	queue_redraw()


func _start_windup(pattern: int) -> void:
	_attack_pattern = pattern
	_is_current_crimson = (pattern == 2)
	_ai_state = AIState.WINDUP
	var player := get_player()
	if player != null:
		facing_dir = 1 if player.global_position.x >= global_position.x else -1
		weapon_hitbox.scale.x = float(facing_dir)

	if _is_current_crimson:
		_state_timer = 0.68 # 充分给玩家辨识红光与冲刺闪避的时间
		AudioManager.play("crimson_warn", 0.02, 2.0)
		if vfx_layer != null:
			vfx_layer.spawn_crimson_flash(global_position + Vector2(facing_dir * 24.0, -76.0))
	elif pattern == 1:
		_state_timer = 0.34 # 紧促但可读的二连斩节拍
	else:
		_state_timer = 0.46


func _start_strike() -> void:
	_ai_state = AIState.STRIKE
	_state_timer = 0.16
	velocity.x = float(facing_dir) * (340.0 if _is_current_crimson else 210.0)

	var dmg := DamageData.new()
	dmg.amount = 34 if _is_current_crimson else 20
	dmg.posture_damage = 0.0
	dmg.knockback = Vector2(float(facing_dir) * (420.0 if _is_current_crimson else 270.0), -130.0)
	dmg.hitstop_sec = 0.07
	dmg.parryable = not _is_current_crimson
	dmg.is_unblockable = _is_current_crimson
	dmg.source_node = self
	dmg.source_position = global_position
	dmg.hit_direction = facing_dir

	AudioManager.play("slash_heavy" if _is_current_crimson else "slash", 0.07, 0.0)
	_set_hitbox(true, dmg)


func _set_hitbox(active: bool, dmg: DamageData = null) -> void:
	_hitbox_on = active
	if active and dmg != null:
		weapon_hitbox.activate(dmg)
	else:
		weapon_hitbox.deactivate()


func _draw() -> void:
	if is_dead:
		return

	# 骑士主体轮廓（比玩家稍高大威严）
	var base_col: Color = Color(1.0, 1.0, 1.0) if _flash_timer > 0.0 else Color(0.24, 0.21, 0.29)
	if is_staggered:
		base_col = Color(0.38, 0.24, 0.24)
	var trim_col := Color(0.68, 0.62, 0.76)

	var h: float = 82.0 if is_staggered else 104.0
	draw_rect(Rect2(-22, -h, 44, h), base_col)
	draw_rect(Rect2(-22, -h, 44, h), trim_col, false, 2.2)

	# 头盔与面甲眼缝
	draw_rect(Rect2(-16, -h - 22, 32, 22), base_col)
	var eye_c: Color = Color(1.0, 0.18, 0.22) if _is_current_crimson else Color(0.95, 0.72, 0.35)
	draw_line(Vector2(facing_dir * 3.0, -h - 11.0), Vector2(facing_dir * 14.0, -h - 11.0), eye_c, 3.5)

	# 蓄力前摇提示（白金光 = 可精准弹反；鲜红光 = 不可格挡，须冲刺闪避）
	if _ai_state == AIState.WINDUP:
		var warn_col: Color = Color(1.0, 0.16, 0.2, 0.95) if _is_current_crimson else Color(1.0, 0.92, 0.65, 0.92)
		# 高举巨剑蓄力姿态
		draw_line(Vector2(-facing_dir * 10.0, -h + 16.0), Vector2(-facing_dir * 42.0, -h - 32.0), warn_col, 6.0)
		draw_circle(Vector2(facing_dir * 18.0, -h - 18.0), 10.0 if _is_current_crimson else 7.0, warn_col)
	elif _ai_state == AIState.STRIKE:
		var slash_col: Color = Color(1.0, 0.15, 0.22, 0.9) if _is_current_crimson else Color(0.95, 0.85, 0.72, 0.85)
		var a0: float = -1.1 if facing_dir > 0 else PI - 1.1
		var a1: float = 0.95 if facing_dir > 0 else PI + 0.95
		draw_arc(Vector2(facing_dir * 26.0, -56.0), 102.0, a0, a1, 18, slash_col, 14.0)
	else:
		# 持剑警戒
		draw_line(Vector2(facing_dir * 16.0, -56.0), Vector2(facing_dir * 52.0, -28.0), trim_col, 5.0)

	draw_status_bars(-h - 46.0, 88.0)
