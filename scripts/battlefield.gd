@tool
extends Node2D
## Procedural garden battlefield and the first plant-fusion gameplay prototype.
## Lane and column counts remain editable in the Inspector.

const PlantScript = preload("res://scripts/plant.gd")
const ZombieScript = preload("res://scripts/zombie.gd")
const ProjectileScript = preload("res://scripts/pea_projectile.gd")
const SunPickupScript = preload("res://scripts/sun_pickup.gd")

const SEED_PLANT_TYPES = [0, 3] # Peashooter, Sunflower
const CARD_WIDTH: float = 190.0
const CARD_HEIGHT: float = 74.0
const CARD_SPACING: float = 12.0
const CARD_START_X: float = 18.0
const CARD_START_Y: float = 16.0

@export_range(1, 20, 1) var lane_count: int = 5:
	set(value):
		lane_count = maxi(1, value)
		queue_redraw()

@export_range(1, 30, 1) var column_count: int = 9:
	set(value):
		column_count = maxi(1, value)
		queue_redraw()

# Larger default tiles let the lawn and its units use more of a 1080p viewport.
@export var cell_size: Vector2 = Vector2(168.0, 150.0):
	set(value):
		cell_size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		queue_redraw()

@export_range(0.0, 20.0, 0.5) var cell_gap: float = 3.0:
	set(value):
		cell_gap = maxf(value, 0.0)
		queue_redraw()

@export var background_color: Color = Color("#507e4d")
@export var board_border_color: Color = Color("#263b2d")
@export var tile_color_a: Color = Color("#62964d")
@export var tile_color_b: Color = Color("#6da454")
@export var tile_outline_color: Color = Color("#4c7b3e")

var sun_amount: int = 150
var _selected_plant: int = 0
var _plants: Array[Node2D] = []
var _sun_pickups: Array[Node2D] = []
var _zombie_spawn_clock: float = 30.0
var _message: String = "Place base plants, then drag matching plants together to fuse them."
var _message_clock: float = 6.0
var _game_over: bool = false
var _zombie_count: int = 0

var _dragged_plant: Node2D
var _drag_original_position: Vector2 = Vector2.ZERO
var _drag_original_z_index: int = 0


func _ready() -> void:
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	if Engine.is_editor_hint():
		queue_redraw()
		return
	randomize()
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	if not _game_over:
		_zombie_spawn_clock -= delta
		if _zombie_spawn_clock <= 0.0:
			_spawn_zombie()
			_zombie_spawn_clock = 24.0
		_update_combat_targets()

	_cleanup_invalid_nodes()
	_message_clock = maxf(_message_clock - delta, 0.0)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_selected_plant = 0
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_2:
			_selected_plant = 3
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			_selected_plant = -1
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_R and _game_over:
			get_viewport().set_input_as_handled()
			get_tree().reload_current_scene()
			return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse_position := get_local_mouse_position()
		if event.pressed:
			if _collect_sun_at(mouse_position):
				get_viewport().set_input_as_handled()
				return

			for card_index in range(SEED_PLANT_TYPES.size()):
				if _card_rect(card_index).has_point(mouse_position):
					_selected_plant = int(SEED_PLANT_TYPES[card_index])
					queue_redraw()
					get_viewport().set_input_as_handled()
					return

			var clicked_plant := _plant_at_point(mouse_position)
			if clicked_plant != null:
				_begin_plant_drag(clicked_plant)
				get_viewport().set_input_as_handled()
				return

			if not _game_over:
				var cell := _cell_at_point(mouse_position)
				if cell.x >= 0:
					_place_plant(cell)
					get_viewport().set_input_as_handled()
		else:
			if _dragged_plant != null:
				_finish_plant_drag(mouse_position)
				get_viewport().set_input_as_handled()
				return

	if event is InputEventMouseMotion and _dragged_plant != null:
		_dragged_plant.position = get_local_mouse_position()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	_draw_background(viewport_size)
	_draw_seed_bank()
	_draw_board()

	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(
			font,
			Vector2(CARD_START_X, 112.0),
			"1 Peashooter   2 Sunflower   |   Drag matching plants together to fuse   |   Click suns to collect",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			16,
			Color("#f3f3df")
		)
		draw_string(
			font,
			Vector2(viewport_size.x - 205.0, 45.0),
			"SUN: %d" % sun_amount,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			27,
			Color("#ffdc55")
		)
		draw_string(
			font,
			Vector2(viewport_size.x - 205.0, 80.0),
			"ZOMBIES: %d" % _zombie_count,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			17,
			Color("#f3f3df")
		)
		if _message_clock > 0.0:
			draw_string(
				font,
				Vector2(CARD_START_X, viewport_size.y - 18.0),
				_message,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				17,
				Color("#fff1c6")
			)

	if _game_over:
		draw_rect(Rect2(Vector2.ZERO, viewport_size), Color(0.0, 0.0, 0.0, 0.62), true)
		if font != null:
			draw_string(
				font,
				viewport_size * 0.5 + Vector2(-190.0, -8.0),
				"A zombie reached the house!",
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				32,
				Color("#fff0d0")
			)
			draw_string(
				font,
				viewport_size * 0.5 + Vector2(-115.0, 34.0),
				"Press R to restart",
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				19,
				Color("#fff0d0")
			)


