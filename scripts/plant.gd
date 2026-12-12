@tool
extends Node2D
## A procedurally drawn plant with a small, data-driven set of prototype behaviors.

signal projectile_requested(origin: Vector2, lane_index: int, damage: float, projectile_speed: float, is_solar_pea: bool, max_travel_distance: float)
signal bambazooka_projectile_requested(origin: Vector2, lane_index: int)
signal explosion_requested(source: Node2D, origin: Vector2, lane_index: int, plant_type: int)
signal sun_produced(origin: Vector2, amount: int, landing_position: Vector2)
signal sun_tower_collect_requested(origin: Vector2, lane_index: int, column_index: int)

@export_enum("Peashooter", "Repeater", "Gatling Pea", "Sunflower", "Twin Sunflower", "Sun Tower", "Solar Pea", "Wall-nut", "Tall-nut", "Jugger-nut", "Sunflower Seeds", "Pea-nut", "Three-nut", "Potato Mine", "Devastater", "Mashed Destruction", "Golden Yukon", "Explode-O-Nut", "Bambazooka")
var plant_type: int = 0
@export_range(0, 19, 1) var lane_index: int = 0
@export_range(0, 29, 1) var column_index: int = 0
@export var cell_size: Vector2 = Vector2(88.0, 88.0)
@export var health: float = 300.0

# The element chart is not finalized yet. Most plants remain unassigned, while
# the Potato Mine family receives its explicitly approved internal "exploder" tag.
@export var elements: Array[String] = []

var _has_target: bool = false
var _fire_clock: float = 0.0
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
var _arming_remaining: float = 0.0
var _explosion_triggered: bool = false


func _ready() -> void:
	_max_health = max_health_for_type(plant_type)
	health = _max_health
	_configure_internal_elements()
	_arming_remaining = 15.0 if plant_type == 13 else 0.0
	_production_clock = _production_interval() * 0.55
	_animation_phase = float((lane_index * 7 + column_index * 11) % 13) * 0.37
	queue_redraw()


func _process(delta: float) -> void:
	_animation_time += delta
	var blink_phase := fposmod(_animation_time + _animation_phase, 4.6)
	_blink_amount = sin(blink_phase / 0.16 * PI) if blink_phase < 0.16 else 0.0
	if plant_type == 13 and _arming_remaining > 0.0:
		_arming_remaining = maxf(_arming_remaining - delta, 0.0)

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
		13:
			return "Potato Mine"
		14:
			return "Devastater"
		15:
			return "Mashed Destruction"
		16:
			return "Golden Yukon"
		17:
			return "Explode-O-Nut"
		18:
			return "Bambazooka"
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
		13:
			return 25
	return 9999


func get_sun_cost() -> int:
	return sun_cost_for_type(plant_type)


static func tier_for_type(value: int) -> int:
	match value:
		0, 3, 7, 13:
			return 1
		1, 4, 6, 8, 10, 11, 14, 16, 17, 18:
			return 2
		2, 5, 9, 12, 15:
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
		13:
			return 300.0
		14:
			return 650.0
		15:
			return 950.0
		16:
			return 550.0
		17:
			return 1200.0
		18:
			return 450.0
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
		13:
			return 14
		14:
			return 15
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
	if (first_type == 3 and second_type == 13) or (first_type == 13 and second_type == 3):
		return 16 # Golden Yukon
	if (first_type == 7 and second_type == 13) or (first_type == 13 and second_type == 7):
		return 17 # Explode-O-Nut
	if (first_type == 0 and second_type == 13) or (first_type == 13 and second_type == 0):
		return 18 # Bambazooka
	if first_type != second_type:
		return -1
	return fusion_result_for_type(first_type)

func set_plant_type(value: int) -> void:
	plant_type = value
	_max_health = max_health_for_type(plant_type)
	# Fusion is a full restoration: the resulting plant starts at max health.
	health = _max_health
	_configure_internal_elements()
	_arming_remaining = 15.0 if plant_type == 13 else 0.0
	_explosion_triggered = false
	_damage_since_sun = 0.0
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


func _configure_internal_elements() -> void:
	# The whole Potato Mine family carries this internal tag. Trigger behavior
	# is still explicit per plant type and is not inherited from this element.
	elements.clear()
	if plant_type >= 13 and plant_type <= 18:
		elements.append("exploder")


func is_contact_explosive() -> bool:
	return plant_type == 13 or plant_type == 14 or plant_type == 15 or plant_type == 16


func is_armed() -> bool:
	return plant_type != 13 or _arming_remaining <= 0.0


func get_arming_progress() -> float:
	if plant_type != 13:
		return 1.0
	return 1.0 - clampf(_arming_remaining / 15.0, 0.0, 1.0)


func trigger_contact_explosion() -> bool:
	if _explosion_triggered or not is_contact_explosive() or not is_armed():
		return false
	_explosion_triggered = true
	explosion_requested.emit(self, global_position, lane_index, plant_type)
	return true


static func explosion_radius_in_tiles(value: int) -> int:
	match value:
		13, 16:
			return 0
		14, 17:
			return 1
		15:
			return 2
	return -1


func is_shooter() -> bool:
	return plant_type == 0 or plant_type == 1 or plant_type == 2 or plant_type == 6 or plant_type == 11 or plant_type == 12 or plant_type == 18


func get_attack_range_pixels() -> float:
	# Pea-nut and Three-nut inherit the short-range firing restriction.
	if plant_type == 11 or plant_type == 12:
		return cell_size.x * 4.0
	return -1.0


func set_target_available(value: bool) -> void:
	_has_target = value
	if not _has_target:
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
			var spawn_position := to_global(Vector2(0.0, -57.0 * scale_factor))
			sun_produced.emit(spawn_position, 25, _sun_landing_position())

	if health <= 0.0:
		if plant_type == 17 and not _explosion_triggered:
			_explosion_triggered = true
			explosion_requested.emit(self, global_position, lane_index, plant_type)
		queue_free()
	else:
		queue_redraw()


func _process_shooter(delta: float) -> void:
	if not _has_target:
		return

	_fire_clock -= delta
	if _fire_clock <= 0.0:
		# Queue the complete attack as one volley. Repeater and Gatling share
		# one wind-up, one launch frame, and one recoil animation.
		for shot_index in range(_shot_count()):
			_total_shots_fired += 1
			var solar_shot := plant_type == 6 and _total_shots_fired % 7 == 0
			_queued_solar_shots.append(solar_shot)
		_fire_clock = _fire_interval()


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
			# Bambazooka has a deliberately longer wind-up before firing.
			var windup_duration := 0.52 if plant_type == 18 else 0.14
			var pull_amount := clampf(_shoot_phase_clock / windup_duration, 0.0, 1.0)
			pull_amount = pull_amount * pull_amount * (3.0 - 2.0 * pull_amount)
			_shoot_stem_bend = lerpf(0.0, -0.25, pull_amount)
			if _shoot_phase_clock >= windup_duration:
				_shoot_phase = 2
				_shoot_phase_clock = 0.0
		2:
			var thrust_duration := 0.16 if plant_type == 18 else 0.10
			var thrust_amount := clampf(_shoot_phase_clock / thrust_duration, 0.0, 1.0)
			_shoot_stem_bend = lerpf(-0.25, 0.23, thrust_amount)
			if _shoot_phase_clock >= thrust_duration:
				_emit_queued_shots()
				_shoot_phase = 3
				_shoot_phase_clock = 0.0
		3:
			# Damped recoil carries the stem back through neutral and settles.
			_shoot_stem_bend = 0.23 * exp(-13.0 * _shoot_phase_clock) * cos(30.0 * _shoot_phase_clock)
			if _shoot_phase_clock >= 0.24:
				_shoot_phase = 0
				_shoot_phase_clock = 0.0
				_shoot_stem_bend = 0.0


