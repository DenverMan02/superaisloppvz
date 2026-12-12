@tool
extends Node2D
## A procedurally drawn plant with a small, data-driven set of prototype behaviors.

signal projectile_requested(origin: Vector2, lane_index: int, damage: float, projectile_speed: float, is_solar_pea: bool, max_travel_distance: float)
signal sun_produced(origin: Vector2, amount: int)

@export_enum("Peashooter", "Repeater", "Gatling Pea", "Sunflower", "Twin Sunflower", "Sun Tower", "Solar Pea", "Wall-nut", "Tall-nut", "Jugger-nut", "Sunflower Seeds", "Pea-nut", "Three-nut")
var plant_type: int = 0
@export_range(0, 19, 1) var lane_index: int = 0
@export_range(0, 29, 1) var column_index: int = 0
@export var cell_size: Vector2 = Vector2(88.0, 88.0)
@export var health: float = 300.0

# The element chart is not finalized yet. Keep this explicit and empty rather
# than silently assigning a speculative elemental affinity to these plants.
@export var elements: Array[String] = []

var _has_target: bool = false
var _fire_clock: float = 0.0
var _burst_clock: float = 0.0
var _shots_remaining: int = 0
var _total_shots_fired: int = 0
var _production_clock: float = 0.0
var _animation_time: float = 0.0
var _animation_phase: float = 0.0
var _blink_amount: float = 0.0

# A small hand-built rig: the root and basal leaves stay fixed while the
# flexible upper stem carries the head through its idle and firing poses.
var _shoot_phase: int = 0
var _shoot_phase_clock: float = 0.0
var _shoot_stem_bend: float = 0.0
var _queued_solar_shots: Array[bool] = []

# Flower production raises every head, holds at the top while suns spawn,
# then lowers the heads back onto their idle stems.
var _sun_animation_phase: int = 0
var _sun_animation_clock: float = 0.0
var _sun_reach: float = 0.0
var _max_health: float = 300.0
var _damage_since_sun: float = 0.0


func _ready() -> void:
	_max_health = max_health_for_type(plant_type)
	health = _max_health
	_production_clock = _production_interval() * 0.55
	_animation_phase = float((lane_index * 7 + column_index * 11) % 13) * 0.37
	queue_redraw()


func _process(delta: float) -> void:
	_animation_time += delta
	var blink_phase := fposmod(_animation_time + _animation_phase, 4.6)
	_blink_amount = sin(blink_phase / 0.16 * PI) if blink_phase < 0.16 else 0.0

	if is_shooter():
		_process_shoot_animation(delta)
		_process_shooter(delta)
	elif plant_type != 10:
		_process_sun_production(delta)

	queue_redraw()


static func name_for_type(value: int) -> String:
	match value:
		0:
			return "Peashooter"
		1:
			return "Repeater"
		2:
			return "Gatling Pea"
		3:
			return "Sunflower"
		4:
			return "Twin Sunflower"
		5:
			return "Sun Tower"
		6:
			return "Solar Pea"
		7:
			return "Wall-nut"
		8:
			return "Tall-nut"
		9:
			return "Jugger-nut"
		10:
			return "Sunflower Seeds"
		11:
			return "Pea-nut"
		12:
			return "Three-nut"
	return "Unknown"


static func sun_cost_for_type(value: int) -> int:
	# Initial balancing placeholders; tune these after the first playtest.
	match value:
		0:
			return 100
		1:
			return 200
		2:
			return 300
		3:
			return 50
		4:
			return 150
		5:
			return 250
		6:
			return 200
		7:
			return 50
	return 9999


func get_sun_cost() -> int:
	return sun_cost_for_type(plant_type)


static func tier_for_type(value: int) -> int:
	match value:
		0, 3, 7:
			return 1
		1, 4, 6, 8, 10, 11:
			return 2
		2, 5, 9, 12:
			return 3
	return 0


static func max_health_for_type(value: int) -> float:
	# Defensive values are prototype tuning placeholders, not final balance.
	match value:
		7:
			return 1200.0
		8:
			return 1900.0
		9:
			return 2800.0
		10:
			return 1400.0
		11:
			return 1550.0
		12:
			return 2300.0
	return 300.0


static func fusion_result_for_type(value: int) -> int:
	# Repeated self-fusions advance each pure plant through its tier line.
	match value:
		0:
			return 1
		1:
			return 2
		3:
			return 4
		4:
			return 5
		7:
			return 8
		8:
			return 9
	return -1


static func fusion_result_for_pair(first_type: int, second_type: int) -> int:
	# Cross-species recipes are authored individually; unlisted pairs stay invalid.
	if (first_type == 0 and second_type == 3) or (first_type == 3 and second_type == 0):
		return 6 # Solar Pea
	if (first_type == 3 and second_type == 7) or (first_type == 7 and second_type == 3):
		return 10 # Sunflower Seeds
	if (first_type == 0 and second_type == 7) or (first_type == 7 and second_type == 0):
		return 11 # Pea-nut
	if (first_type == 8 and second_type == 11) or (first_type == 11 and second_type == 8):
		return 12 # Three-nut
	if first_type != second_type:
		return -1
	return fusion_result_for_type(first_type)

func set_plant_type(value: int) -> void:
	var health_ratio := clampf(health / maxf(_max_health, 1.0), 0.0, 1.0)
	plant_type = value
	_max_health = max_health_for_type(plant_type)
	health = _max_health * health_ratio
	_damage_since_sun = 0.0
	_shots_remaining = 0
	_total_shots_fired = 0
	_fire_clock = 0.0
	_queued_solar_shots.clear()
	_shoot_phase = 0
	_shoot_phase_clock = 0.0
	_shoot_stem_bend = 0.0
	_sun_animation_phase = 0
	_sun_animation_clock = 0.0
	_sun_reach = 0.0
	_production_clock = _production_interval() * 0.55
	queue_redraw()


