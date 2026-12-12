@tool
extends Node2D
## Topmost copy of the procedural foreground tree. The battlefield keeps its
## background pass; this layer draws the same tree over units and shadows.

var _fit_scale: float = 1.0


func configure(fit_scale: float) -> void:
	_fit_scale = maxf(fit_scale, 0.01)
	queue_redraw()


func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	_draw_tree(Vector2(55.0 * _fit_scale, viewport_size.y + 25.0 * _fit_scale), _fit_scale)


func _draw_tree(base: Vector2, size_multiplier: float) -> void:
	var s := size_multiplier
	var trunk_top := base + Vector2(-82.0 * s, -830.0 * s)
	var trunk_points := PackedVector2Array([
		base + Vector2(-31.0 * s, 8.0 * s),
		base + Vector2(37.0 * s, 8.0 * s),
		trunk_top + Vector2(27.0 * s, 18.0 * s),
		trunk_top + Vector2(-19.0 * s, -8.0 * s)
	])
	draw_colored_polygon(trunk_points, Color("#69472f"))
	draw_line(base + Vector2(-14.0 * s, 0.0), trunk_top + Vector2(6.0 * s, 0.0), Color("#9b7047"), 9.0 * s)
	draw_line(base + Vector2(18.0 * s, -25.0 * s), trunk_top + Vector2(15.0 * s, 15.0 * s), Color("#493728"), 7.0 * s)

	draw_line(trunk_top + Vector2(-3.0 * s, 80.0 * s), trunk_top + Vector2(-235.0 * s, -74.0 * s), Color("#69472f"), 28.0 * s)
	draw_line(trunk_top + Vector2(4.0 * s, 72.0 * s), trunk_top + Vector2(210.0 * s, -48.0 * s), Color("#69472f"), 24.0 * s)
	draw_circle(trunk_top + Vector2(-124.0 * s, -88.0 * s), 178.0 * s, Color("#3d6840"))
	draw_circle(trunk_top + Vector2(17.0 * s, -135.0 * s), 190.0 * s, Color("#4b7847"))
	draw_circle(trunk_top + Vector2(176.0 * s, -49.0 * s), 154.0 * s, Color("#426d42"))
	draw_circle(trunk_top + Vector2(-67.0 * s, -203.0 * s), 122.0 * s, Color("#5a874d"))
	draw_circle(trunk_top + Vector2(105.0 * s, -193.0 * s), 132.0 * s, Color("#5b884e"))
	for leaf_cluster in range(18):
		var angle := TAU * float(leaf_cluster) / 18.0
		var cluster_center := trunk_top + Vector2(cos(angle) * 205.0 * s, sin(angle) * 170.0 * s - 95.0 * s)
		draw_circle(cluster_center, 37.0 * s, Color("#4a7947"))
		draw_circle(cluster_center + Vector2(-8.0 * s, -8.0 * s), 18.0 * s, Color("#699456"))
