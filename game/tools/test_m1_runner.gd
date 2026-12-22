extends Node

## M1 核心战斗与精准弹反自动化测试运行器
## 运行方式：Godot_v4.8-stable_win64_console.exe --headless --path game res://tools/test_m1_runner.tscn

var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_tests")


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("[FAIL] " + msg)
		_failed += 1
	else:
		print("[OK]   " + msg)


func _run_tests() -> void:
	var packed: PackedScene = load("res://world/gym/gym_room.tscn")
	_check(packed != null, "加载主场景 gym_room.tscn")
	var gym: Node = packed.instantiate()
	add_child(gym)

	for _i in 3:
		await get_tree().physics_frame

	var player: Player = gym.get_node("Player") as Player
	var knight: TrainingKnight = gym.get_node("Enemies/ParryTutorKnight") as TrainingKnight
	_check(player != null and knight != null, "Player 与 TrainingKnight 正常实例化")

	# 1. 完美弹反窗口测试
	var initial_energy: float = player.energy
	var initial_hp: int = player.hp
	player.state_machine.transition_to("Parry")
	_check(player.parry_phase == "perfect", "Parry 起手处于 perfect 窗口")

	var enemy_dmg := DamageData.new()
	enemy_dmg.amount = 20
	enemy_dmg.parryable = true
	enemy_dmg.is_unblockable = false
	enemy_dmg.source_node = knight
	enemy_dmg.source_position = knight.global_position
	enemy_dmg.hit_direction = -1

	var res1: String = player.hurtbox.receive_hit(enemy_dmg, null)
	_check(res1 == "parried", "完美弹反命中返回 parried")
	_check(player.hp == initial_hp, "完美弹反零扣血")
	_check(player.energy > initial_energy, "完美弹反回复魂力能量")
	_check(player.riposte_ready_timer > 0.0, "完美弹反激活反击斩窗口")
	_check(knight.posture >= player.config.parry_posture_inflict, "完美弹反大幅削减敌人架势")

	# 2. 连续弹反击破架势 + 处决验证
	for _k in 2:
		player.state_machine.transition_to("Parry")
		player.hurtbox.receive_hit(enemy_dmg, null)
	_check(knight.is_staggered, "连续弹反打满架势条进入失衡状态")

	var hp_before_exec: int = knight.hp
	player.global_position = knight.global_position + Vector2(-70, 0)
	player.attack_buffer_timer = 0.1
	player.try_consume_common_transitions()
	_check(knight.hp < hp_before_exec, "对失衡敌人按攻击触发高额处决")

	# 3. 普通防御容错窗口测试
	player.invuln_timer = 0.0
	player.hurtbox.invulnerable = false
	player.parry_phase = "guard"
	var hp_before_guard: int = player.hp
	var res_guard: String = player.hurtbox.receive_hit(enemy_dmg, null)
	_check(res_guard == "guarded", "普通防御返回 guarded")
	_check(player.hp == hp_before_guard - 5, "普通防御减伤 75% (20 -> 5)")

	# 4. 红光不可格挡技击穿防御测试
	player.invuln_timer = 0.0
	player.hurtbox.invulnerable = false
	player.state_machine.transition_to("Parry")
	var hp_before_crimson: int = player.hp
	var crimson_dmg := DamageData.new()
	crimson_dmg.amount = 34
	crimson_dmg.parryable = false
	crimson_dmg.is_unblockable = true
	crimson_dmg.source_node = knight
	crimson_dmg.hit_direction = -1
	var res_crimson: String = player.hurtbox.receive_hit(crimson_dmg, null)
	_check(res_crimson == "unblockable_hit", "红光技击穿弹反返回 unblockable_hit")
	_check(player.hp == hp_before_crimson - 34, "红光技全额生效")

	# 5. 暗影箭完美弹反反弹测试
	player.invuln_timer = 0.0
	player.hurtbox.invulnerable = false
	player.state_machine.transition_to("Parry")
	var arrow := EnemyProjectile.new()
	gym.add_child(arrow)
	arrow.setup(player.global_position + Vector2(30, -50), Vector2.LEFT, 680.0, knight)
	var arrow_dmg := DamageData.new()
	arrow_dmg.amount = 16
	arrow_dmg.parryable = true
	arrow_dmg.source_node = arrow
	arrow_dmg.source_position = arrow.global_position
	var res_arrow: String = player.hurtbox.receive_hit(arrow_dmg, null)
	_check(res_arrow == "parried", "暗影箭可被完美弹反")
	_check(arrow.reflected and arrow.velocity.x > 0.0, "暗影箭被完美弹反后反向高速弹回")

	# 6. 验证行走与跳跃程序化动画反馈（真实模拟按住右移键奔跑 + 起跳拉伸变形）
	GameManager._hitstop_active = false
	Engine.time_scale = 1.0
	player.global_position = Vector2(220, 1040)
	player.velocity = Vector2.ZERO
	player.state_machine.transition_to("Idle")
	await get_tree().physics_frame
	Input.action_press("move_right")
	for _r in 25:
		await get_tree().physics_frame
	_check(player.state_machine.get_current_state_name() == "Run", "按住右移键进入 Run 状态 (实测=%s)" % player.state_machine.get_current_state_name())
	_check(player.run_cycle > 0.5, "Run 状态推进步伐周期 run_cycle (实测=%.2f)" % player.run_cycle)
	_check(absf(player.body_lean) > 0.08, "Run 状态产生明显前倾 body_lean (实测=%.2f)" % player.body_lean)
	Input.action_release("move_right")

	player.state_machine.transition_to("Jump", {"is_double": false})
	_check(player.squash_scale.y > 1.15 and player.squash_scale.x < 0.9, "起跳瞬间触发竖向拉伸 squash_scale")

	Engine.time_scale = 1.0
	gym.queue_free()
	await get_tree().process_frame
	if _failed == 0:
		print("=== ALL M1 COMBAT TESTS PASSED ===")
		get_tree().quit(0)
	else:
		push_error("=== M1 COMBAT TESTS FAILED: %d ===" % _failed)
		get_tree().quit(1)