func is_shooter() -> bool:
	return plant_type == 0 or plant_type == 1 or plant_type == 2 or plant_type == 6 or plant_type == 11 or plant_type == 12


func get_attack_range_pixels() -> float:
	# Pea-nut and Three-nut inherit the short-range firing restriction.
	if plant_type == 11 or plant_type == 12:
		return cell_size.x * 4.0
	return -1.0


func set_target_available(value: bool) -> void:
	_has_target = value
	if not _has_target:
		_shots_remaining = 0
		_queued_solar_shots.clear()
		_fire_clock = minf(_fire_clock, 0.12)


func take_damage(amount: float) -> void:
	var applied_damage := minf(maxf(amount, 0.0), maxf(health, 0.0))
	health = maxf(health - amount, 0.0)

	if plant_type == 10 and applied_damage > 0.0:
		# Every quarter of its maximum health lost produces one 25-sun pickup.
		var damage_threshold := _max_health * 0.25
		_damage_since_sun += applied_damage
		while damage_threshold > 0.0 and _damage_since_sun >= damage_threshold:
			_damage_since_sun -= damage_threshold
			var scale_factor := minf(cell_size.x / 168.0, cell_size.y / 150.0)
			sun_produced.emit(to_global(Vector2(0.0, -57.0 * scale_factor)), 25)

	if health <= 0.0:
		queue_free()
	else:
		queue_redraw()


func _process_shooter(delta: float) -> void:
	if not _has_target:
		return

	if _shots_remaining > 0:
		_burst_clock -= delta
		if _burst_clock <= 0.0:
			_total_shots_fired += 1
			var solar_shot := plant_type == 6 and _total_shots_fired % 7 == 0
			_queued_solar_shots.append(solar_shot)
			_shots_remaining -= 1
			_burst_clock = _burst_gap()
			if _shots_remaining == 0:
				_fire_clock = _fire_interval()
		return

	_fire_clock -= delta
	if _fire_clock <= 0.0:
		_shots_remaining = _shot_count()
		_burst_clock = 0.0


func _process_shoot_animation(delta: float) -> void:
	if _shoot_phase == 0:
		if _queued_solar_shots.is_empty():
			_shoot_stem_bend = 0.0
			return
		_shoot_phase = 1
		_shoot_phase_clock = 0.0

	_shoot_phase_clock += delta
	match _shoot_phase:
		1:
			# Wind the whole upper stem backward. The head follows the stalk
			# tip but is drawn independently at zero rotation.
			var pull_amount := clampf(_shoot_phase_clock / 0.14, 0.0, 1.0)
			pull_amount = pull_amount * pull_amount * (3.0 - 2.0 * pull_amount)
			_shoot_stem_bend = lerpf(0.0, -0.25, pull_amount)
			if _shoot_phase_clock >= 0.14:
				_shoot_phase = 2
				_shoot_phase_clock = 0.0
		2:
			# Reverse through neutral and go past it into a forward snap.
			var thrust_amount := clampf(_shoot_phase_clock / 0.10, 0.0, 1.0)
			_shoot_stem_bend = lerpf(-0.25, 0.23, thrust_amount)
			if _shoot_phase_clock >= 0.10:
				_emit_queued_shot()
				_shoot_phase = 3
				_shoot_phase_clock = 0.0
		3:
			# Damped recoil carries the stem back through neutral and settles.
			_shoot_stem_bend = 0.23 * exp(-13.0 * _shoot_phase_clock) * cos(30.0 * _shoot_phase_clock)
			if _shoot_phase_clock >= 0.24:
				_shoot_phase = 0
				_shoot_phase_clock = 0.0
				_shoot_stem_bend = 0.0


func _emit_queued_shot() -> void:
	if _queued_solar_shots.is_empty():
		return

	var solar_shot: bool = _queued_solar_shots.pop_front()
	var s := minf(cell_size.x / 168.0, cell_size.y / 150.0)
	var muzzle_world: Vector2
	if plant_type == 11 or plant_type == 12:
		# Nut shooters have no stem; their muzzle is attached directly to the shell.
		muzzle_world = Vector2(37.0 * s, -8.0 * s)
	else:
		var stem_root := Vector2(0.0, 29.0 * s)
		var head_center := _pea_head_center(s)
		var stem_angle := _pea_stem_angle()
		var head_world_center := stem_root + (head_center - stem_root).rotated(stem_angle)
		var muzzle_offset := Vector2(38.0 * s * 0.66, -38.0 * s * 0.02)
		muzzle_world = head_world_center + muzzle_offset
	projectile_requested.emit(
		to_global(muzzle_world),
		lane_index,
		_projectile_damage(),
		560.0,
		solar_shot,
		_projectile_range_pixels()
	)


