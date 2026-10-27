extends Node2D
## Screen-space light only. The game owns movement, timing, and eased opening.

var view_size := Vector2(640, 360)
var hinge_uv := Vector2(0.5125, 0.5194)
var player_u: float = 0.2
var opening: float = 0.0
var zoom_amount: float = 1.65
var rift_visible: bool = false
var rift_age: float = 0.0
var reveal_strength: float = 0.0
var pulse_time: float = -1.0
var wall_age: float = -1.0
var arrival_age: float = -1.0
var clock_time: float = 0.0

var _soft_light: Texture2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var texture := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y: int in range(64):
		for x: int in range(64):
			var radius := Vector2(x - 31.5, y - 31.5).length() / 31.5
			texture.set_pixel(x, y, Color(1, 1, 1, pow(maxf(0.0, 1.0 - radius), 2.0)))
	_soft_light = ImageTexture.create_from_image(texture)


func _draw() -> void:
	if opening >= 1.0:
		return
	var origin := hinge_uv * view_size
	var scale_factor := view_size.y / 360.0
	var line_alpha := 1.0 - smoothstep(0.0, 0.12, opening)
	var rift_fade := smoothstep(0.0, 0.4, rift_age) if rift_visible else 0.0
	if pulse_time >= 0.0:
		rift_fade *= 1.0 - smoothstep(0.0, 0.85, pulse_time)
	if rift_fade > 0.0:
		_draw_rift(origin, rift_fade, scale_factor)
	if line_alpha > 0.0:
		var points := PackedVector2Array()
		for i: int in range(129):
			var x := view_size.x * float(i) / 128.0
			var shake: float = 0.0
			if pulse_time >= 0.0 and pulse_time < 0.36:
				shake = sin(pulse_time * 77.0) * sin(PI * x / view_size.x) * 2.6 \
					* pow(1.0 - pulse_time / 0.36, 2.0) * zoom_amount
			points.append(Vector2(x, origin.y + _bend(x, origin.x) + shake * scale_factor))
		for width: float in [20.0, 14.0, 9.0]:
			draw_polyline(points, Color(1.0, 0.20, 0.28, 0.035 * line_alpha), width * zoom_amount * scale_factor, true)
		draw_polyline(points, Color(0.43, 0.64, 0.78, line_alpha), 3.4 * zoom_amount * scale_factor, true)
		draw_polyline(points, Color(0.73, 0.89, 0.96, 0.48 * line_alpha), 1.0 * zoom_amount * scale_factor, true)
	var dot_alpha := 1.0 - smoothstep(0.0, 0.20, opening)
	if dot_alpha > 0.0:
		if rift_visible:
			var marker := origin
			if arrival_age >= 0.0 and arrival_age < 0.32:
				marker += Vector2(sin(arrival_age * 61.0), sin(arrival_age * 44.0) * 0.4) \
					* 3.0 * pow(1.0 - arrival_age / 0.32, 2.0) * scale_factor
			_light(marker, Vector2.ONE * 46.0 * zoom_amount * scale_factor, Color(0.18, 0.58, 1.0, 0.7 * dot_alpha))
			draw_circle(marker, 2.5 * zoom_amount * scale_factor, Color(0.62, 0.87, 1.0, dot_alpha))
		var player := Vector2(((player_u - hinge_uv.x) * zoom_amount + hinge_uv.x) * view_size.x, origin.y)
		player.y += _bend(player.x, origin.x)
		var hit := pow(1.0 - wall_age / 0.32, 2.0) if wall_age >= 0.0 and wall_age < 0.32 else 0.0
		var color := Color(0.37, 0.78, 1.0).lerp(Color(1.0, 0.45, 0.53), hit * 0.8)
		_light(player, Vector2.ONE * 22.0 * zoom_amount * scale_factor, Color(color, dot_alpha * 0.6))
		draw_set_transform(player, 0.0, Vector2(1.0 - hit * 0.4, 1.0 + hit * 0.3))
		draw_circle(Vector2.ZERO, 3.2 * zoom_amount * scale_factor, Color(color, dot_alpha))
		draw_circle(Vector2(-0.8, -0.8) * zoom_amount * scale_factor, 0.9 * zoom_amount * scale_factor, Color(0.82, 0.97, 1.0, dot_alpha))
		draw_set_transform(Vector2.ZERO)
	if pulse_time >= 0.0 and pulse_time < 1.35:
		_draw_pulse(origin, scale_factor)
	if opening > 0.0:
		_draw_unfold(origin, scale_factor)


func _bend(x: float, center: float) -> float:
	var strength := reveal_strength * (1.0 - smoothstep(0.0, 0.08, opening))
	var u := (x - center) / (view_size.x * (0.16 + 0.14 * strength))
	var envelope := exp(-u * u * 1.7)
	return (sin(u * PI * 1.7) * (2.0 + 13.0 * strength)
		+ sin(absf(u) * 8.0 - clock_time * 3.1) * sin(u * PI) * 4.0) \
		* envelope * strength * view_size.y / 360.0