func _draw_background(viewport_size: Vector2) -> void:
	var layout := _board_layout()
	var lawn_origin: Vector2 = layout["origin"]
	var lawn_size: Vector2 = layout["board_size"]
	var fit_scale: float = layout["scale"]
	var lawn_bottom := lawn_origin.y + lawn_size.y

	# Rebuild the backdrop around the supplied front-lawn render: pale sky,
	# distant wooden fence and hedge, concrete paths, house, tree and roadside.
	draw_rect(Rect2(Vector2.ZERO, viewport_size), Color("#718253"), true)

	var horizon_y := maxf(lawn_origin.y - 25.0 * fit_scale, 90.0)
	for band in range(20):
		var t := float(band) / 20.0
		var band_color := Color("#9bcbd0").lerp(Color("#e1ddb5"), t)
		draw_rect(
			Rect2(0.0, horizon_y * t, viewport_size.x, horizon_y / 20.0 + 1.0),
			band_color,
			true
		)

	# Dark timber fence behind the hedge line.
	var fence_y := maxf(horizon_y - 2.0 * fit_scale, 74.0)
	draw_rect(
		Rect2(0.0, fence_y, viewport_size.x, 30.0 * fit_scale),
		Color("#574638"),
		true
	)
	for post_index in range(ceili(viewport_size.x / (27.0 * fit_scale))):
		var post_x := float(post_index) * 27.0 * fit_scale
		draw_rect(
			Rect2(post_x, fence_y - 5.0 * fit_scale, 17.0 * fit_scale, 38.0 * fit_scale),
			Color("#76563e"),
			true
		)
		draw_line(
			Vector2(post_x + 2.0 * fit_scale, fence_y),
			Vector2(post_x + 2.0 * fit_scale, fence_y + 28.0 * fit_scale),
			Color("#9a7650"),
			1.4 * fit_scale
		)

	# Uneven hedge silhouette and rounded shrubs soften the fence.
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(0.0, fence_y + 30.0 * fit_scale),
			Vector2(0.0, fence_y + 10.0 * fit_scale),
			Vector2(viewport_size.x * 0.16, fence_y + 1.0 * fit_scale),
			Vector2(viewport_size.x * 0.33, fence_y + 13.0 * fit_scale),
			Vector2(viewport_size.x * 0.54, fence_y - 1.0 * fit_scale),
			Vector2(viewport_size.x * 0.76, fence_y + 12.0 * fit_scale),
			Vector2(viewport_size.x, fence_y + 2.0 * fit_scale),
			Vector2(viewport_size.x, fence_y + 38.0 * fit_scale)
		]),
		Color("#3f7044")
	)
	for shrub_index in range(22):
		var shrub_x := float(shrub_index) * viewport_size.x / 21.0
		var shrub_y := fence_y + 10.0 * fit_scale + sin(float(shrub_index) * 1.7) * 4.0 * fit_scale
		draw_circle(Vector2(shrub_x, shrub_y), 18.0 * fit_scale, Color("#4d8049"))
		draw_circle(Vector2(shrub_x - 5.0 * fit_scale, shrub_y - 4.0 * fit_scale), 9.0 * fit_scale, Color("#609653"))

	_draw_cloud(Vector2(viewport_size.x * 0.28, horizon_y * 0.34), 0.75 * fit_scale)
	_draw_cloud(Vector2(viewport_size.x * 0.70, horizon_y * 0.27), 0.95 * fit_scale)

	# Concrete paving wraps around the play lawn. The top apron is intentionally
	# narrow because the board uses most of the available viewport height.
	var top_paving_top := fence_y + 39.0 * fit_scale
	var top_paving_bottom := lawn_origin.y - 7.0 * fit_scale
	if top_paving_bottom > top_paving_top:
		draw_rect(
			Rect2(0.0, top_paving_top, viewport_size.x, top_paving_bottom - top_paving_top),
			Color("#b9b7a7"),
			true
		)
		for seam_index in range(1, 18):
			var seam_x := float(seam_index) * viewport_size.x / 18.0
			draw_line(
				Vector2(seam_x, top_paving_top),
				Vector2(seam_x + (8.0 if seam_index % 2 == 0 else -8.0) * fit_scale, top_paving_bottom),
				Color("#96988d"),
				1.2 * fit_scale
			)

	# Side path on the house side of the lawn, plus the broader patio below it.
	draw_rect(
		Rect2(0.0, lawn_origin.y - 7.0 * fit_scale, maxf(lawn_origin.x - 7.0 * fit_scale, 1.0), lawn_size.y + 14.0 * fit_scale),
		Color("#b9b7a7"),
		true
	)
	for seam_y in range(1, 7):
		var seam_position := lawn_origin.y + float(seam_y) * lawn_size.y / 7.0
		draw_line(
			Vector2(0.0, seam_position),
			Vector2(lawn_origin.x - 7.0 * fit_scale, seam_position + 2.0 * fit_scale),
			Color("#96988d"),
			1.2 * fit_scale
		)
	draw_rect(
		Rect2(0.0, lawn_bottom + 7.0 * fit_scale, viewport_size.x, maxf(viewport_size.y - lawn_bottom, 1.0)),
		Color("#b9b7a7"),
		true
	)
	for paving_row in range(1, 4):
		var seam_y := lawn_bottom + 7.0 * fit_scale + float(paving_row) * maxf(viewport_size.y - lawn_bottom - 7.0 * fit_scale, 1.0) / 4.0
		draw_line(
			Vector2(0.0, seam_y),
			Vector2(viewport_size.x, seam_y),
			Color("#96988d"),
			1.4 * fit_scale
		)
	for paving_col in range(1, 17):
		var seam_x := float(paving_col) * viewport_size.x / 17.0
		var offset := 20.0 * fit_scale if paving_col % 2 == 0 else -20.0 * fit_scale
		draw_line(
			Vector2(seam_x, lawn_bottom + 7.0 * fit_scale),
			Vector2(seam_x + offset, viewport_size.y),
			Color("#96988d"),
			1.0 * fit_scale
		)

	# A narrow stone-and-groundcover border runs along the foot of the lawn.
	draw_rect(
		Rect2(lawn_origin.x, lawn_bottom + 1.0 * fit_scale, lawn_size.x, 7.0 * fit_scale),
		Color("#625f45"),
		true
	)
	for stone_index in range(column_count * 2):
		var stone_x := lawn_origin.x + float(stone_index) * lawn_size.x / float(column_count * 2)
		_draw_ellipse(Vector2(stone_x + 4.0 * fit_scale, lawn_bottom + 4.0 * fit_scale), Vector2(7.0, 2.4) * fit_scale, Color("#948b6b"))

	# House and old tree sit along the left edge like the supplied render.
	var house_center := Vector2(lawn_origin.x * 0.50, lawn_origin.y + lawn_size.y * 0.54)
	_draw_house(house_center, fit_scale)
	_draw_tree(Vector2(18.0 * fit_scale, minf(viewport_size.y - 12.0 * fit_scale, lawn_bottom + 72.0 * fit_scale)), 0.88 * fit_scale)

	var road_left := lawn_origin.x + lawn_size.x + 12.0 * fit_scale
	_draw_road(road_left, viewport_size, fit_scale)


