@tool
extends Node2D

## M1 综合白盒测试房（Gym Room）
## 区域划分：
##   Zone A (0 ~ 1250)    : 暗月篝火 + 阶梯跳跃 + 单向穿透平台 + 顶角修正测试
##   Zone B (1250 ~ 2250) : 垂直蹬墙跳竖井 + 尖刺沟壑冲刺跨越
##   Zone C (2250 ~ 3800) : 精准弹反实战道场（普通连斩陪练 + 红光重斩骑士 + 高台反箭弓手）

const ROOM_RECT := Rect2i(0, 0, 3840, 1280)
const SPAWN_POS := Vector2(260.0, 1020.0)

@onready var player: Player = $Player
@onready var camera: SmartCamera2D = $SmartCamera2D
@onready var vfx_layer: CombatVFX = $CombatVFX
@onready var hud: CanvasLayer = $HUD
@onready var enemies_root: Node2D = $Enemies

var _solid_rects: Array[Rect2] = []
var _oneway_rects: Array[Rect2] = []
var _signs: Array[Dictionary] = []


func _ready() -> void:
	_init_layout_data()
	if Engine.is_editor_hint():
		queue_redraw()
		return

	_build_physics_bodies()
	_build_props()

	player.global_position = SPAWN_POS
	player.vfx_layer = vfx_layer
	camera.set_room_limits(ROOM_RECT)
	hud.bind_player(player)

	for child in enemies_root.get_children():
		if child is EnemyBase:
			(child as EnemyBase).vfx_layer = vfx_layer

	EventBus.room_reset_requested.connect(_on_room_reset)
	queue_redraw()


func _init_layout_data() -> void:
	# 房间外框实心边界
	_solid_rects = [
		Rect2(0, 0, 64, 1280),             # 左外墙
		Rect2(3776, 0, 64, 1280),          # 右外墙
		Rect2(0, 0, 3840, 64),             # 天花板

		# Zone A 地面与阶梯
		Rect2(0, 1040, 1460, 240),         # 主地面左侧（至沟壑前）
		Rect2(460, 930, 180, 110),         # 一级台阶（高110，轻跳轻松上）
		Rect2(680, 815, 200, 225),         # 二级高台（高225，测试满跳/二段跳）
		Rect2(960, 740, 140, 48),          # 顶角修正测试悬挑横梁（从下方贴边起跳测试自动滑过）

		# Zone B 尖刺沟壑 + 蹬墙跳竖井
		Rect2(1460, 1150, 360, 130),       # 沟壑底部（安放尖刺）
		Rect2(1820, 1040, 1960, 240),      # Zone B后半 & Zone C 决斗大厅主地面
		Rect2(1420, 460, 56, 460),         # 竖井左墙
		Rect2(1690, 340, 56, 580),         # 竖井右墙（井宽214px，黄金蹬墙跳间距）
		Rect2(1180, 460, 240, 40),         # 竖井顶左平台
		Rect2(1746, 340, 280, 40),         # 竖井顶右观景台

		# Zone C 弓箭手高台
		Rect2(3320, 820, 340, 44)
	]

	# 单向穿透平台（Layer 2，支持从下跃上 & 按住 S + Space 下穿）
	_oneway_rects = [
		Rect2(480, 690, 220, 18),
		Rect2(1010, 900, 190, 18),
		Rect2(2040, 820, 220, 18),
		Rect2(3040, 900, 210, 18)
	]

	# 区域引导标牌
	_signs = [
		{"pos": Vector2(140, 620), "title": "ZONE A · 3C 基础手感区", "sub": "测试加速急停、土狼时间、可变跳高、S+跳下穿虚线平台与顶角修正"},
		{"pos": Vector2(1260, 260), "title": "ZONE B · 蹬墙跳竖井 & 冲刺沟壑", "sub": "按 F1 可实时开关 冲刺 / 蹬墙跳 / 二段跳 体验类恶魔城能力锁"},
		{"pos": Vector2(2360, 620), "title": "ZONE C · 精准弹反道场", "sub": "白金闪光=可完美弹反(L/右键)并接金色反击斩 | 鲜红星芒=不可格挡(Shift冲刺闪避) | 打满黄条按J处决！"}
	]


