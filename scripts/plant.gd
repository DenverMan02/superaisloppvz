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
	var width := cell_size.x
	var height := cell_size.y
	var green := Color("#4d9b3e")
	var dark_green := Color("#286b32")
	var leaf_green := Color("#70b94a")

	# Stem and leaves are shared by the plant family.
	draw_line(Vector2(0.0, height * 0.12), Vector2(0.0, height * 0.37), dark_green, maxf(width * 0.075, 3.0))
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-2.0, height * 0.22),
			Vector2(-width * 0.34, height * 0.08),
			Vector2(-width * 0.20, height * 0.34)
		]),
		leaf_green
	)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(2.0, height * 0.25),
			Vector2(width * 0.32, height * 0.10),
			Vector2(width * 0.20, height * 0.36)
		]),
		green
	)

	match plant_type:
		0:
			_draw_pea_head(Vector2(-width * 0.04, -height * 0.12), width * 0.23, green)
		1:
			_draw_pea_head(Vector2(-width * 0.13, -height * 0.13), width * 0.19, green)
			_draw_pea_head(Vector2(width * 0.13, -height * 0.20), width * 0.19, leaf_green)
		2:
			_draw_pea_head(Vector2(-width * 0.06, -height * 0.12), width * 0.22, green)
			for nozzle in range(4):
				var offset_y := -height * 0.27 + float(nozzle) * height * 0.10
				draw_line(Vector2(width * 0.08, offset_y), Vector2(width * 0.29, offset_y), dark_green, 4.0)
				draw_circle(Vector2(width * 0.30, offset_y), 3.0, Color("#a8db68"))
		3:
			_draw_sunflower_face(Vector2(0.0, -height * 0.13), width * 0.19)
		4:
			_draw_sunflower_face(Vector2(-width * 0.16, -height * 0.13), width * 0.15)
			_draw_sunflower_face(Vector2(width * 0.16, -height * 0.17), width * 0.15)
		5:
			# Sun Tower is a taller, higher-output prototype. Its exact identity
			# and production balance remain open for the design pass.
			draw_rect(Rect2(-width * 0.18, -height * 0.28, width * 0.36, height * 0.55), Color("#527d3d"), true)
			draw_rect(Rect2(-width * 0.22, -height * 0.32, width * 0.44, height * 0.12), Color("#385d35"), true)
			draw_circle(Vector2(0.0, -height * 0.31), width * 0.17, Color("#ffd34f"))
			draw_circle(Vector2(0.0, -height * 0.31), width * 0.105, Color("#fff3a6"))


func _draw_pea_head(center: Vector2, radius: float, color: Color) -> void:
	draw_circle(center, radius, color)
	draw_circle(center + Vector2(radius * 0.66, radius * 0.02), radius * 0.58, color.darkened(0.16))
	draw_circle(center + Vector2(-radius * 0.30, -radius * 0.28), radius * 0.12, Color("#c5f29a"))


func _draw_sunflower_face(center: Vector2, radius: float) -> void:
	for petal_index in range(12):
		var angle := TAU * float(petal_index) / 12.0
		var petal_center := center + Vector2(cos(angle), sin(angle)) * radius * 1.20
		draw_circle(petal_center, radius * 0.43, Color("#ffbd37"))
	draw_circle(center, radius, Color("#a95d25"))
	draw_circle(center, radius * 0.79, Color("#ffd65a"))
	draw_circle(center + Vector2(-radius * 0.29, -radius * 0.10), radius * 0.10, Color("#4b341d"))
	draw_circle(center + Vector2(radius * 0.29, -radius * 0.10), radius * 0.10, Color("#4b341d"))
	draw_arc(
		center + Vector2(0.0, radius * 0.04),
		radius * 0.42,
		0.15,
		PI - 0.15,
		16,
		Color("#70421f"),
		maxf(radius * 0.09, 1.5)
	)