func _emit_queued_shots() -> void:
	if _queued_solar_shots.is_empty():
		return

	var s := minf(cell_size.x / 168.0, cell_size.y / 150.0)
	var standard_muzzle: Vector2
	if plant_type == 18:
		standard_muzzle = Vector2(73.0, -42.0) * s + Vector2(
			_shoot_stem_bend * 17.0 * s,
			-absf(_shoot_stem_bend) * 3.5 * s
		)
	elif plant_type == 11:
		# Pea-nut fires from both its upper and lower muzzles.
		standard_muzzle = Vector2(13.6, -35.1) * s
	elif plant_type == 12:
		# Three-nut uses three individual head muzzle origins below.
		standard_muzzle = Vector2(37.0 * s, -8.0 * s)
	else:
		var stem_root := Vector2(0.0, 29.0 * s)
		var head_center := _pea_head_center(s)
		var stem_angle := _pea_stem_angle()
		var head_world_center := stem_root + (head_center - stem_root).rotated(stem_angle)
		standard_muzzle = head_world_center + Vector2(38.0 * s * 0.66, -38.0 * s * 0.02)

	var volley_size := _queued_solar_shots.size()
	for shot_index in range(volley_size):
		var solar_shot: bool = _queued_solar_shots[shot_index]
		var muzzle_position := standard_muzzle

		if plant_type == 11:
			# The lower head mirrors the upper head's muzzle position.
			muzzle_position = Vector2(13.6, -35.1) * s if shot_index == 0 else Vector2(15.0, 48.4) * s
		elif plant_type == 12:
			# Three-nut fires from its three heads in the same attack.
			match shot_index:
				0:
					muzzle_position = Vector2(-6.3, -38.8) * s
				1:
					muzzle_position = Vector2(38.3, -27.0) * s
				_:
					muzzle_position = Vector2(15.0, 48.4) * s
		elif volley_size > 1:
			# Separate each pea clearly instead of stacking the volley tightly.
			muzzle_position.x -= float(shot_index) * 24.0 * s

		if plant_type == 18:
			bambazooka_projectile_requested.emit(to_global(muzzle_position), lane_index)
		else:
			projectile_requested.emit(
				to_global(muzzle_position),
				lane_index,
				_projectile_damage(),
				560.0,
				solar_shot,
				_projectile_range_pixels()
			)

	_queued_solar_shots.clear()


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
		sun_produced.emit(spawn_position, _production_amount(head_index), _sun_landing_position())

	# Sun Tower produces its normal three pickups first, then vacuums nearby
	# sun from a centered 3x3-cell area.
	if plant_type == 5:
		sun_tower_collect_requested.emit(global_position, lane_index, column_index)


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
		11:
			return 2
		12:
			return 3
	return 1


func _projectile_damage() -> float:
	if plant_type == 11 or plant_type == 12:
		return 30.0
	return 20.0


func _projectile_range_pixels() -> float:
	return get_attack_range_pixels()


func _fire_interval() -> float:
	if plant_type == 2 or plant_type == 12:
		return 1.55
	if plant_type == 18:
		return 4.0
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


func _production_amount(head_index: int) -> int:
	# Sun Tower's side heads produce 25 each; its center head produces 50.
	if plant_type == 5 and head_index == 2:
		return 50
	return 25


func _sun_landing_position() -> Vector2:
	# Plant nodes are lifted slightly above their cell center for their visuals.
	return to_global(Vector2(0.0, -cell_size.y * 0.055))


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
		13:
			_draw_potato_mine(s)
		14:
			_draw_devastater(s)
		15:
			_draw_mashed_destruction(s)
		16:
			_draw_golden_yukon(s)
		17:
			_draw_explode_o_nut(s)
		18:
			_draw_bambazooka(s)




