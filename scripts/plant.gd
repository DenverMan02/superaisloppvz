@tool
extends Node2D
## A procedurally drawn plant with a small, data-driven set of prototype behaviors.

signal projectile_requested(origin: Vector2, lane_index: int, damage: float, projectile_speed: float)
signal sun_produced(origin: Vector2, amount: int)

@export_enum("Peashooter", "Repeater", "Gatling Pea", "Sunflower", "Twin Sunflower", "Sun Tower")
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
var _production_clock: float = 0.0


func _ready() -> void:
	_production_clock = _production_interval() * 0.55
	queue_redraw()


func _process(delta: float) -> void:
	if is_shooter():
		_process_shooter(delta)
	else:
		_process_sun_production(delta)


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
	return 9999


func get_sun_cost() -> int:
	return sun_cost_for_type(plant_type)


static func tier_for_type(value: int) -> int:
	match value:
		0, 3:
			return 1
		1, 4:
			return 2
		2, 5:
			return 3
	return 0


static func fusion_result_for_type(value: int) -> int:
	# Only the agreed self-fusion lines are active:
	# Peashooter -> Repeater -> Gatling Pea
	# Sunflower -> Twin Sunflower -> Sun Tower
	match value:
		0:
			return 1
		1:
			return 2
		3:
			return 4
		4:
			return 5
	return -1


func set_plant_type(value: int) -> void:
	plant_type = value
	_shots_remaining = 0
	_fire_clock = 0.0
	_production_clock = _production_interval() * 0.55
	queue_redraw()


func is_shooter() -> bool:
	return plant_type >= 0 and plant_type <= 2


func set_target_available(value: bool) -> void:
	_has_target = value
	if not _has_target:
		_shots_remaining = 0
		_fire_clock = minf(_fire_clock, 0.12)


func take_damage(amount: float) -> void:
	health -= amount
	if health <= 0.0:
		queue_free()


func _process_shooter(delta: float) -> void:
	if not _has_target:
		return

	if _shots_remaining > 0:
		_burst_clock -= delta
		if _burst_clock <= 0.0:
			var muzzle := global_position + Vector2(cell_size.x * 0.23, -cell_size.y * 0.16)
			projectile_requested.emit(muzzle, lane_index, 20.0, 560.0)
			_shots_remaining -= 1
			_burst_clock = _burst_gap()
			if _shots_remaining == 0:
				_fire_clock = _fire_interval()
		return

	_fire_clock -= delta
	if _fire_clock <= 0.0:
		_shots_remaining = _shot_count()
		_burst_clock = 0.0


func _process_sun_production(delta: float) -> void:
	_production_clock -= delta
	if _production_clock <= 0.0:
		var head_count := _sun_drop_count()
		var sun_value := _production_amount()
		var horizontal_spacing := cell_size.x * 0.34
		for head_index in range(head_count):
			var centered_index := float(head_index) - float(head_count - 1) * 0.5
			var spawn_position := global_position + Vector2(
				centered_index * horizontal_spacing,
				-cell_size.y * 0.34 - absf(centered_index) * cell_size.y * 0.035
			)
			sun_produced.emit(spawn_position, sun_value)
		_production_clock = _production_interval()


func _shot_count() -> int:
	match plant_type:
		1:
			return 2
		2:
			return 4
	return 1


func _burst_gap() -> float:
	if plant_type == 2:
		return 0.11
	return 0.16


func _fire_interval() -> float:
	if plant_type == 2:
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
	var height := cell_size.y
	_draw_ground_shadow(Vector2(0.0, height * 0.36), cell_size.x * 0.27 * s, 7.0 * s)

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