func _draw_house(center: Vector2, size_multiplier: float) -> void:
	var s := size_multiplier
	var wall := Rect2(center.x - 72.0 * s, center.y - 65.0 * s, 144.0 * s, 130.0 * s)

	# A short stone path connects the house porch to the lawn edge.
	var path := PackedVector2Array([
		Vector2(wall.end.x - 10.0 * s, center.y + 31.0 * s),
		Vector2(wall.end.x + 18.0 * s, center.y + 23.0 * s),
		Vector2(wall.end.x + 65.0 * s, center.y + 81.0 * s),
		Vector2(wall.end.x + 28.0 * s, center.y + 91.0 * s)
	])
	draw_colored_polygon(path, Color("#b5a77a"))
	draw_line(path[0], path[1], Color("#d7c997"), 3.0 * s)
	draw_line(path[2], path[3], Color("#897d5d"), 3.0 * s)

	# Foundation and front wall.
	draw_rect(wall.grow(5.0 * s), Color("#594d3f"), true)
	draw_rect(wall, Color("#e3d2a6"), true)
	draw_rect(Rect2(wall.position.x, wall.position.y + 87.0 * s, wall.size.x, 43.0 * s), Color("#c6ad80"), true)
	draw_rect(Rect2(wall.position.x + 9.0 * s, wall.position.y + 9.0 * s, wall.size.x - 18.0 * s, 5.0 * s), Color("#f3e6c5"), true)

	# Gabled roof with a dark outline and warm shingles.
	var roof := PackedVector2Array([
		Vector2(center.x - 87.0 * s, wall.position.y + 5.0 * s),
		Vector2(center.x, center.y - 139.0 * s),
		Vector2(center.x + 87.0 * s, wall.position.y + 5.0 * s),
		Vector2(center.x + 70.0 * s, wall.position.y + 12.0 * s),
		Vector2(center.x - 70.0 * s, wall.position.y + 12.0 * s)
	])
	draw_colored_polygon(roof, Color("#8e493b"))
	for roof_edge in range(roof.size()):
		draw_line(roof[roof_edge], roof[(roof_edge + 1) % roof.size()], Color("#56372f"), 5.0 * s)
	draw_line(Vector2(center.x - 63.0 * s, wall.position.y - 17.0 * s), Vector2(center.x + 63.0 * s, wall.position.y - 17.0 * s), Color("#b9654b"), 3.0 * s)

	# Chimney, windows and trim.
	draw_rect(Rect2(center.x + 38.0 * s, center.y - 133.0 * s, 20.0 * s, 43.0 * s), Color("#9e5a49"), true)
	for window_x in [center.x - 51.0 * s, center.x + 25.0 * s]:
		var window_rect := Rect2(window_x, center.y - 43.0 * s, 29.0 * s, 32.0 * s)
		draw_rect(window_rect.grow(4.0 * s), Color("#6c503b"), true)
		draw_rect(window_rect, Color("#94c8d0"), true)
		draw_line(Vector2(window_rect.position.x + window_rect.size.x * 0.5, window_rect.position.y), Vector2(window_rect.position.x + window_rect.size.x * 0.5, window_rect.end.y), Color("#f4e9c8"), 3.0 * s)
		draw_line(Vector2(window_rect.position.x, window_rect.position.y + window_rect.size.y * 0.5), Vector2(window_rect.end.x, window_rect.position.y + window_rect.size.y * 0.5), Color("#f4e9c8"), 3.0 * s)

	# Front door and small porch.
	var door := Rect2(center.x + 17.0 * s, center.y + 8.0 * s, 31.0 * s, 57.0 * s)
	draw_rect(door.grow(3.0 * s), Color("#59402f"), true)
	draw_rect(door, Color("#8b5c3f"), true)
	draw_circle(Vector2(door.end.x - 7.0 * s, door.position.y + 31.0 * s), 2.5 * s, Color("#f2d36d"))
	draw_rect(Rect2(center.x + 8.0 * s, wall.end.y - 6.0 * s, 49.0 * s, 8.0 * s), Color("#7b6043"), true)

	# Flower beds make the house and lawn feel like one shared garden.
	for flower_x in [center.x - 52.0 * s, center.x - 34.0 * s, center.x + 58.0 * s]:
		draw_line(Vector2(flower_x, wall.end.y - 2.0 * s), Vector2(flower_x, wall.end.y + 12.0 * s), Color("#3e6d37"), 2.0 * s)
		draw_circle(Vector2(flower_x, wall.end.y - 1.0 * s), 5.0 * s, Color("#f0c55e"))
		draw_circle(Vector2(flower_x - 4.0 * s, wall.end.y + 1.0 * s), 3.0 * s, Color("#e78e83"))
		draw_circle(Vector2(flower_x + 4.0 * s, wall.end.y + 1.0 * s), 3.0 * s, Color("#e78e83"))


