extends Node

## 全局事件总线（解耦战斗、UI、音效、镜头、存档与世界状态）

# 玩家状态变化
signal player_hp_changed(current_hp: int, max_hp: int)
signal player_energy_changed(current_energy: float, max_energy: float)
signal player_state_changed(state_name: String)
signal player_died()
signal player_respawned()

# 战斗与弹反核心反馈
signal parry_landed(world_pos: Vector2, attacker: Node)
signal guard_landed(world_pos: Vector2, attacker: Node)
signal attack_hit(world_pos: Vector2, target: Node, damage: int, is_riposte: bool)
signal enemy_posture_broken(enemy: Node, world_pos: Vector2)
signal enemy_executed(enemy: Node, world_pos: Vector2)
signal combat_feedback(text: String, color: Color, world_pos: Vector2)

# 镜头与时间手感控制
signal hitstop_requested(duration_sec: float, time_scale: float)
signal camera_shake_requested(intensity: float, duration_sec: float, direction: Vector2)

# 探索、交互与房间系统
signal checkpoint_rested(room_id: String, spawn_point: String)
signal room_reset_requested()
signal ability_toggled(ability_name: String, enabled: bool)
