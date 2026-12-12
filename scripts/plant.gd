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
	_draw_stem_and_leaves(s)

	match plant_type:
		0:
			# One classic pea head with one forward-facing pea tube.
			var pea_center := Vector2(-8.0 * s, -45.0 * s)
			_draw_pea_barrel(pea_center + Vector2(17.0 * s, -1.0 * s), pea_center + Vector2(57.0 * s, -1.0 * s), 24.0 * s, s)
			_draw_pea_head(pea_center, 37.0 * s, Color("#62b64b"), s)
		1:
			# Repeater is still ONE head: its distinctive feature is the pair
			# of parallel pea tubes, not a second head.
			var repeater_center := Vector2(-9.0 * s, -45.0 * s)
			_draw_pea_barrel(repeater_center + Vector2(17.0 * s, -10.0 * s), repeater_center + Vector2(60.0 * s, -10.0 * s), 17.0 * s, s)
			_draw_pea_barrel(repeater_center + Vector2(17.0 * s, 10.0 * s), repeater_center + Vector2(60.0 * s, 10.0 * s), 17.0 * s, s)
			_draw_pea_head(repeater_center, 37.0 * s, Color("#62b64b"), s)
		2:
			# Gatling Pea has one head, a four-tube firing cluster and a small helmet.
			var gatling_center := Vector2(-12.0 * s, -44.0 * s)
			for barrel_index in range(4):
				var barrel_y := (-21.0 + float(barrel_index) * 14.0) * s
				_draw_pea_barrel(
					gatling_center + Vector2(18.0 * s, barrel_y),
					gatling_center + Vector2(64.0 * s, barrel_y),
					10.5 * s,
					s
				)
			_draw_pea_head(gatling_center, 36.0 * s, Color("#589f43"), s)
			_draw_gatling_helmet(gatling_center, s)
		3:
			_draw_sunflower_face(Vector2(0.0, -45.0 * s), 27.0 * s, s)
		4:
			# Two heads, each visibly capable of producing its own sun.
			_draw_sunflower_face(Vector2(-33.0 * s, -47.0 * s), 22.0 * s, s)
			_draw_sunflower_face(Vector2(33.0 * s, -47.0 * s), 22.0 * s, s)
		5:
			_draw_sun_tower(s)


