@tool
extends Node2D
## HUD pass drawn above the foreground tree. Input is still handled by Battlefield.

const PlantScript = preload("res://scripts/plant.gd")
const SEED_PLANT_TYPES = [0, 3, 7, 13]
const CARD_WIDTH: float = 190.0
const CARD_HEIGHT: float = 74.0
const CARD_SPACING: float = 12.0
const CARD_START_X: float = 18.0
const CARD_START_Y: float = 16.0

var battlefield: Node2D


func configure(owner: Node2D) -> void:
	battlefield = owner
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(battlefield):
		return

	var viewport_size := get_viewport_rect().size
	_draw_seed_bank()

	var speed_rect: Rect2 = battlefield.call("speed_button_rect")
	var fast_forward := bool(battlefield.get("_is_fast_forward"))
	# The active state is shown only by a lighter button surface.
	draw_rect(speed_rect, Color("#354b39") if not fast_forward else Color("#789b61"), true)
	draw_rect(speed_rect, Color("#a2b394"), false, 1.8)
	_draw_speedometer_icon(speed_rect.get_center())

	var pause_rect: Rect2 = battlefield.call("pause_button_rect")
	var paused := bool(battlefield.get("_is_paused"))
	draw_rect(pause_rect, Color("#789b61") if paused else Color("#354b39"), true)
	draw_rect(pause_rect, Color("#a2b394"), false, 1.8)
	_draw_pause_icon(pause_rect.get_center(), paused)

	var shovel_rect: Rect2 = battlefield.call("shovel_button_rect")
	var shovel_active := bool(battlefield.get("_shovel_active"))
	draw_rect(shovel_rect, Color("#354b39") if not shovel_active else Color("#789b61"), true)
	draw_rect(shovel_rect, Color("#a2b394"), false, 1.8)
	_draw_shovel_icon(shovel_rect.get_center())

	var debug_rect: Rect2 = battlefield.call("debug_toggle_rect")
	var debug_mode := bool(battlefield.get("_debug_mode"))
	draw_rect(debug_rect, Color("#354b39") if not debug_mode else Color("#789b61"), true)
	draw_rect(debug_rect, Color("#a2b394"), false, 1.8)

	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(
			font,
			debug_rect.position + Vector2(11.0, 30.0),
			"DBG",
			HORIZONTAL_ALIGNMENT_LEFT,
			debug_rect.size.x - 12.0,
			16,
			Color("#fff1d0")
		)
		if debug_mode:
			var debug_labels := ["BASIC", "CONE", "BUCKET", "FLAG", "RALLY", "BRICK", "IMP", "GARG"]
			for zombie_type in range(debug_labels.size()):
				var spawn_rect: Rect2 = battlefield.call("debug_spawn_button_rect", zombie_type)
				draw_rect(spawn_rect, Color("#29392d"), true)
				draw_rect(spawn_rect, Color("#a2b394"), false, 1.2)
				draw_string(
					font,
					spawn_rect.position + Vector2(6.0, 20.0),
					debug_labels[zombie_type],
					HORIZONTAL_ALIGNMENT_CENTER,
					spawn_rect.size.x - 12.0,
					12,
					Color("#fff1d0")
				)

			var infinite_sun := bool(battlefield.get("_debug_infinite_sun"))
			var infinite_rect: Rect2 = battlefield.call("debug_infinite_sun_rect")
			draw_rect(infinite_rect, Color("#789b61") if infinite_sun else Color("#29392d"), true)
			draw_rect(infinite_rect, Color("#a2b394"), false, 1.2)
			draw_string(
				font,
				infinite_rect.position + Vector2(5.0, 20.0),
				"INFINITE SUN",
				HORIZONTAL_ALIGNMENT_CENTER,
				infinite_rect.size.x - 10.0,
				12,
				Color("#fff1d0")
			)

			var no_cooldowns := bool(battlefield.get("_debug_no_cooldowns"))
			var cooldown_rect: Rect2 = battlefield.call("debug_no_cooldowns_rect")
			draw_rect(cooldown_rect, Color("#789b61") if no_cooldowns else Color("#29392d"), true)
			draw_rect(cooldown_rect, Color("#a2b394"), false, 1.2)
			draw_string(
				font,
				cooldown_rect.position + Vector2(5.0, 20.0),
				"NO COOLDOWNS",
				HORIZONTAL_ALIGNMENT_CENTER,
				cooldown_rect.size.x - 10.0,
				12,
				Color("#fff1d0")
			)
	if font != null:
		draw_string(
			font,
			Vector2(CARD_START_X, 112.0),
			"1/2/3/4 select or deselect   |   Click plants to fuse   |   Shovel removes one plant   |   Pause freezes play   |   F2 debug",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			16,
			Color("#f3f3df")
		)
		var sun_display := "∞" if bool(battlefield.get("_debug_infinite_sun")) else str(int(battlefield.get("sun_amount")))
		draw_string(
			font,
			Vector2(viewport_size.x - 205.0, 45.0),
			"SUN: %s" % sun_display,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			27,
			Color("#ffdc55")
		)
		draw_string(
			font,
			Vector2(viewport_size.x - 205.0, 80.0),
			"ZOMBIES: %d" % int(battlefield.get("_zombie_count")),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			17,
			Color("#f3f3df")
		)
		if float(battlefield.get("_message_clock")) > 0.0:
			draw_string(
				font,
				Vector2(CARD_START_X, viewport_size.y - 18.0),
				str(battlefield.get("_message")),
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				17,
				Color("#fff1c6")
			)

	if bool(battlefield.get("_is_paused")) and not bool(battlefield.get("_game_over")):
		var pause_panel := Rect2(viewport_size * 0.5 - Vector2(150.0, 48.0), Vector2(300.0, 96.0))
		draw_rect(pause_panel, Color("#19241d"), true)
		draw_rect(pause_panel, Color("#a2b394"), false, 2.0)
		if font != null:
			draw_string(
				font,
				pause_panel.position + Vector2(0.0, 58.0),
				"PAUSED",
				HORIZONTAL_ALIGNMENT_CENTER,
				pause_panel.size.x,
				30,
				Color("#fff1d0")
			)

	if bool(battlefield.get("_game_over")):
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



