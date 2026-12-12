extends Node2D
## Basic lane-following zombie with a simple bite behavior and procedural look.

signal reached_house
signal flag_boost_requested(lane_index: int, boost_multiplier: float, boost_duration: float)

@export_enum("Basic Zombie", "Conehead Zombie", "Buckethead Zombie", "Flag Zombie", "Rally Zombie", "Brickhead Zombie", "Imp") var zombie_type: int = 0
@export_range(0, 19, 1) var lane_index: int = 0
@export var speed: float = 24.0
@export var health: float = 200.0
@export var exit_x: float = -60.0

var _armor_health: float = 0.0
var _armor_max_health: float = 0.0
var _speed_boost_multiplier: float = 1.0
var _speed_boost_remaining: float = 0.0
var _flag_swing_clock: float = 7.0
var _flag_swing_remaining: float = 0.0
var _flag_swing_active: bool = false
var _target_plant: Node2D
var _bite_clock: float = 0.55
var _hit_flash: float = 0.0
var _animation_time: float = 0.0
var _walk_phase: float = 0.0
var _bite_amount: float = 0.0


func _ready() -> void:
	match zombie_type:
		1:
			_armor_health = 360.0
		2:
			_armor_health = 1100.0
		4:
			health = 260.0
			_flag_swing_clock = randf_range(5.5, 6.5)
		5:
			_armor_health = 2000.0
		6:
			health = 100.0
	_armor_max_health = _armor_health
	if zombie_type == 3:
		_flag_swing_clock = randf_range(6.0, 8.0)
	add_to_group("zombies")
	queue_redraw()


static func name_for_type(value: int) -> String:
	match value:
		1:
			return "Conehead Zombie"
		2:
			return "Buckethead Zombie"
		3:
			return "Flag Zombie"
		4:
			return "Rally Zombie"
		5:
			return "Brickhead Zombie"
		6:
			return "Imp"
	return "Basic Zombie"


func _process(delta: float) -> void:
	_animation_time += delta

	if _speed_boost_remaining > 0.0:
		_speed_boost_remaining = maxf(_speed_boost_remaining - delta, 0.0)
		if _speed_boost_remaining <= 0.0:
			_speed_boost_multiplier = 1.0

	if zombie_type == 3 or zombie_type == 4:
		if _flag_swing_active:
			_flag_swing_remaining -= delta
			if _flag_swing_remaining <= 0.0:
				_flag_swing_active = false
				var rally_multiplier := 2.0 if zombie_type == 4 else 1.5
				var rally_duration := 6.0 if zombie_type == 4 else 5.0
				flag_boost_requested.emit(lane_index, rally_multiplier, rally_duration)
				_flag_swing_clock = randf_range(5.5, 6.5) if zombie_type == 4 else randf_range(7.0, 9.0)
		else:
			_flag_swing_clock -= delta
			if _flag_swing_clock <= 0.0:
				_flag_swing_active = true
				_flag_swing_remaining = 1.0 if zombie_type == 4 else 1.1

	var is_flag_swinging := (zombie_type == 3 or zombie_type == 4) and _flag_swing_active
	var is_biting := is_instance_valid(_target_plant)

	if is_flag_swinging:
		# The flag zombie plants his feet for the rally animation and ignores
		# plant biting until the lane-wide speed buff is issued.
		_bite_amount = 0.0
	elif is_biting:
		_bite_clock -= delta
		if _bite_clock <= 0.0:
			if _target_plant.has_method("take_damage"):
				_target_plant.call("take_damage", 60.0)
			_bite_clock = 0.85
		_bite_amount = (sin(_animation_time * 8.0) + 1.0) * 0.5
	else:
		_target_plant = null
		position.x -= speed * _speed_boost_multiplier * delta
		_bite_amount = move_toward(_bite_amount, 0.0, delta * 5.0)

	_walk_phase += delta * (5.0 + speed * _speed_boost_multiplier * 0.035)

	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta, 0.0)
		if _hit_flash <= 0.0:
			modulate = Color.WHITE

	if position.x <= exit_x:
		reached_house.emit()
		queue_free()
		return

	queue_redraw()