func _draw_road(road_left: float, viewport_size: Vector2, size_multiplier: float) -> void:
	var s := size_multiplier
	var road_width := maxf(viewport_size.x - road_left, 1.0)

	# Verge, raised curb and broad grey sidewalk separate the lawn from asphalt.
	draw_rect(Rect2(road_left, 0.0, 8.0 * s, viewport_size.y), Color("#6e9250"), true)
	draw_rect(Rect2(road_left + 8.0 * s, 0.0, 9.0 * s, viewport_size.y), Color("#e0d4b6"), true)
	draw_rect(Rect2(road_left + 17.0 * s, 0.0, 8.0 * s, viewport_size.y), Color("#8f9289"), true)
	var asphalt_left := road_left + 25.0 * s
	var asphalt_width := maxf(road_width - 25.0 * s, 1.0)
	draw_rect(Rect2(asphalt_left, 0.0, asphalt_width, viewport_size.y), Color("#454e4e"), true)
	draw_line(Vector2(asphalt_left, 0.0), Vector2(asphalt_left, viewport_size.y), Color("#313a3a"), 2.0 * s)

	# Faded lane marking and a storm drain at the upper end of the street.
	var center_x := asphalt_left + asphalt_width * 0.62
	for dash_index in range(12):
		var dash_y := float(dash_index) * viewport_size.y / 11.0
		draw_line(
			Vector2(center_x, dash_y),
			Vector2(center_x, dash_y + 20.0 * s),
			Color("#d1c58c"),
			2.0 * s
		)
	_draw_ellipse(Vector2(asphalt_left + asphalt_width * 0.75, 76.0 * s), Vector2(22.0, 8.0) * s, Color("#303838"))
	_draw_ellipse(Vector2(asphalt_left + asphalt_width * 0.75, 76.0 * s), Vector2(17.0, 5.0) * s, Color("#737b77"))
	for drain_line in range(5):
		var line_y := 72.0 * s + float(drain_line) * 2.0 * s
		draw_line(Vector2(asphalt_left + asphalt_width * 0.75 - 13.0 * s, line_y), Vector2(asphalt_left + asphalt_width * 0.75 + 13.0 * s, line_y), Color("#3e4744"), 0.8 * s)

	# Compact blue car seen from above, parked along the road.
	var car_center := Vector2(asphalt_left + asphalt_width * 0.50, viewport_size.y * 0.57)
	draw_rect(Rect2(car_center + Vector2(-28.0, -55.0) * s, Vector2(56.0, 110.0) * s), Color("#242d34"), true)
	draw_rect(Rect2(car_center + Vector2(-23.0, -61.0) * s, Vector2(46.0, 122.0) * s), Color("#283d60"), true)
	var car_body := PackedVector2Array([
		car_center + Vector2(-21.0, -58.0) * s,
		car_center + Vector2(17.0, -58.0) * s,
		car_center + Vector2(24.0, -43.0) * s,
		car_center + Vector2(25.0, 43.0) * s,
		car_center + Vector2(16.0, 58.0) * s,
		car_center + Vector2(-19.0, 58.0) * s,
		car_center + Vector2(-25.0, 42.0) * s,
		car_center + Vector2(-24.0, -42.0) * s
	])
	draw_colored_polygon(car_body, Color("#3f5f8e"))
	draw_line(car_center + Vector2(-21.0, -44.0) * s, car_center + Vector2(21.0, -44.0) * s, Color("#8fa4b6"), 2.0 * s)
	draw_rect(Rect2(car_center + Vector2(-17.0, -35.0) * s, Vector2(34.0, 31.0) * s), Color("#83a9b5"), true)
	draw_rect(Rect2(car_center + Vector2(-17.0, 7.0) * s, Vector2(34.0, 29.0) * s), Color("#526f87"), true)
	draw_line(car_center + Vector2(-15.0, -1.0) * s, car_center + Vector2(15.0, -1.0) * s, Color("#263744"), 2.0 * s)
	for wheel_y in [-37.0, 28.0]:
		draw_rect(Rect2(car_center + Vector2(-30.0, wheel_y) * s, Vector2(7.0, 20.0) * s), Color("#1a2022"), true)
		draw_rect(Rect2(car_center + Vector2(23.0, wheel_y) * s, Vector2(7.0, 20.0) * s), Color("#1a2022"), true)
	draw_rect(Rect2(car_center + Vector2(-12.0, -58.0) * s, Vector2(24.0, 4.0) * s), Color("#d6d5c5"), true)
	draw_rect(Rect2(car_center + Vector2(-12.0, 54.0) * s, Vector2(24.0, 4.0) * s), Color("#d7bd84"), true)


