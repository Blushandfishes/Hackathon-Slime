extends Node2D
## Logical room coordinates; the host scales this drawing to the output viewport.

var player_point := Vector2.ZERO
var warp_point := Vector2.ZERO
var warp_visible := false
var proximity := 0.0
var openness := 0.0
var arrival := 0.0
var time := 0.0
var line_extent := 1.0
var player_opacity := 1.0


func _bend_at(x: float) -> float:
	if not warp_visible:
		return 0.0
	var offset_x := x - warp_point.x
	var envelope := exp(-offset_x * offset_x / 3600.0)
	# Both terms vanish at the pivot, keeping the warp on the original slice.
	var bend := sin(offset_x * 0.075) * cos(time * 2.7) * 6.0
	bend += sin(offset_x * 0.035) * sin(time * 4.1) * 3.0
	return bend * envelope * smoothstep(0.0, 1.0, proximity) * (1.0 - openness)


func _draw() -> void:
	var alpha := 1.0 - smoothstep(0.0, 0.45, openness)
	if alpha <= 0.0 or line_extent <= 0.0:
		return
	var shake := sin(time * 64.0) * arrival * 1.2
	var y := player_point.y + shake
	var path := PackedVector2Array()
	var colors := PackedColorArray()
	for index: int in range(161):
		var x := 160.0 + (float(index * 2) - 160.0) * line_extent
		path.append(Vector2(x, y + _bend_at(x)))
		var light := exp(-pow((x - warp_point.x) / 50.0, 2.0)) * proximity if warp_visible else 0.0
		colors.append(Color(0.47, 0.63, 0.72, alpha).lerp(Color(0.56, 0.92, 1.0, alpha), light))
	for width: float in [18.0, 12.0, 7.0]:
		draw_polyline(path, Color(0.8, 0.12, 0.24, 0.025 * alpha), width, true)
	draw_polyline(path, Color(0.14, 0.24, 0.34, alpha), 4.0, true)
	draw_polyline_colors(path, colors, 0.9, true)
	if warp_visible:
		_draw_warp(alpha, shake)
	var player := Vector2(player_point.x, y + _bend_at(player_point.x))
	draw_circle(player, 6, Color(0.15, 0.61, 1.0, 0.15 * alpha * player_opacity), true, -1, true)
	draw_circle(player, 2.2, Color(0.24, 0.7, 1.0, alpha * player_opacity), true, -1, true)
	draw_circle(player + Vector2(-0.5, -0.5), 0.75, Color(0.8, 0.95, 1.0, alpha * player_opacity), true, -1, true)


func _draw_warp(alpha: float, shake: float) -> void:
	var point := warp_point + Vector2(shake, 0)
	var near := smoothstep(0.0, 1.0, proximity)
	for radius: float in [15.0, 10.0, 6.0]:
		draw_circle(point, radius, Color(0.12, 0.56, 1.0, alpha * (0.035 + near * 0.025)), true, -1, true)
	for index: int in range(4):
		var phase := fposmod(time * 0.40 + index / 4.0, 1.0)
		var radius := 3.0 + phase * (30.0 + near * 35.0)
		var strength := pow(1.0 - phase, 1.8) * (0.45 + near * 0.2) * alpha
		draw_arc(point, radius, 0, TAU, 144, Color(0.29, 0.76, 1.0, strength * 0.22), 2.4, true)
		draw_arc(point, radius, 0, TAU, 144, Color(0.46, 0.86, 1.0, strength), 0.55, true)
	for index: int in range(8):
		var angle := index * TAU / 8.0 + time * 0.18
		var distance := 14.0 + fposmod(time * 5.0 + index * 5.3, 34.0)
		var particle := point + Vector2(cos(angle), sin(angle)) * distance
		var strength := near * alpha * (0.25 + 0.25 * sin(time * 2.0 + index))
		draw_circle(particle, 0.6, Color(0.65, 0.9, 1.0, strength), true, -1, true)
	draw_circle(point, 2.4, Color(0.35, 0.8, 1.0, alpha), true, -1, true)
	draw_circle(point, 1.0, Color(0.84, 0.98, 1.0, alpha), true, -1, true)
