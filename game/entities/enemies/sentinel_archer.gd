@tool
class_name SentinelArcher
extends EnemyBase

## 远程暗影弓箭手：定时射出高速箭矢，用于练习远程精准弹反反弹（Deflect）

@export var detect_range: float = 880.0
@export var fire_interval: float = 2.1
@export var aim_time: float = 0.55
@export var projectile_speed: float = 680.0

var _cooldown: float = 1.1
var _aiming: bool = false
var _aim_timer: float = 0.0


func _ready() -> void:
	enemy_name = "高台暗影弓手"
	max_hp = 80
	max_posture = 65.0
	super._ready()


func _on_reset_custom() -> void:
	_cooldown = 1.0
	_aiming = false
	_aim_timer = 0.0


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	tick_common(delta)
	if is_dead:
		return

	velocity.y = minf(velocity.y + gravity * delta, 1100.0)
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	move_and_slide()

	if is_staggered:
		_aiming = false
		queue_redraw()
		return

	var player := get_player()
	if player == null:
		queue_redraw()
		return

	var to_player: Vector2 = (player.global_position + Vector2(0, -48)) - (global_position + Vector2(0, -56))
	if to_player.length() > detect_range:
		_aiming = false
		queue_redraw()
		return

	facing_dir = 1 if to_player.x >= 0.0 else -1

	if _aiming:
		_aim_timer -= delta
		if _aim_timer <= 0.0:
			_aiming = false
			_cooldown = fire_interval
			_fire_arrow(to_player.normalized())
	else:
		_cooldown -= delta
		if _cooldown <= 0.0:
			_aiming = true
			_aim_timer = aim_time

	queue_redraw()


func _fire_arrow(dir: Vector2) -> void:
	var proj := EnemyProjectile.new()
	get_parent().add_child(proj)
	proj.setup(global_position + Vector2(facing_dir * 26.0, -56.0), dir, projectile_speed, self)
	AudioManager.play("slash", 0.1, -3.0)


func _draw() -> void:
	if is_dead:
		return
	var col: Color = Color(1, 1, 1) if _flash_timer > 0.0 else Color(0.22, 0.17, 0.34)
	draw_rect(Rect2(-18, -86, 36, 86), col)
	draw_rect(Rect2(-18, -86, 36, 86), Color(0.75, 0.52, 0.95), false, 2.0)
	# 兜帽
	draw_colored_polygon(PackedVector2Array([
		Vector2(-18, -86), Vector2(0, -108), Vector2(18, -86)
	]), col)
	# 弓箭瞄准闪光
	var bow_x: float = facing_dir * 24.0
	draw_arc(Vector2(bow_x, -56.0), 22.0, -1.2 if facing_dir > 0 else PI - 1.2, 1.2 if facing_dir > 0 else PI + 1.2, 12, Color(0.85, 0.65, 1.0), 3.0)
	if _aiming:
		draw_circle(Vector2(bow_x + facing_dir * 8.0, -56.0), 8.0, Color(1.0, 0.86, 0.45, 0.95))

	draw_status_bars(-126.0, 74.0)