func _draw_ellipse(center: Vector2, radii: Vector2, fill: Color) -> void:
	var points := PackedVector2Array()
	for point_index in range(24):
		var angle := TAU * float(point_index) / 24.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, fill)


func _draw_cloud(center: Vector2, size_multiplier: float) -> void:
	var cloud_color := Color(0.94, 0.97, 0.91, 0.64)
	draw_circle(center + Vector2(-26.0, 5.0) * size_multiplier, 21.0 * size_multiplier, cloud_color)
	draw_circle(center + Vector2(0.0, -5.0) * size_multiplier, 28.0 * size_multiplier, cloud_color)
	draw_circle(center + Vector2(29.0, 6.0) * size_multiplier, 20.0 * size_multiplier, cloud_color)
	draw_rect(
		Rect2(center + Vector2(-27.0, 0.0) * size_multiplier, Vector2(56.0, 20.0) * size_multiplier),
		cloud_color,
		true
	)


func _draw_tree(base: Vector2, size_multiplier: float) -> void:
	var trunk_width := 20.0 * size_multiplier
	var trunk_height := 78.0 * size_multiplier
	draw_rect(
		Rect2(base.x - trunk_width * 0.5, base.y - trunk_height, trunk_width, trunk_height),
		Color("#76573c"),
		true
	)
	draw_circle(base + Vector2(0.0, -trunk_height), 45.0 * size_multiplier, Color("#477b49"))
	draw_circle(base + Vector2(-27.0, -trunk_height + 16.0 * size_multiplier), 31.0 * size_multiplier, Color("#5c914f"))
	draw_circle(base + Vector2(26.0, -trunk_height + 20.0 * size_multiplier), 32.0 * size_multiplier, Color("#568849"))


func _draw_seed_bank() -> void:
	var font := ThemeDB.fallback_font
	for card_index in range(SEED_PLANT_TYPES.size()):
		var plant_type: int = int(SEED_PLANT_TYPES[card_index])
		var rect := _card_rect(card_index)
		var is_selected := plant_type == _selected_plant
		var fill := Color("#29392d") if not is_selected else Color("#435c35")
		var outline := Color("#60745b") if not is_selected else Color("#ffe078")
		draw_rect(rect, fill, true)
		draw_rect(rect, outline, false, 3.0 if is_selected else 1.5)

		var icon_color := _plant_icon_color(plant_type)
		draw_circle(rect.position + Vector2(27.0, 27.0), 15.0, icon_color)
		draw_circle(rect.position + Vector2(22.0, 22.0), 4.0, Color("#e2f0b2"))

		if font != null:
			var plant_name: String = PlantScript.name_for_type(plant_type)
			var cost: int = PlantScript.sun_cost_for_type(plant_type)
			draw_string(
				font,
				rect.position + Vector2(54.0, 29.0),
				plant_name,
				HORIZONTAL_ALIGNMENT_LEFT,
				CARD_WIDTH - 62.0,
				17,
				Color("#f4f1df")
			)
			draw_string(
				font,
				rect.position + Vector2(54.0, 55.0),
				"%d sun  [%d]" % [cost, card_index + 1],
				HORIZONTAL_ALIGNMENT_LEFT,
				CARD_WIDTH - 62.0,
				15,
				Color("#ffdc55")
			)


