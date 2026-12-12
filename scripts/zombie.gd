extends Node2D
## Basic lane-following zombie with a simple bite behavior and procedural look.

signal reached_house

@export_range(0, 19, 1) var lane_index: int = 0
@export var speed: float = 24.0
@export var health: float = 200.0
@export var exit_x: float = -60.0

var _target_plant: Node2D
var _bite_clock: float = 0.55
var _hit_flash: float = 0.0


func _ready() -> void:
	add_to_group("zombies")
	queue_redraw()


func _process(delta: float) -> void:
	if is_instance_valid(_target_plant):
		_bite_clock -= delta
		if _bite_clock <= 0.0:
			if _target_plant.has_method("take_damage"):
				_target_plant.call("take_damage", 60.0)
			_bite_clock = 0.85
	else:
		_target_plant = null
		position.x -= speed * delta

	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta, 0.0)
		if _hit_flash <= 0.0:
			modulate = Color.WHITE

	if position.x <= exit_x:
		reached_house.emit()
		queue_free()


func set_target_plant(value: Node2D) -> void:
	if _target_plant == value:
		return
	_target_plant = value
	_bite_clock = 0.55


func take_damage(amount: float) -> void:
	health -= amount
	_hit_flash = 0.12
	# Node2D.modulate affects every part of the zombie, not just its jacket.
	modulate = Color("#fff0d0")
	if health <= 0.0:
		queue_free()