func _draw_ground_shadow(center: Vector2, radius_x: float, radius_y: float) -> void:
	var points := PackedVector2Array()
	for point_index in range(24):
		var angle := TAU * float(point_index) / 24.0
		points.append(center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	draw_colored_polygon(points, Color(0.14, 0.25, 0.12, 0.30))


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


func _draw_pea_plant(s: float, is_repeater: bool) -> void:
	_draw_base_rosette(s)
	_draw_stem_segment(Vector2(0.0, 29.0 * s), Vector2(-4.0 * s, -17.0 * s), s)
	_draw_stem_segment(Vector2(-4.0 * s, -17.0 * s), Vector2(-13.0 * s, -48.0 * s), s)
	_draw_leaf(Vector2(-24.0 * s, -17.0 * s), 37.0 * s, 12.0 * s, PI + 0.12, s)

	if is_repeater:
		# Repeater keeps a single shooter head and nozzle. Its leafy crown and
		# determined eyebrows distinguish it; its two-shot burst is gameplay logic.
		_draw_leaf(Vector2(-38.0 * s, -66.0 * s), 34.0 * s, 13.0 * s, -2.0, s)
		_draw_leaf(Vector2(-48.0 * s, -51.0 * s), 33.0 * s, 12.0 * s, 2.8, s)
		_draw_leaf(Vector2(-31.0 * s, -80.0 * s), 29.0 * s, 10.0 * s, -1.7, s)

	var head_center := Vector2(-12.0 * s, -49.0 * s)
	var head_color := Color("#62b84a") if not is_repeater else Color("#6ac44c")
	_draw_pea_head(head_center, 38.0 * s, head_color, s, true, true)
	if is_repeater:
		_draw_pea_brows(head_center, 38.0 * s, s)


func _draw_pea_head(
	center: Vector2,
	radius: float,
	base_color: Color,
	s: float,
	show_eyes: bool = true,
	show_muzzle: bool = true
) -> void:
	# A round pea-shaped cranium and a broad, forward-facing trumpet opening.
	draw_circle(center + Vector2(0.0, 2.0 * s), radius + 3.0 * s, Color("#245d32"))
	draw_circle(center, radius, Color("#438b35"))
	draw_circle(center + Vector2(-2.0 * s, -2.0 * s), radius - 2.0 * s, base_color)
	_draw_ellipse(
		center + Vector2(-10.0 * s, -13.0 * s),
		radius * 0.52,
		radius * 0.32,
		Color("#a5df63"),
		Color("#a5df63"),
		0.0,
		-0.35
	)
	_draw_ellipse(
		center + Vector2(-1.0 * s, radius * 0.43),
		radius * 0.68,
		radius * 0.20,
		Color("#4d9e3c"),
		Color("#4d9e3c"),
		0.0
	)

	if show_eyes:
		for eye_index in range(2):
			var eye_x := (-0.27 if eye_index == 0 else 0.16) * radius
			var eye_y := -0.25 * radius + (2.0 * s if eye_index == 1 else 0.0)
			var eye_center := center + Vector2(eye_x, eye_y)
			_draw_ellipse(eye_center, 4.8 * s, 7.1 * s, Color("#111a14"), Color("#111a14"), 0.0)
			_draw_ellipse(eye_center + Vector2(-0.8 * s, -1.2 * s), 1.7 * s, 2.7 * s, Color.WHITE, Color.WHITE, 0.0)

	if show_muzzle:
		_draw_pea_muzzle(center, radius, s)


func _draw_pea_muzzle(center: Vector2, radius: float, s: float) -> void:
	var muzzle_center := center + Vector2(radius * 0.66, -radius * 0.02)
	_draw_ellipse(muzzle_center, radius * 0.58, radius * 0.53, Color("#2a6d2d"), Color("#20532b"), 3.0 * s)
	_draw_ellipse(muzzle_center + Vector2(-1.0 * s, -1.0 * s), radius * 0.46, radius * 0.43, Color("#8bd44f"), Color("#347b32"), 2.0 * s)
	_draw_ellipse(muzzle_center + Vector2(2.0 * s, 1.0 * s), radius * 0.31, radius * 0.34, Color("#1a351d"), Color("#245629"), 2.0 * s)
	_draw_ellipse(muzzle_center + Vector2(-radius * 0.18, -radius * 0.24), radius * 0.20, radius * 0.08, Color("#c4f07c"), Color("#c4f07c"), 0.0, -0.35)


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
	_draw_base_rosette(s)
	_draw_stem_segment(Vector2(0.0, 29.0 * s), Vector2(-5.0 * s, -19.0 * s), s)
	_draw_stem_segment(Vector2(-5.0 * s, -19.0 * s), Vector2(-13.0 * s, -48.0 * s), s)
	_draw_leaf(Vector2(-24.0 * s, -19.0 * s), 37.0 * s, 12.0 * s, PI + 0.12, s)

	var head_center := Vector2(-13.0 * s, -49.0 * s)
	_draw_gatling_helmet(head_center, 38.0 * s, s)
	_draw_pea_head(head_center, 38.0 * s, Color("#5fa847"), s, false, false)
	# A cool tinted visor and compact four-port muzzle make this unmistakably
	# the armored Gatling evolution rather than a generic pea head.
	_draw_ellipse(
		head_center + Vector2(-3.0 * s, -7.0 * s),
		25.0 * s,
		13.0 * s,
		Color("#398da4"),
		Color("#23546b"),
		2.0 * s,
		-0.12
	)
	_draw_ellipse(
		head_center + Vector2(-10.0 * s, -12.0 * s),
		7.0 * s,
		4.0 * s,
		Color("#85d9d5"),
		Color("#85d9d5"),
		0.0,
		-0.15
	)
	_draw_gatling_muzzle(head_center, 38.0 * s, s)


func _draw_gatling_helmet(center: Vector2, radius: float, s: float) -> void:
	var helmet := PackedVector2Array([
		center + Vector2(-0.91 * radius, -0.24 * radius),
		center + Vector2(-0.82 * radius, -0.83 * radius),
		center + Vector2(-0.36 * radius, -1.18 * radius),
		center + Vector2(0.36 * radius, -1.15 * radius),
		center + Vector2(0.83 * radius, -0.76 * radius),
		center + Vector2(0.90 * radius, -0.25 * radius),
		center + Vector2(0.42 * radius, -0.40 * radius),
		center + Vector2(-0.48 * radius, -0.40 * radius)
	])
	_draw_outlined_polygon(helmet, Color("#815a32"), Color("#3c3926"), 4.0 * s)
	var helmet_plate := PackedVector2Array([
		center + Vector2(-0.52 * radius, -0.91 * radius),
		center + Vector2(-0.16 * radius, -1.07 * radius),
		center + Vector2(0.48 * radius, -0.88 * radius),
		center + Vector2(0.57 * radius, -0.66 * radius),
		center + Vector2(-0.50 * radius, -0.64 * radius)
	])
	_draw_outlined_polygon(helmet_plate, Color("#b18448"), Color("#574326"), 2.0 * s)
	_draw_ellipse(center + Vector2(-0.50 * radius, -0.56 * radius), 2.6 * s, 2.6 * s, Color("#d1a65a"), Color("#4f3d26"), 1.0 * s)
	_draw_ellipse(center + Vector2(0.52 * radius, -0.56 * radius), 2.6 * s, 2.6 * s, Color("#d1a65a"), Color("#4f3d26"), 1.0 * s)


func _draw_gatling_muzzle(center: Vector2, radius: float, s: float) -> void:
	var muzzle_center := center + Vector2(radius * 0.68, -radius * 0.02)
	_draw_ellipse(muzzle_center, radius * 0.60, radius * 0.54, Color("#235d2c"), Color("#183f25"), 3.0 * s)
	_draw_ellipse(muzzle_center, radius * 0.48, radius * 0.43, Color("#80c94c"), Color("#2e7430"), 2.0 * s)
	for port_index in range(4):
		var port_x := -1.0 if port_index % 2 == 0 else 1.0
		var port_y := -1.0 if port_index < 2 else 1.0
		var port_center := muzzle_center + Vector2(port_x * 5.8 * s, port_y * 5.8 * s)
		_draw_ellipse(port_center, 5.2 * s, 5.2 * s, Color("#244b2d"), Color("#173923"), 1.4 * s)
		_draw_ellipse(port_center, 3.5 * s, 3.5 * s, Color("#0d2117"), Color("#0d2117"), 0.0)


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
			Color("#b88c22"),
			1.7 * s,
			angle - PI * 0.5
		)

	# Orange-brown seed disk with a darker lower edge, rather than a plain yellow face.
	draw_circle(center + Vector2(0.0, radius * 0.04), radius * 1.04, Color("#6f3c20"))
	draw_circle(center + Vector2(0.0, -radius * 0.01), radius * 0.96, Color("#b96b28"))
	draw_circle(center + Vector2(-radius * 0.06, -radius * 0.10), radius * 0.84, Color("#e69a38"))
	_draw_ellipse(
		center + Vector2(0.0, radius * 0.30),
		radius * 0.82,
		radius * 0.46,
		Color("#9d5528"),
		Color("#9d5528"),
		0.0
	)

	# Small oval seed marks are arranged in rings and sit behind the facial features.
	for ring_index in range(4):
		var seed_count := 12 + ring_index * 7
		var ring_radius := radius * (0.22 + float(ring_index) * 0.16)
		for seed_index in range(seed_count):
			var seed_angle := TAU * (float(seed_index) + float(ring_index) * 0.37) / float(seed_count)
			var seed_center := center + Vector2(cos(seed_angle), sin(seed_angle)) * ring_radius
			_draw_ellipse(
				seed_center,
				1.2 * s,
				2.0 * s,
				Color("#f4bd60"),
				Color("#c77e31"),
				0.6 * s,
				seed_angle
			)

	for eye_side in range(2):
		var eye_x := (-0.29 if eye_side == 0 else 0.29) * radius
		var eye_center := center + Vector2(eye_x, -0.16 * radius)
		_draw_ellipse(eye_center, 0.105 * radius, 0.20 * radius, Color("#271b16"), Color("#271b16"), 0.0)
		_draw_ellipse(eye_center + Vector2(-0.025 * radius, -0.055 * radius), 0.035 * radius, 0.075 * radius, Color.WHITE, Color.WHITE, 0.0)

	draw_arc(
		center + Vector2(0.0, radius * 0.13),
		radius * 0.51,
		0.18,
		PI - 0.18,
		24,
		Color("#2d1c15"),
		2.2 * s
	)


