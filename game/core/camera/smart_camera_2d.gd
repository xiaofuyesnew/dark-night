class_name SmartCamera2D
extends Camera2D

## 现代类恶魔城 2D 智能镜头：移动前瞻 + 平台高度平滑 + 方向性震屏 + 上下主动窥视 + 房间限位

@export var target_path: NodePath
@export var lookahead_distance: float = 115.0
@export var lookahead_speed: float = 6.5
@export var follow_smoothing_x: float = 10.0
@export var follow_smoothing_y_ground: float = 9.0
@export var follow_smoothing_y_air: float = 3.2
@export var peek_offset_y: float = 150.0
@export var peek_hold_delay: float = 0.35

var _target: Node2D = null
var _current_lookahead_x: float = 0.0
var _smooth_y: float = 0.0
var _peek_timer: float = 0.0
var _peek_dir: float = 0.0
var _current_peek_y: float = 0.0

var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _shake_duration: float = 0.1
var _shake_dir: Vector2 = Vector2.ZERO


func _ready() -> void:
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node2D
	if _target != null:
		global_position = _target.global_position
		_smooth_y = _target.global_position.y
	EventBus.camera_shake_requested.connect(_on_camera_shake_requested)


func set_room_limits(rect: Rect2i) -> void:
	limit_left = rect.position.x
	limit_top = rect.position.y
	limit_right = rect.end.x
	limit_bottom = rect.end.y


func _physics_process(delta: float) -> void:
	if _target == null:
		return

	var facing: float = 1.0
	var grounded: bool = true
	if _target.get("facing_dir") != null:
		facing = float(_target.get("facing_dir"))
	if _target is CharacterBody2D:
		grounded = (_target as CharacterBody2D).is_on_floor()

	# 水平前瞻
	var desired_lookahead: float = facing * lookahead_distance
	_current_lookahead_x = lerpf(_current_lookahead_x, desired_lookahead, 1.0 - exp(-lookahead_speed * delta))

	# 静止时按住上下键主动窥视
	var want_peek: float = 0.0
	if grounded and _target is CharacterBody2D and absf((_target as CharacterBody2D).velocity.x) < 15.0:
		if Input.is_action_pressed("move_up"):
			want_peek = -1.0
		elif Input.is_action_pressed("move_down"):
			want_peek = 1.0

	if want_peek != 0.0 and want_peek == _peek_dir:
		_peek_timer += delta
	else:
		_peek_dir = want_peek
		_peek_timer = 0.0

	var target_peek_y: float = (_peek_dir * peek_offset_y) if _peek_timer >= peek_hold_delay else 0.0
	_current_peek_y = lerpf(_current_peek_y, target_peek_y, 1.0 - exp(-8.0 * delta))

	# 垂直高度平滑（空中缓追，落地速追，避免小跳屏幕乱抖）
	var y_rate: float = follow_smoothing_y_ground if grounded else follow_smoothing_y_air
	var target_y: float = _target.global_position.y - 45.0
	if absf(target_y - _smooth_y) > 220.0:
		y_rate = 12.0
	_smooth_y = lerpf(_smooth_y, target_y, 1.0 - exp(-y_rate * delta))

	var target_x: float = _target.global_position.x + _current_lookahead_x
	global_position.x = lerpf(global_position.x, target_x, 1.0 - exp(-follow_smoothing_x * delta))
	global_position.y = _smooth_y + _current_peek_y

	# 方向性衰减震屏
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var decay: float = _shake_timer / maxf(_shake_duration, 0.001)
		var mag: float = _shake_intensity * decay * decay
		var rand_vec := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
		offset = (rand_vec * 0.65 + _shake_dir * 0.35 * sin(decay * PI * 6.0)) * mag
	else:
		offset = offset.lerp(Vector2.ZERO, 1.0 - exp(-20.0 * delta))


func _on_camera_shake_requested(intensity: float, duration_sec: float, direction: Vector2) -> void:
	if intensity >= _shake_intensity * (_shake_timer / maxf(_shake_duration, 0.001)):
		_shake_intensity = intensity
		_shake_duration = maxf(duration_sec, 0.02)
		_shake_timer = _shake_duration
		_shake_dir = direction.normalized() if direction.length_squared() > 0.01 else Vector2.RIGHT
