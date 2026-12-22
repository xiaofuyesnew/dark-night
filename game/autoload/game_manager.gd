extends Node

## 游戏全局管理器：负责输入映射引导、精准顿帧（Hitstop）与全局快捷操作

var _hitstop_end_msec: int = 0
var _hitstop_active: bool = false
var _hitstop_scale: float = 0.04


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input_actions()
	EventBus.hitstop_requested.connect(_on_hitstop_requested)


func _process(_delta: float) -> void:
	if _hitstop_active and Time.get_ticks_msec() >= _hitstop_end_msec:
		_hitstop_active = false
		Engine.time_scale = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset_room"):
		EventBus.room_reset_requested.emit()


func _on_hitstop_requested(duration_sec: float, scale: float) -> void:
	var now: int = Time.get_ticks_msec()
	var target_end: int = now + int(duration_sec * 1000.0)
	if not _hitstop_active or target_end > _hitstop_end_msec:
		_hitstop_end_msec = target_end
		_hitstop_scale = clampf(scale, 0.01, 0.5)
		_hitstop_active = true
		Engine.time_scale = _hitstop_scale


func _setup_input_actions() -> void:
	# 键盘 + 鼠标 + 手柄双轨完整映射
	_bind_action("move_left", [
		_key(KEY_A), _key(KEY_LEFT),
		_joy_btn(JOY_BUTTON_DPAD_LEFT),
		_joy_axis(JOY_AXIS_LEFT_X, -1.0)
	])
	_bind_action("move_right", [
		_key(KEY_D), _key(KEY_RIGHT),
		_joy_btn(JOY_BUTTON_DPAD_RIGHT),
		_joy_axis(JOY_AXIS_LEFT_X, 1.0)
	])
	_bind_action("move_up", [
		_key(KEY_W), _key(KEY_UP),
		_joy_btn(JOY_BUTTON_DPAD_UP),
		_joy_axis(JOY_AXIS_LEFT_Y, -1.0)
	])
	_bind_action("move_down", [
		_key(KEY_S), _key(KEY_DOWN),
		_joy_btn(JOY_BUTTON_DPAD_DOWN),
		_joy_axis(JOY_AXIS_LEFT_Y, 1.0)
	])
	_bind_action("jump", [
		_key(KEY_SPACE), _key(KEY_K),
		_joy_btn(JOY_BUTTON_A)
	])
	_bind_action("attack", [
		_key(KEY_J), _key(KEY_Z),
		_mouse_btn(MOUSE_BUTTON_LEFT),
		_joy_btn(JOY_BUTTON_X)
	])
	_bind_action("parry", [
		_key(KEY_L), _key(KEY_X),
		_mouse_btn(MOUSE_BUTTON_RIGHT),
		_joy_btn(JOY_BUTTON_LEFT_SHOULDER),
		_joy_btn(JOY_BUTTON_RIGHT_SHOULDER)
	])
	_bind_action("dash", [
		_key(KEY_SHIFT), _key(KEY_C),
		_joy_btn(JOY_BUTTON_B),
		_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	])
	_bind_action("heal", [
		_key(KEY_Q),
		_joy_btn(JOY_BUTTON_Y)
	])
	_bind_action("interact", [
		_key(KEY_E), _key(KEY_F),
		_joy_btn(JOY_BUTTON_DPAD_UP)
	])
	_bind_action("debug_toggle", [_key(KEY_F1)])
	_bind_action("reset_room", [_key(KEY_R)])


func _bind_action(action_name: String, events: Array[InputEvent]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.25)
	if InputMap.action_get_events(action_name).is_empty():
		for ev in events:
			InputMap.action_add_event(action_name, ev)


func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	return ev


func _mouse_btn(btn: MouseButton) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	return ev


func _joy_btn(btn: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	return ev


func _joy_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev
