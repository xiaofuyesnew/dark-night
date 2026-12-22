extends CanvasLayer

## Dark Knight 极简日式暗黑风 HUD + F1 可折叠手感调试面板

@onready var hp_bar: ProgressBar = $TopLeft/VBox/HPBar
@onready var hp_label: Label = $TopLeft/VBox/HPLabel
@onready var energy_bar: ProgressBar = $TopLeft/VBox/EnergyBar
@onready var energy_label: Label = $TopLeft/VBox/EnergyLabel
@onready var debug_panel: PanelContainer = $DebugPanel
@onready var debug_info: Label = $DebugPanel/Margin/VBox/DebugInfo
@onready var chk_dash: CheckBox = $DebugPanel/Margin/VBox/AbilityRow/ChkDash
@onready var chk_wall: CheckBox = $DebugPanel/Margin/VBox/AbilityRow/ChkWall
@onready var chk_djump: CheckBox = $DebugPanel/Margin/VBox/AbilityRow/ChkDoubleJump

var _player: Player = null
var _state_text: String = "Idle"
var _parry_count: int = 0


func _ready() -> void:
	EventBus.player_hp_changed.connect(_on_hp_changed)
	EventBus.player_energy_changed.connect(_on_energy_changed)
	EventBus.player_state_changed.connect(_on_state_changed)
	EventBus.parry_landed.connect(_on_parry_landed)

	chk_dash.toggled.connect(func(v: bool) -> void: EventBus.ability_toggled.emit("dash", v))
	chk_wall.toggled.connect(func(v: bool) -> void: EventBus.ability_toggled.emit("wall_jump", v))
	chk_djump.toggled.connect(func(v: bool) -> void: EventBus.ability_toggled.emit("double_jump", v))


func bind_player(p: Player) -> void:
	_player = p
	_on_hp_changed(p.hp, p.config.max_hp)
	_on_energy_changed(p.energy, p.config.max_energy)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle"):
		debug_panel.visible = not debug_panel.visible


func _process(_delta: float) -> void:
	if not debug_panel.visible or _player == null:
		return
	var fps: int = Engine.get_frames_per_second()
	var vel: Vector2 = _player.velocity
	debug_info.text = (
		"FPS: %d  |  State: %s  |  ParryPhase: %s\n"
		+ "Pos: (%.0f, %.0f)  |  Vel: (%.0f, %.0f)\n"
		+ "Floor: %s  |  Wall: %s  |  Riposte: %.2fs  |  Parries: %d"
	) % [
		fps, _state_text, _player.parry_phase,
		_player.global_position.x, _player.global_position.y,
		vel.x, vel.y,
		str(_player.is_on_floor()), str(_player.is_on_wall()),
		_player.riposte_ready_timer, _parry_count
	]


func _on_hp_changed(curr: int, max_v: int) -> void:
	hp_bar.max_value = max_v
	hp_bar.value = curr
	hp_label.text = "HP  %d / %d" % [curr, max_v]


func _on_energy_changed(curr: float, max_v: float) -> void:
	energy_bar.max_value = max_v
	energy_bar.value = curr
	energy_label.text = "SOUL  %d / %d  (Q 治疗需35)" % [int(curr), int(max_v)]


func _on_state_changed(state_name: String) -> void:
	_state_text = state_name


func _on_parry_landed(_pos: Vector2, _attacker: Node) -> void:
	_parry_count += 1
