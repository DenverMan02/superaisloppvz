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
		var spawn_position := global_position + Vector2(0.0, -cell_size.y * 0.34)
		sun_produced.emit(spawn_position, _production_amount())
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


func _production_amount() -> int:
	if plant_type == 5:
		return 50
	return 25


func _draw() -> void:
	var s := minf(cell_size.x / 168.0, cell_size.y / 150.0)
	var width := cell_size.x
	var height := cell_size.y

	# Small grounding shadow and a deliberately shared stem/leaf language.
	_draw_ground_shadow(Vector2(0.0, height * 0.36), width * 0.27 * s, 7.0 * s)
	_draw_stem_and_leaves(s)

	match plant_type:
		0:
			_draw_pea_head(Vector2(-5.0 * s, -43.0 * s), 39.0 * s, Color("#60b64a"), s)
		1:
			_draw_pea_head(Vector2(-25.0 * s, -45.0 * s), 32.0 * s, Color("#5eb149"), s)
			_draw_pea_head(Vector2(30.0 * s, -48.0 * s), 32.0 * s, Color("#79c454"), s)
		2:
			_draw_pea_head(Vector2(-8.0 * s, -44.0 * s), 36.0 * s, Color("#438f3d"), s)
			for barrel_index in range(4):
				var barrel_y := (-64.0 + float(barrel_index) * 13.0) * s
				draw_circle(Vector2(43.0 * s, barrel_y), 9.0 * s, Color("#286535"))
				draw_circle(Vector2(44.0 * s, barrel_y), 6.0 * s, Color("#91d55e"))
		3:
			_draw_sunflower_face(Vector2(0.0, -43.0 * s), 29.0 * s, s)
		4:
			_draw_sunflower_face(Vector2(-29.0 * s, -44.0 * s), 23.0 * s, s)
			_draw_sunflower_face(Vector2(30.0 * s, -47.0 * s), 23.0 * s, s)
		5:
			_draw_sun_tower(Vector2(0.0, -43.0 * s), s)