func _draw_sunflower_stem(head_center: Vector2, s: float) -> void:
	var stem_top := head_center + Vector2(0.0, 17.0 * s)
	_draw_flower_branch(Vector2(0.0, 29.0 * s), stem_top, s)
	_draw_leaf(Vector2(-14.0 * s, -1.0 * s), 30.0 * s, 9.0 * s, PI + 0.2, s)
	_draw_leaf(Vector2(14.0 * s, 8.0 * s), 30.0 * s, 9.0 * s, -0.25, s)


func _draw_sunflower(s: float) -> void:
	_draw_base_rosette(s)
	var head_center := Vector2(0.0, -48.0 * s)
	_draw_sunflower_stem(head_center, s)
	_draw_sunflower_head(head_center, 23.0 * s, s)


func _draw_twin_sunflower(s: float) -> void:
	_draw_base_rosette(s)
	var left_head := Vector2(-25.0 * s, -44.0 * s)
	var right_head := Vector2(26.0 * s, -59.0 * s)
	_draw_flower_branch(Vector2(-2.0 * s, 29.0 * s), left_head + Vector2(0.0, 16.0 * s), s)
	_draw_flower_branch(Vector2(2.0 * s, 29.0 * s), right_head + Vector2(0.0, 16.0 * s), s)
	_draw_leaf(Vector2(-28.0 * s, -1.0 * s), 30.0 * s, 9.0 * s, PI + 0.18, s)
	_draw_leaf(Vector2(21.0 * s, 2.0 * s), 31.0 * s, 9.0 * s, -0.22, s)
	_draw_sunflower_head(left_head, 19.0 * s, s)
	_draw_sunflower_head(right_head, 19.0 * s, s)


