extends Node2D
## Brief expanding impact effect used by plant and projectile explosions.

@export var radius: float = 64.0
@export var lifetime: float = 0.42

var _age: float = 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var progress := clampf(_age / maxf(lifetime, 0.01), 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - progress, 2.0)
	var fade := 1.0 - progress
	var current_radius := maxf(radius, 1.0) * eased
	var flash_radius := maxf(radius, 1.0) * (0.18 + progress * 0.22)

	draw_circle(Vector2.ZERO, flash_radius, Color(1.0, 0.82, 0.34, 0.22 * fade))
	draw_arc(Vector2.ZERO, current_radius, 0.0, TAU, 48, Color(1.0, 0.88, 0.43, 0.92 * fade), maxf(radius * 0.075, 2.0), true)
	draw_arc(Vector2.ZERO, current_radius * 0.72, 0.0, TAU, 40, Color(0.96, 0.40, 0.18, 0.72 * fade), maxf(radius * 0.035, 1.5), true)

	for shard_index in range(10):
		var angle := TAU * float(shard_index) / 10.0
		var direction := Vector2(cos(angle), sin(angle))
		var inner := direction * current_radius * 0.72
		var outer := direction * (current_radius + maxf(radius * 0.10, 4.0))
		draw_line(inner, outer, Color(1.0, 0.74, 0.30, 0.78 * fade), maxf(radius * 0.025, 1.4))
