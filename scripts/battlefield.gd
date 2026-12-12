@tool
extends Node2D
## Procedural garden battlefield and the first plant-fusion gameplay prototype.
## Lane and column counts remain editable in the Inspector.

const PlantScript = preload("res://scripts/plant.gd")
const ZombieScript = preload("res://scripts/zombie.gd")
const ExplosionEffectScript = preload("res://scripts/explosion_effect.gd")
const ProjectileScript = preload("res://scripts/pea_projectile.gd")
const SunPickupScript = preload("res://scripts/sun_pickup.gd")
const ForegroundTreeScript = preload("res://scripts/foreground_tree.gd")
const BattlefieldHudScript = preload("res://scripts/battlefield_hud.gd")

const SEED_PLANT_TYPES = [0, 3, 7, 13] # Peashooter, Sunflower, Wall-nut, Potato Mine
const CARD_WIDTH: float = 190.0
const CARD_HEIGHT: float = 74.0
const CARD_SPACING: float = 12.0
const CARD_START_X: float = 18.0
const CARD_START_Y: float = 16.0

@export_range(1, 20, 1) var lane_count: int = 5:
	set(value):
		lane_count = maxi(1, value)
		queue_redraw()
		_update_foreground_tree()

@export_range(1, 30, 1) var column_count: int = 9:
	set(value):
		column_count = maxi(1, value)
		queue_redraw()
		_update_foreground_tree()

# Larger default tiles let the lawn and its units use more of a 1080p viewport.
@export var cell_size: Vector2 = Vector2(168.0, 150.0):
	set(value):
		cell_size = Vector2(maxf(value.x, 1.0), maxf(value.y, 1.0))
		queue_redraw()
		_update_foreground_tree()

@export_range(0.0, 20.0, 0.5) var cell_gap: float = 3.0:
	set(value):
		cell_gap = maxf(value, 0.0)
		queue_redraw()
		_update_foreground_tree()

@export var background_color: Color = Color("#507e4d")
@export var board_border_color: Color = Color("#263b2d")
@export var tile_color_a: Color = Color("#62964d")
@export var tile_color_b: Color = Color("#6da454")
@export var tile_outline_color: Color = Color("#4c7b3e")
@export var is_night_level: bool = false

var sun_amount: int = 150
var _selected_plant: int = 0
var _plants: Array[Node2D] = []
var _sun_pickups: Array[Node2D] = []
var _zombie_spawn_clock: float = 30.0
var _sky_sun_spawn_clock: float = 10.0
var _elapsed_time: float = 0.0
var _is_fast_forward: bool = false
var _is_paused: bool = false
var _shovel_active: bool = false
var _debug_mode: bool = false
var _debug_infinite_sun: bool = false
var _debug_no_cooldowns: bool = false
var _seed_recharge_remaining: Dictionary = {}
var _message: String = "Place base plants, then drag compatible plants together to fuse them."
var _message_clock: float = 6.0
var _game_over: bool = false
var _zombie_count: int = 0

var _dragged_plant: Node2D
var _drag_visual_plant: Node2D
var _foreground_tree: Node2D
var _foreground_hud: Node2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	_is_paused = false
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	_create_render_overlays()
	if Engine.is_editor_hint():
		queue_redraw()
		return
	randomize()
	_is_fast_forward = false
	Engine.time_scale = 1.0
	queue_redraw()


func _create_render_overlays() -> void:
	if not is_instance_valid(_foreground_tree):
		_foreground_tree = ForegroundTreeScript.new() as Node2D
		_foreground_tree.name = "ForegroundTree"
		_foreground_tree.z_index = 1000
		_foreground_tree.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_foreground_tree)

	if not is_instance_valid(_foreground_hud):
		_foreground_hud = BattlefieldHudScript.new() as Node2D
		_foreground_hud.name = "BattlefieldHUD"
		_foreground_hud.z_index = 2000
		_foreground_hud.process_mode = Node.PROCESS_MODE_ALWAYS
		_foreground_hud.call("configure", self)
		add_child(_foreground_hud)

	_update_foreground_tree()


func _update_foreground_tree() -> void:
	if not is_instance_valid(_foreground_tree):
		return
	var layout := _board_layout()
	_foreground_tree.call("configure", float(layout["scale"]))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	if _is_paused:
		queue_redraw()
		return
	if not _game_over:
		_elapsed_time += delta
		_zombie_spawn_clock -= delta
		if _zombie_spawn_clock <= 0.0:
			_spawn_zombie()
			_zombie_spawn_clock = _zombie_spawn_interval()

		if not is_night_level:
			_sky_sun_spawn_clock -= delta
			if _sky_sun_spawn_clock <= 0.0:
				_spawn_sky_sun()
				_sky_sun_spawn_clock = 10.0

		_update_combat_targets()

	_process_seed_recharges(delta)
	_cleanup_invalid_nodes()
	_message_clock = maxf(_message_clock - delta, 0.0)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if _is_paused:
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_1:
			_select_seed_plant(0)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_2:
			_select_seed_plant(3)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_3:
			_select_seed_plant(7)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_4:
			_select_seed_plant(13)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F2:
			_toggle_debug_mode()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			_selected_plant = -1
			_shovel_active = false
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
			if pause_button_rect().has_point(mouse_position):
				_toggle_pause()
				get_viewport().set_input_as_handled()
				return
			if _is_paused:
				get_viewport().set_input_as_handled()
				return
			if speed_button_rect().has_point(mouse_position):
				_toggle_game_speed()
				get_viewport().set_input_as_handled()
				return
			if shovel_button_rect().has_point(mouse_position):
				_toggle_shovel()
				get_viewport().set_input_as_handled()
				return
			if debug_toggle_rect().has_point(mouse_position):
				_toggle_debug_mode()
				get_viewport().set_input_as_handled()
				return
			if _debug_mode and not _game_over:
				for zombie_type in range(8):
					if debug_spawn_button_rect(zombie_type).has_point(mouse_position):
						_spawn_zombie(zombie_type)
						get_viewport().set_input_as_handled()
						return
				if debug_infinite_sun_rect().has_point(mouse_position):
					_toggle_debug_infinite_sun()
					get_viewport().set_input_as_handled()
					return
				if debug_no_cooldowns_rect().has_point(mouse_position):
					_toggle_debug_no_cooldowns()
					get_viewport().set_input_as_handled()
					return

			if _collect_sun_at(mouse_position):
				get_viewport().set_input_as_handled()
				return

			for card_index in range(SEED_PLANT_TYPES.size()):
				if _card_rect(card_index).has_point(mouse_position):
					var card_plant_type := int(SEED_PLANT_TYPES[card_index])
					_select_seed_plant(card_plant_type)
					get_viewport().set_input_as_handled()
					return

			var clicked_plant := _plant_at_point(mouse_position)
			if clicked_plant != null:
				if _shovel_active:
					_shovel_plant(clicked_plant)
				elif _selected_plant >= 0:
					_attempt_seed_fusion(clicked_plant, _selected_plant)
				else:
					_begin_plant_drag(clicked_plant)
				get_viewport().set_input_as_handled()
				return

			if not _game_over:
				var cell := _cell_at_point(mouse_position)
				if cell.x >= 0:
					if _shovel_active:
						_set_message("Click a plant to remove it.")
					else:
						_place_plant(cell)
					get_viewport().set_input_as_handled()
		else:
			if _is_paused:
				get_viewport().set_input_as_handled()
				return
			if is_instance_valid(_dragged_plant):
				_finish_plant_drag(mouse_position)
				get_viewport().set_input_as_handled()
				return

	if event is InputEventMouseMotion and _is_paused:
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion and is_instance_valid(_drag_visual_plant):
		# Move a visuals-only preview. The real plant stays in its cell so
		# targeting, firing, and zombie biting never observe a dragged position.
		_drag_visual_plant.position = get_local_mouse_position()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	_draw_background(viewport_size)
	_draw_board()