func set_target_plant(value: Node2D) -> void:
	if _target_plant == value:
		return
	_target_plant = value
	_bite_clock = 0.55


func take_damage(amount: float, is_exploder_damage: bool = false) -> void:
	var remaining_damage := maxf(amount, 0.0)
	if _armor_health > 0.0:
		# Exploder damage gets the 1.5x bonus only while being absorbed by
		# headgear. Any overflow that reaches the zombie's body stays normal.
		var armor_multiplier := 1.5 if is_exploder_damage else 1.0
		var base_damage_to_break_armor := _armor_health / armor_multiplier
		var base_damage_absorbed := minf(remaining_damage, base_damage_to_break_armor)
		_armor_health = maxf(_armor_health - base_damage_absorbed * armor_multiplier, 0.0)
		remaining_damage -= base_damage_absorbed
	if remaining_damage > 0.0:
		health -= remaining_damage

	_hit_flash = 0.12
	# Node2D.modulate affects every part of the zombie, not just its jacket.
	modulate = Color("#fff0d0")
	if health <= 0.0:
		queue_free()
	else:
		queue_redraw()


func apply_knockback(distance: float) -> void:
	# Push the zombie away from the house, interrupting its current bite.
	position.x += maxf(distance, 0.0)
	_target_plant = null
	_bite_clock = 0.55
	_bite_amount = 0.0
	queue_redraw()


func apply_speed_boost(multiplier: float, duration: float) -> void:
	_speed_boost_multiplier = maxf(_speed_boost_multiplier, multiplier)
	_speed_boost_remaining = maxf(_speed_boost_remaining, duration)
	queue_redraw()


