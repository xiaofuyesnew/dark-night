class_name EnemyProjectile
extends Area2D

## 可被精准弹反高速反弹回去的暗影箭矢

var velocity: Vector2 = Vector2.ZERO
var damage_amount: int = 16
var owner_enemy: Node = null
var reflected: bool = false
var _lifetime: float = 3.5


func _ready() -> void:
	collision_layer = 128 # EnemyHitbox
	collision_mask = 17   # WorldSolid (1) + PlayerHurtbox (16)
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(36, 12)
	col.shape = shape
	add_child(col)


func setup(pos: Vector2, dir: Vector2, speed: float, shooter: Node) -> void:
	global_position = pos
	velocity = dir.normalized() * speed
	rotation = velocity.angle()
	owner_enemy = shooter


func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()
	queue_redraw()


func on_parried(_posture_dmg: float, _parrier: Node) -> void:
	# 完美弹反 -> 反向高速弹回击伤敌人！
	if reflected:
		return
	reflected = true
	velocity = -velocity * 1.65
	rotation = velocity.angle()
	_lifetime = 2.5
	collision_layer = 64 # PlayerHitbox
	collision_mask = 33  # WorldSolid (1) + EnemyHurtbox (32)
	EventBus.combat_feedback.emit("DEFLECTED!", Color(1.0, 0.9, 0.4), global_position + Vector2(0, -36))


func _on_body_entered(_body: Node2D) -> void:
	queue_free()


func _on_area_entered(area: Area2D) -> void:
	if not (area is Hurtbox):
		return
	var hurtbox := area as Hurtbox
	var dmg := DamageData.new()
	dmg.amount = 42 if reflected else damage_amount
	dmg.posture_damage = 65.0 if reflected else 0.0
	dmg.knockback = Vector2(signf(velocity.x) * 260.0, -90.0)
	dmg.hitstop_sec = 0.06 if reflected else 0.04
	dmg.parryable = not reflected
	dmg.is_unblockable = false
	dmg.is_riposte = reflected
	dmg.source_node = self
	dmg.source_position = global_position
	dmg.hit_direction = 1 if velocity.x >= 0.0 else -1

	var res: String = hurtbox.receive_hit(dmg, null)
	if res == "parried":
		# 已被 on_parried 反弹，保留飞行
		return
	if res != "invulnerable" and res != "ignored":
		if reflected:
			AudioManager.play("hit", 0.06, 1.5)
			EventBus.hitstop_requested.emit(0.06, 0.05)
			EventBus.attack_hit.emit(global_position, hurtbox.get_parent(), dmg.amount, true)
		queue_free()


func _draw() -> void:
	var c: Color = Color(1.0, 0.88, 0.35) if reflected else Color(0.86, 0.45, 1.0)
	draw_line(Vector2(-20, 0), Vector2(18, 0), c, 4.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(22, 0), Vector2(10, -7), Vector2(10, 7)
	]), Color(1.0, 1.0, 1.0))