func _draw_board() -> void:
	var layout := _board_layout()
	var origin: Vector2 = layout["origin"]
	var tile_size: Vector2 = layout["cell_size"]
	var gap: float = layout["gap"]
	var board_size: Vector2 = layout["board_size"]
	var fit_scale: float = layout["scale"]

	# Shadow and layered border make the enlarged board stand out from the backdrop.
	draw_rect(
		Rect2(origin - Vector2(17.0, 17.0) * fit_scale + Vector2(7.0, 10.0) * fit_scale,
			board_size + Vector2(34.0, 34.0) * fit_scale),
		Color("#263b2d"),
		true
	)
	draw_rect(
		Rect2(origin - Vector2(11.0, 11.0) * fit_scale,
			board_size + Vector2(22.0, 22.0) * fit_scale),
		Color("#94764c"),
		true
	)
	draw_rect(
		Rect2(origin - Vector2(6.0, 6.0) * fit_scale,
			board_size + Vector2(12.0, 12.0) * fit_scale),
		board_border_color,
		true
	)

	for lane in range(lane_count):
		for column in range(column_count):
			var cell_position := origin + Vector2(
				float(column) * (tile_size.x + gap),
				float(lane) * (tile_size.y + gap)
			)
			var cell_rect := Rect2(cell_position, tile_size)
			var tile_color := tile_color_a if (lane + column) % 2 == 0 else tile_color_b
			draw_rect(cell_rect, tile_color, true)
			draw_rect(cell_rect, tile_outline_color, false, maxf(fit_scale, 0.75))

			# Fine grass strokes add texture without making the grid noisy.
			var blade_color := Color(0.30, 0.50, 0.25, 0.27)
			for tuft in range(3):
				var tuft_x := cell_position.x + tile_size.x * (0.18 + float(tuft) * 0.29)
				var tuft_y := cell_position.y + tile_size.y * 0.88
				draw_line(
					Vector2(tuft_x, tuft_y),
					Vector2(tuft_x - 3.0 * fit_scale, tuft_y - 8.0 * fit_scale),
					blade_color,
					1.5 * fit_scale
				)

	# Plant shadows belong to the battlefield, not to the moving plant nodes.
	# CanvasItem children are drawn after this parent, so every plant stays in
	# front of every shadow, including when several plants overlap while dragging.
	for plant in _plants:
		if not is_instance_valid(plant):
			continue
		var plant_lane := int(plant.get("lane_index"))
		var plant_column := int(plant.get("column_index"))
		if plant_lane < 0 or plant_lane >= lane_count or plant_column < 0 or plant_column >= column_count:
			continue
		var shadow_center := _cell_center(Vector2i(plant_column, plant_lane), layout)
		var plant_scale := minf(tile_size.x / 168.0, tile_size.y / 150.0)
		var plant_base_y := shadow_center.y + tile_size.y * 0.055 + 42.5 * plant_scale
		shadow_center.y = plant_base_y + tile_size.y * 0.015
		_draw_ellipse(
			shadow_center,
			Vector2(tile_size.x * 0.20, tile_size.y * 0.055),
			Color(0.05, 0.09, 0.04, 0.38)
		)


func _board_layout() -> Dictionary:
	var viewport_size := get_viewport_rect().size
	var raw_cell_size := Vector2(maxf(cell_size.x, 1.0), maxf(cell_size.y, 1.0))
	var raw_gap := maxf(cell_gap, 0.0)
	var raw_board_size := Vector2(
		column_count * raw_cell_size.x + maxi(column_count - 1, 0) * raw_gap,
		lane_count * raw_cell_size.y + maxi(lane_count - 1, 0) * raw_gap
	)

	# Reserve a proper side yard for the house on the left and road on the right.
	var side_margin := minf(190.0, viewport_size.x * 0.12)
	var available_size := Vector2(
		maxf(viewport_size.x - side_margin * 2.0, 1.0),
		maxf(viewport_size.y - 190.0, 1.0)
	)
	var fit_scale := minf(1.0, minf(available_size.x / raw_board_size.x, available_size.y / raw_board_size.y))
	var fitted_cell_size := raw_cell_size * fit_scale
	var fitted_gap := raw_gap * fit_scale
	var board_size := Vector2(
		column_count * fitted_cell_size.x + maxi(column_count - 1, 0) * fitted_gap,
		lane_count * fitted_cell_size.y + maxi(lane_count - 1, 0) * fitted_gap
	)
	var top_margin := 142.0
	var free_height := maxf(viewport_size.y - top_margin - 24.0, 1.0)
	var board_origin := Vector2(
		(viewport_size.x - board_size.x) * 0.5,
		top_margin + (free_height - board_size.y) * 0.5
	)

	return {
		"origin": board_origin,
		"cell_size": fitted_cell_size,
		"gap": fitted_gap,
		"board_size": board_size,
		"scale": fit_scale
	}


