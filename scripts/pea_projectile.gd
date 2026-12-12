extends Node2D
## Lightweight pea projectile. Hits the first zombie found in its lane.

signal solar_sun_requested(origin: Vector2, amount: int)

@export_range(0, 19, 1) var lane_index: int = 0
@export var speed: float = 560.0
@export var damage: float = 20.0
@export var is_solar_pea: bool = false


func _process(delta: float) -> void:
	position.x += speed * delta

	for enemy_node in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy_node):
			continue
		var enemy := enemy_node as Node2D
		if enemy == null:
			continue
		if int(enemy.get("lane_index")) != lane_index:
			continue
		var enemy_half_width := 28.0 * absf(enemy.scale.x)
		var projectile_radius := 8.0 * absf(scale.x)
		if absf(enemy.global_position.x - global_position.x) <= enemy_half_width + projectile_radius:
			enemy.call("take_damage", damage)
			if is_solar_pea:
				# A Solar Pea only creates its sun when its special shot hits.
				solar_sun_requested.emit(global_position, 25)
			queue_free()
			return

	if global_position.x > get_viewport_rect().size.x + 80.0:
		queue_free()


func _draw() -> void:
	if is_solar_pea:
		draw_circle(Vector2.ZERO, 11.5, Color(1.0, 0.78, 0.20, 0.25))
		draw_circle(Vector2.ZERO, 8.0, Color("#ee9a35"))
		draw_circle(Vector2(-2.0, -2.0), 2.5, Color("#fff2a0"))
		draw_line(Vector2(-11.0, 0.0), Vector2(-7.0, 0.0), Color("#ffe65d"), 1.6)
		draw_line(Vector2(7.0, 0.0), Vector2(11.0, 0.0), Color("#ffe65d"), 1.6)
		draw_line(Vector2(0.0, -11.0), Vector2(0.0, -7.0), Color("#ffe65d"), 1.6)
		draw_line(Vector2(0.0, 7.0), Vector2(0.0, 11.0), Color("#ffe65d"), 1.6)
	else:
		draw_circle(Vector2.ZERO, 8.0, Color("#71cb43"))
		draw_circle(Vector2(-2.5, -2.5), 2.5, Color("#c3f58b"))
