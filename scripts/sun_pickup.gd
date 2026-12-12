extends Node2D
## Clickable sun pickup with a short float-in and lifetime.

@export var amount: int = 25

var _age: float = 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age < 0.5:
		position.y -= 18.0 * delta
	if _age >= 12.0:
		queue_free()


func contains_point(point: Vector2) -> bool:
	return global_position.distance_to(point) <= 25.0


func _draw() -> void:
	for ray_index in range(8):
		var angle := TAU * float(ray_index) / 8.0
		var direction := Vector2(cos(angle), sin(angle))
		draw_line(direction * 13.0, direction * 20.0, Color("#ffbd3c"), 4.0)
	draw_circle(Vector2.ZERO, 14.0, Color("#ffd84c"))
	draw_circle(Vector2(-4.0, -4.0), 4.0, Color("#fff4ad"))
