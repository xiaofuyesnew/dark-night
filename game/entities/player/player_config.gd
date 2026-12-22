class_name PlayerConfig
extends Resource

## Dark Knight 角色 3C 手感与精准弹反参数配置（全参数可在 Inspector 热调）

@export_group("Horizontal Movement")
@export var move_speed: float = 460.0
@export var ground_accel_time: float = 0.06
@export var ground_decel_time: float = 0.05
@export var air_accel_time: float = 0.10
@export var air_decel_time: float = 0.14

@export_group("Jump & Gravity")
@export var jump_velocity: float = -790.0
@export var double_jump_velocity: float = -720.0
@export var gravity_rise: float = 1880.0
@export var gravity_fall: float = 2780.0
@export var max_fall_speed: float = 1120.0
@export var jump_cut_multiplier: float = 0.45
@export var apex_velocity_threshold: float = 130.0
@export var apex_gravity_multiplier: float = 0.55
@export var apex_speed_bonus: float = 1.10
@export var coyote_time: float = 0.11
@export var jump_buffer_time: float = 0.12
@export var corner_correction_px: float = 12.0

@export_group("Wall & Dash")
@export var wall_slide_speed: float = 165.0
@export var wall_jump_velocity: Vector2 = Vector2(490.0, -730.0)
@export var wall_jump_lock_time: float = 0.13
@export var dash_speed: float = 980.0
@export var dash_duration: float = 0.16
@export var dash_cooldown: float = 0.42
@export var dash_buffer_time: float = 0.10

@export_group("Combat & Precision Parry")
@export var max_hp: int = 100
@export var max_energy: float = 100.0
@export var attack_damage: Array[int] = [18, 22, 32]
@export var attack_posture_damage: Array[float] = [18.0, 22.0, 34.0]
@export var riposte_damage: int = 44
@export var riposte_posture_damage: float = 42.0
@export var execution_damage: int = 95
@export var attack_buffer_time: float = 0.14
@export var combo_reset_time: float = 0.65

@export var perfect_parry_window: float = 0.16
@export var guard_window: float = 0.20
@export var parry_recovery_time: float = 0.12
@export var parry_buffer_time: float = 0.12
@export var parry_posture_inflict: float = 48.0
@export var parry_energy_gain: float = 25.0
@export var riposte_ready_window: float = 0.70
@export var guard_damage_reduction: float = 0.75

@export var hurt_invuln_time: float = 0.90
@export var heal_energy_cost: float = 35.0
@export var heal_amount: int = 35
@export var heal_duration: float = 0.55
