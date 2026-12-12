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
	# The rendered reference is a tall, left-facing zombie: oversized grey-green
	# head, huge uneven eyes, open jaw, brown jacket, striped tie, blue trousers.
	_draw_zombie_ellipse(Vector2(1.0, 38.0), 22.0, 4.0, Color(0.08, 0.12, 0.08, 0.22), Color(0.0, 0.0, 0.0, 0.0), 0.0)

	# Rear leg and forward leg, both in torn navy trousers.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-1.0, 4.0), Vector2(11.0, 5.0), Vector2(15.0, 25.0),
			Vector2(10.0, 34.0), Vector2(1.0, 31.0), Vector2(-4.0, 15.0)
		]),
		Color("#26365d"), Color("#121d3b"), 2.0
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-13.0, 3.0), Vector2(-1.0, 7.0), Vector2(-6.0, 26.0),
			Vector2(-16.0, 34.0), Vector2(-23.0, 29.0), Vector2(-17.0, 17.0)
		]),
		Color("#304574"), Color("#18274a"), 2.0
	)
	# Jagged trouser cuffs.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-17.0, 24.0), Vector2(-8.0, 27.0), Vector2(-10.0, 33.0),
			Vector2(-16.0, 31.0), Vector2(-21.0, 35.0), Vector2(-24.0, 30.0)
		]),
		Color("#1d2c51"), Color("#111b37"), 1.5
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(4.0, 25.0), Vector2(14.0, 24.0), Vector2(18.0, 31.0),
			Vector2(11.0, 34.0), Vector2(6.0, 30.0), Vector2(1.0, 33.0)
		]),
		Color("#1d2c51"), Color("#111b37"), 1.5
	)

	# Big brown shoes with thick soles and rounded toes pointing toward the lawn.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-25.0, 29.0), Vector2(-13.0, 29.0), Vector2(-7.0, 33.0),
			Vector2(-9.0, 39.0), Vector2(-31.0, 39.0), Vector2(-34.0, 35.0)
		]),
		Color("#725032"), Color("#34291f"), 2.5
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(4.0, 29.0), Vector2(15.0, 29.0), Vector2(25.0, 34.0),
			Vector2(24.0, 39.0), Vector2(3.0, 39.0), Vector2(0.0, 35.0)
		]),
		Color("#805b36"), Color("#34291f"), 2.5
	)
	draw_line(Vector2(-31.0, 37.0), Vector2(-9.0, 37.0), Color("#201d1a"), 2.0)
	draw_line(Vector2(3.0, 37.0), Vector2(24.0, 37.0), Color("#201d1a"), 2.0)
	draw_line(Vector2(-26.0, 32.0), Vector2(-15.0, 32.0), Color("#a17a4d"), 1.5)
	draw_line(Vector2(7.0, 32.0), Vector2(18.0, 33.0), Color("#a17a4d"), 1.5)

	# Jacket body, broad shoulders and ragged lower edge.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-18.0, -31.0), Vector2(-8.0, -39.0), Vector2(8.0, -38.0),
			Vector2(19.0, -30.0), Vector2(18.0, -10.0), Vector2(22.0, 5.0),
			Vector2(12.0, 14.0), Vector2(3.0, 12.0), Vector2(-7.0, 16.0),
			Vector2(-19.0, 11.0), Vector2(-17.0, -4.0), Vector2(-24.0, -18.0)
		]),
		Color("#69452c"), Color("#35271e"), 2.8
	)
	# Warm jacket panels and creases.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(5.0, -35.0), Vector2(16.0, -29.0), Vector2(14.0, -2.0),
			Vector2(18.0, 8.0), Vector2(9.0, 12.0), Vector2(1.0, -8.0)
		]),
		Color("#805737"), Color("#4a3527"), 1.5
	)
	draw_line(Vector2(-14.0, -24.0), Vector2(-7.0, -8.0), Color("#986d45"), 2.0)
	draw_line(Vector2(11.0, -20.0), Vector2(4.0, -2.0), Color("#4a3527"), 2.0)
	draw_line(Vector2(14.0, 3.0), Vector2(8.0, 9.0), Color("#3b2b22"), 2.0)

	# White shirt collar and long red tie.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-9.0, -34.0), Vector2(-1.0, -27.0), Vector2(5.0, -35.0),
			Vector2(1.0, -39.0), Vector2(-6.0, -39.0)
		]),
		Color("#d9d6c3"), Color("#77766a"), 1.1
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-4.0, -32.0), Vector2(3.0, -32.0), Vector2(1.0, -17.0),
			Vector2(5.0, -5.0), Vector2(-1.0, 1.0), Vector2(-8.0, -9.0),
			Vector2(-5.0, -20.0)
		]),
		Color("#a9222a"), Color("#591b25"), 1.4
	)
	for stripe_y in [-24.0, -16.0, -8.0]:
		draw_line(Vector2(-4.7, stripe_y), Vector2(0.4, stripe_y + 3.0), Color("#f0e7d3"), 2.1)

	# Dangling jacket sleeves, thin green forearms and long bony hands.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-17.0, -29.0), Vector2(-23.0, -23.0), Vector2(-25.0, -8.0),
			Vector2(-19.0, -3.0), Vector2(-13.0, -11.0), Vector2(-11.0, -25.0)
		]),
		Color("#765033"), Color("#3d2c22"), 2.0
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(15.0, -28.0), Vector2(22.0, -21.0), Vector2(21.0, -7.0),
			Vector2(15.0, -2.0), Vector2(10.0, -11.0), Vector2(10.0, -24.0)
		]),
		Color("#755034"), Color("#3d2c22"), 2.0
	)
	# Left arm and fingers.
	draw_line(Vector2(-22.0, -8.0), Vector2(-27.0, 2.0), Color("#74816a"), 5.0)
	draw_line(Vector2(-27.0, 2.0), Vector2(-31.0, 8.0), Color("#596c59"), 1.5)
	_draw_zombie_hand(Vector2(-29.0, 4.0), -1.0)
	# Right arm and fingers.
	draw_line(Vector2(17.0, -7.0), Vector2(23.0, 4.0), Color("#74816a"), 5.0)
	draw_line(Vector2(23.0, 4.0), Vector2(27.0, 9.0), Color("#596c59"), 1.5)
	_draw_zombie_hand(Vector2(25.0, 6.0), 1.0)

	# Huge lopsided skull, with a sloped forehead and jutting jaw.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-29.0, -48.0), Vector2(-26.0, -63.0), Vector2(-14.0, -72.0),
			Vector2(3.0, -72.0), Vector2(15.0, -63.0), Vector2(18.0, -50.0),
			Vector2(14.0, -39.0), Vector2(9.0, -28.0), Vector2(-12.0, -27.0),
			Vector2(-23.0, -34.0), Vector2(-31.0, -42.0)
		]),
		Color("#9ba58a"), Color("#3c4437"), 3.0
	)
	# Brow ridge, forehead wrinkles, cheek and jaw planes.
	draw_line(Vector2(-26.0, -61.0), Vector2(-12.0, -65.0), Color("#59644e"), 2.0)
	draw_line(Vector2(-19.0, -57.0), Vector2(-8.0, -60.0), Color("#59644e"), 1.5)
	draw_line(Vector2(4.0, -64.0), Vector2(14.0, -59.0), Color("#59644e"), 1.7)
	draw_line(Vector2(12.0, -48.0), Vector2(17.0, -41.0), Color("#59644e"), 2.0)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-26.0, -39.0), Vector2(-11.0, -35.0), Vector2(8.0, -38.0),
			Vector2(11.0, -30.0), Vector2(1.0, -25.0), Vector2(-18.0, -28.0)
		]),
		Color("#7f8c76"), Color("#495346"), 1.7
	)

	# Enormous uneven eyes: the far eye is smaller, the nearer eye bulges.
	_draw_zombie_ellipse(Vector2(-20.0, -52.0), 7.5, 8.0, Color("#384034"), Color("#222a23"), 2.0)
	_draw_zombie_ellipse(Vector2(-20.5, -52.0), 5.6, 6.0, Color("#f1edb2"), Color("#aaa98a"), 1.0)
	_draw_zombie_ellipse(Vector2(-19.0, -52.0), 1.6, 1.7, Color("#171b15"), Color("#171b15"), 0.0)
	_draw_zombie_ellipse(Vector2(-2.0, -54.0), 11.7, 13.0, Color("#3a4132"), Color("#20281f"), 2.2)
	_draw_zombie_ellipse(Vector2(-2.0, -54.0), 9.3, 10.5, Color("#fbf2c0"), Color("#b4ae85"), 1.0)
	_draw_zombie_ellipse(Vector2(0.0, -54.0), 2.0, 2.0, Color("#11150f"), Color("#11150f"), 0.0)
	_draw_zombie_ellipse(Vector2(-5.0, -60.0), 2.5, 3.0, Color("#fffbe0"), Color("#fffbe0"), 0.0)

	# Sunken nose, open mouth, crooked teeth and tongue.
	_draw_zombie_ellipse(Vector2(-15.0, -42.0), 2.1, 3.0, Color("#30372d"), Color("#30372d"), 0.0, -0.35)
	_draw_zombie_ellipse(Vector2(-8.0, -42.0), 1.6, 2.2, Color("#30372d"), Color("#30372d"), 0.0, -0.35)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-25.0, -37.0), Vector2(-12.0, -34.0), Vector2(0.0, -36.0),
			Vector2(5.0, -31.0), Vector2(1.0, -24.0), Vector2(-17.0, -24.0),
			Vector2(-26.0, -29.0)
		]),
		Color("#39242b"), Color("#27221e"), 2.0
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-21.0, -35.0), Vector2(-14.0, -34.0), Vector2(-13.0, -29.0),
			Vector2(-19.0, -29.0)
		]),
		Color("#e6dfc7"), Color("#796f5d"), 0.8
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-8.0, -34.0), Vector2(-2.0, -34.0), Vector2(-3.0, -29.0),
			Vector2(-9.0, -29.0)
		]),
		Color("#d9d2bc"), Color("#796f5d"), 0.8
	)
	_draw_zombie_ellipse(Vector2(-12.0, -26.0), 5.0, 2.4, Color("#a94e58"), Color("#74343c"), 0.8)

	# Few sparse black hair tufts finish the silhouette.
	draw_line(Vector2(-20.0, -69.0), Vector2(-24.0, -74.0), Color("#252a22"), 2.0)
	draw_line(Vector2(-8.0, -72.0), Vector2(-9.0, -77.0), Color("#252a22"), 2.0)
	draw_line(Vector2(8.0, -68.0), Vector2(11.0, -73.0), Color("#252a22"), 2.0)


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
