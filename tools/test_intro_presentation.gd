extends SceneTree
## Real-input intro/render regression; screenshots are saved outside the project.

var game: Node2D
var checks := 0
var errors: Array[String] = []
var output: String
var traversal_seconds := 0.0
var rendered := false


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		errors.append(description)
		push_error(description)


func _frames(count: int) -> void:
	for index in count:
		await physics_frame
		await process_frame


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _tap(code: Key) -> void:
	_key(code, true)
	await _frames(1)
	_key(code, false)
	await _frames(1)


func _until_phase(target: int, limit: int) -> bool:
	for index in limit:
		if game.phase == target:
			return true
		await _frames(1)
	return game.phase == target


func _shot(name: String) -> void:
	if not rendered:
		return
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	_check(picture.get_size() == Vector2i(1280, 720), name + " renders at native 1280x720")
	picture.save_png(output.path_join(name + ".png"))


func _run() -> void:
	output = ProjectSettings.globalize_path("res://../slime-integration-work/intro-full")
	DirAccess.make_dir_recursive_absolute(output)
	rendered = DisplayServer.get_name() != "headless"
	game = load("res://scenes/levels/slime_adventure.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await _frames(4)
	var camera := game.get_node("Camera2D") as Camera2D
	var initial_camera: Vector2 = camera.position
	_check(root.content_scale_size == Vector2i(1280, 720), "Gameplay uses a native 1280x720 viewport")
	_check(camera.zoom == Vector2(4,4), "Room framing remains 320x180 world units at 4x rendering")
	_check(game._hint.get_theme_font_size("font_size") == 40, "Chinese hints use native 40px fonts")
	_check(game.phase == 0 and game.player.dimension == 1, "Main scene starts in the one-dimensional walk")
	_check(not game._line.warp_visible and float(game._reveal_material.get_shader_parameter("warp_active")) == 0.0, "Warp point and map reveal are hidden before the wall hit")
	_check(float(game._reveal_material.get_shader_parameter("proximity")) == 0.0, "Initial screen has no proximity reveal")
	await _shot("00-one-dimensional-start")
	_key(KEY_D, true)
	var frame_start := Engine.get_physics_frames()
	_check(await _until_phase(1, 240), "Physical D reaches the invisible wall")
	traversal_seconds = float(Engine.get_physics_frames() - frame_start) / 60.0
	_key(KEY_D, false)
	_check(traversal_seconds >= 2.7 and traversal_seconds < 3.1, "One-dimensional traversal is slowed to about 2.76 seconds")
	_check(is_equal_approx(game.player.position.x, 1908.0), "Invisible wall blocks further rightward movement")
	_check(game._hint.text.contains("看不见的墙") and game._hint.text.contains("好痛"), "Wall collision displays the requested Chinese story")
	_check(game._line.warp_visible and game._line.warp_point.x > 150 and game._line.warp_point.x < 170, "Warp appears behind the player near the screen center")
	await _shot("01-wall-and-warp")
	_check(await _until_phase(2, 180), "Wall dialogue advances to the return guidance")
	_key(KEY_A, true)
	for index in 100:
		if game.player.position.x <= 1814.0:
			break
		await _frames(1)
	_key(KEY_A, false)
	await _frames(2)
	var mid_proximity: float = game._line.proximity
	_check(mid_proximity > 0.4 and mid_proximity < 0.7, "Approaching the warp progressively strengthens the reveal")
	_check(absf(game._line._bend_at(game._line.warp_point.x + 22.0)) > 0.05, "Nearby line is visibly bent by the local warp")
	await _shot("02-approaching-warp")
	await _tap(KEY_Q)
	var paused_clock: float = game._clock
	var paused_effect: float = game._reveal_material.get_shader_parameter("effect_time")
	var paused_line: float = game._line.time
	await _shot("03-ability-menu")
	await _frames(90)
	_check(game.ability_menu.is_open(), "Q opens the native-resolution ability menu")
	_check(is_equal_approx(game._clock, paused_clock) and is_equal_approx(game._line.time, paused_line), "Menu pauses story and circular ripple clocks together")
	_check(is_equal_approx(float(game._reveal_material.get_shader_parameter("effect_time")), paused_effect), "Menu also pauses shader refraction and caustics")
	_check(game.ability_menu._ui_scale == 4.0, "Ability menu uses native 4x layout and fonts")
	await _tap(KEY_Q)
	_key(KEY_A, true)
	_check(await _until_phase(3, 100), "Returning to the warp enables Z")
	_key(KEY_A, false)
	await _frames(2)
	_check(game._line.proximity > mid_proximity and game._hint.text.contains("Z"), "Arrival increases the reveal and prompts Z")
	await _shot("04-at-warp")
	await _tap(KEY_Z)
	_check(game.phase == 4 and not game.player.controls_enabled, "Z starts the unfold transition and locks movement")
	var camera_fixed := true
	var captured := false
	for index in 180:
		camera_fixed = camera_fixed and camera.position == initial_camera and camera.zoom == Vector2(4,4)
		if game._open > 0.12 and not captured:
			await _shot("05-paper-unfold")
			captured = true
		if game.phase == 5:
			break
		await _frames(1)
	_check(camera_fixed, "Camera remains fixed throughout the entire paper unfold")
	_check(game.phase == 5 and game.player.dimension == 2, "Unfolding ends in playable two dimensions")
	await _frames(20)
	_check(game.player.is_on_floor() and game.player.position.distance_to(Vector2(1764,272)) < 0.25, "Slime lands on the actual room014 spawn platform")
	_check(not game._reveal.visible and not game._line.visible, "Finished reveal removes the overlay without leaving duplicate maps")
	await _shot("06-two-dimensional-room")
	await _tap(KEY_F8)
	_check(game.phase == 0 and not game._line.warp_visible and float(game._reveal_material.get_shader_parameter("warp_active")) == 0.0, "Restart clears the warp reveal and restores hidden-point opening")
	var report := {"checks": checks, "errors": errors, "passed": errors.is_empty(), "traversal_seconds": traversal_seconds, "rendered": rendered, "capture_folder": output}
	FileAccess.open("res://docs/intro_presentation_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	game.queue_free()
	await process_frame
	quit(0 if errors.is_empty() else 1)