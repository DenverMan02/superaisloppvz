@tool
extends Node2D
## HUD pass drawn above the foreground tree. Input is still handled by Battlefield.

const PlantScript = preload("res://scripts/plant.gd")
const SEED_PLANT_TYPES = [0, 3, 7]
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

	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(
			font,
			Vector2(CARD_START_X, 112.0),
			"1 Peashooter   2 Sunflower   3 Wall-nut   |   Drag compatible plants to fuse   |   Click suns to collect",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			16,
			Color("#f3f3df")
		)
		draw_string(
			font,
			Vector2(viewport_size.x - 205.0, 45.0),
			"SUN: %d" % int(battlefield.get("sun_amount")),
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
		draw_rect(rect, fill, true)
		if recharge_remaining > 0.0:
			draw_rect(rect, Color(0.0, 0.0, 0.0, 0.52), true)
		draw_rect(rect, outline, false, 3.0 if is_selected else 1.5)

		var icon_color: Color = battlefield.call("_plant_icon_color", plant_type)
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
					Color("#ffdc55")
				)


func _card_rect(index: int) -> Rect2:
	return Rect2(
		CARD_START_X + float(index) * (CARD_WIDTH + CARD_SPACING),
		CARD_START_Y,
		CARD_WIDTH,
		CARD_HEIGHT
	)
