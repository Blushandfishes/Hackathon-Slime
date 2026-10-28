extends SceneTree
## Integration check using real physical key events and the shipped gameplay scene.

var map_sha_before := FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn")
var _errors: Array[String] = []
var _checks := 0
var game: Node2D
var player: CharacterBody2D


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_errors.append(description)
		push_error(description)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _frames(count: int) -> void:
	for index in count:
		await physics_frame
		await process_frame


func _tap(key: Key) -> void:
	_key(key, true)
	await _frames(1)
	_key(key, false)
	await _frames(1)


func _until_phase(target: int, limit: int) -> bool:
	for index in limit:
		if game.phase == target:
			return true
		await _frames(1)
	return game.phase == target


func _reach_warp() -> void:
	_key(KEY_D, true)
	_check(await _until_phase(1, 180), "Moving right hits the invisible wall and starts its dialogue")
	_key(KEY_D, false)
	_check(is_equal_approx(player.position.x, 1908.0), "Invisible wall holds the 1D player at the room's right edge")
	_check(game._hint.text.contains("看不见的墙"), "Wall collision displays its Chinese dialogue")
	_check(game._line.warp_visible, "Warp point appears only after the wall encounter")
	_check(await _until_phase(2, 180), "Wall dialogue advances to the return-to-warp instruction")
	_key(KEY_A, true)
	_check(await _until_phase(3, 100), "Physical A returns to the warp point and enables Z")
	_key(KEY_A, false)
	await _frames(1)
	_check(absf(player.position.x - 1764.0) < 7.0, "Z is enabled beside the actual 2D spawn point")


func _bubble_nodes() -> Array[Node]:
	var result: Array[Node] = []
	for child: Node in game.get_node("Room007/OneWay").get_children():
		if child.has_method("on_stepped_on"):
			result.append(child)
	return result


