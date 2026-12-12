extends Node2D
## Lightweight pea projectile. Hits the first zombie found in its lane.

@export_range(0, 19, 1) var lane_index: int = 0
@export var speed: float = 560.0
@export var damage: float = 20.0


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
			queue_free()
			return

	if global_position.x > get_viewport_rect().size.x + 80.0:
		queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 8.0, Color("#71cb43"))
	draw_circle(Vector2(-2.5, -2.5), 2.5, Color("#c3f58b"))
