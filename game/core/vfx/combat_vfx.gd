class_name CombatVFX
extends Node2D

## 轻量级程序化世界空间战斗特效管理器（弹反金光十字星、刀光火花、处决斩线、冲刺残影与伤害飘字）

var _effects: Array[Dictionary] = []
var _floating_texts: Array[Dictionary] = []


func _ready() -> void:
	z_index = 40
	EventBus.parry_landed.connect(_on_parry_landed)
	EventBus.guard_landed.connect(_on_guard_landed)
	EventBus.attack_hit.connect(_on_attack_hit)
	EventBus.enemy_posture_broken.connect(_on_posture_broken)
	EventBus.enemy_executed.connect(_on_executed)
	EventBus.combat_feedback.connect(_on_combat_feedback)


func spawn_afterimage(pos: Vector2, size: Vector2, color: Color) -> void:
	_effects.append({
		"type": "afterimage",
		"pos": pos,
		"size": size,
		"color": color,
		"age": 0.0,
		"duration": 0.18
	})


func spawn_knight_afterimage(pos: Vector2, facing: int, lean: float, squash: Vector2, color: Color) -> void:
	_effects.append({
		"type": "knight_afterimage",
		"pos": pos,
		"facing": facing,
		"lean": lean,
		"squash": squash,
		"color": color,
		"age": 0.0,
		"duration": 0.22
	})


func spawn_dust_puff(pos: Vector2, dir: Vector2, count: int = 5, spread_speed: float = 110.0, color: Color = Color(0.68, 0.72, 0.82, 0.72)) -> void:
	for i in count:
		var vel := dir * randf_range(spread_speed * 0.4, spread_speed)
		vel.x += randf_range(-spread_speed * 0.55, spread_speed * 0.55)
		vel.y += randf_range(-spread_speed * 0.65, -15.0)
		_effects.append({
			"type": "dust",
			"pos": pos + Vector2(randf_range(-8.0, 8.0), randf_range(-4.0, 0.0)),
			"vel": vel,
			"radius": randf_range(4.5, 9.5),
			"color": color,
			"age": 0.0,
			"duration": randf_range(0.22, 0.38)
		})


func spawn_jump_ring(pos: Vector2, is_double: bool = false) -> void:
	_effects.append({
		"type": "jump_ring",
		"pos": pos,
		"is_double": is_double,
		"color": Color(0.55, 0.86, 1.0, 0.92) if is_double else Color(0.84, 0.88, 0.96, 0.72),
		"age": 0.0,
		"duration": 0.28 if is_double else 0.20
	})
	if is_double:
		spawn_dust_puff(pos, Vector2(0, 0.2), 8, 175.0, Color(0.62, 0.88, 1.0, 0.85))
	else:
		spawn_dust_puff(pos, Vector2(0, -0.35), 6, 130.0)


func spawn_wall_spark(pos: Vector2, wall_normal_x: int, count: int = 3) -> void:
	for i in count:
		var vel := Vector2(float(wall_normal_x) * randf_range(60.0, 160.0), randf_range(-90.0, 35.0))
		_effects.append({
			"type": "spark",
			"pos": pos + Vector2(0.0, randf_range(-10.0, 10.0)),
			"vel": vel,
			"color": Color(0.95, 0.84, 0.58),
			"age": 0.0,
			"duration": randf_range(0.14, 0.26)
		})


func spawn_crimson_flash(pos: Vector2) -> void:
	_effects.append({
		"type": "crimson_star",
		"pos": pos,
		"age": 0.0,
		"duration": 0.32
	})


func _on_parry_landed(world_pos: Vector2, _attacker: Node) -> void:
	_effects.append({
		"type": "parry_burst",
		"pos": world_pos,
		"age": 0.0,
		"duration": 0.34
	})
	_spawn_sparks(world_pos, 14, Color(1.0, 0.88, 0.45), 420.0)
	_add_floating_text("PERFECT PARRY!", Color(1.0, 0.87, 0.38), world_pos + Vector2(0, -68), 26)


func _on_guard_landed(world_pos: Vector2, _attacker: Node) -> void:
	_effects.append({
		"type": "ring",
		"pos": world_pos,
		"radius_end": 58.0,
		"color": Color(0.68, 0.82, 0.96),
		"age": 0.0,
		"duration": 0.2
	})
	_spawn_sparks(world_pos, 6, Color(0.75, 0.88, 1.0), 220.0)
	_add_floating_text("GUARD", Color(0.72, 0.84, 0.96), world_pos + Vector2(0, -54), 19)


