extends Node2D
## Clickable sun pickup with a short float-in and lifetime.

@export var amount: int = 25

var _age: float = 0.0
var _spawn_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	_spawn_position = position


func _process(delta: float) -> void:
	_age += delta
	var rise_time := minf(_age, 0.5)
	var idle_time := maxf(_age - 0.5, 0.0)
	position.y = _spawn_position.y - rise_time * 18.0 + sin(idle_time * 2.4) * 2.2

	if _age >= 11.0:
		modulate = Color(1.0, 1.0, 1.0, clampf(12.0 - _age, 0.0, 1.0))
	queue_redraw()
	if _age >= 12.0:
		queue_free()


func contains_point(point: Vector2) -> bool:
	var hit_radius := 25.0 * maxf(absf(scale.x), absf(scale.y))
	return global_position.distance_to(point) <= hit_radius


func _draw() -> void:
	# The rays rotate slowly while the sun itself gently pulses and bobs.
	for ray_index in range(8):
		var angle := TAU * float(ray_index) / 8.0 + _age * 0.55
		var direction := Vector2(cos(angle), sin(angle))
		draw_line(direction * 13.0, direction * 20.0, Color("#ffbd3c"), 4.0)
	var pulse := sin(_age * 4.0) * 0.9
	draw_circle(Vector2.ZERO, 14.0 + pulse, Color("#ffd84c"))
	draw_circle(Vector2(-4.0, -4.0), 4.0, Color("#fff4ad"))
