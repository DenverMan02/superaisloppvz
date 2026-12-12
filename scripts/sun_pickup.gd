extends Node2D
## Clickable sun pickup with a short float-in and lifetime.

signal auto_collected(amount: int)

@export var amount: int = 25

var _age: float = 0.0
var _is_falling: bool = false
var _fall_start_position: Vector2 = Vector2.ZERO
var _fall_target_position: Vector2 = Vector2.ZERO
var _fall_elapsed: float = 0.0
var _fall_duration: float = 0.62
var _attract_after_fall: bool = false
var _is_being_attracted: bool = false
var _attraction_target: Vector2 = Vector2.ZERO


func _ready() -> void:
	pass


func begin_fall(start_position: Vector2, landing_position: Vector2) -> void:
	global_position = start_position
	_fall_start_position = start_position
	# Drop straight down: the tile controls the landing row, while the
	# pickup keeps the X coordinate where it was produced or entered the lawn.
	_fall_target_position = Vector2(start_position.x, landing_position.y)
	_fall_elapsed = 0.0
	_fall_duration = clampf(start_position.distance_to(_fall_target_position) / 360.0, 0.35, 1.8)
	_is_falling = true


func _process(delta: float) -> void:
	_age += delta

	if _is_being_attracted:
		global_position = global_position.move_toward(_attraction_target, 900.0 * delta)
		if global_position.distance_to(_attraction_target) <= 12.0:
			auto_collected.emit(amount)
			queue_free()
			return
	elif _is_falling:
		_fall_elapsed += delta
		var progress := clampf(_fall_elapsed / maxf(_fall_duration, 0.01), 0.0, 1.0)
		# Accelerating movement reads as a drop rather than a slow float.
		var fall_progress := progress * progress
		global_position = _fall_start_position.lerp(_fall_target_position, fall_progress)
		if progress >= 1.0:
			_is_falling = false
			if _attract_after_fall:
				_is_being_attracted = true
				_attract_after_fall = false

	if _age >= 14.0:
		modulate = Color(1.0, 1.0, 1.0, clampf(15.0 - _age, 0.0, 1.0))
	queue_redraw()
	if _age >= 15.0:
		queue_free()


func contains_point(point: Vector2) -> bool:
	if _is_being_attracted or _attract_after_fall:
		return false
	var hit_radius := 25.0 * maxf(absf(scale.x), absf(scale.y))
	return global_position.distance_to(point) <= hit_radius


func get_collection_position() -> Vector2:
	# While falling, Sun Tower checks the tile this pickup will land on, not
	# its temporary position high above the lawn.
	return _fall_target_position if _is_falling else global_position


func is_claimed_by_sun_tower() -> bool:
	return _is_being_attracted or _attract_after_fall


func attract_to(target: Vector2) -> void:
	if _is_being_attracted or _attract_after_fall:
		return
	_attraction_target = target
	if _is_falling:
		# Finish landing on the original tile before Sun Tower pulls this in.
		_attract_after_fall = true
	else:
		_is_being_attracted = true
	modulate = Color.WHITE


func _draw() -> void:
	# Procedural interpretation of References/Misc/Sun.webp: eight sharp,
	# luminous rays around a glossy circular core.
	draw_set_transform(Vector2.ZERO, _age * 0.34, Vector2.ONE)
	_draw_sunburst(25.0, 13.5, Color("#fff02b"))
	_draw_sunburst(20.0, 10.5, Color(1.0, 0.98, 0.56, 0.78))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Only the inner disk pulses in size; the rotating burst remains distinct.
	var pulse := 1.0 + sin(_age * 3.8) * 0.055
	var core_radius := 11.5 * pulse
	draw_circle(Vector2.ZERO, core_radius + 2.0, Color("#f2c800"))
	draw_circle(Vector2.ZERO, core_radius, Color("#ffe318"))
	draw_circle(Vector2(-0.8, -1.0), core_radius * 0.79, Color("#ffed43"))

	# A glossy highlight shifts gently around the center as the rays rotate.
	# The white specular shine stays fixed while only the outer rays rotate.
	var highlight_offset := Vector2(-2.8, -3.2)
	draw_circle(highlight_offset, core_radius * 0.34, Color("#fff9bc"))
	draw_circle(highlight_offset + Vector2(1.0, 1.0), core_radius * 0.19, Color("#ffffff"))


func _draw_sunburst(outer_radius: float, inner_radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for point_index in range(16):
		var angle := -PI * 0.5 + float(point_index) * TAU / 16.0
		var radius := outer_radius if point_index % 2 == 0 else inner_radius
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(points, color)