func _draw_ground_shadow(center: Vector2, radius_x: float, radius_y: float) -> void:
	var points := PackedVector2Array()
	for point_index in range(24):
		var angle := TAU * float(point_index) / 24.0
		points.append(center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	draw_colored_polygon(points, Color(0.14, 0.25, 0.12, 0.30))


func _draw_stem_and_leaves(s: float) -> void:
	# A tapered central stem with distinct, pointed leaves.
	draw_line(Vector2(0.0, 31.0 * s), Vector2(-1.0 * s, -38.0 * s), Color("#245d32"), 13.0 * s)
	draw_line(Vector2(-1.0 * s, 28.0 * s), Vector2(-2.0 * s, -35.0 * s), Color("#70b84d"), 7.0 * s)

	var left_leaf := PackedVector2Array([
		Vector2(-4.0 * s, 13.0 * s),
		Vector2(-28.0 * s, 1.0 * s),
		Vector2(-61.0 * s, 4.0 * s),
		Vector2(-50.0 * s, 25.0 * s),
		Vector2(-25.0 * s, 36.0 * s),
		Vector2(-2.0 * s, 28.0 * s)
	])
	_draw_outlined_polygon(left_leaf, Color("#4e9b42"), Color("#286638"), 4.0 * s)
	draw_line(Vector2(-5.0 * s, 26.0 * s), Vector2(-49.0 * s, 9.0 * s), Color("#a1d66a"), 2.0 * s)

	var right_leaf := PackedVector2Array([
		Vector2(2.0 * s, 27.0 * s),
		Vector2(25.0 * s, 5.0 * s),
		Vector2(58.0 * s, 2.0 * s),
		Vector2(55.0 * s, 21.0 * s),
		Vector2(32.0 * s, 36.0 * s),
		Vector2(4.0 * s, 35.0 * s)
	])
	_draw_outlined_polygon(right_leaf, Color("#66ae45"), Color("#286638"), 4.0 * s)
	draw_line(Vector2(5.0 * s, 31.0 * s), Vector2(51.0 * s, 9.0 * s), Color("#b1df75"), 2.0 * s)


func _draw_outlined_polygon(points: PackedVector2Array, fill: Color, outline: Color, line_width: float) -> void:
	draw_colored_polygon(points, fill)
	for point_index in range(points.size()):
		draw_line(points[point_index], points[(point_index + 1) % points.size()], outline, line_width)


func _draw_pea_barrel(start: Vector2, finish: Vector2, thickness: float, s: float) -> void:
	# Two-tone tube with a visible dark opening at the front.
	draw_line(start, finish, Color("#285d32"), thickness + 5.0 * s)
	draw_line(start, finish, Color("#70b94a"), thickness)
	draw_line(
		start + Vector2(0.0, -thickness * 0.24),
		finish + Vector2(0.0, -thickness * 0.24),
		Color("#a5d96d"),
		maxf(2.0 * s, thickness * 0.12)
	)
	draw_circle(finish, thickness * 0.34, Color("#285d32"))
	draw_circle(finish, thickness * 0.25, Color("#172f20"))
	draw_circle(finish + Vector2(-1.5 * s, -1.5 * s), thickness * 0.09, Color("#83bd55"))


func _draw_pea_head(center: Vector2, radius: float, base_color: Color, s: float) -> void:
	# A single rounded pea head with two eyes. The muzzle is supplied by its tubes.
	draw_circle(center, radius + 3.0 * s, Color("#245d32"))
	draw_circle(center + Vector2(-2.0 * s, -2.0 * s), radius, base_color)
	draw_circle(center + Vector2(-radius * 0.34, -radius * 0.43), radius * 0.31, base_color.lightened(0.22))
	draw_arc(
		center + Vector2(-radius * 0.12, radius * 0.35),
		radius * 0.46,
		0.15,
		PI - 0.15,
		16,
		Color("#34743a"),
		maxf(2.0 * s, radius * 0.07)
	)

	for eye_index in range(2):
		var eye_offset := Vector2((-10.0 + float(eye_index) * 17.0) * s, -radius * 0.23)
		var eye_center := center + eye_offset
		draw_circle(eye_center, 7.7 * s, Color("#28512f"))
		draw_circle(eye_center, 6.0 * s, Color("#fff2d8"))
		draw_circle(eye_center + Vector2(1.8 * s, 0.7 * s), 3.1 * s, Color("#172b20"))
		draw_circle(eye_center + Vector2(2.6 * s, -1.5 * s), 1.1 * s, Color.WHITE)


func _draw_gatling_helmet(center: Vector2, s: float) -> void:
	var helmet := PackedVector2Array([
		center + Vector2(-34.0 * s, -15.0 * s),
		center + Vector2(-30.0 * s, -42.0 * s),
		center + Vector2(-15.0 * s, -57.0 * s),
		center + Vector2(14.0 * s, -57.0 * s),
		center + Vector2(31.0 * s, -43.0 * s),
		center + Vector2(34.0 * s, -20.0 * s),
		center + Vector2(22.0 * s, -25.0 * s),
		center + Vector2(-22.0 * s, -25.0 * s)
	])
	_draw_outlined_polygon(helmet, Color("#527b36"), Color("#244e2e"), 4.0 * s)
	draw_line(
		center + Vector2(-27.0 * s, -38.0 * s),
		center + Vector2(25.0 * s, -38.0 * s),
		Color("#9bc65b"),
		3.0 * s
	)


func _draw_sunflower_face(center: Vector2, radius: float, s: float) -> void:
	# Long, pointed golden petals radiate from a textured brown seed head.
	for petal_index in range(20):
		var angle := TAU * float(petal_index) / 20.0
		var direction := Vector2(cos(angle), sin(angle))
		var tangent := Vector2(-direction.y, direction.x)
		var inner := center + direction * radius * 0.72
		var outer := center + direction * radius * 1.55
		var shoulder := inner.lerp(outer, 0.58)
		var half_width := radius * (0.23 if petal_index % 2 == 0 else 0.19)
		var petal := PackedVector2Array([
			inner + tangent * half_width * 0.52,
			shoulder + tangent * half_width,
			outer,
			shoulder - tangent * half_width,
			inner - tangent * half_width * 0.52
		])
		_draw_outlined_polygon(petal, Color("#f4ad2f") if petal_index % 2 == 0 else Color("#ffd04a"), Color("#bd7627"), 1.8 * s)
		draw_line(
			inner.lerp(outer, 0.26),
			inner.lerp(outer, 0.78),
			Color("#ffe58c"),
			1.2 * s
		)

	# A dark, seeded center makes it read as a sunflower rather than a yellow smiley.
	draw_circle(center, radius * 0.94, Color("#75401f"))
	draw_circle(center, radius * 0.82, Color("#9a5525"))
	draw_circle(center, radius * 0.70, Color("#74401f"))
	for seed_index in range(18):
		var outer_seed_angle := TAU * float(seed_index) / 18.0
		var outer_seed_position := center + Vector2(cos(outer_seed_angle), sin(outer_seed_angle)) * radius * 0.52
		draw_circle(outer_seed_position, 1.5 * s, Color("#d58b37"))
	for seed_index in range(12):
		var inner_seed_angle := TAU * (float(seed_index) + 0.5) / 12.0
		var inner_seed_position := center + Vector2(cos(inner_seed_angle), sin(inner_seed_angle)) * radius * 0.31
		draw_circle(inner_seed_position, 1.2 * s, Color("#d58b37"))

	# Keep the expression understated; the flower's silhouette does the work.
	draw_circle(center + Vector2(-radius * 0.24, -radius * 0.10), radius * 0.055, Color("#281d16"))
	draw_circle(center + Vector2(radius * 0.24, -radius * 0.10), radius * 0.055, Color("#281d16"))
	draw_arc(
		center + Vector2(0.0, radius * 0.07),
		radius * 0.25,
		0.24,
		PI - 0.24,
		12,
		Color("#281d16"),
		maxf(1.5 * s, radius * 0.045)
	)


func _draw_sun_tower(s: float) -> void:
	# Three full sunflower heads on a branching stalk: two lower heads and one crown.
	draw_line(Vector2(0.0, 28.0 * s), Vector2(0.0, -45.0 * s), Color("#245d32"), 12.0 * s)
	draw_line(Vector2(-1.0 * s, 26.0 * s), Vector2(-1.0 * s, -42.0 * s), Color("#70b84d"), 6.0 * s)
	draw_line(Vector2(-1.0 * s, -20.0 * s), Vector2(-43.0 * s, -52.0 * s), Color("#245d32"), 8.0 * s)
	draw_line(Vector2(-1.0 * s, -20.0 * s), Vector2(43.0 * s, -52.0 * s), Color("#245d32"), 8.0 * s)
	draw_line(Vector2(-1.0 * s, -18.0 * s), Vector2(0.0, -78.0 * s), Color("#245d32"), 8.0 * s)
	draw_line(Vector2(-1.0 * s, -20.0 * s), Vector2(-43.0 * s, -52.0 * s), Color("#70b84d"), 4.0 * s)
	draw_line(Vector2(-1.0 * s, -20.0 * s), Vector2(43.0 * s, -52.0 * s), Color("#70b84d"), 4.0 * s)
	draw_line(Vector2(-1.0 * s, -20.0 * s), Vector2(0.0, -88.0 * s), Color("#70b84d"), 4.0 * s)

	_draw_sunflower_face(Vector2(-42.0 * s, -49.0 * s), 17.0 * s, s)
	_draw_sunflower_face(Vector2(42.0 * s, -49.0 * s), 17.0 * s, s)
	_draw_sunflower_face(Vector2(0.0, -82.0 * s), 18.0 * s, s)