func _draw() -> void:
	# A smaller, friendlier-cartoon zombie that shares the plants' rounded
	# silhouettes, clean outlines, and mostly flat colors.
	_draw_zombie_ellipse(Vector2(0.0, 35.0), 19.0, 4.0, Color(0.06, 0.09, 0.06, 0.20), Color(0.0, 0.0, 0.0, 0.0), 0.0)
	if zombie_type == 3:
		_draw_flag_banner(false)
	elif zombie_type == 4:
		_draw_flag_banner(true)

	# Keep the ground shadow stationary beneath the moving feet.
	var is_imp := zombie_type == 6
	if is_imp:
		# Draw the Imp smaller while lowering its local origin so its feet still
		# touch the same ground line as the other zombies.
		draw_set_transform(Vector2(0.0, 13.3), 0.0, Vector2(0.62, 0.62))
	var is_walking := not is_instance_valid(_target_plant) and not _flag_swing_active
	var gait := sin(_walk_phase) if is_walking else 0.0
	var left_stride := gait * 4.0
	var right_stride := -gait * 4.0
	var left_lift := maxf(gait, 0.0) * 3.0
	var right_lift := maxf(-gait, 0.0) * 3.0

	# Keep the torso at a steady height. The leg joints provide the walking
	# motion, rather than bobbing the entire zombie up and down.
	# Alternating feet give the zombie a clear, simple shuffling gait.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-12.0, 1.0), Vector2(-2.0, 2.0),
			Vector2(-5.0 + left_stride, 25.0 - left_lift),
			Vector2(-12.0 + left_stride, 29.0 - left_lift),
			Vector2(-18.0 + left_stride, 24.0 - left_lift)
		]),
		Color("#3f5684"), Color("#354b70"), 2.0
	)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(2.0, 2.0), Vector2(13.0, 0.0),
			Vector2(18.0 + right_stride, 22.0 - right_lift),
			Vector2(13.0 + right_stride, 29.0 - right_lift),
			Vector2(6.0 + right_stride, 25.0 - right_lift)
		]),
		Color("#465b8a"), Color("#354b70"), 2.0
	)
	_draw_zombie_ellipse(Vector2(-17.0 + left_stride, 29.0 - left_lift), 11.0, 5.5, Color("#7b5737"), Color("#3d3528"), 2.0)
	_draw_zombie_ellipse(Vector2(11.0 + right_stride, 29.0 - right_lift), 11.0, 5.5, Color("#87603a"), Color("#3d3528"), 2.0)
	draw_line(Vector2(-25.0 + left_stride, 31.0 - left_lift), Vector2(-8.0 + left_stride, 31.0 - left_lift), Color("#30291f"), 1.7)
	draw_line(Vector2(3.0 + right_stride, 31.0 - right_lift), Vector2(20.0 + right_stride, 31.0 - right_lift), Color("#30291f"), 1.7)

	# Rounded jacket body.
	var jacket_fill := Color("#a3373e") if is_imp else Color("#805a3a")
	var jacket_edge := Color("#702b32") if is_imp else Color("#48543e")
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-17.0, -36.0), Vector2(-10.0, -42.0), Vector2(8.0, -41.0),
			Vector2(17.0, -33.0), Vector2(18.0, -9.0), Vector2(14.0, 8.0),
			Vector2(4.0, 12.0), Vector2(-10.0, 10.0), Vector2(-18.0, 4.0),
			Vector2(-20.0, -15.0)
		]),
		jacket_fill, jacket_edge, 2.4
	)
	# Both arms remain visibly attached at the shoulders. Each one is drawn as
	# overlapping upper arm, forearm, wrist and hand segments with shared joints.
	var left_shoulder := Vector2(-13.0, -29.0)
	var right_shoulder := Vector2(13.0, -29.0)
	var left_elbow: Vector2
	var right_elbow: Vector2
	var left_wrist: Vector2
	var right_wrist: Vector2
	var left_hand: Vector2
	var right_hand: Vector2

	if (zombie_type == 3 or zombie_type == 4) and _flag_swing_active:
		# Raise both hands during the rally swing.
		var flag_swing := sin(_animation_time * 15.0) * 5.0
		left_elbow = Vector2(-22.0 - flag_swing * 0.35, -31.0)
		right_elbow = Vector2(18.0 + flag_swing * 0.35, -34.0)
		left_wrist = Vector2(-32.0 - flag_swing, -22.0 - absf(flag_swing) * 0.2)
		right_wrist = Vector2(23.0 + flag_swing, -31.0 - absf(flag_swing) * 0.25)
		left_hand = Vector2(-34.0 - flag_swing, -13.0)
		right_hand = Vector2(18.0 + flag_swing, -39.0 - absf(flag_swing) * 0.3)
	elif zombie_type == 3 or zombie_type == 4:
		# Keep one hand clamped around the flag pole while shuffling.
		var arm_swing := gait * 3.0
		left_elbow = Vector2(-21.0 - arm_swing * 0.4, -23.0)
		left_wrist = Vector2(-29.0 - arm_swing * 0.5, -13.0)
		left_hand = Vector2(-31.0 - arm_swing * 0.5, -6.0)
		right_elbow = Vector2(17.0 + arm_swing * 0.3, -19.0)
		right_wrist = Vector2(22.0 + arm_swing * 0.5, -8.0)
		right_hand = Vector2(23.0 + arm_swing * 0.5, 5.0)
	elif is_walking:
		var arm_swing := gait * 5.0
		left_elbow = Vector2(-17.0 - arm_swing * 0.55, -20.0)
		right_elbow = Vector2(17.0 + arm_swing * 0.55, -19.0)
		left_wrist = Vector2(-21.0 - arm_swing, -9.0)
		right_wrist = Vector2(21.0 + arm_swing, -8.0)
		left_hand = Vector2(-23.0 - arm_swing, 5.0)
		right_hand = Vector2(23.0 + arm_swing, 6.0)
	else:
		# Alternate the reach so the zombie repeatedly grabs and pulls at the plant.
		var left_reach := 0.48 + _bite_amount * 0.52
		var right_reach := 0.48 + (1.0 - _bite_amount) * 0.52
		left_elbow = Vector2(lerpf(-17.0, -27.0, left_reach), lerpf(-20.0, -25.0, left_reach))
		right_elbow = Vector2(lerpf(17.0, -14.0, right_reach), lerpf(-19.0, -25.0, right_reach))
		left_wrist = Vector2(lerpf(-21.0, -38.0, left_reach), lerpf(-9.0, -31.0, left_reach))
		right_wrist = Vector2(lerpf(21.0, -34.0, right_reach), lerpf(-8.0, -32.0, right_reach))
		left_hand = Vector2(lerpf(-23.0, -43.0, left_reach), lerpf(5.0, -37.0, left_reach))
		right_hand = Vector2(lerpf(23.0, -40.0, right_reach), lerpf(6.0, -38.0, right_reach))

	_draw_zombie_arm(left_shoulder, left_elbow, left_wrist, left_hand)
	_draw_zombie_arm(right_shoulder, right_elbow, right_wrist, right_hand)

	# Regular zombies wear a shirt collar and tie; the Imp has a plain red shirt.
	if not is_imp:
		_draw_zombie_polygon(
			PackedVector2Array([
				Vector2(-8.0, -39.0), Vector2(-1.0, -31.0), Vector2(6.0, -39.0),
				Vector2(2.0, -44.0), Vector2(-5.0, -44.0)
			]),
			Color("#e4e1d0"), Color("#8c8d7b"), 1.0
		)
		_draw_zombie_polygon(
			PackedVector2Array([
				Vector2(-4.0, -34.0), Vector2(3.0, -34.0), Vector2(2.0, -18.0),
				Vector2(5.0, -7.0), Vector2(-1.0, -2.0), Vector2(-7.0, -9.0),
				Vector2(-5.0, -20.0)
			]),
			Color("#b53c42"), Color("#6c2b32"), 1.2
		)
		for stripe_y in [-26.0, -18.0, -10.0]:
			draw_line(Vector2(-4.0, stripe_y), Vector2(1.0, stripe_y + 2.5), Color("#f3ead8"), 1.8)

	# One large, round head with a slightly jutting left-facing jaw.
	_draw_zombie_ellipse(Vector2(-3.0, -55.0), 23.0, 25.0, Color("#a5b38e"), Color("#465641"), 2.8)
	# A single soft highlight instead of lots of dark wrinkles and facets.
	_draw_zombie_ellipse(Vector2(-12.0, -68.0), 8.0, 3.0, Color("#c0cba4"), Color("#c0cba4"), 0.0, -0.3)

	# Two expressive eyes, intentionally uneven but clean and readable.
	_draw_zombie_ellipse(Vector2(-19.0, -59.0), 7.8, 8.4, Color("#546047"), Color("#3f503a"), 1.5)
	_draw_zombie_ellipse(Vector2(-19.0, -59.0), 6.2, 6.9, Color("#f3efc0"), Color("#c2bf93"), 0.8)
	_draw_zombie_ellipse(Vector2(-17.5, -59.0), 1.7, 1.9, Color("#182018"), Color("#182018"), 0.0)
	_draw_zombie_ellipse(Vector2(-3.0, -61.0), 9.7, 10.6, Color("#536046"), Color("#3e4c39"), 1.7)
	_draw_zombie_ellipse(Vector2(-3.0, -61.0), 7.9, 8.9, Color("#f8f0c4"), Color("#c2bd8f"), 0.8)
	_draw_zombie_ellipse(Vector2(-1.5, -61.5), 1.9, 2.0, Color("#182018"), Color("#182018"), 0.0)
	_draw_zombie_ellipse(Vector2(-5.2, -66.5), 1.8, 2.0, Color.WHITE, Color.WHITE, 0.0)

	# The mouth sits well inside the round head silhouette, not on the jaw edge.
	_draw_zombie_ellipse(Vector2(-21.0, -47.0), 1.6, 2.0, Color("#485640"), Color("#485640"), 0.0)
	_draw_zombie_ellipse(Vector2(-16.0, -47.0), 1.4, 1.8, Color("#485640"), Color("#485640"), 0.0)
	var mouth_height := lerpf(3.0, 6.2, _bite_amount)
	_draw_zombie_ellipse(Vector2(-14.0, -40.0), 6.6, mouth_height, Color("#39252a"), Color("#39252a"), 0.0)
	# A short upper tooth and tiny tongue remain completely inside the mouth.
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(-18.2, -43.2), Vector2(-14.8, -43.2),
			Vector2(-14.8, -40.7), Vector2(-17.8, -40.7)
		]),
		Color("#e7e0ca"), Color("#e7e0ca"), 0.0
	)
	_draw_zombie_ellipse(Vector2(-11.8, -38.1), 2.4, 1.0, Color("#b75d63"), Color("#b75d63"), 0.0)

	# A few hair tufts keep the silhouette lively without cluttering it.
	draw_line(Vector2(-19.0, -77.0), Vector2(-23.0, -82.0), Color("#354033"), 2.2)
	draw_line(Vector2(-5.0, -80.0), Vector2(-6.0, -84.0), Color("#354033"), 2.2)
	if _armor_health > 0.0:
		_draw_headgear()
	if is_imp:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_flag_banner(is_rally: bool = false) -> void:
	# Based on References/Zombies/FlagZombie.png: a tall wooden pole and a
	# rippling red brain banner, kept behind the zombie's body and gripping hand.
	var wave_phase := _animation_time * 4.5 + (0.9 if _flag_swing_active else 0.0)
	var swing_motion := sin(_animation_time * 15.0) * 5.0 if _flag_swing_active else 0.0
	var wave := sin(wave_phase) * (7.0 if _flag_swing_active else 4.0)
	var lower_wave := sin(wave_phase - 0.8) * (5.0 if _flag_swing_active else 3.0)
	var grip_sway := sin(_animation_time * 15.0) * 5.0 if _flag_swing_active else sin(_walk_phase) * 1.5
	var pole_bottom := Vector2(-31.0 - grip_sway, -13.0 if _flag_swing_active else -6.0)
	var pole_top := Vector2(-9.0 + swing_motion * 0.45, -145.0)
	draw_line(pole_bottom + Vector2(2.0, 0.0), pole_top + Vector2(2.0, 0.0), Color("#342319"), 9.0)
	draw_line(pole_bottom, pole_top, Color("#704522"), 6.0)
	draw_line(pole_bottom + Vector2(-1.0, 0.0), pole_top + Vector2(-1.0, 0.0), Color("#b7894d"), 1.8)

	var banner := PackedVector2Array([
		Vector2(-9.0 + swing_motion * 0.45, -137.0),
		Vector2(13.0 + swing_motion * 0.60, -145.0 + wave * 0.35),
		Vector2(43.0 + swing_motion, -140.0 + wave),
		Vector2(53.0 + swing_motion, -129.0 + lower_wave),
		Vector2(49.0 + swing_motion * 0.75, -98.0 + lower_wave * 0.6),
		Vector2(22.0 + swing_motion * 0.35, -91.0 + wave * 0.45),
		Vector2(-6.0 + swing_motion * 0.15, -96.0)
	])
	var banner_fill := Color("#58317d") if is_rally else Color("#d20f1b")
	var banner_outline := Color("#e8aa35") if is_rally else Color("#71101a")
	draw_colored_polygon(banner, banner_fill)
	for point_index in range(banner.size()):
		draw_line(banner[point_index], banner[(point_index + 1) % banner.size()], banner_outline, 4.0 if is_rally else 2.6)
	draw_line(Vector2(-5.0, -132.0), Vector2(16.0, -139.0 + wave * 0.35), Color("#ffcf63") if is_rally else Color("#ff6070"), 3.0)
	draw_line(Vector2(16.0, -139.0 + wave * 0.35), Vector2(43.0, -134.0 + wave), Color("#ffcf63") if is_rally else Color("#ff6070"), 2.0)
	if is_rally:
		# The Rally banner uses the gold double-chevron shown in its reference.
		_draw_zombie_polygon(
			PackedVector2Array([
				Vector2(0.0, -106.0), Vector2(13.0, -98.0),
				Vector2(0.0, -90.0), Vector2(6.0, -90.0),
				Vector2(22.0, -98.0), Vector2(6.0, -106.0)
			]),
			Color("#f3a52d"), Color("#8e5425"), 1.6
		)
		_draw_zombie_polygon(
			PackedVector2Array([
				Vector2(15.0, -106.0), Vector2(28.0, -98.0),
				Vector2(15.0, -90.0), Vector2(21.0, -90.0),
				Vector2(37.0, -98.0), Vector2(21.0, -106.0)
			]),
			Color("#f3a52d"), Color("#8e5425"), 1.6
		)

	# A compact cream brain emblem: connected lobes with a dark red fold line.
	var brain_center := Vector2(23.0, -116.0 + wave * 0.5)
	var brain_color := Color("#f4d5a3")
	var brain_outline := Color("#a85a4b")
	_draw_zombie_ellipse(brain_center + Vector2(-12.0, 1.0), 10.0, 11.0, brain_color, brain_outline, 1.8)
	_draw_zombie_ellipse(brain_center + Vector2(0.0, -4.0), 12.0, 13.0, brain_color, brain_outline, 1.8)
	_draw_zombie_ellipse(brain_center + Vector2(12.0, 1.0), 10.0, 11.0, brain_color, brain_outline, 1.8)
	_draw_zombie_ellipse(brain_center + Vector2(0.0, 8.0), 17.0, 8.0, brain_color, brain_outline, 1.8)
	draw_line(brain_center + Vector2(-1.0, -13.0), brain_center + Vector2(-4.0, -3.0), Color("#9a554a"), 1.6)
	draw_line(brain_center + Vector2(-4.0, -3.0), brain_center + Vector2(2.0, 2.0), Color("#9a554a"), 1.6)
	draw_line(brain_center + Vector2(2.0, 2.0), brain_center + Vector2(-1.0, 9.0), Color("#9a554a"), 1.6)
	draw_line(brain_center + Vector2(5.0, -9.0), brain_center + Vector2(9.0, -1.0), Color("#9a554a"), 1.4)