func _draw_ground_shadow(center: Vector2, radius_x: float, radius_y: float) -> void:
	var points := PackedVector2Array()
	for point_index in range(20):
		var angle := TAU * float(point_index) / 20.0
		points.append(center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	draw_colored_polygon(points, Color(0.14, 0.25, 0.12, 0.30))


func _draw_stem_and_leaves(s: float) -> void:
	# Stem is outlined first, then highlighted down its center.
	draw_line(Vector2(0.0, 29.0 * s), Vector2(-2.0 * s, -33.0 * s), Color("#245d32"), 12.0 * s)
	draw_line(Vector2(-2.0 * s, 27.0 * s), Vector2(-3.0 * s, -30.0 * s), Color("#70b84d"), 7.0 * s)

	var left_leaf := PackedVector2Array([
		Vector2(-3.0 * s, 12.0 * s),
		Vector2(-26.0 * s, -1.0 * s),
		Vector2(-59.0 * s, 3.0 * s),
		Vector2(-51.0 * s, 23.0 * s),
		Vector2(-27.0 * s, 35.0 * s),
		Vector2(-2.0 * s, 27.0 * s)
	])
	_draw_outlined_polygon(left_leaf, Color("#4e9b42"), Color("#286638"), 4.0 * s)
	draw_line(Vector2(-5.0 * s, 24.0 * s), Vector2(-48.0 * s, 8.0 * s), Color("#a1d66a"), 2.0 * s)

	var right_leaf := PackedVector2Array([
		Vector2(1.0 * s, 25.0 * s),
		Vector2(23.0 * s, 4.0 * s),
		Vector2(55.0 * s, 1.0 * s),
		Vector2(57.0 * s, 19.0 * s),
		Vector2(35.0 * s, 35.0 * s),
		Vector2(4.0 * s, 34.0 * s)
	])
	_draw_outlined_polygon(right_leaf, Color("#66ae45"), Color("#286638"), 4.0 * s)
	draw_line(Vector2(4.0 * s, 30.0 * s), Vector2(49.0 * s, 8.0 * s), Color("#b1df75"), 2.0 * s)


func _draw_outlined_polygon(points: PackedVector2Array, fill: Color, outline: Color, line_width: float) -> void:
	draw_colored_polygon(points, fill)
	for point_index in range(points.size()):
		draw_line(points[point_index], points[(point_index + 1) % points.size()], outline, line_width)


func _draw_pea_head(center: Vector2, radius: float, base_color: Color, s: float) -> void:
	# Rounded pea head with a protruding muzzle and readable face highlights.
	draw_circle(center, radius + 2.0 * s, Color("#245d32"))
	draw_circle(center + Vector2(-2.0 * s, -2.0 * s), radius, base_color)
	draw_circle(center + Vector2(-radius * 0.43, -radius * 0.42), radius * 0.34, base_color.lightened(0.22))
	draw_circle(center + Vector2(radius * 0.62, 2.0 * s), radius * 0.57, Color("#286638"))
	draw_circle(center + Vector2(radius * 0.62, 1.0 * s), radius * 0.49, base_color.lightened(0.10))
	draw_circle(center + Vector2(radius * 0.78, 1.0 * s), radius * 0.25, Color("#24552f"))
	draw_circle(center + Vector2(radius * 0.78, 1.0 * s), radius * 0.16, Color("#183e28"))

	var eye_center := center + Vector2(-2.0 * s, -radius * 0.37)
	draw_circle(eye_center, 8.0 * s, Color("#244c2e"))
	draw_circle(eye_center, 6.3 * s, Color("#fff4d9"))
	draw_circle(eye_center + Vector2(1.5 * s, 1.0 * s), 3.2 * s, Color("#1f2f27"))
	draw_circle(eye_center + Vector2(2.0 * s, -1.0 * s), 1.2 * s, Color.WHITE)
	draw_arc(center + Vector2(2.0 * s, radius * 0.36), radius * 0.27, 0.15, PI - 0.25, 12, Color("#285b34"), 2.0 * s)


func _draw_sunflower_face(center: Vector2, radius: float, s: float) -> void:
	# Layered petals and a warm, outlined face give both sunflower tiers a consistent style.
	for petal_index in range(16):
		var angle := TAU * float(petal_index) / 16.0
		var direction := Vector2(cos(angle), sin(angle))
		var petal_center := center + direction * radius * 1.12
		var petal_radius := radius * (0.39 if petal_index % 2 == 0 else 0.34)
		draw_circle(petal_center, petal_radius + 2.0 * s, Color("#a95f25"))
		draw_circle(petal_center, petal_radius, Color("#ffbd3d") if petal_index % 2 == 0 else Color("#ffd45c"))
		draw_circle(petal_center - direction * 2.0 * s, petal_radius * 0.35, Color("#ffe79a"))

	draw_circle(center, radius + 3.0 * s, Color("#8d4c24"))
	draw_circle(center, radius, Color("#b86b2e"))
	draw_circle(center, radius * 0.82, Color("#ffd35e"))
	draw_circle(center + Vector2(-radius * 0.28, -radius * 0.12), radius * 0.105, Color("#70401f"))
	draw_circle(center + Vector2(radius * 0.28, -radius * 0.12), radius * 0.105, Color("#70401f"))
	draw_circle(center + Vector2(-radius * 0.31, -radius * 0.17), radius * 0.035, Color("#fff0b4"))
	draw_circle(center + Vector2(radius * 0.25, -radius * 0.17), radius * 0.035, Color("#fff0b4"))
	draw_arc(center + Vector2(0.0, radius * 0.02), radius * 0.38, 0.22, PI - 0.22, 18, Color("#75421f"), maxf(2.0 * s, radius * 0.075))
	draw_circle(center + Vector2(-radius * 0.48, radius * 0.20), radius * 0.10, Color(1.0, 0.48, 0.36, 0.55))
	draw_circle(center + Vector2(radius * 0.48, radius * 0.20), radius * 0.10, Color(1.0, 0.48, 0.36, 0.55))


func _draw_sun_tower(center: Vector2, s: float) -> void:
	# The Tier 3 placeholder is deliberately taller and more architectural than a sunflower.
	draw_rect(Rect2(-24.0 * s, -28.0 * s, 48.0 * s, 68.0 * s), Color("#285b38"), true)
	draw_rect(Rect2(-19.0 * s, -31.0 * s, 38.0 * s, 64.0 * s), Color("#6c9d44"), true)
	draw_rect(Rect2(-29.0 * s, -35.0 * s, 58.0 * s, 9.0 * s), Color("#426f39"), true)
	for ray_index in range(12):
		var angle := TAU * float(ray_index) / 12.0
		var direction := Vector2(cos(angle), sin(angle))
		draw_line(center + direction * 30.0 * s, center + direction * 44.0 * s, Color("#e69b32"), 5.0 * s)
	draw_circle(center, 31.0 * s, Color("#9a5525"))
	draw_circle(center, 26.0 * s, Color("#ffd34f"))
	draw_circle(center + Vector2(-8.0 * s, -7.0 * s), 3.2 * s, Color("#70401f"))
	draw_circle(center + Vector2(8.0 * s, -7.0 * s), 3.2 * s, Color("#70401f"))
	draw_arc(center + Vector2(0.0, 1.0 * s), 11.0 * s, 0.2, PI - 0.2, 12, Color("#70401f"), 2.2 * s)