func _draw_pause_icon(center: Vector2, paused: bool) -> void:
	var icon_color := Color("#fff1d0")
	if paused:
		# Resume triangle.
		var play_points := PackedVector2Array([
			center + Vector2(-7.0, -11.0),
			center + Vector2(11.0, 0.0),
			center + Vector2(-7.0, 11.0)
		])
		draw_colored_polygon(play_points, icon_color)
	else:
		# Two solid pause bars.
		draw_rect(Rect2(center + Vector2(-9.0, -11.0), Vector2(5.0, 22.0)), icon_color, true)
		draw_rect(Rect2(center + Vector2(4.0, -11.0), Vector2(5.0, 22.0)), icon_color, true)


func _draw_speedometer_icon(center: Vector2) -> void:
	var icon_color := Color("#fff1d0")
	var arc_center := center + Vector2(0.0, 5.0)
	draw_arc(arc_center, 14.0, PI, TAU, 24, icon_color, 2.6, true)
	for tick_index in range(5):
		var angle := PI + float(tick_index) * PI / 4.0
		var inner_point := arc_center + Vector2(cos(angle), sin(angle)) * 9.5
		var outer_point := arc_center + Vector2(cos(angle), sin(angle)) * 13.5
		draw_line(inner_point, outer_point, icon_color, 1.8)
	draw_line(arc_center, arc_center + Vector2(8.0, -8.0), Color("#ffe07a"), 2.8)
	draw_circle(arc_center, 3.0, icon_color)



func _draw_shovel_icon(center: Vector2) -> void:
	# A small hand-drawn shovel: wooden handle and a broad metal blade.
	draw_line(center + Vector2(-5.0, -13.0), center + Vector2(5.0, 4.0), Color("#4a3525"), 6.0)
	draw_line(center + Vector2(-5.0, -13.0), center + Vector2(5.0, 4.0), Color("#d6ad6d"), 2.4)
	var blade := PackedVector2Array([
		center + Vector2(2.0, 0.0),
		center + Vector2(15.0, 5.0),
		center + Vector2(9.0, 17.0),
		center + Vector2(-2.0, 8.0)
	])
	draw_colored_polygon(blade, Color("#b7c2bd"))
	for point_index in range(blade.size()):
		draw_line(blade[point_index], blade[(point_index + 1) % blade.size()], Color("#41514f"), 1.4)


func _draw_seed_bank() -> void:
	var font := ThemeDB.fallback_font
	var selected_plant := int(battlefield.get("_selected_plant"))
	for card_index in range(SEED_PLANT_TYPES.size()):
		var plant_type: int = int(SEED_PLANT_TYPES[card_index])
		var rect := _card_rect(card_index)
		var is_selected := plant_type == selected_plant
		var fill := Color("#29392d") if not is_selected else Color("#435c35")
		var outline := Color("#60745b") if not is_selected else Color("#ffe078")
		var recharge_remaining := float(battlefield.call("get_seed_recharge_remaining", plant_type))
		var can_afford := bool(battlefield.call("can_afford_seed_packet", plant_type))
		draw_rect(rect, fill, true)
		if recharge_remaining > 0.0:
			draw_rect(rect, Color(0.0, 0.0, 0.0, 0.52), true)
		elif not can_afford:
			draw_rect(rect, Color(0.0, 0.0, 0.0, 0.38), true)
		draw_rect(rect, outline, false, 3.0 if is_selected else 1.5)

		var icon_color: Color = battlefield.call("_plant_icon_color", plant_type)
		if not can_afford:
			icon_color = icon_color.darkened(0.58)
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
			if recharge_remaining > 0.0:
				draw_string(
					font,
					rect.position + Vector2(54.0, 55.0),
					"Recharging %.1fs" % recharge_remaining,
					HORIZONTAL_ALIGNMENT_LEFT,
					CARD_WIDTH - 62.0,
					15,
					Color("#f1d58a")
				)
				var recharge_duration := float(battlefield.call("get_seed_recharge_seconds", plant_type))
				var recharge_progress := 1.0 - clampf(recharge_remaining / maxf(recharge_duration, 0.01), 0.0, 1.0)
				draw_rect(
					Rect2(rect.position + Vector2(0.0, CARD_HEIGHT - 5.0), Vector2(CARD_WIDTH * recharge_progress, 4.0)),
					Color("#edc65c"),
					true
				)
			else:
				draw_string(
					font,
					rect.position + Vector2(54.0, 55.0),
					"%d sun  [%d]" % [cost, card_index + 1],
					HORIZONTAL_ALIGNMENT_LEFT,
					CARD_WIDTH - 62.0,
					15,
					Color("#ffdc55") if can_afford else Color("#e58a7c")
				)


func _card_rect(index: int) -> Rect2:
	return Rect2(
		CARD_START_X + float(index) * (CARD_WIDTH + CARD_SPACING),
		CARD_START_Y,
		CARD_WIDTH,
		CARD_HEIGHT
	)