func _draw() -> void:
	# A deliberately exaggerated, left-facing basic zombie, following the render:
	# enormous lopsided head, bulging yellow eyes, gaping mouth, loose suit and tie.
	_draw_zombie_ellipse(Vector2(0.0, 41.0), 24.0, 4.5, Color(0.06, 0.09, 0.06, 0.24), Color(0.0, 0.0, 0.0, 0.0), 0.0)

	# Long, crooked legs in torn blue trousers.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-4.0, 1.0), Vector2(10.0, 0.0), Vector2(17.0, 18.0),
			Vector2(14.0, 31.0), Vector2(7.0, 35.0), Vector2(0.0, 23.0)
		]),
		Color("#344a79"), Color("#17264a"), 2.0
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-17.0, -1.0), Vector2(-3.0, 4.0), Vector2(-8.0, 20.0),
			Vector2(-18.0, 34.0), Vector2(-25.0, 31.0), Vector2(-21.0, 16.0)
		]),
		Color("#293d70"), Color("#17264a"), 2.0
	)
	# Ragged hems and torn fabric.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-22.0, 24.0), Vector2(-14.0, 27.0), Vector2(-13.0, 34.0),
			Vector2(-20.0, 31.0), Vector2(-25.0, 35.0), Vector2(-27.0, 29.0)
		]),
		Color("#1c2b54"), Color("#111b38"), 1.4
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(8.0, 25.0), Vector2(17.0, 23.0), Vector2(20.0, 31.0),
			Vector2(14.0, 36.0), Vector2(8.0, 31.0), Vector2(3.0, 34.0)
		]),
		Color("#1c2b54"), Color("#111b38"), 1.4
	)
	draw_line(Vector2(-18.0, 18.0), Vector2(-12.0, 22.0), Color("#7183a3"), 1.3)
	draw_line(Vector2(11.0, 14.0), Vector2(15.0, 20.0), Color("#7183a3"), 1.3)

	# Oversized, scuffed brown shoes.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-25.0, 29.0), Vector2(-12.0, 29.0), Vector2(-5.0, 34.0),
			Vector2(-7.0, 41.0), Vector2(-32.0, 41.0), Vector2(-36.0, 37.0)
		]),
		Color("#805a37"), Color("#332820"), 2.7
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(5.0, 29.0), Vector2(17.0, 28.0), Vector2(28.0, 34.0),
			Vector2(27.0, 40.0), Vector2(4.0, 41.0), Vector2(1.0, 36.0)
		]),
		Color("#765133"), Color("#332820"), 2.7
	)
	draw_line(Vector2(-34.0, 38.5), Vector2(-8.0, 38.5), Color("#201e1a"), 2.0)
	draw_line(Vector2(3.0, 38.5), Vector2(26.0, 38.5), Color("#201e1a"), 2.0)
	draw_line(Vector2(-28.0, 32.0), Vector2(-16.0, 32.0), Color("#a17a4d"), 1.5)
	draw_line(Vector2(8.0, 32.0), Vector2(20.0, 33.0), Color("#a17a4d"), 1.5)

	# Neck and an oversized, badly fitting brown suit jacket.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-12.0, -42.0), Vector2(8.0, -43.0), Vector2(9.0, -30.0),
			Vector2(-2.0, -24.0), Vector2(-15.0, -31.0)
		]),
		Color("#78836d"), Color("#3d4a39"), 1.8
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-22.0, -35.0), Vector2(-11.0, -42.0), Vector2(8.0, -41.0),
			Vector2(21.0, -32.0), Vector2(25.0, -13.0), Vector2(22.0, 7.0),
			Vector2(13.0, 15.0), Vector2(3.0, 10.0), Vector2(-8.0, 17.0),
			Vector2(-21.0, 11.0), Vector2(-19.0, -4.0), Vector2(-27.0, -20.0)
		]),
		Color("#765033"), Color("#38291f"), 2.8
	)
	# Jacket panels and angular folds.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(7.0, -38.0), Vector2(19.0, -30.0), Vector2(17.0, -4.0),
			Vector2(22.0, 9.0), Vector2(12.0, 13.0), Vector2(2.0, -10.0)
		]),
		Color("#88603b"), Color("#503727"), 1.7
	)
	draw_line(Vector2(-20.0, -26.0), Vector2(-11.0, -8.0), Color("#9a7048"), 2.0)
	draw_line(Vector2(-14.0, -18.0), Vector2(-7.0, -5.0), Color("#4b3526"), 1.5)
	draw_line(Vector2(16.0, -22.0), Vector2(7.0, -3.0), Color("#4a3427"), 2.0)
	draw_line(Vector2(18.0, 2.0), Vector2(11.0, 10.0), Color("#3d2c21"), 2.0)

	# White shirt and loose red-and-white striped tie.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-11.0, -39.0), Vector2(-3.0, -30.0), Vector2(5.0, -39.0),
			Vector2(1.0, -44.0), Vector2(-7.0, -44.0)
		]),
		Color("#e0ddca"), Color("#77766a"), 1.2
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-5.0, -34.0), Vector2(3.0, -34.0), Vector2(1.0, -17.0),
			Vector2(7.0, -4.0), Vector2(-1.0, 4.0), Vector2(-10.0, -8.0),
			Vector2(-7.0, -21.0)
		]),
		Color("#a3262d"), Color("#591b25"), 1.5
	)
	for stripe_y in [-26.0, -19.0, -12.0, -5.0]:
		draw_line(Vector2(-6.5, stripe_y), Vector2(0.3, stripe_y + 3.3), Color("#f2ebd9"), 2.2)
	# Jacket lapels frame the tie and collar.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-14.0, -39.0), Vector2(-4.0, -31.0), Vector2(-11.0, -19.0),
			Vector2(-19.0, -31.0)
		]),
		Color("#8c6441"), Color("#4b3527"), 1.4
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(8.0, -39.0), Vector2(1.0, -31.0), Vector2(10.0, -18.0),
			Vector2(16.0, -31.0)
		]),
		Color("#8c6441"), Color("#4b3527"), 1.4
	)

	# Loose sleeves, green wrists and large hanging hands.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-21.0, -34.0), Vector2(-28.0, -27.0), Vector2(-29.0, -10.0),
			Vector2(-22.0, -5.0), Vector2(-15.0, -13.0), Vector2(-15.0, -29.0)
		]),
		Color("#765235"), Color("#38291f"), 2.0
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(18.0, -32.0), Vector2(26.0, -24.0), Vector2(25.0, -7.0),
			Vector2(18.0, -2.0), Vector2(12.0, -12.0), Vector2(12.0, -28.0)
		]),
		Color("#765235"), Color("#38291f"), 2.0
	)
	draw_line(Vector2(-24.0, -8.0), Vector2(-29.0, 3.0), Color("#7d8872"), 5.0)
	draw_line(Vector2(20.0, -6.0), Vector2(25.0, 6.0), Color("#7d8872"), 5.0)
	_draw_zombie_hand(Vector2(-31.0, 5.0), -1.0)
	_draw_zombie_hand(Vector2(26.0, 8.0), 1.0)

	# Giant head leans forward over the shoulders, with a squared cheek and jutting chin.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-36.0, -50.0), Vector2(-34.0, -70.0), Vector2(-24.0, -85.0),
			Vector2(-8.0, -91.0), Vector2(8.0, -86.0), Vector2(19.0, -73.0),
			Vector2(20.0, -56.0), Vector2(14.0, -43.0), Vector2(8.0, -31.0),
			Vector2(-10.0, -27.0), Vector2(-25.0, -34.0), Vector2(-34.0, -42.0)
		]),
		Color("#a1aa91"), Color("#3d4738"), 3.2
	)
	# A separate jaw plane and cheek crease give the face the same angular silhouette.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-34.0, -47.0), Vector2(-21.0, -43.0), Vector2(-5.0, -45.0),
			Vector2(11.0, -40.0), Vector2(8.0, -29.0), Vector2(-9.0, -26.0),
			Vector2(-25.0, -32.0), Vector2(-34.0, -39.0)
		]),
		Color("#8c987f"), Color("#59644e"), 1.6
	)
	_draw_zombie_ellipse(Vector2(15.0, -57.0), 5.0, 8.0, Color("#858f7a"), Color("#46513f"), 1.8)

	# Forehead wrinkles, sloping brow and a few sparse hairs.
	draw_line(Vector2(-29.0, -74.0), Vector2(-16.0, -79.0), Color("#5d6953"), 2.0)
	draw_line(Vector2(-21.0, -69.0), Vector2(-8.0, -73.0), Color("#5d6953"), 1.5)
	draw_line(Vector2(4.0, -80.0), Vector2(15.0, -74.0), Color("#5d6953"), 1.6)
	draw_line(Vector2(-30.0, -64.0), Vector2(-14.0, -68.0), Color("#4b5743"), 3.0)
	draw_line(Vector2(-12.0, -70.0), Vector2(1.0, -71.0), Color("#4b5743"), 3.3)
	draw_line(Vector2(-29.0, -86.0), Vector2(-33.0, -92.0), Color("#242a21"), 2.0)
	draw_line(Vector2(-12.0, -90.0), Vector2(-13.0, -95.0), Color("#242a21"), 2.0)
	draw_line(Vector2(7.0, -88.0), Vector2(11.0, -93.0), Color("#242a21"), 2.0)

	# Uneven, oversized yellow eyes in dark sockets.
	_draw_zombie_ellipse(Vector2(-25.0, -62.0), 8.6, 9.2, Color("#343d31"), Color("#242b22"), 2.0)
	_draw_zombie_ellipse(Vector2(-25.0, -62.0), 6.5, 7.1, Color("#f5f0bb"), Color("#c2bc8b"), 0.9)
	_draw_zombie_ellipse(Vector2(-23.0, -63.0), 1.7, 1.8, Color("#11150f"), Color("#11150f"), 0.0)
	_draw_zombie_ellipse(Vector2(-5.0, -66.0), 13.0, 14.5, Color("#30392e"), Color("#22291f"), 2.4)
	_draw_zombie_ellipse(Vector2(-5.0, -66.0), 10.4, 12.0, Color("#fff3c3"), Color("#b9b38c"), 1.0)
	_draw_zombie_ellipse(Vector2(-2.0, -66.0), 2.2, 2.3, Color("#11150f"), Color("#11150f"), 0.0)
	_draw_zombie_ellipse(Vector2(-8.0, -73.0), 2.8, 3.4, Color("#fffce4"), Color("#fffce4"), 0.0)

	# Crooked nose and a wide, unmistakably open mouth.
	_draw_zombie_ellipse(Vector2(-18.0, -50.0), 2.5, 3.6, Color("#30372d"), Color("#30372d"), 0.0, -0.35)
	_draw_zombie_ellipse(Vector2(-10.0, -49.0), 1.8, 2.8, Color("#30372d"), Color("#30372d"), 0.0, -0.35)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-34.0, -46.0), Vector2(-22.0, -43.0), Vector2(-8.0, -45.0),
			Vector2(5.0, -41.0), Vector2(9.0, -34.0), Vector2(3.0, -26.0),
			Vector2(-14.0, -24.0), Vector2(-28.0, -29.0), Vector2(-36.0, -37.0)
		]),
		Color("#35212a"), Color("#27231d"), 2.2
	)
	# Ragged upper teeth and lower teeth.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-32.0, -43.0), Vector2(-26.0, -42.0), Vector2(-26.0, -35.0),
			Vector2(-31.0, -35.0)
		]),
		Color("#e4dec8"), Color("#776f5c"), 0.8
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-18.0, -43.0), Vector2(-11.0, -44.0), Vector2(-12.0, -37.0),
			Vector2(-18.0, -37.0)
		]),
		Color("#e4dec8"), Color("#776f5c"), 0.8
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-7.0, -42.0), Vector2(0.0, -40.0), Vector2(-1.0, -34.0),
			Vector2(-7.0, -35.0)
		]),
		Color("#ddd6c0"), Color("#776f5c"), 0.8
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-24.0, -30.0), Vector2(-18.0, -29.0), Vector2(-17.0, -25.0),
			Vector2(-23.0, -26.0)
		]),
		Color("#d8d1ba"), Color("#776f5c"), 0.8
	)
	_draw_zombie_ellipse(Vector2(-16.0, -27.0), 6.0, 2.8, Color("#ad5960"), Color("#71353e"), 0.8)
	# Chin edge and cheek creases finish the expression.
	draw_line(Vector2(-31.0, -31.0), Vector2(-18.0, -25.0), Color("#616c56"), 2.0)
	draw_line(Vector2(7.0, -42.0), Vector2(12.0, -47.0), Color("#58634d"), 1.6)