func _ellipse_points(center: Vector2, radius_x: float, radius_y: float, ellipse_rotation: float = 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point_index in range(28):
		var angle := TAU * float(point_index) / 28.0
		var point := Vector2(cos(angle) * radius_x, sin(angle) * radius_y).rotated(ellipse_rotation)
		points.append(center + point)
	return points


func _draw_ellipse(
	center: Vector2,
	radius_x: float,
	radius_y: float,
	fill: Color,
	outline: Color,
	line_width: float,
	ellipse_rotation: float = 0.0
) -> void:
	var points := _ellipse_points(center, radius_x, radius_y, ellipse_rotation)
	draw_colored_polygon(points, fill)
	if line_width > 0.0:
		for point_index in range(points.size()):
			draw_line(points[point_index], points[(point_index + 1) % points.size()], outline, line_width)


func _draw_outlined_polygon(points: PackedVector2Array, fill: Color, outline: Color, line_width: float) -> void:
	# Triangulate concave silhouettes before filling. This keeps the shell color
	# intact when damage adds inward notches to the perimeter.
	var triangles := Geometry2D.triangulate_polygon(points)
	if triangles.is_empty():
		draw_colored_polygon(points, fill)
	else:
		for triangle_index in range(0, triangles.size(), 3):
			var triangle := PackedVector2Array([
				points[triangles[triangle_index]],
				points[triangles[triangle_index + 1]],
				points[triangles[triangle_index + 2]]
			])
			draw_colored_polygon(triangle, fill)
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
	# Nudge the shell slightly upward so its base stays inside the tile.
	_begin_nut_idle_transform(s, 0.0, 1.0, -4.0)
	_draw_walnut_shell(54.0 * s, 70.0 * s, s, Color("#dca63c"))
	_draw_wallnut_face(54.0 * s, 70.0 * s, s)
	_end_nut_idle_transform()


func _draw_tallnut(s: float) -> void:
	# Restore the full Tall-nut height and move the drawing upward instead
	# of shrinking the body to keep its base inside the tile.
	_begin_nut_idle_transform(s, 0.7, 0.75, -20.0)
	_draw_tallnut_shell(54.0 * s, 82.0 * s, s, Color("#d9a13a"))
	_draw_tallnut_face(54.0 * s, 82.0 * s, s)
	_end_nut_idle_transform()


func _draw_juggernut(s: float) -> void:
	# Jugger-nut is the same design language as Tall-nut, simply much taller.
	# Keep the familiar shell, ridges, and stern face; only increase its stature.
	# Jugger-nut is taller than Tall-nut; shift the whole silhouette upward
	# rather than compressing its height.
	_begin_nut_idle_transform(s, 1.3, 0.55, -54.0)
	_draw_tallnut_shell(59.0 * s, 116.0 * s, s, Color("#d9a13a"))
	_draw_tallnut_face(59.0 * s, 116.0 * s, s)
	_end_nut_idle_transform()


func _draw_sunflower_seeds(s: float) -> void:
	_begin_nut_idle_transform(s, 0.4, 0.9)
	# A sunflower crown grows directly out of the shell; it has no stalk.
	for petal_index in range(11):
		var angle := PI + float(petal_index) * PI / 10.0
		var direction := Vector2(cos(angle), sin(angle))
		_draw_ellipse(
			direction * 43.0 * s + Vector2(0.0, -35.0 * s),
			8.0 * s, 18.0 * s,
			Color("#ffdf45") if petal_index % 2 == 0 else Color("#f5bd32"),
			Color("#bb822c"), 1.2 * s,
			angle - PI * 0.5
		)
	_draw_walnut_shell(51.0 * s, 63.0 * s, s, Color("#d69b38"))
	_draw_wallnut_face(51.0 * s, 63.0 * s, s)
	_end_nut_idle_transform()


func _draw_pea_nut(s: float) -> void:
	_draw_multihead_peanut(s, false)


func _draw_three_nut(s: float) -> void:
	_draw_multihead_peanut(s, true)


func _draw_multihead_peanut(s: float, has_third_head: bool) -> void:
	# Each hybrid is ONE connected plant body. The heads are separate faces
	# attached to a shared peanut-shaped shell, not three miniature plants.
	var body_time := _animation_time * 2.0 + _animation_phase + 0.3
	var body_breath := sin(body_time * 0.72) * 0.010
	var body_tilt := sin(body_time * 0.58) * 0.018 + _shoot_stem_bend * 0.06
	var body_bob := sin(body_time) * 1.5 * s
	var body_scale := Vector2(1.0 + body_breath, 1.0 - body_breath)
	var body_offset := Vector2(0.0, -9.0 * s + body_bob)
	draw_set_transform(body_offset, body_tilt, body_scale)

	var body_points: PackedVector2Array
	if has_third_head:
		body_points = PackedVector2Array([
			Vector2(-0.34, -1.00), Vector2(-0.02, -0.98),
			Vector2(0.19, -0.79), Vector2(0.43, -0.91),
			Vector2(0.79, -0.77), Vector2(0.98, -0.48),
			Vector2(0.93, -0.20), Vector2(0.69, 0.02),
			Vector2(0.59, 0.24), Vector2(0.84, 0.52),
			Vector2(0.72, 0.83), Vector2(0.37, 1.00),
			Vector2(-0.22, 0.98), Vector2(-0.67, 0.80),
			Vector2(-0.94, 0.50), Vector2(-0.88, 0.19),
			Vector2(-0.67, -0.02), Vector2(-0.82, -0.27),
			Vector2(-0.95, -0.58), Vector2(-0.75, -0.87)
		])
	else:
		body_points = PackedVector2Array([
			Vector2(-0.39, -1.00), Vector2(0.13, -1.02),
			Vector2(0.63, -0.82), Vector2(0.79, -0.53),
			Vector2(0.51, -0.20), Vector2(0.43, 0.02),
			Vector2(0.69, 0.31), Vector2(0.77, 0.62),
			Vector2(0.49, 0.89), Vector2(0.06, 1.00),
			Vector2(-0.47, 0.92), Vector2(-0.78, 0.65),
			Vector2(-0.75, 0.34), Vector2(-0.49, 0.06),
			Vector2(-0.51, -0.18), Vector2(-0.77, -0.48),
			Vector2(-0.68, -0.82)
		])

	var body_size := Vector2(48.0, 76.0) * s
	var upper_notch := PackedVector2Array([
		Vector2(0.61, -0.72), Vector2(0.47, -0.67),
		Vector2(0.56, -0.55), Vector2(0.40, -0.51),
		Vector2(0.57, -0.43)
	])
	var lower_notch := PackedVector2Array([
		Vector2(-0.10, 0.92), Vector2(-0.20, 0.82),
		Vector2(-0.36, 0.88), Vector2(-0.40, 0.74),
		Vector2(-0.55, 0.80)
	])
	var upper_after_index := 4 if has_third_head else 2
	var lower_after_index := 12 if has_third_head else 9
	var scaled_body := _nut_outline_with_damage(
		body_points, body_size.x, body_size.y,
		upper_after_index, lower_after_index, upper_notch, lower_notch
	)
	_draw_outlined_polygon(scaled_body, Color("#edc092"), Color("#754d2f"), 3.6 * s)

	# Keep the peanut shell clean: no isolated dark patches that read as
	# detached spots on the continuous silhouette.
	_draw_ellipse(Vector2(-14.0, -54.0) * s, 14.0 * s, 7.0 * s, Color("#f7d4a8"), Color("#f7d4a8"), 0.0, -0.25)


	if has_third_head:
		# The extra upper-side head is the Repeater-derived head: smaller,
		# more assertive, and marked by Repeater-style brows.
		_draw_multihead_peanut_face(Vector2(-18.0, -43.0) * s, 25.0 * s, s, 0.2, false, body_offset, body_tilt, body_scale)
		_draw_multihead_peanut_face(Vector2(27.0, -31.0) * s, 24.0 * s, s, 1.4, true, body_offset, body_tilt, body_scale)
		_draw_multihead_peanut_face(Vector2(0.0, 43.0) * s, 30.0 * s, s, 2.7, false, body_offset, body_tilt, body_scale)
	else:
		_draw_multihead_peanut_face(Vector2(0.0, -40.0) * s, 29.0 * s, s, 0.4, false, body_offset, body_tilt, body_scale)
		_draw_multihead_peanut_face(Vector2(0.0, 43.0) * s, 32.0 * s, s, 2.1, false, body_offset, body_tilt, body_scale)

	_end_nut_idle_transform()


func _draw_multihead_peanut_face(
	center: Vector2,
	size: float,
	s: float,
	phase: float,
	repeater_style: bool,
	body_offset: Vector2,
	body_tilt: float,
	body_scale: Vector2
) -> void:
	# Each face bobs slightly, but its origin and scale remain attached to the
	# transformed shared body so the plant never breaks into separate pieces.
	var time_value := _animation_time * 2.15 + _animation_phase + phase
	var bob := sin(time_value) * 1.1 * s
	var tilt := sin(time_value * 0.62) * 0.012
	var head_origin := body_offset + (center * body_scale + Vector2(0.0, bob)).rotated(body_tilt)
	draw_set_transform(head_origin, body_tilt + tilt, body_scale)

	# Peanut-inspired head shape with one large and one smaller eye.
	_draw_nut_eye(Vector2(-0.25 * size, -0.17 * size), 0.27 * size, 0.30 * size, s, Vector2(0.12, 0.02))
	_draw_nut_eye(Vector2(0.37 * size, -0.22 * size), 0.17 * size, 0.22 * size, s, Vector2(-0.04, 0.02))

	if repeater_style:
		draw_line(Vector2(-0.48, -0.52) * size, Vector2(-0.05, -0.43) * size, Color("#754d2f"), 3.2 * s)
		draw_line(Vector2(0.16, -0.44) * size, Vector2(0.50, -0.55) * size, Color("#754d2f"), 3.2 * s)

	_draw_nut_muzzle(Vector2(0.47 * size, 0.17 * size), 0.34 * size, s)
	draw_set_transform(body_offset, body_tilt, body_scale)


func _begin_nut_idle_transform(
	s: float,
	phase: float,
	strength: float,
	vertical_offset: float = 0.0
) -> void:
	# Stemless nuts animate as a single solid body: gentle breathing, a soft
	# vertical bob, and a little side-to-side weight shift.
	var time_value := _animation_time * 2.0 + _animation_phase + phase
	var breath := sin(time_value * 0.72) * 0.012 * strength
	var tilt := sin(time_value * 0.58) * 0.022 * strength
	tilt += _shoot_stem_bend * 0.07
	var bob := sin(time_value) * 1.8 * s * strength
	draw_set_transform(Vector2(0.0, vertical_offset * s + bob), tilt, Vector2(1.0 + breath, 1.0 - breath))


func _begin_nut_part_transform(center: Vector2, s: float, phase: float, strength: float) -> void:
	# Multi-head hybrids let each nut head bob independently.
	var time_value := _animation_time * 2.15 + _animation_phase + phase
	var breath := sin(time_value * 0.72) * 0.012 * strength
	var tilt := sin(time_value * 0.61) * 0.025 * strength
	tilt += _shoot_stem_bend * 0.045
	var bob := sin(time_value) * 1.7 * s * strength
	draw_set_transform(center + Vector2(0.0, bob), tilt, Vector2(1.0 + breath, 1.0 - breath))


func _end_nut_idle_transform() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_walnut_shell(radius_x: float, radius_y: float, s: float, shell_color: Color) -> void:
	# Build damage into the shell's actual perimeter. Missing sections are
	# transparent, so plants behind the nut remain visible through the gaps.
	var unit_points := PackedVector2Array([
		Vector2(-0.39, -1.00), Vector2(-0.72, -0.94),
		Vector2(-0.94, -0.70), Vector2(-0.89, -0.43),
		Vector2(-1.02, -0.17), Vector2(-0.97, 0.13),
		Vector2(-0.88, 0.47), Vector2(-0.66, 0.78),
		Vector2(-0.32, 0.96), Vector2(0.12, 1.00),
		Vector2(0.53, 0.89), Vector2(0.84, 0.66),
		Vector2(0.99, 0.32), Vector2(0.93, -0.02),
		Vector2(0.83, -0.37), Vector2(0.62, -0.72),
		Vector2(0.29, -0.94), Vector2(-0.05, -0.96)
	])
	var upper_notch := PackedVector2Array([
		Vector2(0.70, -0.50), Vector2(0.62, -0.40),
		Vector2(0.62, -0.55), Vector2(0.50, -0.48),
		Vector2(0.55, -0.68)
	])
	var lower_notch := PackedVector2Array([
		Vector2(-0.83, 0.51), Vector2(-0.70, 0.49),
		Vector2(-0.75, 0.60), Vector2(-0.60, 0.61),
		Vector2(-0.59, 0.73)
	])
	var health_ratio := clampf(health / maxf(_max_health, 1.0), 0.0, 1.0)
	var shell_points := _nut_outline_with_damage(
		unit_points, radius_x, radius_y, 14, 6, upper_notch, lower_notch
	)
	_draw_outlined_polygon(shell_points, shell_color, Color("#62401f"), 4.0 * s)

	# Keep the soft shell ridge away from the lower bite when critically damaged.
	if health_ratio > 0.25:
		var ridge := PackedVector2Array([
			Vector2(-0.60, -0.91) * Vector2(radius_x, radius_y),
			Vector2(-0.85, -0.72) * Vector2(radius_x, radius_y),
			Vector2(-0.79, -0.48) * Vector2(radius_x, radius_y),
			Vector2(-0.93, -0.24) * Vector2(radius_x, radius_y),
			Vector2(-0.82, 0.02) * Vector2(radius_x, radius_y),
			Vector2(-0.79, 0.39) * Vector2(radius_x, radius_y),
			Vector2(-0.55, 0.73) * Vector2(radius_x, radius_y)
		])
		draw_polyline(ridge, Color("#edc36a"), 3.2 * s, true)


func _draw_tallnut_shell(radius_x: float, radius_y: float, s: float, shell_color: Color) -> void:
	# Tall-nut and Jugger-nut use the same transparent, notched damage treatment.
	var unit_points := PackedVector2Array([
		Vector2(-0.66, -1.00), Vector2(-0.23, -1.03),
		Vector2(0.38, -1.00), Vector2(0.80, -0.91),
		Vector2(0.98, -0.67), Vector2(0.99, -0.24),
		Vector2(0.96, 0.48), Vector2(0.78, 0.87),
		Vector2(0.39, 1.00), Vector2(-0.40, 0.98),
		Vector2(-0.82, 0.85), Vector2(-0.98, 0.51),
		Vector2(-0.96, -0.25), Vector2(-0.85, -0.73)
	])
	var upper_notch := PackedVector2Array([
		Vector2(0.84, -0.85), Vector2(0.71, -0.82),
		Vector2(0.77, -0.72), Vector2(0.61, -0.67),
		Vector2(0.82, -0.59)
	])
	var lower_notch := PackedVector2Array([
		Vector2(-0.54, 0.92), Vector2(-0.50, 0.80),
		Vector2(-0.65, 0.82), Vector2(-0.66, 0.69),
		Vector2(-0.74, 0.75)
	])
	var shell_points := _nut_outline_with_damage(
		unit_points, radius_x, radius_y, 3, 9, upper_notch, lower_notch
	)
	_draw_outlined_polygon(shell_points, shell_color, Color("#62401f"), 4.0 * s)


func _nut_outline_with_damage(
	unit_points: PackedVector2Array,
	radius_x: float,
	radius_y: float,
	upper_after_index: int,
	lower_after_index: int,
	upper_notch: PackedVector2Array,
	lower_notch: PackedVector2Array
) -> PackedVector2Array:
	var health_ratio := clampf(health / maxf(_max_health, 1.0), 0.0, 1.0)
	var damaged_unit_points := PackedVector2Array()
	for point_index in range(unit_points.size()):
		damaged_unit_points.append(unit_points[point_index])
		if health_ratio <= 0.50 and point_index == upper_after_index:
			for notch_point in upper_notch:
				damaged_unit_points.append(notch_point)
		if health_ratio <= 0.25 and point_index == lower_after_index:
			for notch_point in lower_notch:
				damaged_unit_points.append(notch_point)

	var scaled_points := PackedVector2Array()
	var radii := Vector2(radius_x, radius_y)
	for point in damaged_unit_points:
		scaled_points.append(point * radii)
	return scaled_points


func _draw_wallnut_face(radius_x: float, radius_y: float, s: float) -> void:
	# Wall-nut's wide, surprised eyes and tiny smile are intentionally not
	# shared with the stern Tall-nut face.
	_draw_nut_eye(Vector2(-0.25 * radius_x, -0.14 * radius_y), 0.18 * radius_x, 0.18 * radius_y, s, Vector2(0.02, 0.02))
	_draw_nut_eye(Vector2(0.27 * radius_x, -0.19 * radius_y), 0.15 * radius_x, 0.16 * radius_y, s, Vector2(0.02, 0.01))
	# Tiny, simple smile: no decorative brow arcs or odd circular marks.
	draw_line(
		Vector2(-0.07 * radius_x, 0.16 * radius_y),
		Vector2(0.0, 0.19 * radius_y),
		Color("#6e431f"),
		1.8 * s
	)
	draw_line(
		Vector2(0.0, 0.19 * radius_y),
		Vector2(0.07 * radius_x, 0.16 * radius_y),
		Color("#6e431f"),
		1.8 * s
	)


func _draw_tallnut_face(radius_x: float, radius_y: float, s: float) -> void:
	# Narrow, low-set eyes and a hard brow make Tall-nut look imposing.
	_draw_nut_eye(Vector2(-0.30 * radius_x, -0.17 * radius_y), 0.22 * radius_x, 0.105 * radius_y, s, Vector2(0.02, 0.0))
	_draw_nut_eye(Vector2(0.30 * radius_x, -0.17 * radius_y), 0.21 * radius_x, 0.105 * radius_y, s, Vector2(-0.01, 0.0))
	draw_line(Vector2(-0.71 * radius_x, -0.29 * radius_y), Vector2(-0.06 * radius_x, -0.26 * radius_y), Color("#704719"), 5.0 * s)
	draw_line(Vector2(0.04 * radius_x, -0.26 * radius_y), Vector2(0.68 * radius_x, -0.31 * radius_y), Color("#704719"), 5.0 * s)
	draw_arc(Vector2(0.0, 0.15 * radius_y), 0.14 * radius_x, 0.18, PI - 0.18, 16, Color("#422919"), 2.0 * s)


func _draw_nut_eye(center: Vector2, radius_x: float, radius_y: float, s: float, pupil_offset: Vector2 = Vector2.ZERO) -> void:
	var open_amount := 1.0 - _blink_amount * 0.96
	var eye_height := maxf(radius_y * open_amount, 1.25 * s)
	_draw_ellipse(center + Vector2(0.0, 1.8 * s), radius_x * 1.12, eye_height * 1.10, Color("#704a28"), Color("#704a28"), 1.2 * s)
	_draw_ellipse(center, radius_x, eye_height, Color("#fff8d9"), Color("#8b5a2d"), 2.0 * s)
	var pupil_center := center + Vector2(pupil_offset.x * radius_x, pupil_offset.y * radius_y)
	var pupil_radius := minf(radius_x, eye_height) * 0.36
	draw_circle(pupil_center, pupil_radius, Color("#211810"))
	draw_circle(pupil_center + Vector2(-pupil_radius * 0.30, -pupil_radius * 0.35), pupil_radius * 0.30, Color.WHITE)


func _draw_peanut_lobe(center: Vector2, radius_x: float, radius_y: float, s: float, phase: float, strength: float) -> void:
	_begin_nut_part_transform(center, s, phase, strength)
	var unit_points := PackedVector2Array([
		Vector2(-0.36, -1.00), Vector2(0.16, -1.02),
		Vector2(0.63, -0.83), Vector2(0.78, -0.50),
		Vector2(0.52, -0.18), Vector2(0.40, 0.02),
		Vector2(0.62, 0.27), Vector2(0.76, 0.58),
		Vector2(0.51, 0.87), Vector2(0.06, 1.00),
		Vector2(-0.48, 0.91), Vector2(-0.75, 0.65),
		Vector2(-0.70, 0.34), Vector2(-0.47, 0.06),
		Vector2(-0.48, -0.18), Vector2(-0.73, -0.48),
		Vector2(-0.67, -0.81)
	])
	var upper_notch := PackedVector2Array([
		Vector2(0.61, -0.76), Vector2(0.45, -0.69),
		Vector2(0.54, -0.57), Vector2(0.38, -0.52),
		Vector2(0.62, -0.42)
	])
	var lower_notch := PackedVector2Array([
		Vector2(-0.34, 0.85), Vector2(-0.31, 0.72),
		Vector2(-0.49, 0.75), Vector2(-0.54, 0.62),
		Vector2(-0.67, 0.68)
	])
	var damaged_points := _nut_outline_with_damage(
		unit_points, radius_x, radius_y, 2, 10, upper_notch, lower_notch
	)
	_draw_outlined_polygon(damaged_points, Color("#e9b987"), Color("#754d2f"), 3.3 * s)
	_draw_ellipse(Vector2(-0.23 * radius_x, -0.64 * radius_y), 0.37 * radius_x, 0.16 * radius_y, Color("#f8d2a5"), Color("#f8d2a5"), 0.0, -0.20)
	for patch in [
		Vector2(-0.48, -0.42), Vector2(0.27, -0.58),
		Vector2(-0.35, 0.42), Vector2(0.34, 0.62)
	]:
		_draw_ellipse(patch * Vector2(radius_x, radius_y), 0.18 * radius_x, 0.13 * radius_y, Color("#c98e61"), Color("#c98e61"), 0.0, -0.30)

	# Both joined peanut halves have their own expressive eyes and pea muzzle.
	_draw_nut_eye(Vector2(-0.24 * radius_x, -0.18 * radius_y), 0.28 * radius_x, 0.31 * radius_y, s, Vector2(0.12, 0.06))
	_draw_nut_eye(Vector2(0.34 * radius_x, -0.18 * radius_y), 0.17 * radius_x, 0.24 * radius_y, s, Vector2(-0.05, 0.02))
	_draw_nut_muzzle(Vector2(0.49 * radius_x, 0.10 * radius_y), 0.23 * radius_x, s)
	_end_nut_idle_transform()


func _draw_three_nut_head(center: Vector2, radius_x: float, radius_y: float, s: float, phase: float, strength: float, face_style: int) -> void:
	_begin_nut_part_transform(center, s, phase, strength)
	_draw_walnut_shell(radius_x, radius_y, s, Color("#e0b56c"))
	_draw_nut_eye(Vector2(-0.25 * radius_x, -0.15 * radius_y), 0.22 * radius_x, 0.24 * radius_y, s, Vector2(0.05, 0.0))
	_draw_nut_eye(Vector2(0.29 * radius_x, -0.12 * radius_y), 0.17 * radius_x, 0.19 * radius_y, s, Vector2(-0.02, 0.0))
	match face_style:
		0:
			draw_arc(Vector2(0.02 * radius_x, 0.19 * radius_y), 0.15 * radius_x, 0.12, PI - 0.12, 16, Color("#754c2e"), 2.1 * s)
		1:
			draw_line(Vector2(-0.62 * radius_x, -0.35 * radius_y), Vector2(-0.02 * radius_x, -0.29 * radius_y), Color("#754c2e"), 3.6 * s)
			draw_line(Vector2(0.05 * radius_x, -0.29 * radius_y), Vector2(0.60 * radius_x, -0.36 * radius_y), Color("#754c2e"), 3.6 * s)
			draw_arc(Vector2(0.05 * radius_x, 0.18 * radius_y), 0.12 * radius_x, PI + 0.15, TAU - 0.15, 14, Color("#754c2e"), 2.0 * s)
		_:
			draw_arc(Vector2(0.0, 0.17 * radius_y), 0.17 * radius_x, 0.12, PI - 0.12, 16, Color("#754c2e"), 2.2 * s)
	_end_nut_idle_transform()


func _draw_nut_muzzle(center: Vector2, radius: float, s: float) -> void:
	# The pea muzzle grows from the peanut flesh; it is a warm tan nozzle,
	# not a green Peashooter trumpet.
	_draw_ellipse(center, radius * 1.12, radius * 1.02, Color("#754d2f"), Color("#754d2f"), 1.2 * s)
	_draw_ellipse(center, radius * 0.98, radius * 0.88, Color("#e2ad7d"), Color("#e2ad7d"), 0.0)
	_draw_ellipse(center + Vector2(-radius * 0.12, -radius * 0.18), radius * 0.74, radius * 0.65, Color("#f3c99e"), Color("#a97650"), 1.5 * s)
	_draw_ellipse(center + Vector2(radius * 0.12, radius * 0.06), radius * 0.25, radius * 0.30, Color("#33231b"), Color("#33231b"), 0.0)
	_draw_ellipse(center + Vector2(-radius * 0.22, -radius * 0.34), radius * 0.18, radius * 0.10, Color("#fff0d7"), Color("#fff0d7"), 0.0, -0.35)



func _draw_mine_rocks(s: float, dark: Color = Color("#6d3928")) -> void:
	# Separate stones shift slightly at different phases so the buried base feels alive.
	var centers: Array[Vector2] = [
		Vector2(-48.0, 27.0), Vector2(-32.0, 39.0),
		Vector2(-10.0, 43.0), Vector2(16.0, 41.0),
		Vector2(39.0, 32.0), Vector2(52.0, 19.0)
	]
	var radii: Array[Vector2] = [
		Vector2(18.0, 13.0), Vector2(21.0, 15.0),
		Vector2(22.0, 14.0), Vector2(24.0, 15.0),
		Vector2(21.0, 15.0), Vector2(16.0, 12.0)
	]
	for rock_index in range(centers.size()):
		var phase := _animation_time * 1.65 + _animation_phase + float(rock_index) * 0.87
		var rock_offset := Vector2(0.0, sin(phase) * 1.1 * s)
		var rock_color := dark.lightened(0.08 if rock_index % 2 == 0 else 0.0)
		_draw_ellipse(
			centers[rock_index] * s + rock_offset,
			radii[rock_index].x * s,
			radii[rock_index].y * s,
			rock_color,
			Color("#48251f"),
			2.8 * s
		)


func _draw_mine_button(
	base: Vector2,
	stem_height: float,
	radius: float,
	s: float,
	direction: Vector2 = Vector2.UP,
	phase_offset: float = 0.0
) -> void:
	# The red pressure cap sways gently. The stem direction also supports the
	# horizontal side plungers used by Devastater and Mashed Destruction.
	var heading := direction.normalized()
	var sideways := heading.rotated(PI * 0.5)
	var phase := _animation_time * 2.3 + _animation_phase + phase_offset
	var bob := sin(phase) * 1.2 * s
	var sway := sin(phase * 0.72) * 1.0 * s
	var top := base + heading * (stem_height + bob) + sideways * sway
	var cap_rotation := heading.angle() + PI * 0.5
	draw_line(base, top, Color("#382c2a"), 10.0 * s)
	draw_line(base + sideways * 1.5 * s, top + sideways * 1.5 * s, Color("#77736e"), 5.0 * s)
	_draw_ellipse(top, radius * 1.12, radius * 0.80, Color("#7d1013"), Color("#4a1112"), 2.5 * s, cap_rotation)
	_draw_ellipse(
		top + (sideways * -1.0 + heading * -1.5) * s,
		radius * 0.88,
		radius * 0.60,
		Color("#f32125"),
		Color("#a80c13"),
		1.8 * s,
		cap_rotation
	)
	_draw_ellipse(
		top + sideways * (-radius * 0.28) + heading * (-radius * 0.25),
		radius * 0.24,
		radius * 0.16,
		Color("#fff1dc"),
		Color("#fff1dc"),
		0.0,
		cap_rotation
	)


func _draw_mine_head(
	center: Vector2,
	radius: float,
	s: float,
	body_color: Color,
	stem_height: float,
	expression: int = 0,
	phase_offset: float = 0.0,
	show_button: bool = true,
	show_spots: bool = true
) -> void:
	# All potato heads share a soft breathing/bobbing animation and use the
	# plant blink timer. Each head has a slightly different phase when fused.
	var phase := _animation_time * 1.55 + _animation_phase + phase_offset
	var breath := sin(phase * 0.82) * 0.018
	var bob := sin(phase * 1.25) * 1.6 * s
	var tilt := sin(phase * 0.62) * 0.018
	draw_set_transform(center + Vector2(0.0, bob), tilt, Vector2(1.0 + breath, 1.0 - breath))

	var outline := Color("#70432c")
	_draw_ellipse(Vector2(0.0, 3.0 * s), radius * 1.08, radius * 0.94, Color("#9a5b32"), Color("#5d3022"), 3.4 * s)
	_draw_ellipse(Vector2.ZERO, radius, radius * 0.88, body_color, outline, 3.0 * s)
	if show_spots:
		_draw_ellipse(Vector2(-radius * 0.38, -radius * 0.43), radius * 0.22, radius * 0.095, body_color.lightened(0.22), body_color.lightened(0.22), 0.0, -0.35)
		_draw_ellipse(Vector2(radius * 0.38, -radius * 0.24), radius * 0.11, radius * 0.07, Color("#bd8b4d"), Color("#bd8b4d"), 0.0)
		_draw_ellipse(Vector2(-radius * 0.55, radius * 0.16), radius * 0.10, radius * 0.075, Color("#bd8b4d"), Color("#bd8b4d"), 0.0)

	var blink_open := 1.0 - _blink_amount * 0.96
	var eye_y := -radius * 0.12
	for eye_index in range(2):
		var eye_x := (-0.28 if eye_index == 0 else 0.28) * radius
		var eye_center := Vector2(eye_x, eye_y + (3.0 * s if eye_index == 1 else 0.0))
		_draw_ellipse(
			eye_center + Vector2(0.0, 1.5 * s),
			radius * 0.19,
			maxf(radius * 0.25 * blink_open, 1.4 * s),
			Color("#663a2b"),
			Color("#663a2b"),
			1.0 * s
		)
		_draw_ellipse(eye_center, radius * 0.15, maxf(radius * 0.21 * blink_open, 1.1 * s), Color("#fff7dc"), Color("#784b34"), 1.6 * s)
		_draw_ellipse(
			eye_center + Vector2(2.0 * s, 2.0 * s),
			radius * 0.065,
			maxf(radius * 0.105 * blink_open, 0.8 * s),
			Color("#241914"),
			Color("#241914"),
			0.0
		)
		if blink_open > 0.25:
			_draw_ellipse(eye_center + Vector2(0.0, -radius * 0.08), radius * 0.038, radius * 0.045, Color.WHITE, Color.WHITE, 0.0)

	if expression > 0:
		draw_line(Vector2(-radius * 0.48, -radius * 0.42), Vector2(-radius * 0.05, -radius * 0.31), outline, 3.4 * s)
		draw_line(Vector2(radius * 0.05, -radius * 0.31), Vector2(radius * 0.48, -radius * 0.42), outline, 3.4 * s)
		_draw_ellipse(Vector2(0.0, radius * 0.35), radius * 0.18, radius * 0.10, Color("#3d211b"), Color("#3d211b"), 0.0)
	else:
		_draw_ellipse(Vector2(0.0, radius * 0.34), radius * 0.17, radius * 0.085, Color("#4b2920"), Color("#4b2920"), 0.0)
		draw_line(Vector2(-radius * 0.11, radius * 0.30), Vector2(0.0, radius * 0.39), Color("#fff3dc"), 1.8 * s)
		draw_line(Vector2(0.0, radius * 0.39), Vector2(radius * 0.11, radius * 0.30), Color("#fff3dc"), 1.8 * s)

	if show_button:
		_draw_mine_button(Vector2(0.0, -radius * 0.76), stem_height, radius * 0.34, s, Vector2.UP, phase_offset)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_potato_mine(s: float) -> void:
	_draw_mine_rocks(s)
	var stem_height := lerpf(3.0, 38.0, get_arming_progress()) * s
	_draw_mine_head(Vector2(0.0, -2.0 * s), 53.0 * s, s, Color("#efcf78"), stem_height)


func _draw_devastater(s: float) -> void:
	# Devastater is one broad, fused potato body with a crown of mashed potato
	# lobes and two red plungers mounted horizontally on either side.
	_draw_mine_rocks(s, Color("#77432f"))
	_draw_mine_head(Vector2(0.0, 0.0), 49.0 * s, s, Color("#efcf78"), 0.0, 1, 0.0, false)

	var crown_centers: Array[Vector2] = [
		Vector2(-35.0, -34.0), Vector2(-17.0, -46.0),
		Vector2(5.0, -47.0), Vector2(27.0, -38.0)
	]
	var crown_sizes: Array[Vector2] = [
		Vector2(24.0, 20.0), Vector2(22.0, 21.0),
		Vector2(25.0, 21.0), Vector2(22.0, 19.0)
	]
	for lobe_index in range(crown_centers.size()):
		var lobe_phase := _animation_time * 1.35 + float(lobe_index) * 0.8 + _animation_phase
		var lobe_offset := Vector2(0.0, sin(lobe_phase) * 1.0 * s)
		var lobe_color := Color("#f3d58f") if lobe_index % 2 == 0 else Color("#e8bd6d")
		_draw_ellipse(
			crown_centers[lobe_index] * s + lobe_offset,
			crown_sizes[lobe_index].x * s,
			crown_sizes[lobe_index].y * s,
			lobe_color,
			Color("#a97842"),
			2.8 * s,
			sin(lobe_phase * 0.5) * 0.05
		)
	_draw_ellipse(Vector2(-17.0, -37.0) * s, 7.0 * s, 4.0 * s, Color("#c18b4f"), Color("#c18b4f"), 0.0, -0.3)

	_draw_mine_button(Vector2(-37.0, -3.0) * s, 28.0 * s, 16.0 * s, s, Vector2(-1.0, -0.08), 0.4)
	_draw_mine_button(Vector2(37.0, -3.0) * s, 28.0 * s, 16.0 * s, s, Vector2(1.0, -0.08), 1.4)


func _draw_mashed_destruction(s: float) -> void:
	# A furious red-orange mine surrounded by a jagged blast silhouette.
	var aura_points := PackedVector2Array()
	for point_index in range(24):
		var angle := -PI * 0.5 + TAU * float(point_index) / 24.0
		var outer_radius := 77.0 if point_index % 2 == 0 else 62.0
		var point := Vector2(cos(angle) * outer_radius * 0.78, sin(angle) * outer_radius)
		aura_points.append(point * s)
	_draw_outlined_polygon(aura_points, Color("#a92e2d"), Color("#5a2528"), 3.8 * s)

	_draw_mine_rocks(s, Color("#753329"))
	_draw_mine_head(Vector2(0.0, 3.0 * s), 57.0 * s, s, Color("#dc7653"), 0.0, 1, 0.3, false, false)

	# The reference's creamy mashed-potato beard/moustache is a large, connected
	# cluster that covers the lower face, rather than a ring of small flames.
	var mash_phase := _animation_time * 1.8 + _animation_phase + 0.9
	var mash_breath := sin(mash_phase * 0.8) * 0.014
	var mash_bob := sin(mash_phase) * 1.2 * s
	draw_set_transform(Vector2(0.0, mash_bob), sin(mash_phase * 0.55) * 0.012, Vector2(1.0 + mash_breath, 1.0 - mash_breath))
	var mash_color := Color("#f2d78c")
	var mash_outline := Color("#a17a45")
	_draw_ellipse(Vector2(0.0, 24.0) * s, 33.0 * s, 21.0 * s, mash_color, mash_outline, 3.0 * s)
	_draw_ellipse(Vector2(-22.0, 19.0) * s, 18.0 * s, 14.0 * s, Color("#ead087"), mash_outline, 2.5 * s, -0.35)
	_draw_ellipse(Vector2(22.0, 19.0) * s, 18.0 * s, 14.0 * s, Color("#ead087"), mash_outline, 2.5 * s, 0.35)
	_draw_ellipse(Vector2(-5.0, 36.0) * s, 19.0 * s, 11.0 * s, Color("#e8c778"), mash_outline, 2.2 * s, -0.2)
	_draw_ellipse(Vector2(11.0, 34.0) * s, 16.0 * s, 10.0 * s, Color("#f5df9e"), mash_outline, 2.0 * s, 0.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# A small angry mouth remains visible beneath the moustache.
	_draw_ellipse(Vector2(4.0, 37.0) * s, 12.0 * s, 6.0 * s, Color("#502625"), Color("#502625"), 0.0)
	_draw_outlined_polygon(
		PackedVector2Array([
			Vector2(-3.0, 35.0) * s, Vector2(2.0, 40.0) * s,
			Vector2(7.0, 35.0) * s, Vector2(11.0, 40.0) * s
		]),
		Color("#fff0d4"),
		Color("#fff0d4"),
		0.8 * s
	)

	_draw_mine_button(Vector2(0.0, -39.0) * s, 34.0 * s, 14.0 * s, s, Vector2.UP, 0.0)
	_draw_mine_button(Vector2(-44.0, -4.0) * s, 26.0 * s, 15.0 * s, s, Vector2(-1.0, -0.05), 0.9)
	_draw_mine_button(Vector2(44.0, -4.0) * s, 26.0 * s, 15.0 * s, s, Vector2(1.0, -0.05), 1.8)


func _draw_golden_yukon(s: float) -> void:
	for petal_index in range(12):
		var angle := TAU * float(petal_index) / 12.0
		var direction := Vector2(cos(angle), sin(angle))
		var petal_sway := sin(_animation_time * 1.1 + float(petal_index) * 0.52 + _animation_phase) * 0.035
		var petal_center := direction * 48.0 * s + Vector2(0.0, -4.0 * s)
		_draw_ellipse(
			petal_center,
			11.0 * s,
			22.0 * s,
			Color("#ffd447") if petal_index % 2 == 0 else Color("#f6b927"),
			Color("#c78522"),
			2.0 * s,
			angle - PI * 0.5 + petal_sway
		)
	_draw_leaf(Vector2(-38.0 * s, 29.0 * s), 42.0 * s, 14.0 * s, PI + 0.12, s)
	_draw_leaf(Vector2(39.0 * s, 29.0 * s), 42.0 * s, 14.0 * s, -0.12, s)
	_draw_mine_head(Vector2(0.0, 1.0 * s), 41.0 * s, s, Color("#e6ad48"), 34.0 * s)


func _draw_explode_o_nut(s: float) -> void:
	_draw_mine_rocks(s, Color("#8b3d2a"))
	_begin_nut_idle_transform(s, 0.2, 0.9, -5.0)
	_draw_walnut_shell(53.0 * s, 68.0 * s, s, Color("#cf6845"))
	_draw_tallnut_face(53.0 * s, 68.0 * s, s)
	_end_nut_idle_transform()
	_draw_mine_button(Vector2(0.0, -60.0 * s), 28.0 * s, 13.0 * s, s)


func _draw_bambazooka(s: float) -> void:
	# A bamboo cannon made from a tall segmented culm and a side-mounted,
	# hollow bamboo barrel. The face belongs to the upright culm.
	var phase := _animation_time * 1.45 + _animation_phase
	var breath := sin(phase * 0.75) * 0.012
	var bob := sin(phase * 1.3) * 1.5 * s
	var tilt := sin(phase * 0.62) * 0.018 + _shoot_stem_bend * 0.05
	draw_set_transform(Vector2(0.0, bob), tilt, Vector2(1.0 + breath, 1.0 - breath))

	# Base leaves frame the upright bamboo instead of a conventional flower rosette.
	_draw_leaf(Vector2(-28.0, 25.0) * s, 50.0 * s, 16.0 * s, PI + 0.25, s)
	_draw_leaf(Vector2(21.0, 28.0) * s, 53.0 * s, 17.0 * s, -0.18, s)
	_draw_leaf(Vector2(-7.0, 34.0) * s, 38.0 * s, 13.0 * s, PI * 0.5, s)

	# Main culm: tall, thick, slightly tapered, with a visible open cut at the top.
	var culm := PackedVector2Array([
		Vector2(-25.0, 34.0) * s, Vector2(-28.0, -52.0) * s,
		Vector2(-19.0, -78.0) * s, Vector2(8.0, -83.0) * s,
		Vector2(27.0, -60.0) * s, Vector2(26.0, 31.0) * s,
		Vector2(10.0, 41.0) * s, Vector2(-13.0, 40.0) * s
	])
	_draw_outlined_polygon(culm, Color("#79ad42"), Color("#244f2c"), 4.2 * s)
	_draw_ellipse(Vector2(3.0, -76.0) * s, 23.0 * s, 7.5 * s, Color("#b0cb58"), Color("#3d6835"), 2.4 * s, -0.12)
	_draw_ellipse(Vector2(3.0, -76.0) * s, 15.5 * s, 4.2 * s, Color("#274b2c"), Color("#274b2c"), 0.0, -0.12)
	_draw_ellipse(Vector2(-1.0, -78.0) * s, 8.0 * s, 1.8 * s, Color("#182f22"), Color("#182f22"), 0.0)

	# Bamboo nodes and glossy longitudinal fibres.
	draw_line(Vector2(-27.0, -39.0) * s, Vector2(26.0, -39.0) * s, Color("#d5d866"), 4.0 * s)
	draw_line(Vector2(-25.0, 17.0) * s, Vector2(25.0, 17.0) * s, Color("#d5d866"), 4.0 * s)
	draw_line(Vector2(-15.0, -58.0) * s, Vector2(-13.0, 7.0) * s, Color("#acd35a"), 2.4 * s)
	draw_line(Vector2(16.0, -55.0) * s, Vector2(17.0, 5.0) * s, Color("#5b913a"), 2.2 * s)

	# The side barrel recoils with the long shooting wind-up.
	var barrel_motion := Vector2(_shoot_stem_bend * 17.0 * s, -absf(_shoot_stem_bend) * 3.5 * s)
	var barrel := PackedVector2Array([
		Vector2(12.0, -48.0) * s + barrel_motion,
		Vector2(43.0, -62.0) * s + barrel_motion,
		Vector2(71.0, -56.0) * s + barrel_motion,
		Vector2(78.0, -42.0) * s + barrel_motion,
		Vector2(66.0, -25.0) * s + barrel_motion,
		Vector2(40.0, -24.0) * s + barrel_motion,
		Vector2(13.0, -30.0) * s + barrel_motion
	])
	_draw_outlined_polygon(barrel, Color("#88b94a"), Color("#285630"), 4.0 * s)
	draw_line(Vector2(27.0, -48.0) * s + barrel_motion, Vector2(62.0, -45.0) * s + barrel_motion, Color("#c5d763"), 3.0 * s)
	_draw_ellipse(Vector2(72.0, -42.0) * s + barrel_motion, 8.0 * s, 14.0 * s, Color("#d1d66d"), Color("#2b562e"), 3.0 * s, -0.16)
	_draw_ellipse(Vector2(73.0, -42.0) * s + barrel_motion, 5.3 * s, 10.0 * s, Color("#183e29"), Color("#183e29"), 0.0, -0.16)
	_draw_ellipse(Vector2(70.0, -47.0) * s + barrel_motion, 2.0 * s, 4.0 * s, Color("#477b3c"), Color("#477b3c"), 0.0, -0.16)

	# An expressive, slightly asymmetrical face on the main stalk.
	var blink_open := 1.0 - _blink_amount * 0.96
	var left_eye := Vector2(-11.0, -5.0) * s
	var right_eye := Vector2(10.0, -8.0) * s
	_draw_ellipse(left_eye + Vector2(0.0, 2.0 * s), 8.6 * s, maxf(12.0 * s * blink_open, 1.3 * s), Color("#264c2d"), Color("#264c2d"), 1.0 * s)
	_draw_ellipse(left_eye, 7.4 * s, maxf(9.5 * s * blink_open, 1.2 * s), Color("#fff5d7"), Color("#315d33"), 1.6 * s)
	_draw_ellipse(left_eye + Vector2(2.0 * s, 1.0 * s), 2.9 * s, maxf(4.4 * s * blink_open, 0.8 * s), Color("#263321"), Color("#263321"), 0.0)
	_draw_ellipse(right_eye + Vector2(0.0, 1.0 * s), 10.0 * s, maxf(14.0 * s * blink_open, 1.3 * s), Color("#264c2d"), Color("#264c2d"), 1.0 * s)
	_draw_ellipse(right_eye, 8.5 * s, maxf(12.0 * s * blink_open, 1.2 * s), Color("#fff5d7"), Color("#315d33"), 1.6 * s)
	_draw_ellipse(right_eye + Vector2(2.0 * s, 1.5 * s), 3.2 * s, maxf(5.0 * s * blink_open, 0.8 * s), Color("#263321"), Color("#263321"), 0.0)
	if blink_open > 0.25:
		_draw_ellipse(left_eye + Vector2(-1.5 * s, -4.0 * s), 2.0 * s, 2.4 * s, Color.WHITE, Color.WHITE, 0.0)
		_draw_ellipse(right_eye + Vector2(-1.5 * s, -5.0 * s), 2.2 * s, 2.7 * s, Color.WHITE, Color.WHITE, 0.0)
	draw_line(Vector2(-21.0, -17.0) * s, Vector2(-5.0, -14.0) * s, Color("#24472c"), 4.0 * s)
	draw_line(Vector2(3.0, -18.0) * s, Vector2(20.0, -22.0) * s, Color("#24472c"), 4.0 * s)
	_draw_ellipse(Vector2(0.0, 14.0) * s, 11.0 * s, 5.0 * s, Color("#263a28"), Color("#263a28"), 0.0)
	_draw_ellipse(Vector2(0.0, 12.0) * s, 7.0 * s, 1.8 * s, Color("#e7edaa"), Color("#e7edaa"), 0.0)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