func _process_sun_production(delta: float) -> void:
	match _sun_animation_phase:
		0:
			_production_clock -= delta
			if _production_clock <= 0.0:
				_sun_animation_phase = 1
				_sun_animation_clock = 0.0
		1:
			_sun_animation_clock += delta
			var raise_amount := clampf(_sun_animation_clock / 0.24, 0.0, 1.0)
			_sun_reach = raise_amount * raise_amount * (3.0 - 2.0 * raise_amount)
			if raise_amount >= 1.0:
				_sun_animation_phase = 2
				_sun_animation_clock = 0.0
		2:
			_sun_reach = 1.0
			_sun_animation_clock += delta
			if _sun_animation_clock >= 0.12:
				_emit_produced_suns()
				_sun_animation_phase = 3
				_sun_animation_clock = 0.0
		3:
			_sun_animation_clock += delta
			var lower_amount := clampf(_sun_animation_clock / 0.30, 0.0, 1.0)
			var eased_lower := lower_amount * lower_amount * (3.0 - 2.0 * lower_amount)
			_sun_reach = 1.0 - eased_lower
			if lower_amount >= 1.0:
				_sun_reach = 0.0
				_sun_animation_phase = 0
				_sun_animation_clock = 0.0
				_production_clock = _production_interval()


func _emit_produced_suns() -> void:
	var s := minf(cell_size.x / 168.0, cell_size.y / 150.0)
	var heads := _flower_head_specs(s)
	for head_index in range(heads.size()):
		var spec: Dictionary = heads[head_index]
		var radius: float = spec["radius"]
		var spawn_position := _flower_head_world_position(head_index, s, Vector2(0.0, -radius * 1.12))
		sun_produced.emit(spawn_position, _production_amount())


func _pea_stem_angle() -> float:
	# The stalk has a visible idle sway, but the head stays perfectly upright.
	return sin(_animation_time * 1.15 + _animation_phase) * 0.14 + _shoot_stem_bend


func _pea_head_center(s: float) -> Vector2:
	return Vector2(-1.0 * s, -49.0 * s)


func _flower_stem_angle(head_index: int) -> float:
	return sin(_animation_time * 1.1 + _animation_phase + float(head_index) * 0.83) * 0.038


func _flower_head_specs(s: float) -> Array[Dictionary]:
	var heads: Array[Dictionary] = []
	match plant_type:
		3:
			heads.append({"root": Vector2(0.0, 29.0 * s), "center": Vector2(0.0, -48.0 * s), "radius": 23.0 * s})
		4:
			heads.append({"root": Vector2(-2.0 * s, 29.0 * s), "center": Vector2(-25.0 * s, -44.0 * s), "radius": 19.0 * s})
			heads.append({"root": Vector2(2.0 * s, 29.0 * s), "center": Vector2(26.0 * s, -59.0 * s), "radius": 19.0 * s})
		5:
			heads.append({"root": Vector2(-2.0 * s, 29.0 * s), "center": Vector2(-40.0 * s, -43.0 * s), "radius": 21.0 * s})
			heads.append({"root": Vector2(2.0 * s, 29.0 * s), "center": Vector2(40.0 * s, -48.0 * s), "radius": 21.0 * s})
			heads.append({"root": Vector2(0.0, 21.0 * s), "center": Vector2(0.0, -68.0 * s), "radius": 21.0 * s})
	return heads


func _flower_head_world_position(head_index: int, s: float, extra_offset: Vector2 = Vector2.ZERO) -> Vector2:
	var heads := _flower_head_specs(s)
	var spec: Dictionary = heads[head_index]
	var root: Vector2 = spec["root"]
	var center: Vector2 = spec["center"] + Vector2(0.0, -14.0 * s * _sun_reach) + extra_offset
	var angle := _flower_stem_angle(head_index)
	return to_global(root + (center - root).rotated(angle))


func _shot_count() -> int:
	match plant_type:
		1:
			return 2
		2:
			return 4
		12:
			return 3
	return 1


func _projectile_damage() -> float:
	if plant_type == 11 or plant_type == 12:
		return 30.0
	return 20.0


func _projectile_range_pixels() -> float:
	return get_attack_range_pixels()


func _burst_gap() -> float:
	if plant_type == 2:
		return 0.11
	return 0.16


func _fire_interval() -> float:
	if plant_type == 2 or plant_type == 12:
		return 1.55
	return 1.35


func _production_interval() -> float:
	match plant_type:
		3:
			return 12.0
		4:
			return 6.0
		5:
			return 10.0
	return 999999.0


func _sun_drop_count() -> int:
	match plant_type:
		4:
			return 2
		5:
			return 3
	return 1


func _production_amount() -> int:
	# Each Sun Tower head produces a larger pickup; other flower heads
	# produce one normal pickup each.
	if plant_type == 5:
		return 50
	return 25


func _draw() -> void:
	var s := minf(cell_size.x / 168.0, cell_size.y / 150.0)

	match plant_type:
		0:
			_draw_pea_plant(s, false)
		1:
			_draw_pea_plant(s, true)
		2:
			_draw_gatling_pea(s)
		3:
			_draw_sunflower(s)
		4:
			_draw_twin_sunflower(s)
		5:
			_draw_sun_tower(s)
		6:
			_draw_solar_pea(s)
		7:
			_draw_wallnut(s)
		8:
			_draw_tallnut(s)
		9:
			_draw_juggernut(s)
		10:
			_draw_sunflower_seeds(s)
		11:
			_draw_pea_nut(s)
		12:
			_draw_three_nut(s)




