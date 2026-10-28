extends SceneTree
## Integration coverage: real title button input, timed reveal, and the original 1D story.

const TITLE_PATH := "res://scenes/ui/start_screen.tscn"
const GAME_PATH := "res://scenes/levels/slime_adventure.tscn"
const ARTWORK_SHA256 := "c74937166c52e0dc2e5e0500f6c1264a9829757c9f6b29564b51d59e9660d7ac"

var _checks := 0
var _errors: Array[String] = []
var _trace: Array[Dictionary] = []
var _game_entries := 0
var _map_sha := FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn")
var game: Node2D
var player: CharacterBody2D


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_errors.append(description)
		push_error(description)


func _frames(count: int) -> void:
	for index in count:
		await physics_frame
		await process_frame


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _tap(key: Key) -> void:
	_key(key, true)
	await _frames(1)
	_key(key, false)
	await _frames(1)


func _click(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		# Godot's headless window may be smaller than its content viewport.
		event.position = root.get_final_transform() * point
		event.global_position = event.position
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(1)


func _entered(node: Node) -> void:
	if node.scene_file_path == GAME_PATH:
		_game_entries += 1


func _until_phase(target: int, limit: int) -> bool:
	for index in limit:
		if game.phase == target:
			return true
		await _frames(1)
	return game.phase == target


func _run() -> void:
	root.child_entered_tree.connect(_entered)
	var entry: String = ProjectSettings.get_setting("application/run/main_scene")
	_check(entry == TITLE_PATH, "F5 starts the supplied title scene")
	var title: Control = load(entry).instantiate()
	root.add_child(title)
	current_scene = title
	await _frames(3)
	var artwork := title.get_node("Artwork") as TextureRect
	var button := title.get_node("StartButton") as Button
	var line: Node2D = title._line
	_check(FileAccess.get_sha256(artwork.texture.resource_path) == ARTWORK_SHA256, "Title artwork is a byte-for-byte copy of the supplied PNG")
	_check(artwork.texture.get_size() == Vector2(1920, 1080), "Full-resolution 1920 by 1080 artwork is preserved")
	_check(artwork.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "Title artwork keeps its original aspect ratio")
	_check(button.text == "开始游戏", "The only start button uses the requested Chinese text")
	_check(button.get_global_rect().get_center().y > 0.75 * root.get_visible_rect().size.y, "Start text is placed near the bottom of the screen")
	_check(is_zero_approx(line.line_extent) and is_zero_approx(line.player_opacity), "Line and slime are hidden before starting")
	_check(title.find_children("*", "CharacterBody2D", true, false).is_empty() and _game_entries == 0, "Gameplay and player physics have not been instantiated under the title")
	for key: Key in [KEY_A, KEY_D, KEY_Q, KEY_Z, KEY_F12]:
		await _tap(key)
	_key(KEY_D, true)
	await _frames(20)
	_key(KEY_D, false)
	_check(current_scene == title and not title._opening and _game_entries == 0, "Movement, abilities, Z and room shortcuts cannot advance gameplay before the click")
	await _click(Vector2(64, 600))
	_check(not title._opening, "Clicking the background does not activate the start button")
	var click_point := button.get_global_rect().get_center()
	await _click(click_point)
	_check(title._opening and button.disabled, "Real left mouse input activates and disables the start button")
	_check(_game_entries == 0 and is_zero_approx(line.line_extent), "The artwork fades before the line opens or gameplay begins")
	var tween_id: int = title._transition.get_instance_id()
	await _click(click_point)
	await _click(click_point)
	_check(title._transition.get_instance_id() == tween_id, "Repeated mouse clicks do not restart the opening animation")
	var monotonic := true
	var dot_after_line := true
	var centered_line := true
	var previous_extent := 0.0
	for frame in 120:
		if not is_instance_valid(title) or current_scene != title:
			break
		var extent: float = line.line_extent
		var opacity: float = line.player_opacity
		monotonic = monotonic and extent >= previous_extent and extent <= 1.0
		dot_after_line = dot_after_line and (is_zero_approx(opacity) or is_equal_approx(extent, 1.0))
		centered_line = centered_line and (is_zero_approx(opacity) and is_equal_approx(line.player_point.y, 90.0) or opacity > 0.0)
		_trace.append({"frame": frame, "extent": extent, "player_opacity": opacity, "player_x": line.player_point.x, "line_y": line.player_point.y})
		previous_extent = extent
		await _frames(1)
	_check(monotonic, "The line expands continuously without collapsing or restarting")
	_check(centered_line, "The empty line opens at the screen's vertical center")
	_check(dot_after_line, "The slime appears only after the horizontal line has opened")
	var growth: Array[float] = []
	var dot_faded := false
	for sample: Dictionary in _trace:
		if sample.extent > 0.0 and sample.extent < 1.0:
			growth.append(sample.extent)
		if sample.player_opacity > 0.0 and sample.player_opacity < 1.0:
			dot_faded = true
	_check(growth.size() > 36, "The reveal takes enough frames to read as an animation")
	if growth.size() > 36:
		var first_growth := growth[12] - growth[0]
		var last_growth := growth[36] - growth[24]
		_check(first_growth > last_growth * 1.8, "Equal-time samples confirm a fast beginning and slower end")
	_check(dot_faded, "The left-hand slime dot fades in smoothly")
	var final_slice: Dictionary = _trace.back()
	_check(is_equal_approx(final_slice.extent, 1.0) and is_equal_approx(final_slice.player_opacity, 1.0), "The completed line and dot are visible before scene handoff")
	_check(is_equal_approx(final_slice.player_x, 32.0) and is_equal_approx(final_slice.line_y, 94.0), "The final slice matches the original gameplay's left-side spawn coordinates")
	await _frames(3)
	_check(not is_instance_valid(title), "Title resources are released after the opening")
	_check(current_scene != null and current_scene.scene_file_path == GAME_PATH and _game_entries == 1, "Exactly one handoff enters the original gameplay scene")
	if current_scene == null or current_scene.scene_file_path != GAME_PATH:
		await _finish()
		return
	game = current_scene as Node2D
	player = game.player
	_check(game.preview_room == Vector2i(5, 1) and game.phase == 0 and player.dimension == 1, "The title hands off into room 014 in one-dimensional mode")
	_check(player.position == Vector2(1632, 272) and player.controls_enabled, "The normal game resumes at the left spawn with controls enabled")
	_check(game._line.player_point == Vector2(32, 94) and not game._line.warp_visible, "The original line continues at the same dot location with the warp hidden")
	_check(is_equal_approx(game._line.line_extent, 1.0) and is_equal_approx(game._line.player_opacity, 1.0), "Default line settings preserve the existing 1D effects")
	_key(KEY_D, true)
	_check(await _until_phase(1, 180), "D still reaches the invisible wall after starting from the title")
	_key(KEY_D, false)
	_check(game._hint.text.contains("看不见的墙") and game._line.warp_visible, "The wall dialogue and water-ripple warp trigger remain intact")
	_check(await _until_phase(2, 180), "The wall dialogue advances to the return instruction")
	_key(KEY_A, true)
	_check(await _until_phase(3, 100), "A returns the slime to the warp point")
	_key(KEY_A, false)
	await _tap(KEY_Z)
	_check(game.phase == 4, "Z starts the existing dimensional reveal")
	_check(await _until_phase(5, 180), "The original reveal finishes in playable 2D")
	await _frames(24)
	_check(player.dimension == 2 and player.sprite.visible and player.is_on_floor(), "The normal slime appears safely on its room 014 platform")
	await _tap(KEY_F8)
	_check(game.preview_room == Vector2i(5, 1) and game.phase == 0 and player.dimension == 1, "F8 still replays the room 014 1D opening")
	_check(current_scene == game and _game_entries == 1, "Replay does not reopen the title or create a duplicate gameplay scene")
	_check(FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn") == _map_sha, "The editable map is unchanged by title and gameplay checks")
	await _finish()


func _finish() -> void:
	var report := {
		"checks": _checks,
		"errors": _errors,
		"passed": _errors.is_empty(),
		"artwork_sha256": ARTWORK_SHA256,
		"whitebox_sha256": _map_sha,
		"game_scene_entries": _game_entries,
		"opening_samples": _trace
	}
	FileAccess.open("res://docs/start_screen_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify({"checks": _checks, "errors": _errors, "passed": _errors.is_empty(), "game_scene_entries": _game_entries}))
	if current_scene != null:
		current_scene.queue_free()
	await process_frame
	quit(0 if _errors.is_empty() else 1)