func _draw_headgear() -> void:
	var armor_ratio := clampf(_armor_health / maxf(_armor_max_health, 0.01), 0.0, 1.0)
	var moderately_damaged := armor_ratio <= 0.66
	var heavily_damaged := armor_ratio <= 0.33
	if zombie_type == 5:
		_draw_brickhead_armor(moderately_damaged, heavily_damaged)
	elif zombie_type == 1:
		# A bright traffic cone sits on the crown and remains until its armor
		# durability is exhausted.
		var cone: PackedVector2Array
		if heavily_damaged:
			# The upper third has broken away, leaving an uneven, jagged rim.
			cone = PackedVector2Array([
				Vector2(-25.0, -65.0), Vector2(-13.0, -88.0),
				Vector2(-7.0, -82.0), Vector2(-2.0, -99.0),
				Vector2(5.0, -91.0), Vector2(11.0, -99.0),
				Vector2(21.0, -65.0), Vector2(18.0, -60.0),
				Vector2(-23.0, -60.0)
			])
		elif moderately_damaged:
			# A crushed-in side and a small bite missing from the cone tip.
			cone = PackedVector2Array([
				Vector2(-25.0, -65.0), Vector2(-9.0, -111.0),
				Vector2(-2.0, -117.0), Vector2(2.0, -110.0),
				Vector2(8.0, -113.0), Vector2(21.0, -65.0),
				Vector2(18.0, -60.0), Vector2(-23.0, -60.0)
			])
		else:
			cone = PackedVector2Array([
				Vector2(-25.0, -65.0), Vector2(-3.0, -125.0),
				Vector2(21.0, -65.0), Vector2(18.0, -60.0),
				Vector2(-23.0, -60.0)
			])
		draw_colored_polygon(cone, Color("#ed8534"))
		for point_index in range(cone.size()):
			draw_line(cone[point_index], cone[(point_index + 1) % cone.size()], Color("#754526"), 2.0)
		draw_line(Vector2(-21.0, -72.0), Vector2(17.0, -72.0), Color("#fff0d0"), 4.0)
		if moderately_damaged:
			draw_line(Vector2(-9.0, -94.0), Vector2(-1.0, -86.0), Color("#8b3d28"), 2.2)
		if heavily_damaged:
			draw_line(Vector2(-1.0, -86.0), Vector2(7.0, -91.0), Color("#8b3d28"), 2.2)
		else:
			draw_line(Vector2(-10.0, -101.0), Vector2(5.0, -105.0), Color("#f8b45a"), 2.0)
	elif zombie_type == 2:
		# The bucket is a broad metal shell with a thick rolled rim.
		var bucket: PackedVector2Array
		if heavily_damaged:
			# Deep dents in the rim and a torn-out section on the right wall.
			bucket = PackedVector2Array([
				Vector2(-17.0, -116.0), Vector2(-9.0, -115.0),
				Vector2(-5.0, -109.0), Vector2(3.0, -113.0),
				Vector2(10.0, -116.0), Vector2(13.0, -116.0),
				Vector2(20.0, -85.0), Vector2(14.0, -82.0),
				Vector2(27.0, -64.0), Vector2(21.0, -58.0),
				Vector2(-27.0, -58.0), Vector2(-31.0, -64.0)
			])
		elif moderately_damaged:
			# The top rim is dented and the left edge is creased.
			bucket = PackedVector2Array([
				Vector2(-17.0, -116.0), Vector2(-9.0, -112.0),
				Vector2(-3.0, -116.0), Vector2(13.0, -116.0),
				Vector2(27.0, -64.0), Vector2(21.0, -58.0),
				Vector2(-27.0, -58.0), Vector2(-31.0, -64.0)
			])
		else:
			bucket = PackedVector2Array([
				Vector2(-17.0, -116.0), Vector2(13.0, -116.0),
				Vector2(27.0, -64.0), Vector2(21.0, -58.0),
				Vector2(-27.0, -58.0), Vector2(-31.0, -64.0)
			])
		draw_colored_polygon(bucket, Color("#9daeb3"))
		for point_index in range(bucket.size()):
			draw_line(bucket[point_index], bucket[(point_index + 1) % bucket.size()], Color("#3f5156"), 2.4)
		draw_line(Vector2(-29.0, -66.0), Vector2(25.0, -66.0), Color("#52666b"), 5.0)
		if moderately_damaged:
			draw_line(Vector2(-12.0, -108.0), Vector2(-3.0, -94.0), Color("#596b70"), 2.6)
		if heavily_damaged:
			draw_line(Vector2(-3.0, -94.0), Vector2(9.0, -104.0), Color("#596b70"), 2.6)
			draw_line(Vector2(17.0, -84.0), Vector2(23.0, -72.0), Color("#dce6e5"), 1.8)
		else:
			draw_line(Vector2(-14.0, -108.0), Vector2(8.0, -108.0), Color("#dce6e5"), 2.0)
		draw_arc(Vector2(-2.0, -116.0), 19.0, PI, TAU, 16, Color("#65777b"), 2.0, true)