func _draw_zombie_polygon(points: PackedVector2Array, fill: Color, outline: Color, line_width: float) -> void:
	draw_colored_polygon(points, fill)
	if line_width > 0.0:
		for point_index in range(points.size()):
			draw_line(points[point_index], points[(point_index + 1) % points.size()], outline, line_width)


func _draw_zombie_ellipse(
	center: Vector2,
	radius_x: float,
	radius_y: float,
	fill: Color,
	outline: Color,
	line_width: float,
	rotation: float = 0.0
) -> void:
	var points := PackedVector2Array()
	for point_index in range(24):
		var angle := TAU * float(point_index) / 24.0
		points.append(center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y).rotated(rotation))
	draw_colored_polygon(points, fill)
	if line_width > 0.0:
		for point_index in range(points.size()):
			draw_line(points[point_index], points[(point_index + 1) % points.size()], outline, line_width)


func _draw_zombie_hand(center: Vector2, direction: float) -> void:
	var skin := Color("#78846d")
	var dark := Color("#3d4d3d")
	_draw_zombie_ellipse(center, 4.4, 5.0, skin, dark, 1.2)
	for finger_index in range(3):
		var offset := float(finger_index) - 1.0
		var start := center + Vector2(direction * 2.0, offset * 2.4)
		var middle := start + Vector2(direction * 3.0, offset * 2.2 + 3.0)
		var finish := middle + Vector2(direction * 1.0, 3.0)
		draw_line(start, middle, skin, 2.1)
		draw_line(middle, finish, skin, 1.7)
		draw_line(middle, finish, dark, 0.7)
