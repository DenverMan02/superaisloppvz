extends Node2D
## Lightweight pea projectile. Hits the first zombie found in its lane.

signal solar_sun_requested(origin: Vector2, amount: int)
signal impact_explosion_requested(origin: Vector2, lane_index: int)

@export_range(0, 19, 1) var lane_index: int = 0
@export var speed: float = 560.0
@export var damage: float = 20.0
@export var is_solar_pea: bool = false
@export var max_travel_distance: float = -1.0
@export var is_explosive: bool = false
@export var is_exploder_damage: bool = false
@export var splash_cell_width: float = 88.0
@export var knockback_distance: float = 0.0

var _age: float = 0.0
var _start_x: float = 0.0


func _ready() -> void:
	_start_x = global_position.x


func _process(delta: float) -> void:
	_age += delta
	position.x += speed * delta
	var reached_range_limit := false
	if max_travel_distance > 0.0:
		var range_end_x := _start_x + max_travel_distance
		if global_position.x >= range_end_x:
			global_position.x = range_end_x
			reached_range_limit = true
	queue_redraw()

	for enemy_node in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(enemy_node):
			continue
		var enemy := enemy_node as Node2D
		if enemy == null:
			continue
		if enemy.has_method("is_airborne_thrown_imp") and bool(enemy.call("is_airborne_thrown_imp")):
			continue
		if int(enemy.get("lane_index")) != lane_index:
			continue
		if max_travel_distance > 0.0 and enemy.global_position.x - _start_x > max_travel_distance:
			continue
		var enemy_half_width := 28.0 * absf(enemy.scale.x)
		var projectile_radius := 8.0 * absf(scale.x)
		if absf(enemy.global_position.x - global_position.x) <= enemy_half_width + projectile_radius:
			if is_explosive:
				_detonate_splash(global_position)
			else:
				enemy.call("take_damage", damage)
				if is_solar_pea:
					# A Solar Pea only creates its sun when its special shot hits.
					solar_sun_requested.emit(global_position, 25)
			queue_free()
			return

	if reached_range_limit:
		queue_free()
		return

	if global_position.x > get_viewport_rect().size.x + 80.0:
		queue_free()


func _detonate_splash(impact_position: Vector2) -> void:
	impact_explosion_requested.emit(impact_position, lane_index)
	var zombies := get_tree().get_nodes_in_group("zombies")
	for zombie_node in zombies:
		if not is_instance_valid(zombie_node) or zombie_node.is_queued_for_deletion():
			continue
		var zombie := zombie_node as Node2D
		if zombie == null or int(zombie.get("lane_index")) != lane_index:
			continue
		if zombie.has_method("is_airborne_thrown_imp") and bool(zombie.call("is_airborne_thrown_imp")):
			continue
		if absf(zombie.global_position.x - impact_position.x) > splash_cell_width * 0.5:
			continue
		zombie.call("take_damage", damage, is_exploder_damage)
		if knockback_distance > 0.0 and zombie.has_method("apply_knockback"):
			zombie.call("apply_knockback", knockback_distance)


func _draw() -> void:
	if is_explosive:
		# A chunky golden projectile distinguishes the delayed Bambazooka shot.
		draw_line(Vector2(-20.0, 2.0), Vector2(-7.0, 2.0), Color(0.91, 0.65, 0.20, 0.45), 4.0)
		draw_circle(Vector2.ZERO, 10.5, Color("#9f692c"))
		draw_circle(Vector2.ZERO, 8.0, Color("#e3a43c"))
		draw_circle(Vector2(-2.5, -2.5), 2.6, Color("#fff0a5"))
	elif is_solar_pea:
		# A small rotating starburst and warm trail distinguish the powered shot.
		draw_line(Vector2(-19.0, 1.0), Vector2(-8.0, 1.0), Color(1.0, 0.70, 0.18, 0.38), 3.0)
		draw_set_transform(Vector2.ZERO, _age * 2.6, Vector2.ONE)
		var glow_radius := 11.5 + sin(_age * 8.0) * 0.8
		draw_circle(Vector2.ZERO, glow_radius, Color(1.0, 0.78, 0.20, 0.25))
		draw_circle(Vector2.ZERO, 8.0, Color("#ee9a35"))
		draw_circle(Vector2(-2.0, -2.0), 2.5, Color("#fff2a0"))
		draw_line(Vector2(-11.0, 0.0), Vector2(-7.0, 0.0), Color("#ffe65d"), 1.6)
		draw_line(Vector2(7.0, 0.0), Vector2(11.0, 0.0), Color("#ffe65d"), 1.6)
		draw_line(Vector2(0.0, -11.0), Vector2(0.0, -7.0), Color("#ffe65d"), 1.6)
		draw_line(Vector2(0.0, 7.0), Vector2(0.0, 11.0), Color("#ffe65d"), 1.6)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		# A faint streak and moving highlight make the round pea read as a shot.
		draw_line(Vector2(-14.0, 2.0), Vector2(-6.0, 2.0), Color(0.40, 0.78, 0.28, 0.35), 3.0)
		draw_circle(Vector2.ZERO, 8.0, Color("#71cb43"))
		var glint := Vector2(cos(_age * 5.0), sin(_age * 5.0)) * 2.0
		draw_circle(glint + Vector2(-1.0, -1.0), 2.5, Color("#c3f58b"))