func _on_attack_hit(world_pos: Vector2, _target: Node, damage: int, is_riposte: bool) -> void:
	var col: Color = Color(1.0, 0.78, 0.28) if is_riposte else Color(0.95, 0.95, 1.0)
	_spawn_sparks(world_pos, 10 if is_riposte else 7, col, 320.0 if is_riposte else 230.0)
	_effects.append({
		"type": "slash_line",
		"pos": world_pos,
		"angle": randf_range(-0.55, 0.55),
		"length": 135.0 if is_riposte else 85.0,
		"color": col,
		"age": 0.0,
		"duration": 0.16
	})
	var label: String = "%d! RIPOSTE" % damage if is_riposte else str(damage)
	_add_floating_text(label, col, world_pos + Vector2(randf_range(-16, 16), -45), 24 if is_riposte else 20)


func _on_posture_broken(_enemy: Node, world_pos: Vector2) -> void:
	_effects.append({
		"type": "ring",
		"pos": world_pos,
		"radius_end": 120.0,
		"color": Color(1.0, 0.34, 0.25),
		"age": 0.0,
		"duration": 0.35
	})
	_add_floating_text("POSTURE BROKEN! [J/攻击 处决]", Color(1.0, 0.42, 0.32), world_pos + Vector2(0, -82), 24)


func _on_executed(_enemy: Node, world_pos: Vector2) -> void:
	_effects.append({
		"type": "slash_line",
		"pos": world_pos,
		"angle": -0.35,
		"length": 260.0,
		"color": Color(1.0, 0.22, 0.22),
		"age": 0.0,
		"duration": 0.28
	})
	_effects.append({
		"type": "ring",
		"pos": world_pos,
		"radius_end": 150.0,
		"color": Color(1.0, 0.28, 0.24),
		"age": 0.0,
		"duration": 0.32
	})
	_spawn_sparks(world_pos, 22, Color(1.0, 0.3, 0.25), 480.0)
	_add_floating_text("EXECUTION!", Color(1.0, 0.25, 0.25), world_pos + Vector2(0, -90), 30)


func _on_combat_feedback(text: String, color: Color, world_pos: Vector2) -> void:
	_add_floating_text(text, color, world_pos, 21)


func _spawn_sparks(pos: Vector2, count: int, color: Color, speed: float) -> void:
	for i in count:
		var ang: float = randf() * TAU
		var spd: float = randf_range(speed * 0.45, speed)
		_effects.append({
			"type": "spark",
			"pos": pos,
			"vel": Vector2.from_angle(ang) * spd,
			"color": color,
			"age": 0.0,
			"duration": randf_range(0.16, 0.32)
		})


func _add_floating_text(text: String, color: Color, pos: Vector2, font_size: int) -> void:
	_floating_texts.append({
		"text": text,
		"color": color,
		"pos": pos,
		"font_size": font_size,
		"age": 0.0,
		"duration": 0.85
	})


func _process(delta: float) -> void:
	var dirty: bool = not _effects.is_empty() or not _floating_texts.is_empty()
	for i in range(_effects.size() - 1, -1, -1):
		var fx: Dictionary = _effects[i]
		fx["age"] = float(fx["age"]) + delta
		if fx["type"] == "spark":
			var vel: Vector2 = fx["vel"]
			vel.y += 780.0 * delta
			fx["vel"] = vel
			fx["pos"] = Vector2(fx["pos"]) + vel * delta
		elif fx["type"] == "dust":
			var dvel: Vector2 = fx["vel"]
			dvel = dvel.lerp(Vector2(0.0, -18.0), clampf(delta * 6.5, 0.0, 1.0))
			fx["vel"] = dvel
			fx["pos"] = Vector2(fx["pos"]) + dvel * delta
		if float(fx["age"]) >= float(fx["duration"]):
			_effects.remove_at(i)

	for i in range(_floating_texts.size() - 1, -1, -1):
		var ft: Dictionary = _floating_texts[i]
		ft["age"] = float(ft["age"]) + delta
		ft["pos"] = Vector2(ft["pos"]) + Vector2(0.0, -48.0 * delta)
		if float(ft["age"]) >= float(ft["duration"]):
			_floating_texts.remove_at(i)

	if dirty:
		queue_redraw()