func _draw_brickhead_armor(moderately_damaged: bool, heavily_damaged: bool) -> void:
	# Brickhead wears a stacked orange brick wall around the head, with a
	# narrow eye opening and a masonry hammer embedded in the upper course.
	var brick_fill := Color("#df5a1b")
	var brick_edge := Color("#6e2915")
	var mortar := Color("#65757a")
	# Upper course: missing blocks expose the intermediate and severe damage states.
	var top_bricks: Array[Rect2] = [
		Rect2(-33.0, -128.0, 23.0, 23.0),
		Rect2(-8.0, -130.0, 24.0, 25.0),
		Rect2(18.0, -126.0, 18.0, 21.0)
	]
	for brick_index in range(top_bricks.size()):
		if heavily_damaged and brick_index >= 1:
			continue
		if moderately_damaged and brick_index == 2:
			continue
		draw_rect(top_bricks[brick_index], brick_fill.darkened(0.04 * float(brick_index)), true)
		draw_rect(top_bricks[brick_index], brick_edge, false, 2.2)
	# Side blocks frame the zombie's eyes instead of hiding them.
	draw_rect(Rect2(-35.0, -103.0, 12.0, 34.0), brick_fill.darkened(0.08), true)
	draw_rect(Rect2(-35.0, -103.0, 12.0, 34.0), brick_edge, false, 2.0)
	draw_rect(Rect2(13.0, -103.0, 23.0, 34.0), brick_fill.darkened(0.12), true)
	draw_rect(Rect2(13.0, -103.0, 23.0, 34.0), brick_edge, false, 2.0)
	# Bottom course protects the jaw and shirt collar while leaving the eyes clear.
	if not heavily_damaged:
		draw_rect(Rect2(-33.0, -45.0, 30.0, 15.0), brick_fill.darkened(0.05), true)
		draw_rect(Rect2(-33.0, -45.0, 30.0, 15.0), brick_edge, false, 2.0)
		draw_rect(Rect2(-1.0, -45.0, 37.0, 15.0), brick_fill.darkened(0.10), true)
		draw_rect(Rect2(-1.0, -45.0, 37.0, 15.0), brick_edge, false, 2.0)
	else:
		draw_line(Vector2(-29.0, -44.0), Vector2(-12.0, -30.0), brick_edge, 2.5)
		draw_line(Vector2(2.0, -45.0), Vector2(17.0, -33.0), brick_edge, 2.5)
	# Mortar seams and chipped damage.
	draw_line(Vector2(-9.0, -128.0), Vector2(-8.0, -105.0), mortar, 3.0)
	draw_line(Vector2(16.0, -104.0), Vector2(35.0, -104.0), mortar, 3.0)
	if moderately_damaged:
		draw_line(Vector2(-28.0, -116.0), Vector2(-18.0, -105.0), Color("#7f321b"), 2.2)
		draw_line(Vector2(-18.0, -105.0), Vector2(-22.0, -94.0), Color("#7f321b"), 2.2)
	if heavily_damaged:
		draw_line(Vector2(17.0, -119.0), Vector2(7.0, -108.0), Color("#7f321b"), 3.0)
		draw_line(Vector2(7.0, -108.0), Vector2(11.0, -94.0), Color("#7f321b"), 2.5)
		draw_line(Vector2(-32.0, -85.0), Vector2(-22.0, -77.0), Color("#7f321b"), 2.5)
	# A metal masonry hammer is caught in the top-right bricks.
	draw_line(Vector2(20.0, -119.0), Vector2(43.0, -145.0), Color("#744324"), 5.0)
	draw_line(Vector2(20.0, -119.0), Vector2(43.0, -145.0), Color("#b77b43"), 2.0)
	_draw_zombie_polygon(
		PackedVector2Array([
			Vector2(30.0, -151.0), Vector2(48.0, -156.0),
			Vector2(54.0, -148.0), Vector2(43.0, -136.0),
			Vector2(35.0, -139.0)
		]),
		Color("#aab8bb"), Color("#46585d"), 2.2
	)
	_draw_zombie_ellipse(Vector2(35.0, -144.0), 4.0, 3.0, Color("#d7e1e1"), Color("#64777b"), 1.0)


