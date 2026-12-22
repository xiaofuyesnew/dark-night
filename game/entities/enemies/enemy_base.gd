@tool
class_name EnemyBase
extends CharacterBody2D

## 敌人基类：内置血量、架势条（Posture）、失衡处决窗口、被弹反回调与头顶状态条绘制

@export var enemy_name: String = "Hollow Knight"
@export var max_hp: int = 120
@export var max_posture: float = 100.0
@export var posture_decay_delay: float = 2.6
@export var posture_decay_rate: float = 16.0
@export var stagger_duration: float = 2.8
@export var gravity: float = 2200.0

var hp: int = 120
var posture: float = 0.0
var is_staggered: bool = false
var is_dead: bool = false
var facing_dir: int = -1

var _posture_decay_timer: float = 0.0
var _stagger_timer: float = 0.0
var _flash_timer: float = 0.0
var _spawn_pos: Vector2 = Vector2.ZERO
var _respawn_timer: float = 0.0

var vfx_layer: CombatVFX = null


func _ready() -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	add_to_group("enemies")
	_spawn_pos = global_position
	reset_enemy()


func reset_enemy() -> void:
	global_position = _spawn_pos
	velocity = Vector2.ZERO
	hp = max_hp
	posture = 0.0
	is_staggered = false
	is_dead = false
	_stagger_timer = 0.0
	_flash_timer = 0.0
	_respawn_timer = 0.0
	visible = true
	set_physics_process(true)
	var hurtbox := get_node_or_null("Hurtbox") as Hurtbox
	if hurtbox != null:
		hurtbox.invulnerable = false
	_on_reset_custom()
	queue_redraw()


func _on_reset_custom() -> void:
	pass


func tick_common(delta: float) -> void:
	_flash_timer = maxf(0.0, _flash_timer - delta)

	if is_dead:
		return

	if is_staggered:
		_stagger_timer -= delta
		if _stagger_timer <= 0.0:
			is_staggered = false
			posture = max_posture * 0.35
	else:
		if _posture_decay_timer > 0.0:
			_posture_decay_timer -= delta
		elif posture > 0.0:
			posture = maxf(0.0, posture - posture_decay_rate * delta)


func add_posture(amount: float) -> void:
	if is_dead or is_staggered:
		return
	posture = minf(max_posture, posture + amount)
	_posture_decay_timer = posture_decay_delay
	if posture >= max_posture:
		enter_stagger()


func enter_stagger() -> void:
	is_staggered = true
	_stagger_timer = stagger_duration
	posture = max_posture
	AudioManager.play("posture_break", 0.04, 1.5)
	EventBus.hitstop_requested.emit(0.08, 0.04)
	EventBus.camera_shake_requested.emit(9.0, 0.2, Vector2.UP)
	EventBus.enemy_posture_broken.emit(self, global_position + Vector2(0, -56))
	_on_enter_stagger_custom()


func _on_enter_stagger_custom() -> void:
	pass


func on_parried(posture_dmg: float, _parrier: Node) -> void:
	if is_dead:
		return
	_flash_timer = 0.14
	velocity.x = -facing_dir * 180.0
	add_posture(posture_dmg)
	_on_parried_custom()


func _on_parried_custom() -> void:
	pass


func handle_incoming_hit(damage: DamageData, _hitbox: Hitbox) -> String:
	if is_dead:
		return "ignored"
	hp = maxi(0, hp - damage.amount)
	_flash_timer = 0.12
	var kb_dir: int = damage.hit_direction if damage.hit_direction != 0 else -facing_dir
	velocity.x = float(kb_dir) * absf(damage.knockback.x) * 0.65
	if is_on_floor():
		velocity.y = damage.knockback.y * 0.4
	add_posture(damage.posture_damage)
	if hp <= 0:
		_die()
	return "hit"


func receive_execution(damage: DamageData) -> void:
	if is_dead:
		return
	hp = maxi(0, hp - damage.amount)
	is_staggered = false
	posture = 0.0
	_flash_timer = 0.2
	velocity = damage.knockback
	if hp <= 0:
		_die()


func _die() -> void:
	is_dead = true
	is_staggered = false
	var hurtbox := get_node_or_null("Hurtbox") as Hurtbox
	if hurtbox != null:
		hurtbox.invulnerable = true
	_on_death_custom()
	visible = false
	set_physics_process(false)
	EventBus.combat_feedback.emit("%s 已击倒 (按 R 或篝火刷新)" % enemy_name, Color(0.85, 0.85, 0.92), global_position + Vector2(0, -90))


func _on_death_custom() -> void:
	pass


func get_player() -> Player:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is Player:
		return players[0] as Player
	return null


func draw_status_bars(offset_y: float = -124.0, bar_w: float = 84.0) -> void:
	var x0: float = -bar_w * 0.5
	# 血条背景 + 血条
	draw_rect(Rect2(x0 - 1, offset_y - 1, bar_w + 2, 10), Color(0.05, 0.05, 0.08, 0.9))
	var hp_ratio: float = clampf(float(hp) / maxf(float(max_hp), 1.0), 0.0, 1.0)
	draw_rect(Rect2(x0, offset_y, bar_w * hp_ratio, 8), Color(0.78, 0.18, 0.22))

	# 架势条（满值闪烁金红，提示可处决！）
	var py: float = offset_y + 12.0
	draw_rect(Rect2(x0 - 1, py - 1, bar_w + 2, 8), Color(0.05, 0.05, 0.08, 0.9))
	var p_ratio: float = clampf(posture / maxf(max_posture, 1.0), 0.0, 1.0)
	var p_col: Color = Color(1.0, 0.3, 0.22) if is_staggered else Color(0.98, 0.78, 0.25)
	draw_rect(Rect2(x0, py, bar_w * p_ratio, 6), p_col)

	# 失衡处决红圈标靶
	if is_staggered:
		var pulse: float = 1.0 + 0.18 * sin(float(Time.get_ticks_msec()) * 0.018)
		draw_circle(Vector2(0, -56), 14.0 * pulse, Color(1.0, 0.18, 0.18, 0.85))
		draw_arc(Vector2(0, -56), 22.0 * pulse, 0.0, TAU, 24, Color(1.0, 0.86, 0.4, 0.95), 3.0)