func _build_physics_bodies() -> void:
	# 构建物理静态体
	var solid_body := StaticBody2D.new()
	solid_body.name = "WorldSolids"
	solid_body.collision_layer = 1 # WorldSolid
	solid_body.collision_mask = 0
	for r in _solid_rects:
		var col := CollisionShape2D.new()
		var shp := RectangleShape2D.new()
		shp.size = r.size
		col.shape = shp
		col.position = r.position + r.size * 0.5
		solid_body.add_child(col)
	add_child(solid_body)

	var oneway_body := StaticBody2D.new()
	oneway_body.name = "OneWayPlatforms"
	oneway_body.collision_layer = 2 # OneWayPlatform
	oneway_body.collision_mask = 0
	for r in _oneway_rects:
		var col := CollisionShape2D.new()
		var shp := RectangleShape2D.new()
		shp.size = r.size
		col.shape = shp
		col.position = r.position + r.size * 0.5
		col.one_way_collision = true
		col.one_way_collision_margin = 10.0
		oneway_body.add_child(col)
	add_child(oneway_body)


func _build_props() -> void:
	# 暗月篝火
	var bonfire := CheckpointBonfire.new()
	bonfire.position = Vector2(260, 1040)
	add_child(bonfire)

	# 沟壑尖刺
	var spikes := SpikeHazard.new()
	spikes.position = Vector2(1470, 1150)
	spikes.width = 340.0
	add_child(spikes)


func _on_room_reset() -> void:
	player.global_position = SPAWN_POS
	player.restore_full()
	for child in enemies_root.get_children():
		if child is EnemyBase:
			(child as EnemyBase).reset_enemy()
	# 清除残留弹幕
	for child in get_children():
		if child is EnemyProjectile:
			child.queue_free()


func _draw() -> void:
	if _solid_rects.is_empty():
		_init_layout_data()
	# 1. 日式暗黑哥特背景底色 + 远景大教堂立柱与尖拱剪影
	draw_rect(Rect2(0, 0, ROOM_RECT.size.x, ROOM_RECT.size.y), Color(0.055, 0.062, 0.092))

	# 远景苍白暗月
	draw_circle(Vector2(2780, 260), 115.0, Color(0.78, 0.84, 0.96, 0.12))
	draw_circle(Vector2(2780, 260), 86.0, Color(0.88, 0.92, 1.0, 0.16))

	# 远景哥特柱廊剪影
	for x in range(180, ROOM_RECT.size.x, 340):
		draw_rect(Rect2(x, 64, 48, 1040), Color(0.08, 0.09, 0.135, 0.9))
		draw_arc(Vector2(x + 194, 340), 146.0, PI, TAU, 24, Color(0.095, 0.105, 0.155, 0.8), 16.0)

	# 细微参考方格（帮助调优跳跃高度与距离感，每格 100px）
	var grid_col := Color(1.0, 1.0, 1.0, 0.03)
	for gx in range(0, ROOM_RECT.size.x, 100):
		draw_line(Vector2(gx, 0), Vector2(gx, ROOM_RECT.size.y), grid_col, 1.0)
	for gy in range(0, ROOM_RECT.size.y, 100):
		draw_line(Vector2(0, gy), Vector2(ROOM_RECT.size.x, gy), grid_col, 1.0)

	# 2. 绘制实心石砖块体（顶边微亮高光，清晰可读的现代白盒风格）
	for r in _solid_rects:
		draw_rect(r, Color(0.14, 0.155, 0.215))
		draw_rect(r, Color(0.28, 0.31, 0.42), false, 2.0)
		draw_line(r.position, r.position + Vector2(r.size.x, 0), Color(0.52, 0.56, 0.72, 0.85), 3.0)

	# 3. 绘制单向穿透木/铁架平台（虚线边缘标识可下穿）
	for r in _oneway_rects:
		draw_rect(r, Color(0.26, 0.34, 0.44, 0.85))
		draw_line(r.position, r.position + Vector2(r.size.x, 0), Color(0.62, 0.86, 1.0), 3.0)
		for dx in range(8, int(r.size.x) - 8, 24):
			draw_line(r.position + Vector2(dx, r.size.y), r.position + Vector2(dx + 12, r.size.y), Color(0.62, 0.86, 1.0, 0.55), 2.0)

	# 4. 区域标牌文字
	var font: Font = ThemeDB.fallback_font
	for s in _signs:
		var p: Vector2 = s["pos"]
		draw_string(font, p, str(s["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.92, 0.86, 0.72, 0.88))
		draw_string(font, p + Vector2(0, 28), str(s["sub"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.72, 0.78, 0.88, 0.75))