func _cell_center(cell: Vector2i, layout: Dictionary) -> Vector2:
	var origin: Vector2 = layout["origin"]
	var tile_size: Vector2 = layout["cell_size"]
	var gap: float = layout["gap"]
	return origin + Vector2(
		float(cell.x) * (tile_size.x + gap) + tile_size.x * 0.5,
		float(cell.y) * (tile_size.y + gap) + tile_size.y * 0.5
	)


func _cell_at_point(point: Vector2) -> Vector2i:
	var layout := _board_layout()
	var origin: Vector2 = layout["origin"]
	var tile_size: Vector2 = layout["cell_size"]
	var gap: float = layout["gap"]
	var pitch := tile_size + Vector2.ONE * gap
	var relative := point - origin
	if relative.x < 0.0 or relative.y < 0.0:
		return Vector2i(-1, -1)

	var column := floori(relative.x / pitch.x)
	var lane := floori(relative.y / pitch.y)
	if column < 0 or column >= column_count or lane < 0 or lane >= lane_count:
		return Vector2i(-1, -1)

	var within_cell := Vector2(
		relative.x - float(column) * pitch.x,
		relative.y - float(lane) * pitch.y
	)
	if within_cell.x > tile_size.x or within_cell.y > tile_size.y:
		return Vector2i(-1, -1)
	return Vector2i(column, lane)


func _card_rect(index: int) -> Rect2:
	return Rect2(
		CARD_START_X + float(index) * (CARD_WIDTH + CARD_SPACING),
		CARD_START_Y,
		CARD_WIDTH,
		CARD_HEIGHT
	)


func _plant_icon_color(plant_type: int) -> Color:
	match plant_type:
		0:
			return Color("#63b44e")
		3:
			return Color("#f3bf43")
	return Color.WHITE


func _place_plant(cell: Vector2i) -> void:
	if _selected_plant < 0:
		_set_message("Choose Peashooter or Sunflower first.")
		return

	for existing_plant in _plants:
		if not is_instance_valid(existing_plant):
			continue
		if int(existing_plant.get("lane_index")) == cell.y and int(existing_plant.get("column_index")) == cell.x:
			_set_message("Drag a matching plant onto this one to fuse.")
			return

	var cost: int = PlantScript.sun_cost_for_type(_selected_plant)
	if sun_amount < cost:
		_set_message("Not enough sun for %s." % PlantScript.name_for_type(_selected_plant))
		return

	var layout := _board_layout()
	var tile_size: Vector2 = layout["cell_size"]
	var plant := PlantScript.new() as Node2D
	plant.set("plant_type", _selected_plant)
	plant.set("lane_index", cell.y)
	plant.set("column_index", cell.x)
	plant.set("cell_size", tile_size)
	plant.position = _cell_center(cell, layout) + Vector2(0.0, tile_size.y * 0.055)
	plant.connect("projectile_requested", Callable(self, "_spawn_projectile"))
	plant.connect("sun_produced", Callable(self, "_spawn_sun"))
	add_child(plant)
	_plants.append(plant)
	sun_amount -= cost
	_set_message("%s planted." % PlantScript.name_for_type(_selected_plant))


func _plant_at_point(point: Vector2, excluded_plant: Node2D = null) -> Node2D:
	for plant in _plants:
		if not is_instance_valid(plant) or plant == excluded_plant:
			continue
		var plant_cell_size: Vector2 = plant.get("cell_size")
		if absf(point.x - plant.position.x) <= plant_cell_size.x * 0.43 		and absf(point.y - plant.position.y) <= plant_cell_size.y * 0.43:
			return plant
	return null


func _begin_plant_drag(plant: Node2D) -> void:
	_dragged_plant = plant
	_drag_original_position = plant.position
	_drag_original_z_index = plant.z_index
	plant.z_index = 20
	_set_message("Drop this plant onto an identical one to fuse it.")