func _run() -> void:
	game = load("res://scenes/levels/slime_adventure.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	await _frames(3)
	_check(FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn") == map_sha_before, "Original editable whitebox data remains byte-for-byte unchanged")
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/ui/start_screen.tscn", "F5 launches the title before the playable slime scene")
	_check(game.preview_room == Vector2i(5, 1), "Game boots in room 014")
	_check(game.phase == 0 and player.dimension == 1, "Game starts in the one-dimensional walk phase")
	_check(player.position == Vector2(1632, 272), "1D opening starts at the room 014 left position")
	_check(not game._line.warp_visible, "Warp point is initially hidden")
	var camera := game.get_node("Camera2D") as Camera2D
	var original_camera_position: Vector2 = camera.position
	await _tap(KEY_Q)
	var stopped_position: Vector2 = player.position
	var stopped_phase_time: float = game.phase_time
	_key(KEY_D, true)
	await _frames(30)
	_check(game.ability_menu.is_open() and not player.controls_enabled, "Q opens the empty selector and freezes 1D controls")
	_check(player.position == stopped_position and is_equal_approx(game.phase_time, stopped_phase_time), "Ability selection pauses 1D movement and story timers")
	_key(KEY_D, false)
	await _tap(KEY_ESCAPE)
	_check(not game.ability_menu.is_open() and player.controls_enabled, "Escape returns control to the 1D opening")
	await _reach_warp()
	await _tap(KEY_Z)
	_check(game.phase == 4 and not player.controls_enabled, "Physical Z begins unfolding and locks movement")
	await _frames(12)
	await _tap(KEY_Q)
	var stopped_open: float = game._open
	var stopped_zoom: float = game._view_zoom
	await _frames(90)
	_check(game.phase == 4 and is_equal_approx(game._open, stopped_open) and is_equal_approx(game._view_zoom, stopped_zoom), "Q also pauses the ongoing unfold tween")
	_check(camera.position == original_camera_position and camera.zoom == Vector2(4, 4), "High-resolution camera stays fixed while the paper-plane presentation unfolds")
	await _tap(KEY_Q)
	_check(not player.controls_enabled, "Closing abilities during unfolding does not prematurely enable movement")
	_check(await _until_phase(5, 180), "Unfolding resumes and finishes in playable 2D")
	await _frames(24)
	_check(player.dimension == 2 and player.sprite.visible and player.is_on_floor(), "Room 014 unfolds to a visible normal slime standing on the original platform")
	_check(camera.position == original_camera_position, "Room camera stays fixed through the completed reveal")
	_check(absf(player.position.x - 1764.0) < 0.1 and absf(player.position.y - 272.0) < 0.2, "2D slime occupies the intended room 014 start point")
	await _tap(KEY_Q)
	stopped_position = player.position
	_key(KEY_D, true)
	_key(KEY_W, true)
	await _frames(20)
	_check(player.position == stopped_position, "Ability selector blocks 2D walking and jumping")
	_key(KEY_D, false)
	_key(KEY_W, false)
	await _tap(KEY_F7)
	_check(game.preview_room == Vector2i(5, 1), "Test-room shortcut does not teleport while the ability selector is open")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_F7)
	await _frames(5)
	_check(game.preview_room == Vector2i(6, 0) and player.dimension == 2, "F7 enters room 007 directly in 2D")
	_check(player.position.distance_to(Vector2(1948, 152)) < 0.2 and player.is_on_floor(), "Room 007 spawn is safely grounded")
	_check(_bubble_nodes().size() == 2, "Test room instantiates both independently reusable bubbles")
	# The ladder and water are actual overlap areas connected by the gameplay host.
	player.respawn(Vector2(2180, 152))
	game._previous_feet = player.global_position
	await _frames(5)
	_check(player.on_climbable and not player.in_water, "Room 007 ladder overlap activates climbing")
	_key(KEY_W, true)
	await _frames(24)
	_key(KEY_W, false)
	_check(player.position.y < 136, "W climbs the test-room ladder")
	player.respawn(Vector2(2208, 152))
	game._previous_feet = player.global_position
	await _frames(5)
	_check(game.phase == 6 and not player.controls_enabled, "Touching the test-pool surface starts death instead of swimming")
	_check(not player.in_water, "Main gameplay never enables swimming in lethal water")
	await _frames(30)
	_check(game.phase == 5 and player.position.distance_to(Vector2(1948, 152)) < 0.2, "Water death returns the player to the test-room spawn")
	var bubbles := _bubble_nodes()
	if bubbles.size() == 2:
		var bubble: Node2D = bubbles[0]
		player.respawn(bubble.global_position + Vector2(0, -18))
		game._previous_feet = player.global_position
		await _frames(40)
		_check(is_instance_valid(bubble) and bubble.phase == 1, "Landing on a test bubble starts its countdown through real collision")
		await _frames(160)
		_check(not is_instance_valid(bubble), "Stepped-on bubble bursts and is removed after its countdown")
		_check(_bubble_nodes().size() == 1, "The untouched bubble remains present")
	await _tap(KEY_F7)
	await _frames(5)
	_check(_bubble_nodes().size() == 2 and player.position.distance_to(Vector2(1948, 152)) < 0.2, "F7 rebuilds popped bubbles and resets the test-room spawn")
	await _tap(KEY_F8)
	_check(game.preview_room == Vector2i(5, 1) and game.phase == 0 and player.dimension == 1, "F8 returns to the room 014 one-dimensional opening")
	await _reach_warp()
	await _tap(KEY_Z)
	await _frames(10)
	await _tap(KEY_F7)
	await _frames(180)
	_check(game.preview_room == Vector2i(6, 0) and game.phase == 5 and player.dimension == 2, "F7 safely cancels an unfold tween without a later stale callback")
	_check(FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn") == map_sha_before, "Runtime gameplay and resetting tests never rewrite the original map")
	var report := {"checks": _checks, "errors": _errors, "passed": _errors.is_empty(), "whitebox_sha256": map_sha_before}
	FileAccess.open("res://docs/slime_adventure_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	game.queue_free()
	await process_frame
	quit(0 if _errors.is_empty() else 1)
