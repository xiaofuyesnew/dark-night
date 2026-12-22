class_name Hitbox
extends Area2D

## 攻击判定区：负责激活/关闭攻击帧、单次挥击去重，并接收目标弹反回调

signal hit_connected(hurtbox: Hurtbox, result: String)

var damage_data: DamageData = DamageData.new()
var _hit_targets: Array[int] = []


func _ready() -> void:
	monitoring = false
	monitorable = false
	area_entered.connect(_on_area_entered)


func activate(data: DamageData) -> void:
	damage_data = data
	_hit_targets.clear()
	set_deferred("monitoring", true)
	# 立即补检当前已重叠区域（防止敌人紧贴时第一帧漏判）
	call_deferred("_check_overlapping")


func deactivate() -> void:
	set_deferred("monitoring", false)
	_hit_targets.clear()


func _check_overlapping() -> void:
	if not monitoring:
		return
	for area in get_overlapping_areas():
		_on_area_entered(area)


func _on_area_entered(area: Area2D) -> void:
	if not monitoring:
		return
	if not (area is Hurtbox):
		return
	var hurtbox := area as Hurtbox
	var target_id: int = hurtbox.get_instance_id()
	if target_id in _hit_targets:
		return
	_hit_targets.append(target_id)
	var result: String = hurtbox.receive_hit(damage_data, self)
	hit_connected.emit(hurtbox, result)