func _ellipse_points(center: Vector2, radius_x: float, radius_y: float, rotation: float = 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point_index in range(28):
		var angle := TAU * float(point_index) / 28.0
		var point := Vector2(cos(angle) * radius_x, sin(angle) * radius_y).rotated(rotation)
		points.append(center + point)
	return points


func _draw_ellipse(
	center: Vector2,
	radius_x: float,
	radius_y: float,
	fill: Color,
	outline: Color,
	line_width: float,
	rotation: float = 0.0
) -> void:
	var points := _ellipse_points(center, radius_x, radius_y, rotation)
	draw_colored_polygon(points, fill)
	if line_width > 0.0:
		for point_index in range(points.size()):
			draw_line(points[point_index], points[(point_index + 1) % points.size()], outline, line_width)


func _draw_outlined_polygon(points: PackedVector2Array, fill: Color, outline: Color, line_width: float) -> void:
	draw_colored_polygon(points, fill)
	for point_index in range(points.size()):
		draw_line(points[point_index], points[(point_index + 1) % points.size()], outline, line_width)


func _draw_leaf(center: Vector2, length: float, half_width: float, angle: float, s: float) -> void:
	var direction := Vector2(cos(angle), sin(angle))
	var side := Vector2(-direction.y, direction.x)
	var base := center - direction * length * 0.5
	var tip := center + direction * length * 0.5
	var points := PackedVector2Array([
		base,
		center - direction * length * 0.12 + side * half_width,
		tip,
		center - direction * length * 0.12 - side * half_width
	])
	_draw_outlined_polygon(points, Color("#65ae45"), Color("#286238"), 3.0 * s)
	draw_line(base + direction * length * 0.16, tip - direction * length * 0.13, Color("#a6d96a"), 1.5 * s)


func _draw_base_rosette(s: float) -> void:
	# Three broad basal leaves give every plant a planted, leafy silhouette.
	_draw_leaf(Vector2(-13.0 * s, 27.0 * s), 43.0 * s, 13.0 * s, PI + 0.08, s)
	_draw_leaf(Vector2(14.0 * s, 27.0 * s), 43.0 * s, 13.0 * s, -0.08, s)
	_draw_leaf(Vector2(0.0, 27.0 * s), 31.0 * s, 12.0 * s, -PI * 0.5, s)


func _draw_stem_segment(from: Vector2, to: Vector2, s: float) -> void:
	draw_line(from, to, Color("#245d32"), 10.0 * s)
	draw_line(from, to, Color("#63ad49"), 6.0 * s)
	draw_line(
		from + Vector2(-1.4 * s, 0.0),
		to + Vector2(-1.4 * s, 0.0),
		Color("#a1d46a"),
		1.5 * s
	)


func _stem_curve_point(from: Vector2, to: Vector2, bend: float, t: float, s: float) -> Vector2:
	var control := from.lerp(to, 0.5) + Vector2(sin(bend) * 48.0 * s, 0.0)
	var inverse_t := 1.0 - t
	return from * inverse_t * inverse_t + control * 2.0 * inverse_t * t + to * t * t


func _draw_flexible_stem(from: Vector2, to: Vector2, bend: float, s: float) -> void:
	# Draw a visibly curved stalk in battlefield-local coordinates. The root
	# stays planted; the full stalk endpoint swings left/right with the head.
	var points := PackedVector2Array([from])
	for segment_index in range(1, 9):
		var t := float(segment_index) / 8.0
		var point := _stem_curve_point(from, to, bend, t, s)
		points.append(point)

	_draw_stem_curve(points, Color("#245d32"), 10.0 * s, Vector2.ZERO)
	_draw_stem_curve(points, Color("#63ad49"), 6.0 * s, Vector2.ZERO)
	_draw_stem_curve(points, Color("#a1d46a"), 1.5 * s, Vector2(-1.4 * s, 0.0))


func _draw_stem_curve(points: PackedVector2Array, tint: Color, width: float, offset: Vector2) -> void:
	for point_index in range(1, points.size()):
		draw_line(
			points[point_index - 1] + offset,
			points[point_index] + offset,
			tint,
			width
		)


func _draw_pea_plant(
	s: float,
	is_repeater: bool,
	include_muzzle: bool = true,
	head_color_override: Color = Color(0.0, 0.0, 0.0, 0.0),
	is_gatling: bool = false
) -> void:
	var stem_root := Vector2(0.0, 29.0 * s)
	_draw_base_rosette(s)

	var stem_angle := _pea_stem_angle()
	var head_center := _pea_head_center(s)
	var head_world_center := stem_root + (head_center - stem_root).rotated(stem_angle)
	var stem_attach := head_world_center + Vector2(0.0, 24.0 * s)

	# The complete stalk bends from its planted base. The rear leaf is attached
	# to an upper-stalk point so it travels with the same curved bone.
	_draw_flexible_stem(stem_root, stem_attach, stem_angle, s)
	var leaf_anchor := _stem_curve_point(stem_root, stem_attach, stem_angle, 0.70, s)
	draw_set_transform(leaf_anchor, stem_angle * 0.68, Vector2.ONE)
	_draw_leaf(Vector2(-15.0 * s, 0.0), 37.0 * s, 12.0 * s, PI + 0.12, s)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# The head follows the swaying stalk, but is drawn at zero rotation.
	draw_set_transform(head_world_center - head_center, 0.0, Vector2.ONE)
	if is_repeater:
		_draw_leaf(Vector2(-38.0 * s, -66.0 * s), 34.0 * s, 13.0 * s, -2.0, s)
		_draw_leaf(Vector2(-48.0 * s, -51.0 * s), 33.0 * s, 12.0 * s, 2.8, s)
		_draw_leaf(Vector2(-31.0 * s, -80.0 * s), 29.0 * s, 10.0 * s, -1.7, s)

	var head_color := Color("#62b84a") if is_repeater else Color("#6ac44c")
	if head_color_override.a > 0.0:
		head_color = head_color_override
	_draw_pea_head(head_center, 38.0 * s, head_color, s, true, include_muzzle)
	if is_repeater:
		_draw_pea_brows(head_center, 38.0 * s, s)
	if is_gatling:
		_draw_gatling_helmet(head_center + Vector2(0.0, -9.0 * s), 38.0 * s, s)
		_draw_gatling_muzzle(head_center, 38.0 * s, s)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_pea_head(
	center: Vector2,
	radius: float,
	base_color: Color,
	s: float,
	show_eyes: bool = true,
	show_muzzle: bool = true,
	solar_palette: bool = false
) -> void:
	# A round pea-shaped cranium and a broad, forward-facing trumpet opening.
	var outline_color := Color("#b45c25") if solar_palette else Color("#3d8033")
	var highlight_color := Color("#ffcc55") if solar_palette else Color("#91d45a")
	draw_circle(center + Vector2(0.0, 1.0 * s), radius + 2.0 * s, outline_color)
	draw_circle(center, radius, base_color)
	_draw_ellipse(
		center + Vector2(-10.0 * s, -14.0 * s),
		radius * 0.43,
		radius * 0.23,
		highlight_color,
		highlight_color,
		0.0,
		-0.35
	)

	if show_eyes:
		for eye_index in range(2):
			var eye_x := (-0.27 if eye_index == 0 else 0.16) * radius
			var eye_y := -0.25 * radius + (2.0 * s if eye_index == 1 else 0.0)
			var eye_center := center + Vector2(eye_x, eye_y)
			var eye_height := lerpf(7.1, 0.8, _blink_amount) * s
			var shine_height := lerpf(2.7, 0.25, _blink_amount) * s
			_draw_ellipse(eye_center, 4.8 * s, eye_height, Color("#111a14"), Color("#111a14"), 0.0)
			_draw_ellipse(eye_center + Vector2(-0.8 * s, -1.2 * s), 1.7 * s, shine_height, Color.WHITE, Color.WHITE, 0.0)

	if show_muzzle:
		_draw_pea_muzzle(center, radius, s, solar_palette)


func _draw_pea_muzzle(center: Vector2, radius: float, s: float, solar_palette: bool = false) -> void:
	var muzzle_center := center + Vector2(radius * 0.66, -radius * 0.02)
	var outer_fill := Color("#c86a26") if solar_palette else Color("#2a6d2d")
	var outer_line := Color("#a84c20") if solar_palette else Color("#20532b")
	var inner_fill := Color("#f3aa43") if solar_palette else Color("#8bd44f")
	var inner_line := Color("#d47c2a") if solar_palette else Color("#347b32")
	var opening_fill := Color("#5e2c1d") if solar_palette else Color("#1a351d")
	var opening_line := Color("#a94e24") if solar_palette else Color("#245629")
	var shine_fill := Color("#ffd76b") if solar_palette else Color("#c4f07c")
	# Same muzzle geometry for Peashooter, Repeater and Solar Pea, with a
	# lighter outline weight. Gatling has its own heavier metal barrel housing.
	_draw_ellipse(muzzle_center, radius * 0.58, radius * 0.53, outer_fill, outer_line, 1.45 * s)
	_draw_ellipse(muzzle_center + Vector2(-1.0 * s, -1.0 * s), radius * 0.46, radius * 0.43, inner_fill, inner_line, 1.0 * s)
	_draw_ellipse(muzzle_center + Vector2(2.0 * s, 1.0 * s), radius * 0.31, radius * 0.34, opening_fill, opening_line, 1.0 * s)
	_draw_ellipse(muzzle_center + Vector2(-radius * 0.18, -radius * 0.24), radius * 0.20, radius * 0.08, shine_fill, shine_fill, 0.0, -0.35)


func _draw_pea_brows(center: Vector2, radius: float, s: float) -> void:
	draw_line(
		center + Vector2(-0.49 * radius, -0.48 * radius),
		center + Vector2(-0.08 * radius, -0.39 * radius),
		Color("#28602e"),
		4.5 * s
	)
	draw_line(
		center + Vector2(0.03 * radius, -0.43 * radius),
		center + Vector2(0.36 * radius, -0.57 * radius),
		Color("#28602e"),
		4.5 * s
	)


func _draw_gatling_pea(s: float) -> void:
	# Gatling shares the Repeater rig, so its helmet and barrel follow the head.
	_draw_pea_plant(s, true, false, Color("#5eaa45"), true)


func _draw_gatling_helmet(center: Vector2, radius: float, s: float) -> void:
	# Olive military helmet, curved crown, heavy rim and side ear guard.
	var dome := PackedVector2Array([
		center + Vector2(-0.98 * radius, -0.26 * radius),
		center + Vector2(-0.91 * radius, -0.84 * radius),
		center + Vector2(-0.56 * radius, -1.22 * radius),
		center + Vector2(0.12 * radius, -1.34 * radius),
		center + Vector2(0.70 * radius, -1.08 * radius),
		center + Vector2(0.98 * radius, -0.42 * radius),
		center + Vector2(0.92 * radius, -0.17 * radius),
		center + Vector2(-0.88 * radius, -0.16 * radius)
	])
	_draw_outlined_polygon(dome, Color("#777526"), Color("#252819"), 3.0 * s)
	var helmet_highlight := PackedVector2Array([
		center + Vector2(-0.77 * radius, -0.83 * radius),
		center + Vector2(-0.43 * radius, -1.13 * radius),
		center + Vector2(0.10 * radius, -1.23 * radius),
		center + Vector2(0.51 * radius, -1.03 * radius),
		center + Vector2(0.12 * radius, -0.98 * radius),
		center + Vector2(-0.54 * radius, -0.91 * radius)
	])
	_draw_outlined_polygon(helmet_highlight, Color("#85832c"), Color("#85832c"), 0.0)
	draw_line(center + Vector2(-0.98 * radius, -0.22 * radius), center + Vector2(0.98 * radius, -0.22 * radius), Color("#252819"), 5.0 * s)
	draw_line(center + Vector2(-0.83 * radius, -0.29 * radius), center + Vector2(0.82 * radius, -0.29 * radius), Color("#a09b38"), 1.5 * s)
	_draw_ellipse(center + Vector2(-0.83 * radius, -0.10 * radius), 5.5 * s, 8.5 * s, Color("#494d2b"), Color("#22261a"), 2.0 * s)
	draw_line(center + Vector2(-0.72 * radius, -0.06 * radius), center + Vector2(-0.58 * radius, 0.43 * radius), Color("#323626"), 3.0 * s)
	draw_line(center + Vector2(0.55 * radius, -0.12 * radius), center + Vector2(0.48 * radius, 0.30 * radius), Color("#323626"), 2.5 * s)
	_draw_ellipse(center + Vector2(0.48 * radius, 0.31 * radius), 3.0 * s, 2.4 * s, Color("#777b58"), Color("#292d20"), 1.0 * s)
	_draw_gatling_star(center + Vector2(0.31 * radius, -0.88 * radius), 5.8 * s)


func _draw_gatling_star(center: Vector2, outer_radius: float) -> void:
	var points := PackedVector2Array()
	for point_index in range(10):
		var angle := -PI * 0.5 + float(point_index) * PI / 5.0
		var radius := outer_radius if point_index % 2 == 0 else outer_radius * 0.43
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(points, Color("#fff9e8"))


func _draw_gatling_muzzle(center: Vector2, radius: float, s: float) -> void:
	# Metallic barrel housing with four dark circular ports.
	var muzzle_center := center + Vector2(radius * 0.78, -radius * 0.01)
	_draw_ellipse(muzzle_center, radius * 0.60, radius * 0.58, Color("#34452b"), Color("#1f3324"), 2.5 * s)
	_draw_ellipse(muzzle_center, radius * 0.48, radius * 0.46, Color("#c4c9b7"), Color("#657064"), 2.2 * s)
	_draw_ellipse(muzzle_center + Vector2(-1.0 * s, -1.0 * s), radius * 0.36, radius * 0.35, Color("#e1e4d8"), Color("#7a8476"), 1.0 * s)
	for port_index in range(4):
		var port_x := -1.0 if port_index % 2 == 0 else 1.0
		var port_y := -1.0 if port_index < 2 else 1.0
		var port_center := muzzle_center + Vector2(port_x * 6.6 * s, port_y * 6.6 * s)
		_draw_ellipse(port_center, 4.2 * s, 4.2 * s, Color("#26342d"), Color("#667069"), 1.1 * s)
		_draw_ellipse(port_center, 2.8 * s, 2.8 * s, Color("#0b120f"), Color("#0b120f"), 0.0)



func _draw_solar_pea(s: float) -> void:
	# Solar Pea uses the same anchored, flexing stalk as the green shooters.
	var stem_root := Vector2(0.0, 29.0 * s)
	_draw_base_rosette(s)

	var stem_angle := _pea_stem_angle()
	var head_center := _pea_head_center(s)
	var head_world_center := stem_root + (head_center - stem_root).rotated(stem_angle)
	var stem_attach := head_world_center + Vector2(0.0, 24.0 * s)
	_draw_flexible_stem(stem_root, stem_attach, stem_angle, s)
	var leaf_anchor := _stem_curve_point(stem_root, stem_attach, stem_angle, 0.70, s)
	draw_set_transform(leaf_anchor, stem_angle * 0.68, Vector2.ONE)
	_draw_leaf(Vector2(-15.0 * s, 0.0), 37.0 * s, 12.0 * s, PI + 0.12, s)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Solar Pea's head remains perfectly level while the stalk bends beneath it.
	draw_set_transform(head_world_center - head_center, 0.0, Vector2.ONE)
	_draw_solar_petals(head_center, 30.0 * s, s)
	_draw_pea_head(head_center, 38.0 * s, Color("#e99a37"), s, true, true, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_solar_petals(center: Vector2, radius: float, s: float) -> void:
	# Identical petal count, rounded ellipse proportions, overlap and rotation
	# to the regular Sunflower; only the gold/orange palette is changed.
	for petal_index in range(18):
		var angle := TAU * float(petal_index) / 18.0
		var direction := Vector2(cos(angle), sin(angle))
		var petal_center := center + direction * radius * 1.12
		var petal_color := Color("#ffec35") if petal_index % 2 == 0 else Color("#ffc52b")
		_draw_ellipse(
			petal_center,
			radius * 0.31,
			radius * 0.59,
			petal_color,
			Color("#d98522"),
			1.0 * s,
			angle - PI * 0.5
		)


func _draw_flower_branch(from: Vector2, to: Vector2, s: float) -> void:
	_draw_stem_segment(from, to, s)


func _draw_sunflower_head(center: Vector2, radius: float, s: float) -> void:
	# Wide, rounded golden petals; the warm seed disk and face sit in front.
	for petal_index in range(18):
		var angle := TAU * float(petal_index) / 18.0
		var direction := Vector2(cos(angle), sin(angle))
		var petal_center := center + direction * radius * 1.12
		var petal_color := Color("#fff17a") if petal_index % 2 == 0 else Color("#ffd94b")
		_draw_ellipse(
			petal_center,
			radius * 0.31,
			radius * 0.59,
			petal_color,
			Color("#d5ad40"),
			1.0 * s,
			angle - PI * 0.5
		)

	# A clean, mostly flat orange seed disk with only a gentle rim.
	draw_circle(center, radius * 0.99, Color("#a85f2a"))
	draw_circle(center + Vector2(-radius * 0.03, -radius * 0.03), radius * 0.91, Color("#d88635"))
	draw_circle(center + Vector2(-radius * 0.05, -radius * 0.07), radius * 0.84, Color("#e99b3e"))

	for eye_side in range(2):
		var eye_x := (-0.29 if eye_side == 0 else 0.29) * radius
		var eye_center := center + Vector2(eye_x, -0.16 * radius)
		var eye_height := lerpf(0.20, 0.025, _blink_amount) * radius
		var shine_height := lerpf(0.075, 0.008, _blink_amount) * radius
		_draw_ellipse(eye_center, 0.105 * radius, eye_height, Color("#271b16"), Color("#271b16"), 0.0)
		_draw_ellipse(eye_center + Vector2(-0.025 * radius, -0.055 * radius), 0.035 * radius, shine_height, Color.WHITE, Color.WHITE, 0.0)

	draw_arc(
		center + Vector2(0.0, radius * 0.13),
		radius * 0.51,
		0.18,
		PI - 0.18,
		24,
		Color("#2d1c15"),
		2.2 * s
	)


func _draw_flower_bone(root: Vector2, base_center: Vector2, radius: float, s: float, head_index: int) -> void:
	var head_center := base_center + Vector2(0.0, -14.0 * s * _sun_reach)
	var sway := _flower_stem_angle(head_index)
	draw_set_transform(root - root.rotated(sway), sway, Vector2.ONE)
	_draw_flower_branch(root, head_center + Vector2(0.0, radius * 0.74), s)
	_draw_sunflower_head(head_center, radius, s)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sunflower(s: float) -> void:
	_draw_base_rosette(s)
	_draw_leaf(Vector2(-14.0 * s, -1.0 * s), 30.0 * s, 9.0 * s, PI + 0.2, s)
	_draw_leaf(Vector2(14.0 * s, 8.0 * s), 30.0 * s, 9.0 * s, -0.25, s)
	var spec: Dictionary = _flower_head_specs(s)[0]
	_draw_flower_bone(spec["root"], spec["center"], spec["radius"], s, 0)


func _draw_twin_sunflower(s: float) -> void:
	_draw_base_rosette(s)
	_draw_leaf(Vector2(-28.0 * s, -1.0 * s), 30.0 * s, 9.0 * s, PI + 0.18, s)
	_draw_leaf(Vector2(21.0 * s, 2.0 * s), 31.0 * s, 9.0 * s, -0.22, s)
	var heads := _flower_head_specs(s)
	for head_index in range(heads.size()):
		var spec: Dictionary = heads[head_index]
		_draw_flower_bone(spec["root"], spec["center"], spec["radius"], s, head_index)


func _draw_sun_tower(s: float) -> void:
	_draw_base_rosette(s)
	_draw_leaf(Vector2(-32.0 * s, 0.0), 30.0 * s, 8.5 * s, PI + 0.18, s)
	_draw_leaf(Vector2(32.0 * s, -2.0 * s), 30.0 * s, 8.5 * s, -0.18, s)
	_draw_leaf(Vector2(-1.0 * s, -28.0 * s), 26.0 * s, 7.5 * s, -PI * 0.5, s)
	var heads := _flower_head_specs(s)
	for head_index in range(heads.size()):
		var spec: Dictionary = heads[head_index]
		_draw_flower_bone(spec["root"], spec["center"], spec["radius"], s, head_index)



func _draw_wallnut(s: float) -> void:
	_draw_nut_shell(s, 1.0, 1.0, Color("#b77b43"))


func _draw_tallnut(s: float) -> void:
	_draw_nut_shell(s, 0.88, 1.22, Color("#b9844b"))
	# A thick crown ridge makes Tall-nut read as a larger defensive upgrade.
	draw_arc(Vector2(0.0, -49.0 * s), 27.0 * s, PI * 1.08, PI * 1.92, 24, Color("#e1b875"), 3.0 * s)


func _draw_juggernut(s: float) -> void:
	_draw_nut_shell(s, 1.08, 1.28, Color("#9d673c"))
	# Broad armor bands and rivets distinguish the final pure-fusion form.
	_draw_outlined_polygon(
		PackedVector2Array([
			Vector2(-31.0, -22.0) * s,
			Vector2(-25.0, -34.0) * s,
			Vector2(27.0, -34.0) * s,
			Vector2(34.0, -20.0) * s,
			Vector2(30.0, -9.0) * s,
			Vector2(-30.0, -9.0) * s
		]),
		Color("#6d533e"),
		Color("#45382e"),
		2.0 * s
	)
	for rivet_x in [-23.0, 23.0]:
		_draw_ellipse(Vector2(rivet_x * s, -22.0 * s), 3.2 * s, 3.2 * s, Color("#d5b17c"), Color("#4b392a"), 1.0 * s)


func _draw_sunflower_seeds(s: float) -> void:
	_draw_nut_shell(s, 0.96, 0.94, Color("#b77b43"))
	# A compact flower sits directly on the shell; there is deliberately no stalk.
	_draw_sunflower_head(Vector2(0.0, -43.0 * s), 14.5 * s, s)


func _draw_pea_nut(s: float) -> void:
	_draw_nut_shell(s, 1.0, 1.0, Color("#ad7845"))
	_draw_nut_muzzle(Vector2(29.0 * s, -6.0 * s), 17.0 * s, s)


func _draw_three_nut(s: float) -> void:
	_draw_nut_shell(s, 1.02, 1.20, Color("#a16a3d"))
	# Three compact pea ports visually echo its three-shot burst.
	_draw_nut_muzzle(Vector2(25.0 * s, -28.0 * s), 10.0 * s, s)
	_draw_nut_muzzle(Vector2(31.0 * s, -7.0 * s), 10.0 * s, s)
	_draw_nut_muzzle(Vector2(25.0 * s, 14.0 * s), 10.0 * s, s)


func _draw_nut_shell(s: float, width_factor: float, height_factor: float, shell_color: Color) -> void:
	# Nut plants are rooted directly on the lawn: no stem or basal rosette.
	var center := Vector2(0.0, 5.0 * s)
	var radius_x := 39.0 * s * width_factor
	var radius_y := 51.0 * s * height_factor
	var outline := Color("#60402b")
	var shell := PackedVector2Array([
		center + Vector2(-radius_x * 0.57, -radius_y * 0.93),
		center + Vector2(-radius_x * 0.12, -radius_y),
		center + Vector2(radius_x * 0.53, -radius_y * 0.88),
		center + Vector2(radius_x * 0.91, -radius_y * 0.54),
		center + Vector2(radius_x, radius_y * 0.05),
		center + Vector2(radius_x * 0.79, radius_y * 0.66),
		center + Vector2(radius_x * 0.35, radius_y * 0.96),
		center + Vector2(-radius_x * 0.42, radius_y * 0.94),
		center + Vector2(-radius_x * 0.86, radius_y * 0.60),
		center + Vector2(-radius_x, -radius_y * 0.05),
		center + Vector2(-radius_x * 0.83, -radius_y * 0.61)
	])
	_draw_outlined_polygon(shell, shell_color, outline, 3.0 * s)
	_draw_ellipse(
		center + Vector2(-radius_x * 0.25, -radius_y * 0.48),
		radius_x * 0.38,
		radius_y * 0.19,
		Color("#d6a365"),
		Color("#d6a365"),
		0.0,
		-0.42
	)
	# A subtle central seam gives the shell a walnut-like surface.
	draw_line(
		center + Vector2(-radius_x * 0.08, -radius_y * 0.82),
		center + Vector2(radius_x * 0.05, radius_y * 0.77),
		Color("#805431"),
		1.8 * s
	)

	var eye_y := center.y - radius_y * 0.18
	for eye_index in range(2):
		var eye_x := center.x + (-radius_x * 0.25 if eye_index == 0 else radius_x * 0.18)
		var eye_center := Vector2(eye_x, eye_y + (1.5 * s if eye_index == 1 else 0.0))
		var eye_height := 6.2 * s
		_draw_ellipse(eye_center, 4.4 * s, eye_height, Color("#211a14"), Color("#211a14"), 0.0)
		_draw_ellipse(eye_center + Vector2(-1.0 * s, -1.6 * s), 1.5 * s, 1.8 * s, Color.WHITE, Color.WHITE, 0.0)
	draw_arc(
		center + Vector2(0.0, radius_y * 0.12),
		8.5 * s,
		0.15,
		PI - 0.15,
		18,
		Color("#543323"),
		2.0 * s
	)

	var health_ratio := clampf(health / maxf(_max_health, 1.0), 0.0, 1.0)
	if health_ratio <= 0.50:
		# The first damaged form has a visibly chipped-away upper-right chunk.
		var first_chip := PackedVector2Array([
			center + Vector2(radius_x * 0.54, -radius_y * 0.92),
			center + Vector2(radius_x * 0.97, -radius_y * 0.69),
			center + Vector2(radius_x * 0.82, -radius_y * 0.48),
			center + Vector2(radius_x * 0.63, -radius_y * 0.58),
			center + Vector2(radius_x * 0.46, -radius_y * 0.73)
		])
		_draw_outlined_polygon(first_chip, Color("#523522"), Color("#e0b477"), 1.8 * s)
		draw_line(
			center + Vector2(radius_x * 0.57, -radius_y * 0.73),
			center + Vector2(radius_x * 0.78, -radius_y * 0.60),
			Color("#2f2119"),
			2.0 * s
		)
	if health_ratio <= 0.25:
		# At critical health, a second chunk is missing from the lower-left edge.
		var second_chip := PackedVector2Array([
			center + Vector2(-radius_x * 0.98, radius_y * 0.22),
			center + Vector2(-radius_x * 0.76, radius_y * 0.18),
			center + Vector2(-radius_x * 0.71, radius_y * 0.42),
			center + Vector2(-radius_x * 0.49, radius_y * 0.57),
			center + Vector2(-radius_x * 0.80, radius_y * 0.77),
			center + Vector2(-radius_x * 1.01, radius_y * 0.54)
		])
		_draw_outlined_polygon(second_chip, Color("#493020"), Color("#d9a96f"), 1.8 * s)


func _draw_nut_muzzle(center: Vector2, radius: float, s: float) -> void:
	_draw_ellipse(center, radius * 1.12, radius * 0.92, Color("#245d2d"), Color("#193f24"), 2.0 * s)
	_draw_ellipse(center + Vector2(-1.0 * s, -1.0 * s), radius * 0.87, radius * 0.72, Color("#79c84b"), Color("#397f32"), 1.3 * s)
	_draw_ellipse(center + Vector2(2.0 * s, 1.0 * s), radius * 0.57, radius * 0.53, Color("#17331d"), Color("#24532a"), 1.2 * s)
	_draw_ellipse(center + Vector2(-radius * 0.24, -radius * 0.32), radius * 0.19, radius * 0.10, Color("#c7f28b"), Color("#c7f28b"), 0.0, -0.35)