func _draw_zombie_arm(shoulder: Vector2, elbow: Vector2, wrist: Vector2, hand: Vector2) -> void:
	var outline := Color("#702b32") if zombie_type == 6 else Color("#48543e")
	var sleeve := Color("#a3373e") if zombie_type == 6 else Color("#805a3a")
	var skin := Color("#97a781")
	var skin_highlight := Color("#a4b38e")

	# Draw a dark continuous limb silhouette first, then overlap the colored
	# sleeve and skin segments so no gaps appear as the joints bend.
	draw_line(shoulder, elbow, outline, 14.0)
	draw_line(elbow, wrist, outline, 11.0)
	draw_line(wrist, hand, outline, 10.0)
	draw_line(shoulder, elbow, sleeve, 10.0)
	draw_line(elbow, wrist, skin, 7.5)
	draw_line(wrist, hand, skin_highlight, 7.0)

	# The overlapping strokes meet directly at each joint. No outlined
	# joint circles: the limbs should read as one soft, connected arm.
	_draw_zombie_hand(hand, -1.0)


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
	var skin := Color("#a4b38e")
	var dark := Color("#48543e")
	_draw_zombie_ellipse(center, 4.4, 5.0, skin, dark, 1.2)
	for finger_index in range(3):
		var offset := float(finger_index) - 1.0
		var start := center + Vector2(direction * 2.0, offset * 2.4)
		var middle := start + Vector2(direction * 3.0, offset * 2.2 + 3.0)
		var finish := middle + Vector2(direction * 1.0, 3.0)
		draw_line(start, middle, skin, 2.1)
		draw_line(middle, finish, skin, 1.7)
		draw_line(middle, finish, dark, 0.7)
