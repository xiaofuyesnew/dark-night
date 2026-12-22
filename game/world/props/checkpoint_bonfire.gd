class_name CheckpointBonfire
extends Area2D

## 暗月篝火存档点：靠近按 E 休息，回复全状态、保存进度并重置房间敌人

@export var room_id: String = "gym_room"
@export var spawn_point_id: String = "bonfire_start"

var _player_in_range: Player = null
var _pulse: float = 0.0


func _ready() -> void:
	collision_layer = 512 # Interactable
	collision_mask = 4    # PlayerBody
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(110, 120)
	col.position = Vector2(0, -60)
	col.shape = shape
	add_child(col)


func _process(delta: float) -> void:
	_pulse += delta * 5.0
	if _player_in_range != null and Input.is_action_just_pressed("interact"):
		_rest()
	queue_redraw()


func _rest() -> void:
	AudioManager.play("heal", 0.02, 2.0)
	_player_in_range.restore_full()
	EventBus.checkpoint_rested.emit(room_id, spawn_point_id)
	EventBus.room_reset_requested.emit()
	EventBus.combat_feedback.emit("已在暗月篝火休息 · 状态与敌人已重置", Color(0.68, 0.88, 1.0), global_position + Vector2(0, -125))


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_player_in_range = body as Player


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null


func _draw() -> void:
	# 底座石台与插地圣剑
	draw_rect(Rect2(-34, -12, 68, 12), Color(0.28, 0.3, 0.38))
	draw_line(Vector2(0, -12), Vector2(0, -82), Color(0.78, 0.84, 0.94), 4.0)
	draw_line(Vector2(-16, -62), Vector2(16, -62), Color(0.78, 0.84, 0.94), 4.0)

	# 摇曳苍白魂火
	var flame_h: float = 34.0 + sin(_pulse) * 6.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(-14, -12), Vector2(0, -12 - flame_h), Vector2(14, -12)
	]), Color(0.45, 0.78, 1.0, 0.8))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-7, -12), Vector2(0, -12 - flame_h * 0.65), Vector2(7, -12)
	]), Color(0.9, 0.98, 1.0, 0.92))

	if _player_in_range != null:
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(-78, -102), "[E / 上] 篝火休息 & 刷新敌人", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.85, 0.95, 1.0))