func _draw_background(viewport_size: Vector2) -> void:
	var layout := _board_layout()
	var lawn_origin: Vector2 = layout["origin"]
	var lawn_size: Vector2 = layout["board_size"]
	var fit_scale: float = layout["scale"]
	var lawn_bottom := lawn_origin.y + lawn_size.y
	var lawn_right := lawn_origin.x + lawn_size.x

	# Soft blue-green sky, with distant tree tops visible over the rear fence.
	draw_rect(Rect2(Vector2.ZERO, viewport_size), Color("#8fc9c7"), true)
	var sky_height := viewport_size.y * 0.14
	for band in range(18):
		var amount := float(band) / 18.0
		var sky_color := Color("#a5d9d2").lerp(Color("#d9dfb5"), amount)
		draw_rect(
			Rect2(0.0, sky_height * amount, viewport_size.x, sky_height / 18.0 + 1.0),
			sky_color,
			true
		)
	for tree_index in range(13):
		var tree_x := float(tree_index) * viewport_size.x / 12.0
		var tree_y := sky_height + sin(float(tree_index) * 1.8) * 9.0 * fit_scale
		draw_circle(Vector2(tree_x, tree_y), 47.0 * fit_scale, Color("#668d65"))
		draw_circle(Vector2(tree_x - 17.0 * fit_scale, tree_y - 15.0 * fit_scale), 30.0 * fit_scale, Color("#7ca276"))

	# Tall, uneven picket fence with a continuous hedge behind it.
	var fence_y := viewport_size.y * 0.105
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(0.0, fence_y + 32.0 * fit_scale),
			Vector2(0.0, fence_y - 3.0 * fit_scale),
			Vector2(viewport_size.x * 0.15, fence_y - 10.0 * fit_scale),
			Vector2(viewport_size.x * 0.31, fence_y + 3.0 * fit_scale),
			Vector2(viewport_size.x * 0.48, fence_y - 13.0 * fit_scale),
			Vector2(viewport_size.x * 0.69, fence_y - 2.0 * fit_scale),
			Vector2(viewport_size.x * 0.86, fence_y - 12.0 * fit_scale),
			Vector2(viewport_size.x, fence_y - 1.0 * fit_scale),
			Vector2(viewport_size.x, fence_y + 47.0 * fit_scale)
		]),
		Color("#426b43")
	)
	for hedge_index in range(35):
		var hedge_x := float(hedge_index) * viewport_size.x / 34.0
		var hedge_y := fence_y + 3.0 * fit_scale + sin(float(hedge_index) * 1.31) * 5.0 * fit_scale
		draw_circle(Vector2(hedge_x, hedge_y), 19.0 * fit_scale, Color("#4d7948"))
		draw_circle(Vector2(hedge_x - 5.0 * fit_scale, hedge_y - 5.0 * fit_scale), 10.0 * fit_scale, Color("#659457"))

	# Dark irregular fence boards, rails and a few sun-faded board edges.
	draw_rect(
		Rect2(0.0, fence_y + 15.0 * fit_scale, viewport_size.x, 8.0 * fit_scale),
		Color("#49382e"),
		true
	)
	draw_rect(
		Rect2(0.0, fence_y + 37.0 * fit_scale, viewport_size.x, 7.0 * fit_scale),
		Color("#49382e"),
		true
	)
	for board_index in range(ceili(viewport_size.x / (25.0 * fit_scale))):
		var board_x := float(board_index) * 25.0 * fit_scale
		var board_height := (35.0 + float((board_index * 7) % 11)) * fit_scale
		var board := PackedVector2Array([
			Vector2(board_x, fence_y + 2.0 * fit_scale),
			Vector2(board_x + 8.0 * fit_scale, fence_y - 7.0 * fit_scale),
			Vector2(board_x + 17.0 * fit_scale, fence_y + 1.0 * fit_scale),
			Vector2(board_x + 19.0 * fit_scale, fence_y + board_height),
			Vector2(board_x - 1.0 * fit_scale, fence_y + board_height)
		])
		draw_colored_polygon(board, Color("#574235") if board_index % 3 == 0 else Color("#674c39"))
		draw_line(
			Vector2(board_x + 3.0 * fit_scale, fence_y + 7.0 * fit_scale),
			Vector2(board_x + 3.0 * fit_scale, fence_y + board_height - 4.0 * fit_scale),
			Color("#8b694d"),
			1.2 * fit_scale
		)

	_draw_cloud(Vector2(viewport_size.x * 0.69, sky_height * 0.45), 0.72 * fit_scale)

	# Broad concrete path above and on both sides of the lawn.
	var paving_color := Color("#b9b9a9")
	var paving_shadow := Color("#989b90")
	var top_paving_top := fence_y + 48.0 * fit_scale
	var top_paving_height := maxf(lawn_origin.y - top_paving_top, 1.0)
	draw_rect(Rect2(0.0, top_paving_top, viewport_size.x, top_paving_height), paving_color, true)
	for seam_x_index in range(1, 16):
		var seam_x := float(seam_x_index) * viewport_size.x / 16.0
		draw_line(
			Vector2(seam_x, top_paving_top),
			Vector2(seam_x + sin(float(seam_x_index)) * 4.0 * fit_scale, lawn_origin.y),
			paving_shadow,
			1.4 * fit_scale
		)
	for seam_y_index in range(1, 3):
		var seam_y := top_paving_top + float(seam_y_index) * top_paving_height / 3.0
		draw_line(Vector2(0.0, seam_y), Vector2(viewport_size.x, seam_y), Color("#a5a69b"), 1.2 * fit_scale)

	# Side pavements are wider on the street side, with individual concrete slabs.
	var left_path_width := maxf(lawn_origin.x - 6.0 * fit_scale, 1.0)
	draw_rect(
		Rect2(0.0, lawn_origin.y - 5.0 * fit_scale, left_path_width, lawn_size.y + 10.0 * fit_scale),
		paving_color,
		true
	)
	for slab_y_index in range(1, 8):
		var slab_y := lawn_origin.y + float(slab_y_index) * lawn_size.y / 8.0
		draw_line(Vector2(0.0, slab_y), Vector2(left_path_width, slab_y + 2.0 * fit_scale), paving_shadow, 1.2 * fit_scale)
	var right_path_left := lawn_right + 5.0 * fit_scale
	var road_left := lawn_right + 96.0 * fit_scale
	draw_rect(
		Rect2(right_path_left, lawn_origin.y - 5.0 * fit_scale, maxf(road_left - right_path_left, 1.0), lawn_size.y + 10.0 * fit_scale),
		paving_color,
		true
	)
	for slab_y_index in range(1, 8):
		var slab_y := lawn_origin.y + float(slab_y_index) * lawn_size.y / 8.0
		draw_line(Vector2(right_path_left, slab_y), Vector2(road_left, slab_y + 2.0 * fit_scale), paving_shadow, 1.2 * fit_scale)
	for paving_weed in range(8):
		var weed_x := right_path_left + float((paving_weed * 17) % 89) * fit_scale
		var weed_y := lawn_origin.y + float(paving_weed + 1) * lawn_size.y / 9.0
		draw_line(Vector2(weed_x, weed_y), Vector2(weed_x - 3.0 * fit_scale, weed_y - 7.0 * fit_scale), Color("#58734c"), 1.5 * fit_scale)

	# Concrete patio below the lawn and its low rock/soil retaining edge.
	var bottom_patio_y := lawn_bottom + 23.0 * fit_scale
	draw_rect(
		Rect2(0.0, bottom_patio_y, viewport_size.x, maxf(viewport_size.y - bottom_patio_y, 1.0)),
		paving_color,
		true
	)
	for patio_row in range(1, 4):
		var patio_y := bottom_patio_y + float(patio_row) * maxf(viewport_size.y - bottom_patio_y, 1.0) / 4.0
		draw_line(Vector2(0.0, patio_y), Vector2(viewport_size.x, patio_y), paving_shadow, 1.4 * fit_scale)
	for patio_col in range(1, 17):
		var patio_x := float(patio_col) * viewport_size.x / 17.0
		var offset := 16.0 * fit_scale if patio_col % 2 == 0 else -16.0 * fit_scale
		draw_line(Vector2(patio_x, bottom_patio_y), Vector2(patio_x + offset, viewport_size.y), paving_shadow, 1.0 * fit_scale)

	draw_rect(
		Rect2(lawn_origin.x, lawn_bottom + 1.0 * fit_scale, lawn_size.x, 20.0 * fit_scale),
		Color("#4c4937"),
		true
	)
	for stone_index in range(column_count * 2 + 1):
		var stone_x := lawn_origin.x + float(stone_index) * lawn_size.x / float(column_count * 2)
		var stone_width := (8.0 + float(stone_index % 3) * 2.0) * fit_scale
		_draw_ellipse(
			Vector2(stone_x + 4.0 * fit_scale, lawn_bottom + 9.0 * fit_scale),
			Vector2(stone_width, 4.3 * fit_scale),
			Color("#77775f") if stone_index % 2 == 0 else Color("#999078")
		)
		draw_line(
			Vector2(stone_x - 2.0 * fit_scale, lawn_bottom + 15.0 * fit_scale),
			Vector2(stone_x + 5.0 * fit_scale, lawn_bottom + 15.0 * fit_scale),
			Color("#b3a783"),
			1.0 * fit_scale
		)

	# Low foreground hedge and uneven dark pickets at the bottom edge of the scene.
	var lower_hedge_y := minf(viewport_size.y + 20.0 * fit_scale, lawn_bottom + 77.0 * fit_scale)
	for shrub_index in range(18):
		var shrub_x := float(shrub_index) * viewport_size.x / 17.0
		var shrub_radius := (27.0 + float(shrub_index % 4) * 5.0) * fit_scale
		draw_circle(Vector2(shrub_x, lower_hedge_y + 19.0 * fit_scale), shrub_radius, Color("#426a3e"))
	for fence_board in range(ceili(viewport_size.x / (34.0 * fit_scale))):
		var board_x := float(fence_board) * 34.0 * fit_scale
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(board_x, viewport_size.y + 4.0 * fit_scale),
				Vector2(board_x + 11.0 * fit_scale, viewport_size.y - 18.0 * fit_scale),
				Vector2(board_x + 22.0 * fit_scale, viewport_size.y + 4.0 * fit_scale)
			]),
			Color("#3c3029")
		)

	# House facade occupies the left edge beneath the foreground tree layer.
	var house_center := Vector2(lawn_origin.x * 0.30, viewport_size.y * 0.47)
	_draw_house(house_center, fit_scale * 2.55)

	# Bicycle and coiled hose beside the house, partially on the concrete path.
	var bike_center := Vector2(lawn_origin.x * 0.76, lawn_origin.y + lawn_size.y * 0.78)
	_draw_ellipse(bike_center + Vector2(-15.0 * fit_scale, 0.0), Vector2(15.0, 15.0) * fit_scale, Color("#343c38"))
	_draw_ellipse(bike_center + Vector2(25.0 * fit_scale, -2.0 * fit_scale), Vector2(15.0, 15.0) * fit_scale, Color("#343c38"))
	draw_line(bike_center + Vector2(-15.0, 0.0) * fit_scale, bike_center + Vector2(-2.0, -17.0) * fit_scale, Color("#79583b"), 2.0 * fit_scale)
	draw_line(bike_center + Vector2(-2.0, -17.0) * fit_scale, bike_center + Vector2(25.0, -2.0) * fit_scale, Color("#79583b"), 2.0 * fit_scale)
	draw_line(bike_center + Vector2(25.0, -2.0) * fit_scale, bike_center + Vector2(2.0, -2.0) * fit_scale, Color("#79583b"), 2.0 * fit_scale)
	draw_line(bike_center + Vector2(2.0, -2.0) * fit_scale, bike_center + Vector2(-15.0, 0.0) * fit_scale, Color("#79583b"), 2.0 * fit_scale)
	draw_line(bike_center + Vector2(-2.0, -17.0) * fit_scale, bike_center + Vector2(4.0, -27.0) * fit_scale, Color("#594938"), 2.0 * fit_scale)
	for hose_loop in range(3):
		draw_arc(
			Vector2(lawn_origin.x * 0.67 + float(hose_loop) * 2.0 * fit_scale, lawn_origin.y + lawn_size.y * 0.86),
			(12.0 + float(hose_loop) * 4.0) * fit_scale,
			0.0,
			TAU,
			24,
			Color("#47784b"),
			2.0 * fit_scale
		)

	# A red hydrant and a rural-style mailbox stand on the right-hand paving.
	var hydrant_center := Vector2(lawn_right + 37.0 * fit_scale, lawn_origin.y - 16.0 * fit_scale)
	draw_rect(Rect2(hydrant_center + Vector2(-5.0, -14.0) * fit_scale, Vector2(10.0, 25.0) * fit_scale), Color("#a63e32"), true)
	draw_rect(Rect2(hydrant_center + Vector2(-9.0, -17.0) * fit_scale, Vector2(18.0, 6.0) * fit_scale), Color("#c6533b"), true)
	draw_circle(hydrant_center + Vector2(0.0, -17.0) * fit_scale, 4.0 * fit_scale, Color("#d16a4b"))
	draw_rect(Rect2(hydrant_center + Vector2(-10.0, -5.0) * fit_scale, Vector2(20.0, 5.0) * fit_scale), Color("#7e302c"), true)

	var mailbox_center := Vector2(lawn_right + 68.0 * fit_scale, lawn_origin.y - 76.0 * fit_scale)
	draw_rect(Rect2(mailbox_center + Vector2(-2.0, 0.0) * fit_scale, Vector2(4.0, 37.0) * fit_scale), Color("#76634c"), true)
	draw_rect(Rect2(mailbox_center + Vector2(-14.0, -17.0) * fit_scale, Vector2(30.0, 19.0) * fit_scale), Color("#647b82"), true)
	draw_rect(Rect2(mailbox_center + Vector2(-14.0, -17.0) * fit_scale, Vector2(30.0, 5.0) * fit_scale), Color("#82969a"), true)
	draw_line(mailbox_center + Vector2(11.0, -12.0) * fit_scale, mailbox_center + Vector2(11.0, -31.0) * fit_scale, Color("#a94a3a"), 2.0 * fit_scale)
	draw_circle(mailbox_center + Vector2(11.0, -32.0) * fit_scale, 2.5 * fit_scale, Color("#c55746"))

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
	# Rows of terracotta roof tiles make the house less like a flat triangle.
	for tile_row in range(1, 8):
		var row_amount := float(tile_row) / 8.0
		var row_y := center.y - 139.0 * s + row_amount * 79.0 * s
		var row_half_width := row_amount * 82.0 * s
		draw_line(
			Vector2(center.x - row_half_width, row_y),
			Vector2(center.x + row_half_width, row_y),
			Color("#bd7257"),
			1.5 * s
		)
		for tile_column in range(tile_row + 1):
			var tile_x := center.x - row_half_width + float(tile_column) * (row_half_width * 2.0) / float(maxi(tile_row, 1))
			var seam_y := row_y - 4.0 * s if tile_column % 2 == 0 else row_y + 2.0 * s
			draw_line(
				Vector2(tile_x, seam_y),
				Vector2(tile_x - 3.0 * s, row_y + 5.0 * s),
				Color("#704034"),
				1.0 * s
			)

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

	# The broad concrete apron meets a raised curb before the dark street.
	draw_rect(Rect2(road_left, 0.0, 10.0 * s, viewport_size.y), Color("#d3d0bb"), true)
	draw_rect(Rect2(road_left + 10.0 * s, 0.0, 7.0 * s, viewport_size.y), Color("#a4a49a"), true)
	for seam_index in range(1, 15):
		var seam_y := float(seam_index) * viewport_size.y / 15.0
		draw_line(
			Vector2(road_left, seam_y),
			Vector2(road_left + 10.0 * s, seam_y),
			Color("#999b91"),
			1.0 * s
		)
	var curb_left := road_left + 17.0 * s
	draw_rect(Rect2(curb_left, 0.0, 10.0 * s, viewport_size.y), Color("#777d79"), true)
	draw_line(Vector2(curb_left, 0.0), Vector2(curb_left, viewport_size.y), Color("#d7d1bc"), 1.5 * s)

	var asphalt_left := road_left + 27.0 * s
	var asphalt_width := maxf(road_width - 27.0 * s, 1.0)
	draw_rect(Rect2(asphalt_left, 0.0, asphalt_width, viewport_size.y), Color("#424b4b"), true)
	draw_rect(Rect2(asphalt_left, 0.0, asphalt_width, viewport_size.y), Color(0.12, 0.16, 0.16, 0.12), true)
	draw_line(Vector2(asphalt_left, 0.0), Vector2(asphalt_left, viewport_size.y), Color("#303a3a"), 2.0 * s)

	# Worn lane dashes and a manhole near the driveway end of the street.
	var center_x := asphalt_left + asphalt_width * 0.43
	for dash_index in range(11):
		var dash_y := float(dash_index) * viewport_size.y / 10.0
		draw_line(
			Vector2(center_x, dash_y),
			Vector2(center_x, dash_y + 27.0 * s),
			Color("#b8af7e"),
			2.4 * s
		)
	var manhole_center := Vector2(asphalt_left + asphalt_width * 0.20, viewport_size.y * 0.14)
	_draw_ellipse(manhole_center, Vector2(23.0, 17.0) * s, Color("#303938"))
	_draw_ellipse(manhole_center, Vector2(17.0, 12.0) * s, Color("#89918a"))
	_draw_ellipse(manhole_center, Vector2(12.0, 8.0) * s, Color("#515b57"))
	for drain_slot in range(6):
		var slot_x := manhole_center.x - 9.0 * s + float(drain_slot) * 3.5 * s
		draw_line(
			Vector2(slot_x, manhole_center.y - 5.0 * s),
			Vector2(slot_x, manhole_center.y + 5.0 * s),
			Color("#343e3a"),
			1.0 * s
		)
	# A long storm drain runs beside the curb.
	draw_rect(
		Rect2(asphalt_left + 2.0 * s, viewport_size.y * 0.60, 8.0 * s, 43.0 * s),
		Color("#303938"),
		true
	)
	for drain_line in range(7):
		var line_y := viewport_size.y * 0.60 + float(drain_line) * 6.0 * s
		draw_line(
			Vector2(asphalt_left + 3.0 * s, line_y),
			Vector2(asphalt_left + 9.0 * s, line_y),
			Color("#7d8882"),
			0.8 * s
		)

	# Large blue car, seen from above and angled slightly along the road.
	var car_scale := s * 2.0
	var car_center := Vector2(asphalt_left + asphalt_width * 0.60, viewport_size.y * 0.55)
	_draw_ellipse(car_center + Vector2(0.0, 5.0) * car_scale, Vector2(31.0, 70.0) * car_scale, Color(0.08, 0.10, 0.10, 0.35))
	var car_body := PackedVector2Array([
		car_center + Vector2(-19.0, -62.0) * car_scale,
		car_center + Vector2(15.0, -62.0) * car_scale,
		car_center + Vector2(25.0, -45.0) * car_scale,
		car_center + Vector2(28.0, 43.0) * car_scale,
		car_center + Vector2(18.0, 61.0) * car_scale,
		car_center + Vector2(-17.0, 61.0) * car_scale,
		car_center + Vector2(-28.0, 42.0) * car_scale,
		car_center + Vector2(-26.0, -44.0) * car_scale
	])
	draw_colored_polygon(car_body, Color("#294568"))
	_draw_ellipse(car_center + Vector2(0.0, -1.0) * car_scale, Vector2(20.0, 51.0) * car_scale, Color("#42618d"))
	draw_rect(
		Rect2(car_center + Vector2(-18.0, -37.0) * car_scale, Vector2(36.0, 31.0) * car_scale),
		Color("#8bb0bd"),
		true
	)
	draw_rect(
		Rect2(car_center + Vector2(-18.0, 6.0) * car_scale, Vector2(36.0, 31.0) * car_scale),
		Color("#577991"),
		true
	)
	draw_line(
		car_center + Vector2(-17.0, -2.0) * car_scale,
		car_center + Vector2(17.0, -2.0) * car_scale,
		Color("#263744"),
		2.0 * car_scale
	)
	for wheel_y in [-39.0, 27.0]:
		draw_rect(
			Rect2(car_center + Vector2(-31.0, wheel_y) * car_scale, Vector2(8.0, 21.0) * car_scale),
			Color("#171d20"),
			true
		)
		draw_rect(
			Rect2(car_center + Vector2(23.0, wheel_y) * car_scale, Vector2(8.0, 21.0) * car_scale),
			Color("#171d20"),
			true
		)
	draw_rect(Rect2(car_center + Vector2(-11.0, -58.0) * car_scale, Vector2(22.0, 4.0) * car_scale), Color("#eee8d4"), true)
	draw_rect(Rect2(car_center + Vector2(-11.0, 56.0) * car_scale, Vector2(22.0, 4.0) * car_scale), Color("#d8b77a"), true)

	# A pale vehicle is cropped at the lower-right edge, as in the render.
	var van_center := Vector2(viewport_size.x + 24.0 * s, viewport_size.y * 0.84)
	var van_scale := s * 1.85
	_draw_ellipse(van_center, Vector2(54.0, 90.0) * van_scale, Color("#383e3d"))
	_draw_ellipse(van_center + Vector2(-3.0, -2.0) * van_scale, Vector2(49.0, 83.0) * van_scale, Color("#d6d0b9"))
	_draw_ellipse(van_center + Vector2(-4.0, -42.0) * van_scale, Vector2(35.0, 27.0) * van_scale, Color("#647c85"))
	_draw_ellipse(van_center + Vector2(-4.0, 27.0) * van_scale, Vector2(35.0, 27.0) * van_scale, Color("#b8b09b"))
	draw_rect(
		Rect2(van_center + Vector2(-49.0, -12.0) * van_scale, Vector2(16.0, 27.0) * van_scale),
		Color("#8d3530"),
		true
	)
	draw_rect(
		Rect2(van_center + Vector2(22.0, -12.0) * van_scale, Vector2(16.0, 27.0) * van_scale),
		Color("#8d3530"),
		true
	)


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

			# Small irregular grass clumps and occasional weeds soften the chessboard squares.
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
			var weed_count := (lane * 3 + column * 2 + 1) % 4
			for weed_index in range(weed_count):
				var weed_x := cell_position.x + tile_size.x * (0.16 + float((weed_index * 23 + column * 7) % 67) / 100.0)
				var weed_y := cell_position.y + tile_size.y * (0.22 + float((weed_index * 19 + lane * 11) % 59) / 100.0)
				draw_line(
					Vector2(weed_x, weed_y + 3.0 * fit_scale),
					Vector2(weed_x - 2.5 * fit_scale, weed_y - 4.0 * fit_scale),
					Color("#6c9856"),
					1.3 * fit_scale
				)
				draw_line(
					Vector2(weed_x, weed_y + 3.0 * fit_scale),
					Vector2(weed_x + 2.5 * fit_scale, weed_y - 3.0 * fit_scale),
					Color("#749e5c"),
					1.2 * fit_scale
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


func speed_button_rect() -> Rect2:
	var viewport_size := get_viewport_rect().size
	return Rect2(Vector2(viewport_size.x - 78.0, 100.0), Vector2(56.0, 48.0))


func pause_button_rect() -> Rect2:
	var viewport_size := get_viewport_rect().size
	return Rect2(Vector2(viewport_size.x - 270.0, 100.0), Vector2(56.0, 48.0))


func shovel_button_rect() -> Rect2:
	var viewport_size := get_viewport_rect().size
	return Rect2(Vector2(viewport_size.x - 142.0, 100.0), Vector2(56.0, 48.0))


func debug_toggle_rect() -> Rect2:
	var viewport_size := get_viewport_rect().size
	return Rect2(Vector2(viewport_size.x - 206.0, 100.0), Vector2(56.0, 48.0))


func debug_spawn_button_rect(zombie_type: int) -> Rect2:
	var viewport_size := get_viewport_rect().size
	return Rect2(Vector2(viewport_size.x - 548.0 + float(zombie_type) * 68.0, 156.0), Vector2(64.0, 30.0))


func debug_infinite_sun_rect() -> Rect2:
	var viewport_size := get_viewport_rect().size
	return Rect2(Vector2(viewport_size.x - 300.0, 194.0), Vector2(140.0, 30.0))


func debug_no_cooldowns_rect() -> Rect2:
	var viewport_size := get_viewport_rect().size
	return Rect2(Vector2(viewport_size.x - 152.0, 194.0), Vector2(140.0, 30.0))


func _toggle_pause() -> void:
	_is_paused = not _is_paused
	get_tree().paused = _is_paused
	_set_message("Game paused." if _is_paused else "Game resumed.")
	queue_redraw()


func _toggle_game_speed() -> void:
	_is_fast_forward = not _is_fast_forward
	Engine.time_scale = 1.5 if _is_fast_forward else 1.0
	queue_redraw()


func _toggle_shovel() -> void:
	_shovel_active = not _shovel_active
	if _shovel_active:
		_selected_plant = -1
		_set_message("Shovel selected. Click a plant to remove it.")
	else:
		_set_message("Shovel deselected.")
	queue_redraw()


func _toggle_debug_mode() -> void:
	_debug_mode = not _debug_mode
	if not _debug_mode:
		_debug_infinite_sun = false
		_debug_no_cooldowns = false
		_refresh_selected_seed_affordability()
	_set_message("Debug tools enabled." if _debug_mode else "Debug mode disabled; debug cheats were turned off.")
	queue_redraw()


func _toggle_debug_infinite_sun() -> void:
	_debug_infinite_sun = not _debug_infinite_sun
	_refresh_selected_seed_affordability()
	_set_message("Infinite sun enabled." if _debug_infinite_sun else "Infinite sun disabled.")
	queue_redraw()


func _toggle_debug_no_cooldowns() -> void:
	_debug_no_cooldowns = not _debug_no_cooldowns
	if _debug_no_cooldowns:
		_seed_recharge_remaining.clear()
	_set_message("No seed cooldowns enabled." if _debug_no_cooldowns else "Seed cooldowns restored.")
	queue_redraw()


func _shovel_plant(plant: Node2D) -> void:
	if not is_instance_valid(plant):
		return
	var plant_name := PlantScript.name_for_type(int(plant.get("plant_type")))
	_plants.erase(plant)
	plant.queue_free()
	_shovel_active = false
	_set_message("%s removed." % plant_name)
	queue_redraw()




func get_seed_recharge_seconds(plant_type: int) -> float:
	if _debug_no_cooldowns:
		return 0.0
	match plant_type:
		0, 3:
			return 5.0
		7, 13:
			return 20.0
	return 0.0


func get_seed_recharge_remaining(plant_type: int) -> float:
	if _debug_no_cooldowns:
		return 0.0
	return maxf(float(_seed_recharge_remaining.get(plant_type, 0.0)), 0.0)


func can_afford_seed_packet(plant_type: int) -> bool:
	return _debug_infinite_sun or sun_amount >= int(PlantScript.sun_cost_for_type(plant_type))


func _refresh_selected_seed_affordability() -> void:
	if _selected_plant >= 0 and not can_afford_seed_packet(_selected_plant):
		_selected_plant = -1
		queue_redraw()


func _select_seed_plant(plant_type: int) -> void:
	var remaining := get_seed_recharge_remaining(plant_type)
	if remaining > 0.0:
		_selected_plant = -1
		_set_message("%s is recharging (%.0f seconds)." % [
			PlantScript.name_for_type(plant_type),
			ceilf(remaining)
		])
		queue_redraw()
		return

	var cost: int = PlantScript.sun_cost_for_type(plant_type)
	if not _debug_infinite_sun and sun_amount < cost:
		_selected_plant = -1
		_set_message("Need %d more sun for %s." % [
			cost - sun_amount,
			PlantScript.name_for_type(plant_type)
		])
		queue_redraw()
		return

	_shovel_active = false
	if _selected_plant == plant_type:
		_selected_plant = -1
	else:
		_selected_plant = plant_type
	queue_redraw()


func _process_seed_recharges(delta: float) -> void:
	if _debug_no_cooldowns:
		_seed_recharge_remaining.clear()
		return
	for plant_type in _seed_recharge_remaining.keys():
		var remaining := maxf(float(_seed_recharge_remaining[plant_type]) - delta, 0.0)
		if remaining <= 0.0:
			_seed_recharge_remaining.erase(plant_type)
		else:
			_seed_recharge_remaining[plant_type] = remaining


func _zombie_spawn_interval() -> float:
	# Spawn intervals tighten gradually over the run, but never become frantic.
	return maxf(12.0, 24.0 - _elapsed_time * 0.015)


func _plant_render_order(cell: Vector2i) -> int:
	# Lane is deliberately dominant: lower plants are drawn in front.
	# Within a lane, plants farther left receive a higher render priority.
	return cell.y * 32 + (column_count - cell.x)


func _plant_icon_color(plant_type: int) -> Color:
	match plant_type:
		0:
			return Color("#63b44e")
		3:
			return Color("#f3bf43")
		7:
			return Color("#a97843")
		13:
			return Color("#d7b45e")
	return Color.WHITE


func _place_plant(cell: Vector2i) -> void:
	if _selected_plant < 0:
		_set_message("Choose a seed packet first.")
		return

	var selected_type := _selected_plant
	var recharge_duration := get_seed_recharge_seconds(selected_type)
	var recharge_remaining := get_seed_recharge_remaining(selected_type)
	if recharge_remaining > 0.0:
		_selected_plant = -1
		_set_message("%s is recharging (%.0f seconds)." % [
			PlantScript.name_for_type(selected_type),
			ceilf(recharge_remaining)
		])
		queue_redraw()
		return

	for existing_plant in _plants:
		if not is_instance_valid(existing_plant) or existing_plant.is_queued_for_deletion():
			continue
		if int(existing_plant.get("lane_index")) == cell.y and int(existing_plant.get("column_index")) == cell.x:
			_attempt_seed_fusion(existing_plant, selected_type)
			return

	var cost: int = PlantScript.sun_cost_for_type(selected_type)
	if not _debug_infinite_sun and sun_amount < cost:
		_selected_plant = -1
		_set_message("Not enough sun for %s." % PlantScript.name_for_type(selected_type))
		queue_redraw()
		return

	var layout := _board_layout()
	var tile_size: Vector2 = layout["cell_size"]
	var plant := PlantScript.new() as Node2D
	plant.process_mode = Node.PROCESS_MODE_PAUSABLE
	plant.set("plant_type", selected_type)
	plant.set("lane_index", cell.y)
	plant.set("column_index", cell.x)
	plant.set("cell_size", tile_size)
	plant.position = _cell_center(cell, layout) + Vector2(0.0, tile_size.y * 0.055)
	plant.z_index = _plant_render_order(cell)
	plant.connect("projectile_requested", Callable(self, "_spawn_projectile"))
	plant.connect("bambazooka_projectile_requested", Callable(self, "_spawn_bambazooka_projectile"))
	plant.connect("explosion_requested", Callable(self, "_on_plant_explosion_requested"))
	plant.connect("sun_produced", Callable(self, "_spawn_sun"))
	plant.connect("sun_tower_collect_requested", Callable(self, "_auto_collect_sun_around"))
	add_child(plant)
	_plants.append(plant)
	if not _debug_infinite_sun:
		sun_amount -= cost
	if recharge_duration > 0.0:
		_seed_recharge_remaining[selected_type] = recharge_duration
	_selected_plant = -1
	_set_message("%s planted." % PlantScript.name_for_type(selected_type))
	queue_redraw()


func _attempt_seed_fusion(target: Node2D, seed_plant_type: int) -> void:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return
	var target_type := int(target.get("plant_type"))
	var result_type: int = PlantScript.fusion_result_for_pair(seed_plant_type, target_type)
	if result_type < 0:
		_set_message("%s cannot fuse with %s." % [
			PlantScript.name_for_type(seed_plant_type),
			PlantScript.name_for_type(target_type)
		])
		return

	var recharge_remaining := get_seed_recharge_remaining(seed_plant_type)
	if recharge_remaining > 0.0:
		_selected_plant = -1
		_set_message("%s is recharging (%.0f seconds)." % [
			PlantScript.name_for_type(seed_plant_type),
			ceilf(recharge_remaining)
		])
		queue_redraw()
		return

	var cost: int = PlantScript.sun_cost_for_type(seed_plant_type)
	if not _debug_infinite_sun and sun_amount < cost:
		_selected_plant = -1
		_set_message("Not enough sun for %s." % PlantScript.name_for_type(seed_plant_type))
		queue_redraw()
		return

	target.call("set_plant_type", result_type)
	if not _debug_infinite_sun:
		sun_amount -= cost
	var recharge_duration := get_seed_recharge_seconds(seed_plant_type)
	if recharge_duration > 0.0:
		_seed_recharge_remaining[seed_plant_type] = recharge_duration
	_selected_plant = -1
	_set_message("Fused into %s!" % PlantScript.name_for_type(result_type))
	queue_redraw()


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
	plant.tree_exiting.connect(Callable(self, "_on_dragged_plant_tree_exiting"), CONNECT_ONE_SHOT)

	# Keep the real plant in its original cell for all gameplay systems. A
	# separate, unconnected visual copy follows the pointer during the drag.
	var preview := PlantScript.new() as Node2D
	preview.process_mode = Node.PROCESS_MODE_PAUSABLE
	preview.set("plant_type", int(plant.get("plant_type")))
	preview.set("lane_index", int(plant.get("lane_index")))
	preview.set("column_index", int(plant.get("column_index")))
	preview.set("cell_size", plant.get("cell_size"))
	preview.z_index = 1500
	preview.position = plant.position
	add_child(preview)
	preview.set("health", float(plant.get("health")))

	_drag_visual_plant = preview
	plant.visible = false
	_set_message("Drop this plant onto a compatible plant to fuse it.")


func _on_dragged_plant_tree_exiting() -> void:
	# A plant can be destroyed while its visual drag preview is being held.
	# Tear down the preview immediately so release never touches a freed node.
	_cancel_plant_drag()


func _cancel_plant_drag() -> void:
	if is_instance_valid(_drag_visual_plant):
		_drag_visual_plant.queue_free()
	_drag_visual_plant = null
	_dragged_plant = null


func _finish_plant_drag(drop_position: Vector2) -> void:
	var source := _dragged_plant
	if not is_instance_valid(source) or source.is_queued_for_deletion():
		_cancel_plant_drag()
		return

	var target := _plant_at_point(drop_position, source)
	var source_type := int(source.get("plant_type"))

	# Restore the real plant exactly where it has always been. The preview has
	# no signals and is not in the gameplay plant list, so it cannot fight.
	source.visible = true
	_cancel_plant_drag()

	if target == null:
		return

	var target_type := int(target.get("plant_type"))
	var result_type: int = PlantScript.fusion_result_for_pair(source_type, target_type)
	if result_type < 0:
		_set_message("Those plants don't have an approved fusion recipe.")
		return

	target.call("set_plant_type", result_type)
	_plants.erase(source)
	source.queue_free()
	_set_message("Fused into %s!" % PlantScript.name_for_type(result_type))


func _choose_zombie_type() -> int:
	# The opening remains Basic-only. Imp and Flag appear after 60s; Rally
	# and Brickhead join after 120s; Gargantuar is reserved for the late game.
	if _elapsed_time < 60.0:
		return 0
	var roll := randf()
	if _elapsed_time < 120.0:
		if roll < 0.10:
			return 3 # Flag
		if roll < 0.22:
			return 6 # Imp
		if roll < 0.52:
			return 1 # Conehead
		return 0
	if _elapsed_time < 180.0:
		if roll < 0.03:
			return 4 # Rally
		if roll < 0.06:
			return 5 # Brickhead
		if roll < 0.11:
			return 3 # Flag
		if roll < 0.21:
			return 6 # Imp
		if roll < 0.36:
			return 2 # Buckethead
		if roll < 0.60:
			return 1 # Conehead
		return 0 # Basic

	# After three minutes, Gargantuars are rare bosses (1% of spawns).
	if roll < 0.01:
		return 7 # Gargantuar
	if roll < 0.04:
		return 4 # Rally
	if roll < 0.07:
		return 5 # Brickhead
	if roll < 0.12:
		return 3 # Flag
	if roll < 0.22:
		return 6 # Imp
	if roll < 0.37:
		return 2 # Buckethead
	if roll < 0.61:
		return 1 # Conehead
	return 0 # Basic


func _spawn_zombie(zombie_type_override: int = -1) -> void:
	var zombie_type := _choose_zombie_type() if zombie_type_override < 0 else clampi(zombie_type_override, 0, 7)
	var layout := _board_layout()
	var origin: Vector2 = layout["origin"]
	var tile_size: Vector2 = layout["cell_size"]
	var gap: float = layout["gap"]
	var board_size: Vector2 = layout["board_size"]
	var lane := randi_range(0, lane_count - 1)
	var center_y := origin.y + float(lane) * (tile_size.y + gap) + tile_size.y * 0.5

	var zombie := ZombieScript.new() as Node2D
	zombie.process_mode = Node.PROCESS_MODE_PAUSABLE
	zombie.set("zombie_type", zombie_type)
	zombie.set("lane_index", lane)
	# Keep zombies in front of plants in their own lane while preserving the
	# same lower-lane-first depth ordering used by planted units.
	zombie.z_index = lane * 32 + column_count + 1
	zombie.position = Vector2(origin.x + board_size.x + tile_size.x * 0.55, center_y)
	zombie.set("exit_x", origin.x - tile_size.x * 0.55)
	var zombie_speed := 24.0
	match zombie_type:
		3:
			zombie_speed = 28.0 # Flag
		4:
			zombie_speed = 30.0 # Rally
		5:
			zombie_speed = 20.0 # Brickhead's heavy armor
		6:
			zombie_speed = 48.0 # Imp: twice Basic speed
		7:
			zombie_speed = 12.0 # Gargantuar: deliberately slow boss
	zombie.set("speed", zombie_speed * (tile_size.x / 88.0))
	var base_zombie_scale := Vector2(tile_size.x / 88.0, tile_size.y / 88.0) * 0.88
	zombie.scale = base_zombie_scale
	if zombie_type == 7:
		# The custom Gargantuar art has a deeper foot line and is naturally
		# much taller/wider than the standard zombie rig.
		zombie.position.y -= 24.0 * base_zombie_scale.y
	zombie.connect("reached_house", Callable(self, "_on_zombie_reached_house"))
	zombie.connect("flag_boost_requested", Callable(self, "_on_flag_boost_requested"))
	zombie.connect("imp_thrown", Callable(self, "_on_gargantuar_imp_thrown"))
	add_child(zombie)
	_zombie_count += 1
	_set_message("A %s has entered lane %d." % [ZombieScript.name_for_type(zombie_type), lane + 1])


func _on_gargantuar_imp_thrown(origin: Vector2, lane_index: int) -> void:
	var layout := _board_layout()
	var origin_board: Vector2 = to_local(origin)
	var tile_size: Vector2 = layout["cell_size"]
	var board_origin: Vector2 = layout["origin"]
	var gap: float = layout["gap"]
	var lane_ground_y := board_origin.y + float(lane_index) * (tile_size.y + gap) + tile_size.y * 0.5
	var imp := ZombieScript.new() as Node2D
	imp.process_mode = Node.PROCESS_MODE_PAUSABLE
	imp.set("zombie_type", 6)
	imp.set("lane_index", lane_index)
	imp.z_index = lane_index * 32 + column_count + 1
	imp.set("exit_x", board_origin.x - tile_size.x * 0.55)
	imp.set("speed", 48.0 * (tile_size.x / 88.0))
	var base_scale := Vector2(tile_size.x / 88.0, tile_size.y / 88.0) * 0.88
	imp.scale = base_scale

	# Launch from the actual rider position on Gargantuar's back and arc down
	# to the center of column three (zero-based column index 2).
	var start_position := origin_board + Vector2(55.0 * base_scale.x, -178.0 * base_scale.y)
	var third_column := mini(2, maxi(column_count - 1, 0))
	var landing_x := board_origin.x + float(third_column) * (tile_size.x + gap) + tile_size.x * 0.5
	var landing_position := Vector2(landing_x, lane_ground_y)
	imp.position = start_position
	imp.connect("reached_house", Callable(self, "_on_zombie_reached_house"))
	imp.connect("flag_boost_requested", Callable(self, "_on_flag_boost_requested"))
	imp.connect("imp_thrown", Callable(self, "_on_gargantuar_imp_thrown"))
	add_child(imp)
	imp.call("start_thrown_arc", landing_position)
	_zombie_count += 1
	_set_message("Gargantuar threw an Imp into lane %d!" % (lane_index + 1))


func _on_flag_boost_requested(lane_index: int, boost_multiplier: float, boost_duration: float) -> void:
	var boosted_zombies := 0
	for zombie_node in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(zombie_node) or zombie_node.is_queued_for_deletion():
			continue
		if int(zombie_node.get("lane_index")) != lane_index:
			continue
		if zombie_node.has_method("apply_speed_boost"):
			zombie_node.call("apply_speed_boost", boost_multiplier, boost_duration)
			boosted_zombies += 1
	var caller_name := "Rally Zombie" if boost_multiplier > 1.5 else "Flag Zombie"
	_set_message("%s rallied lane %d! %d zombies move %.1fx faster for %.1f seconds." % [
		caller_name,
		lane_index + 1,
		boosted_zombies,
		boost_multiplier,
		boost_duration
	])


func _spawn_bambazooka_projectile(origin: Vector2, lane_index: int) -> void:
	if _game_over:
		return
	var projectile := ProjectileScript.new() as Node2D
	projectile.process_mode = Node.PROCESS_MODE_PAUSABLE
	var tile_size: Vector2 = _board_layout()["cell_size"]
	var scale_factor := tile_size.x / 88.0
	projectile.set("lane_index", lane_index)
	projectile.set("damage", 100.0)
	projectile.set("speed", 360.0 * scale_factor)
	projectile.set("is_explosive", true)
	projectile.set("is_exploder_damage", true)
	projectile.set("splash_cell_width", tile_size.x)
	projectile.set("knockback_distance", 18.0 * scale_factor)
	projectile.connect("impact_explosion_requested", Callable(self, "_spawn_bambazooka_impact"))
	projectile.scale = Vector2(tile_size.x / 88.0, tile_size.y / 88.0)
	projectile.global_position = origin
	add_child(projectile)


func _spawn_bambazooka_impact(origin: Vector2, _lane_index: int) -> void:
	var tile_size: Vector2 = _board_layout()["cell_size"]
	_spawn_explosion_effect(origin, tile_size.x * 0.5)


func _spawn_explosion_effect(origin: Vector2, radius_pixels: float) -> void:
	var effect := ExplosionEffectScript.new() as Node2D
	effect.process_mode = Node.PROCESS_MODE_PAUSABLE
	effect.set("radius", radius_pixels)
	effect.position = to_local(origin)
	effect.z_index = 500
	add_child(effect)


func _on_plant_explosion_requested(source: Node2D, origin: Vector2, lane_index: int, plant_type: int) -> void:
	if is_instance_valid(source):
		_plants.erase(source)
		if not source.is_queued_for_deletion():
			source.queue_free()

	var layout := _board_layout()
	var tile_size: Vector2 = layout["cell_size"]
	var pitch := tile_size.x + float(layout["gap"])
	var area_radius := PlantScript.explosion_radius_in_tiles(plant_type)
	if area_radius < 0:
		return

	var full_damage := 1800.0
	var outer_damage := 650.0
	if plant_type == 17:
		# Explode-O-Nut is still weaker than Devastater, but its delayed
		# death-triggered blast should be a meaningful defensive payoff.
		full_damage = 400.0
		outer_damage = 400.0

	var zombies := get_tree().get_nodes_in_group("zombies")
	for zombie_node in zombies:
		if not is_instance_valid(zombie_node) or zombie_node.is_queued_for_deletion():
			continue
		var zombie := zombie_node as Node2D
		if zombie == null:
			continue
		if zombie.has_method("is_airborne_thrown_imp") and bool(zombie.call("is_airborne_thrown_imp")):
			continue
		var lane_distance := absi(int(zombie.get("lane_index")) - lane_index)
		if lane_distance > area_radius:
			continue
		var horizontal_distance := absf(zombie.global_position.x - origin.x)
		if horizontal_distance > (float(area_radius) + 0.5) * pitch:
			continue

		var in_full_damage_zone := false
		match plant_type:
			13, 16:
				in_full_damage_zone = true
			14:
				in_full_damage_zone = lane_distance == 0 and horizontal_distance <= pitch * 0.5
			15:
				in_full_damage_zone = lane_distance <= 1 and horizontal_distance <= pitch * 1.5
		# Every Potato Mine-family explosion carries the Exploder damage type.
		# Zombies only receive the bonus while cone/bucket armor remains.
		zombie.call("take_damage", full_damage if in_full_damage_zone else outer_damage, true)

	var effect_radius := (float(area_radius) + 0.5) * tile_size.x
	_spawn_explosion_effect(origin, effect_radius)

	if plant_type == 16:
		# Golden Yukon grants the sun only after its contact detonation.
		_spawn_sun(origin, 50, _nearest_tile_center_for_point(origin))
		_set_message("Golden Yukon exploded and produced 50 sun!")
	else:
		_set_message("%s exploded!" % PlantScript.name_for_type(plant_type))


func _spawn_projectile(
	origin: Vector2,
	lane_index: int,
	damage: float,
	projectile_speed: float,
	is_solar_pea: bool,
	max_travel_distance: float
) -> void:
	if _game_over:
		return
	var pea := ProjectileScript.new() as Node2D
	pea.process_mode = Node.PROCESS_MODE_PAUSABLE
	var layout := _board_layout()
	var tile_size: Vector2 = layout["cell_size"]
	pea.set("lane_index", lane_index)
	pea.set("damage", damage)
	pea.set("speed", projectile_speed * (tile_size.x / 88.0))
	pea.set("is_solar_pea", is_solar_pea)
	pea.set("max_travel_distance", max_travel_distance)
	pea.connect("solar_sun_requested", Callable(self, "_spawn_solar_sun"))
	pea.scale = Vector2(tile_size.x / 88.0, tile_size.y / 88.0)
	pea.global_position = origin
	add_child(pea)


func _spawn_sun(origin: Vector2, amount: int, landing_position: Vector2) -> void:
	var pickup := SunPickupScript.new() as Node2D
	pickup.process_mode = Node.PROCESS_MODE_PAUSABLE
	var tile_size: Vector2 = _board_layout()["cell_size"]
	pickup.set("amount", amount)
	pickup.scale = Vector2(tile_size.x / 88.0, tile_size.y / 88.0)
	# Pickups intentionally render over the HUD, including the seed cards.
	pickup.z_index = 3000
	pickup.connect("auto_collected", Callable(self, "_on_sun_pickup_auto_collected"))
	add_child(pickup)
	pickup.call("begin_fall", origin, landing_position)
	_sun_pickups.append(pickup)


func _spawn_solar_sun(origin: Vector2, amount: int) -> void:
	# Solar Pea sun belongs near the zombie hit, not back at the shooter.
	_spawn_sun(origin, amount, _nearest_tile_center_for_point(origin))


func _nearest_tile_center_for_point(point: Vector2) -> Vector2:
	if lane_count <= 0 or column_count <= 0:
		return point
	var layout := _board_layout()
	var nearest_position := to_global(_cell_center(Vector2i(0, 0), layout))
	var nearest_distance := point.distance_squared_to(nearest_position)
	for lane in range(lane_count):
		for column in range(column_count):
			var candidate := to_global(_cell_center(Vector2i(column, lane), layout))
			var distance := point.distance_squared_to(candidate)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest_position = candidate
	return nearest_position


func _spawn_sky_sun() -> void:
	if is_night_level or lane_count <= 0 or column_count <= 0:
		return
	var layout := _board_layout()
	var origin: Vector2 = layout["origin"]
	var tile_size: Vector2 = layout["cell_size"]
	var lane := randi_range(0, lane_count - 1)
	var column := randi_range(0, column_count - 1)
	var tile_center := _cell_center(Vector2i(column, lane), layout)
	var sky_position := Vector2(tile_center.x, origin.y - tile_size.y * 1.15)
	_spawn_sun(to_global(sky_position), 25, to_global(tile_center))


func _collect_sun_at(point: Vector2) -> bool:
	for pickup in _sun_pickups:
		if not is_instance_valid(pickup):
			continue
		if bool(pickup.call("contains_point", point)):
			var collected_amount := int(pickup.get("amount"))
			if not _debug_infinite_sun:
				sun_amount += collected_amount
				_refresh_selected_seed_affordability()
			pickup.queue_free()
			_set_message(
				"Sun pickup collected (infinite sun active)." if _debug_infinite_sun
				else "+%d sun" % collected_amount
			)
			return true
	return false


func _auto_collect_sun_around(center: Vector2, lane_index: int, column_index: int) -> void:
	var layout := _board_layout()
	var tile_size: Vector2 = layout["cell_size"]
	var pitch := tile_size + Vector2.ONE * float(layout["gap"])
	var cell_center := to_global(_cell_center(Vector2i(column_index, lane_index), layout))
	var search_area := Rect2(cell_center - pitch * 1.5, pitch * 3.0)
	var total_attracted_sun := 0
	var attracted_pickups := 0

	for pickup in _sun_pickups:
		if not is_instance_valid(pickup):
			continue
		if bool(pickup.call("is_claimed_by_sun_tower")):
			continue
		var pickup_tile_position: Vector2 = pickup.call("get_collection_position")
		if search_area.has_point(pickup_tile_position):
			total_attracted_sun += int(pickup.get("amount"))
			attracted_pickups += 1
			pickup.call("attract_to", center)

	if attracted_pickups > 0:
		_set_message("Sun Tower is pulling in %d sun." % total_attracted_sun)


func _on_sun_pickup_auto_collected(amount: int) -> void:
	if _debug_infinite_sun:
		return
	sun_amount += amount
	_refresh_selected_seed_affordability()


func _update_combat_targets() -> void:
	var layout := _board_layout()
	var tile_size: Vector2 = layout["cell_size"]
	var zombies := get_tree().get_nodes_in_group("zombies")

	# Contact detonation is opt-in per plant type. The internal "exploder"
	# element does not automatically grant this trigger to every fusion.
	for plant in _plants.duplicate():
		if not is_instance_valid(plant) or plant.is_queued_for_deletion():
			continue
		if not bool(plant.call("is_contact_explosive")) or not bool(plant.call("is_armed")):
			continue
		for zombie_node in zombies:
			if not is_instance_valid(zombie_node) or zombie_node.is_queued_for_deletion():
				continue
			var zombie := zombie_node as Node2D
			if zombie == null:
				continue
			if zombie.has_method("is_airborne_thrown_imp") and bool(zombie.call("is_airborne_thrown_imp")):
				continue
			if int(zombie.get("lane_index")) != int(plant.get("lane_index")):
				continue
			if absf(zombie.global_position.x - plant.global_position.x) <= tile_size.x * 0.42:
				plant.call("trigger_contact_explosion")
				break

	for plant in _plants:
		if not is_instance_valid(plant) or plant.is_queued_for_deletion():
			continue
		var has_target := false
		var attack_range := float(plant.call("get_attack_range_pixels"))
		for zombie_node in zombies:
			if not is_instance_valid(zombie_node) or zombie_node.is_queued_for_deletion():
				continue
			var zombie := zombie_node as Node2D
			if zombie == null:
				continue
			if zombie.has_method("is_airborne_thrown_imp") and bool(zombie.call("is_airborne_thrown_imp")):
				continue
			var distance := zombie.global_position.x - plant.global_position.x
			var in_range := attack_range < 0.0 or distance <= attack_range
			if int(zombie.get("lane_index")) == int(plant.get("lane_index")) and distance > 0.0 and in_range:
				has_target = true
				break
		plant.call("set_target_available", has_target)

	for zombie_node in zombies:
		if not is_instance_valid(zombie_node) or zombie_node.is_queued_for_deletion():
			continue
		var zombie := zombie_node as Node2D
		if zombie == null:
			continue
		if zombie.has_method("is_airborne_thrown_imp") and bool(zombie.call("is_airborne_thrown_imp")):
			zombie.call("set_target_plant", null)
			continue
		var target_plant: Node2D = null
		for plant in _plants:
			if not is_instance_valid(plant) or plant.is_queued_for_deletion():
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
	_update_foreground_tree()
