@tool
extends Node2D
## Procedural battlefield grid. Lane/column counts are editable in the Inspector.

@export_range(1, 20, 1) var lane_count: int = 5:
	set(value):
		lane_count = maxi(1, value)
		queue_redraw()

@export_range(1, 30, 1) var column_count: int = 9:
	set(value):
		column_count = maxi(1, value)
		queue_redraw()

@export var cell_size: Vector2 = Vector2(88.0, 88.0):
	set(value):
		cell_size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		queue_redraw()

@export_range(0.0, 20.0, 0.5) var cell_gap: float = 3.0:
	set(value):
		cell_gap = maxf(value, 0.0)
		queue_redraw()

@export var background_color: Color = Color("#17231d")
@export var board_border_color: Color = Color("#263b2d")
@export var tile_color_a: Color = Color("#578447")
@export var tile_color_b: Color = Color("#608f4d")
@export var tile_outline_color: Color = Color("#41683a")


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, viewport_size), background_color, true)

	var raw_cell_size := Vector2(maxf(cell_size.x, 1.0), maxf(cell_size.y, 1.0))
	var raw_gap := maxf(cell_gap, 0.0)
	var raw_board_size := Vector2(
		column_count * raw_cell_size.x + maxi(column_count - 1, 0) * raw_gap,
		lane_count * raw_cell_size.y + maxi(lane_count - 1, 0) * raw_gap
	)

	# Keep larger custom boards visible by scaling the grid down to fit.
	var available_size := Vector2(
		maxf(viewport_size.x - 80.0, 1.0),
		maxf(viewport_size.y - 80.0, 1.0)
	)
	var fit_scale := minf(
		1.0,
		minf(available_size.x / raw_board_size.x, available_size.y / raw_board_size.y)
	)
	var tile_size := raw_cell_size * fit_scale
	var gap := raw_gap * fit_scale
	var board_size := Vector2(
		column_count * tile_size.x + maxi(column_count - 1, 0) * gap,
		lane_count * tile_size.y + maxi(lane_count - 1, 0) * gap
	)
	var board_origin := (viewport_size - board_size) * 0.5

	draw_rect(
		Rect2(board_origin - Vector2(10.0, 10.0) * fit_scale,
			board_size + Vector2(20.0, 20.0) * fit_scale),
		board_border_color,
		true
	)

	for lane in range(lane_count):
		for column in range(column_count):
			var cell_position := board_origin + Vector2(
				column * (tile_size.x + gap),
				lane * (tile_size.y + gap)
			)
			var cell_rect := Rect2(cell_position, tile_size)
			var tile_color := tile_color_a if (lane + column) % 2 == 0 else tile_color_b
			draw_rect(cell_rect, tile_color, true)
			draw_rect(cell_rect, tile_outline_color, false, maxf(fit_scale, 0.5))