func _finish_plant_drag(drop_position: Vector2) -> void:
	var source := _dragged_plant
	if not is_instance_valid(source):
		_dragged_plant = null
		return

	var target := _plant_at_point(drop_position, source)
	var source_type := int(source.get("plant_type"))
	source.position = _drag_original_position
	source.z_index = _drag_original_z_index
	_dragged_plant = null

	if target == null:
		return

	var target_type := int(target.get("plant_type"))
	if source_type != target_type 	or PlantScript.tier_for_type(source_type) != PlantScript.tier_for_type(target_type):
		_set_message("Fusion requires two identical plants from the same tier.")
		return

	var result_type: int = PlantScript.fusion_result_for_type(source_type)
	if result_type < 0:
		_set_message("%s is already at the highest fusion tier." % PlantScript.name_for_type(source_type))
		return

	target.call("set_plant_type", result_type)
	_plants.erase(source)
	source.queue_free()
	_set_message("Fused into %s!" % PlantScript.name_for_type(result_type))


func _spawn_zombie() -> void:
	var layout := _board_layout()
	var origin: Vector2 = layout["origin"]
	var tile_size: Vector2 = layout["cell_size"]
	var gap: float = layout["gap"]
	var board_size: Vector2 = layout["board_size"]
	var lane := randi_range(0, lane_count - 1)
	var center_y := origin.y + float(lane) * (tile_size.y + gap) + tile_size.y * 0.5

	var zombie := ZombieScript.new() as Node2D
	zombie.set("lane_index", lane)
	zombie.position = Vector2(origin.x + board_size.x + tile_size.x * 0.55, center_y)
	zombie.set("exit_x", origin.x - tile_size.x * 0.55)
	zombie.set("speed", 24.0 * (tile_size.x / 88.0))
	zombie.scale = Vector2(tile_size.x / 88.0, tile_size.y / 88.0)
	zombie.connect("reached_house", Callable(self, "_on_zombie_reached_house"))
	add_child(zombie)
	_zombie_count += 1
	_set_message("A basic zombie has entered lane %d." % (lane + 1))


func _spawn_projectile(origin: Vector2, lane_index: int, damage: float, projectile_speed: float) -> void:
	if _game_over:
		return
	var pea := ProjectileScript.new() as Node2D
	var layout := _board_layout()
	var tile_size: Vector2 = layout["cell_size"]
	pea.set("lane_index", lane_index)
	pea.set("damage", damage)
	pea.set("speed", projectile_speed * (tile_size.x / 88.0))
	pea.scale = Vector2(tile_size.x / 88.0, tile_size.y / 88.0)
	pea.global_position = origin
	add_child(pea)


func _spawn_sun(origin: Vector2, amount: int) -> void:
	var pickup := SunPickupScript.new() as Node2D
	var tile_size: Vector2 = _board_layout()["cell_size"]
	pickup.set("amount", amount)
	pickup.scale = Vector2(tile_size.x / 88.0, tile_size.y / 88.0)
	pickup.global_position = origin
	add_child(pickup)
	_sun_pickups.append(pickup)


func _collect_sun_at(point: Vector2) -> bool:
	for pickup in _sun_pickups:
		if not is_instance_valid(pickup):
			continue
		if bool(pickup.call("contains_point", point)):
			var collected_amount := int(pickup.get("amount"))
			sun_amount += collected_amount
			pickup.queue_free()
			_set_message("+%d sun" % collected_amount)
			return true
	return false


func _update_combat_targets() -> void:
	var layout := _board_layout()
	var tile_size: Vector2 = layout["cell_size"]
	var zombies := get_tree().get_nodes_in_group("zombies")

	for plant in _plants:
		if not is_instance_valid(plant):
			continue
		var has_target := false
		for zombie_node in zombies:
			if not is_instance_valid(zombie_node):
				continue
			var zombie := zombie_node as Node2D
			if zombie == null:
				continue
			if int(zombie.get("lane_index")) == int(plant.get("lane_index")) and zombie.global_position.x > plant.global_position.x:
				has_target = true
				break
		plant.call("set_target_available", has_target)

	for zombie_node in zombies:
		if not is_instance_valid(zombie_node):
			continue
		var zombie := zombie_node as Node2D
		if zombie == null:
			continue
		var target_plant: Node2D = null
		for plant in _plants:
			if not is_instance_valid(plant):
				continue
			if int(plant.get("lane_index")) != int(zombie.get("lane_index")):
				continue
			if absf(zombie.global_position.x - plant.global_position.x) <= tile_size.x * 0.42:
				target_plant = plant
				break
		zombie.call("set_target_plant", target_plant)


func _cleanup_invalid_nodes() -> void:
	for index in range(_plants.size() - 1, -1, -1):
		if not is_instance_valid(_plants[index]):
			_plants.remove_at(index)
	for index in range(_sun_pickups.size() - 1, -1, -1):
		if not is_instance_valid(_sun_pickups[index]):
			_sun_pickups.remove_at(index)


func _on_zombie_reached_house() -> void:
	if _game_over:
		return
	_game_over = true
	_set_message("The lawn has been overrun.")


func _set_message(value: String) -> void:
	_message = value
	_message_clock = 3.0
	queue_redraw()


func _on_viewport_size_changed() -> void:
	queue_redraw()
