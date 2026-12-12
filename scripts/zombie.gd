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
	var jacket := Color("#687a78")

	# Legs and shoes.
	draw_line(Vector2(-7.0, 10.0), Vector2(-10.0, 27.0), Color("#363d4b"), 7.0)
	draw_line(Vector2(7.0, 10.0), Vector2(10.0, 27.0), Color("#363d4b"), 7.0)
	draw_line(Vector2(-10.0, 27.0), Vector2(-16.0, 29.0), Color("#292d38"), 6.0)
	draw_line(Vector2(10.0, 27.0), Vector2(16.0, 29.0), Color("#292d38"), 6.0)

	# Jacket, crooked arms, and tie.
	draw_rect(Rect2(-14.0, -17.0, 28.0, 31.0), jacket, true)
	draw_line(Vector2(-12.0, -10.0), Vector2(-24.0, 1.0), jacket, 7.0)
	draw_line(Vector2(12.0, -10.0), Vector2(23.0, 0.0), jacket, 7.0)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-3.0, -14.0),
			Vector2(3.0, -14.0),
			Vector2(1.0, 2.0),
			Vector2(-1.0, 2.0)
		]),
		Color("#a33f3d")
	)

	# Head and facial details.
	draw_circle(Vector2(0.0, -30.0), 15.0, Color("#a4aa8b"))
	draw_rect(Rect2(-12.0, -47.0, 24.0, 5.0), Color("#77756b"), true)
	draw_circle(Vector2(-5.0, -32.0), 2.0, Color("#292c24"))
	draw_circle(Vector2(5.0, -32.0), 2.0, Color("#292c24"))
	draw_line(Vector2(-4.0, -23.0), Vector2(4.0, -22.0), Color("#51483b"), 2.0)