func _draw() -> void:
	for fx in _effects:
		var t: float = clampf(float(fx["age"]) / maxf(float(fx["duration"]), 0.001), 0.0, 1.0)
		var alpha: float = 1.0 - t
		var pos: Vector2 = to_local(fx["pos"])
		match str(fx["type"]):
			"parry_burst":
				# 标志性完美弹反：扩展冲击金环 + 锋利十字星芒
				var ring_r: float = lerpf(16.0, 128.0, 1.0 - pow(1.0 - t, 3.0))
				draw_arc(pos, ring_r, 0.0, TAU, 32, Color(1.0, 0.9, 0.45, alpha), maxf(1.5, 6.0 * alpha))
				var ray_len: float = lerpf(28.0, 118.0, sin(t * PI))
				var ray_w: float = maxf(2.0, 8.0 * alpha)
				draw_line(pos + Vector2(-ray_len, 0), pos + Vector2(ray_len, 0), Color(1.0, 0.98, 0.85, alpha), ray_w)
				draw_line(pos + Vector2(0, -ray_len * 0.85), pos + Vector2(0, ray_len * 0.85), Color(1.0, 0.98, 0.85, alpha), ray_w)
				draw_circle(pos, lerpf(24.0, 4.0, t), Color(1.0, 1.0, 0.92, alpha * 0.85))
			"crimson_star":
				# 红光不可格挡警告星芒
				var len_c: float = lerpf(12.0, 76.0, sin(t * PI))
				var col_c := Color(1.0, 0.14, 0.18, alpha)
				draw_line(pos + Vector2(-len_c, 0), pos + Vector2(len_c, 0), col_c, 5.0 * alpha)
				draw_line(pos + Vector2(0, -len_c), pos + Vector2(0, len_c), col_c, 5.0 * alpha)
				draw_line(pos + Vector2(-len_c * 0.6, -len_c * 0.6), pos + Vector2(len_c * 0.6, len_c * 0.6), col_c, 3.0 * alpha)
				draw_line(pos + Vector2(len_c * 0.6, -len_c * 0.6), pos + Vector2(-len_c * 0.6, len_c * 0.6), col_c, 3.0 * alpha)
				draw_arc(pos, lerpf(10.0, 48.0, t), 0.0, TAU, 24, col_c, 3.0 * alpha)
			"ring":
				var r_end: float = float(fx["radius_end"])
				var c: Color = fx["color"]
				c.a = alpha
				draw_arc(pos, lerpf(12.0, r_end, 1.0 - pow(1.0 - t, 2.0)), 0.0, TAU, 28, c, maxf(1.5, 4.5 * alpha))
			"slash_line":
				var ang: float = float(fx["angle"])
				var half_l: float = float(fx["length"]) * 0.5 * (0.65 + 0.35 * t)
				var d := Vector2.from_angle(ang) * half_l
				var c2: Color = fx["color"]
				c2.a = alpha
				draw_line(pos - d, pos + d, c2, maxf(2.0, 7.0 * alpha))
			"spark":
				var v: Vector2 = fx["vel"]
				var tail: Vector2 = pos - v.normalized() * minf(v.length() * 0.045, 22.0)
				var c3: Color = fx["color"]
				c3.a = alpha
				draw_line(pos, tail, c3, maxf(1.5, 3.5 * alpha))
			"afterimage":
				var sz: Vector2 = fx["size"]
				var c4: Color = fx["color"]
				c4.a *= alpha * 0.45
				draw_rect(Rect2(pos - Vector2(sz.x * 0.5, sz.y), sz), c4)
			"knight_afterimage":
				var facing_a: float = float(fx["facing"])
				var lean_a: float = float(fx["lean"])
				var sq_a: Vector2 = fx["squash"]
				var c_k: Color = fx["color"]
				c_k.a *= alpha * 0.48
				draw_set_transform(pos, lean_a, sq_a)
				draw_rect(Rect2(-14, -70, 28, 44), c_k)
				draw_colored_polygon(PackedVector2Array([
					Vector2(-13, -70), Vector2(-12, -92), Vector2(0, -98),
					Vector2(13, -88), Vector2(13, -70)
				]), c_k)
				draw_line(Vector2(-facing_a * 8.0, -68.0), Vector2(-facing_a * 42.0, -34.0), c_k, 10.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"dust":
				var r_d: float = float(fx["radius"]) * (0.75 + 0.65 * t)
				var c_d: Color = fx["color"]
				c_d.a *= alpha
				draw_circle(pos, r_d, c_d)
			"jump_ring":
				var is_d: bool = bool(fx["is_double"])
				var rx: float = lerpf(14.0, 62.0 if is_d else 44.0, 1.0 - pow(1.0 - t, 3.0))
				var ry: float = rx * 0.28
				var c_j: Color = fx["color"]
				c_j.a *= alpha
				var pts := PackedVector2Array()
				for seg in 21:
					var a: float = (float(seg) / 20.0) * TAU
					pts.append(pos + Vector2(cos(a) * rx, sin(a) * ry))
				draw_polyline(pts, c_j, maxf(1.5, (4.5 if is_d else 3.0) * alpha))

	var font: Font = ThemeDB.fallback_font
	for ft in _floating_texts:
		var t2: float = clampf(float(ft["age"]) / maxf(float(ft["duration"]), 0.001), 0.0, 1.0)
		var alpha2: float = 1.0 - pow(t2, 1.8)
		var pos2: Vector2 = to_local(ft["pos"])
		var col2: Color = ft["color"]
		col2.a = alpha2
		var fsize: int = int(ft["font_size"])
		var txt: String = str(ft["text"])
		# 阴影 + 清晰文字
		draw_string(font, pos2 + Vector2(2, 2), txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, Color(0, 0, 0, alpha2 * 0.8))
		draw_string(font, pos2, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, col2)
