class_name StateMachine
extends Node

## 通用节点式有限状态机

signal transitioned(old_state_name: String, new_state_name: String)

@export var initial_state: State

var current_state: State = null
var previous_state_name: String = ""
var _states: Dictionary = {}


func _ready() -> void:
	for child in get_children():
		if child is State:
			child.state_machine = self
			_states[child.name] = child
	if initial_state != null:
		current_state = initial_state
		current_state.enter()
		transitioned.emit("", current_state.name)


func _unhandled_input(event: InputEvent) -> void:
	if current_state != null:
		current_state.handle_input(event)


func _process(delta: float) -> void:
	if current_state != null:
		current_state.update(delta)


func _physics_process(delta: float) -> void:
	if current_state != null:
		current_state.physics_update(delta)


func transition_to(target_state_name: String, msg: Dictionary = {}) -> void:
	if not _states.has(target_state_name):
		push_warning("StateMachine: 找不到状态 '%s'" % target_state_name)
		return
	var next_state: State = _states[target_state_name]
	var old_name: String = current_state.name if current_state != null else ""
	if current_state != null:
		current_state.exit()
	previous_state_name = old_name
	current_state = next_state
	current_state.enter(msg)
	transitioned.emit(old_name, current_state.name)


func get_current_state_name() -> String:
	return current_state.name if current_state != null else "None"