func _draw_sun_tower(s: float) -> void:
	# Three independent flowering branches: lower-left, lower-right, and a higher crown.
	_draw_base_rosette(s)
	var left_head := Vector2(-34.0 * s, -46.0 * s)
	var right_head := Vector2(34.0 * s, -53.0 * s)
	var crown_head := Vector2(0.0, -83.0 * s)
	_draw_flower_branch(Vector2(-4.0 * s, 29.0 * s), left_head + Vector2(0.0, 14.0 * s), s)
	_draw_flower_branch(Vector2(4.0 * s, 29.0 * s), right_head + Vector2(0.0, 14.0 * s), s)
	_draw_flower_branch(Vector2(0.0, 21.0 * s), crown_head + Vector2(0.0, 13.0 * s), s)
	_draw_leaf(Vector2(-29.0 * s, 0.0), 28.0 * s, 8.5 * s, PI + 0.16, s)
	_draw_leaf(Vector2(28.0 * s, -2.0 * s), 29.0 * s, 8.5 * s, -0.16, s)
	_draw_leaf(Vector2(-1.0 * s, -33.0 * s), 27.0 * s, 8.0 * s, -PI * 0.5, s)
	_draw_sunflower_head(left_head, 16.0 * s, s)
	_draw_sunflower_head(right_head, 16.0 * s, s)
	_draw_sunflower_head(crown_head, 16.0 * s, s)