func _draw_rift(origin: Vector2, fade: float, scale_factor: float) -> void:
	var breathe := 0.92 + sin(clock_time * 2.1) * 0.08
	_light(origin, Vector2(100.0 + reveal_strength * 300.0, 45.0 + reveal_strength * 190.0) * scale_factor,
		Color(0.15, 0.43, 0.84, fade * (0.30 + reveal_strength * 0.18) * breathe))
	for i: int in range(3):
		var age := rift_age - float(i) * 0.58
		if age <= 0.0:
			continue
		var u := fposmod(age, 1.74) / 1.74
		var radius := (7.0 + (55.0 + reveal_strength * 65.0) * (1.0 - pow(1.0 - u, 1.5))) * scale_factor
		var alpha := fade * minf(u * 8.0, 1.0) * pow(1.0 - u, 1.6)
		draw_arc(origin, radius, 0.0, TAU, 64, Color(0.20, 0.57, 1.0, alpha * 0.06), 5.0 * scale_factor, true)
		draw_arc(origin, radius, 0.0, TAU, 64, Color(0.44, 0.80, 1.0, alpha * 0.4), 0.8 * scale_factor, true)


func _draw_pulse(origin: Vector2, scale_factor: float) -> void:
	_light(origin, Vector2(150, 75) * scale_factor, Color(0.45, 0.81, 1.0, maxf(0.0, 1.0 - pulse_time / 0.4) * 0.65))
	for i: int in range(3):
		var age := pulse_time - float(i) * 0.12
		if age <= 0.0 or age >= 1.05:
			continue
		var u := age / 1.05
		var radius := (5.0 + 85.0 * (1.0 - pow(1.0 - u, 1.6))) * scale_factor
		var alpha := minf(u * 10.0, 1.0) * pow(1.0 - u, 1.7)
		draw_arc(origin, radius, 0.0, TAU, 80, Color(0.20, 0.60, 1.0, alpha * 0.10), 5.0 * scale_factor, true)
		draw_arc(origin, radius, 0.0, TAU, 80, Color(0.50, 0.86, 1.0, alpha * 0.70), 1.0 * scale_factor, true)


func _draw_unfold(origin: Vector2, scale_factor: float) -> void:
	# Recover normalized time from the game's cubic ease-out; effects follow
	# the plane's progress without imposing a second animation or camera move.
	var u := 1.0 - pow(1.0 - opening, 1.0 / 3.0)
	var fade := smoothstep(0.0, 0.04, u) * pow(1.0 - u, 1.3)
	var top := origin.y * (1.0 - opening * zoom_amount)
	var bottom := origin.y + (view_size.y - origin.y) * opening * zoom_amount
	var crest_x := origin.x + view_size.x * 0.65 * (1.0 - exp(-u * 5.0))
	for y: float in [top + 3.0, bottom - 3.0]:
		_light(Vector2(crest_x - 50.0 * scale_factor, y), Vector2(view_size.x * 0.90, 50.0 * scale_factor), Color(0.20, 0.56, 0.94, fade * 0.48))
		_light(Vector2(crest_x, y), Vector2(view_size.x * 0.30, 8.0 * scale_factor), Color(0.65, 0.90, 1.0, fade * 0.58))
	_light(origin, Vector2(240, 95) * scale_factor, Color(0.48, 0.84, 1.0, fade * exp(-u * 12.0) * 0.85))
	for i: int in range(24):
		var seed := _noise(i + 1)
		var spread := _noise(i + 53)
		var age := u - spread * 0.18
		if age <= 0.0:
			continue
		var direction := -1.0 if _noise(i + 111) < 0.5 else 1.0
		var travel := 1.0 - exp(-age * 4.0)
		var displacement := Vector2((spread - 0.25) * 330.0, direction * (40.0 + seed * 160.0)) * travel * scale_factor
		var point := origin + displacement
		if point.y <= top + 4.0 or point.y >= bottom - 4.0:
			continue
		var alpha := fade * minf(age / 0.035, 1.0) * maxf(0.0, 1.0 - age / 0.8)
		var color := Color(0.43, 0.80, 1.0) if i % 7 != 0 else Color(1.0, 0.52, 0.68)
		_light(point, Vector2.ONE * 13.0 * scale_factor, Color(color, alpha * 0.55))
		draw_line(point - displacement.normalized() * 5.0 * scale_factor, point, Color(color, alpha * 0.5), scale_factor, true)
		draw_circle(point, scale_factor * (1.2 if i % 4 == 0 else 0.8), Color(0.82, 0.96, 1.0, alpha))


func _noise(index: int) -> float:
	return fposmod(sin(float(index) * 12.9898) * 43758.5453, 1.0)


func _light(center: Vector2, size: Vector2, color: Color) -> void:
	if _soft_light != null:
		draw_texture_rect(_soft_light, Rect2(center - size * 0.5, size), false, color)
