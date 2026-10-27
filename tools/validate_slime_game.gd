extends SceneTree
## Run: Godot --headless --fixed-fps 60 --path . --script tools/validate_slime_game.gd
## This suite drives the actual scene, authored TileMaps and keyboard mapping.

const GAME_SCENE = preload("res://scenes/game.tscn")
var game: Control
var results: Array[Dictionary] = []
var route: Array[Dictionary] = []
var frame_count := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/game.tscn", "F5 launches the playable game entry")
	game = GAME_SCENE.instantiate()
	root.add_child(game)
	await _step(3)
	_check(game.phase == game.Phase.LINE, "Game begins in one dimension")
	_check(game.current_room == Vector2i(5, 1), "Room 14 is the initial room")
	_check(game.camera.position == Vector2(1760, 264), "Camera frames room 14")
	_check(not game.rift_visible and game.reveal_strength == 0.0, "Warp point and room glimpse start hidden")
	var initial_x: float = game.line_x
	await _tap(KEY_Z)
	_check(game.phase == game.Phase.LINE, "Z cannot unfold before the wall encounter")
	_key(KEY_W, true)
	await _step(6)
	_key(KEY_W, false)
	_check(game.player.position.y == 272.0, "W cannot move vertically in one dimension")

	await _tap(KEY_Q)
	_check(game.ability_menu.is_open, "Q opens the ability selector in one dimension")
	_check(game.ability_menu.abilities.is_empty() and game.ability_menu.selected_ability == null, "Ability inventory and equipped ability are empty")
	_check(game.ability_menu.find_children("EmptySlot*", "Button", true, false).size() == 8, "The selector exposes eight empty slots")
	var frozen_clock: float = game.clock_time
	_key(KEY_D, true)
	await _step(12)
	_key(KEY_D, false)
	_check(game.line_x == initial_x and game.clock_time == frozen_clock, "Ability menu freezes movement and introduction timing")
	_check(game.ability_menu.selected_slot == 1, "D changes the empty slot selection")
	await _tap(KEY_S)
	_check(game.ability_menu.selected_slot == 5, "S selects the lower row")
	await _tap(KEY_A)
	await _tap(KEY_W)
	_check(game.ability_menu.selected_slot == 0 and game.ability_menu.selected_ability == null, "WASD navigates empty slots without granting an ability")
	await _tap(KEY_Z)
	_check(game.phase == game.Phase.LINE, "Z does not unfold through the ability menu")
	await _tap(KEY_Q)
	_check(not game.ability_menu.is_open, "Q closes the ability selector")
	_key(KEY_D, true)
	await _step(12)
	_check(game.line_x > initial_x + 14.0 and not game.rift_visible, "D moves the slime right before the wall")
	await _until(func(): return game.rift_visible, 120)
	_key(KEY_D, false)
	_check(game.rift_visible and game.wall_age < 0.20, "Only reaching the invisible wall reveals the warp point")
	_check(game.current_hint() == "呀！好痛", "First wall collision displays the pain prompt")
	await _step(70)
	_check(game.current_hint() == "看来这里有一堵我看不见的墙", "The wall explanation follows the collision")
	await _until(func(): return game.wall_age >= 2.8, 120)
	_check(game.current_hint().contains("曲翘点"), "The next prompt guides the player back to the warp point")
	_key(KEY_A, true)
	await _step(22)
	_check(game.reveal_strength > 0.01, "Approaching the warp point reveals part of the room")
	await _until(func(): return game.at_rift(), 90)
	_key(KEY_A, false)
	await _step(15)
	_check(game.at_rift() and absf(game.line_x - 1764.0) < 0.01, "The player reaches the warp point at the room spawn")
	_check(game.current_hint() == "点击Z转动视角", "At the warp point Z is prompted")
	var fixed_hinge: Vector2 = game.hinge_uv
	var fixed_camera: Vector2 = game.camera.position
	await _tap(KEY_Z)
	_check(game.phase == game.Phase.UNFOLD and game.opening == 0.0, "Z starts the pullback before the plane opens")
	var zoom_start: float = game.zoom_amount
	await _step(12)
	var zoom_early: float = game.zoom_amount
	_check(zoom_early < zoom_start and game.opening == 0.0, "The opening stays closed during the early pullback")
	await _step(12)
	var zoom_late: float = game.zoom_amount
	_check(zoom_start - zoom_early > zoom_early - zoom_late, "Pullback slows down over equal time intervals")
	await _until(func(): return game.opening > 0.001, 90)
	_check(absf(game.zoom_amount - 1.0) < 0.001, "The normal game scale is reached before unfolding")
	var open_start: float = game.opening
	await _step(20)
	var open_early: float = game.opening
	await _step(20)
	var open_late: float = game.opening
	_check(open_early - open_start > open_late - open_early, "The plane unfolds quickly then eases to a stop")
	_check(game.hinge_uv == fixed_hinge and game.camera.position == fixed_camera, "The slime slice and room camera stay fixed during unfolding")
	await _tap(KEY_Q)
	var frozen_open: float = game.opening
	var frozen_phase_time: float = game.phase_time
	await _step(20)
	_check(game.opening == frozen_open and game.phase_time == frozen_phase_time, "The ability selector also freezes an unfolding animation")
	await _tap(KEY_ESCAPE)
	_check(not game.ability_menu.is_open and not game.player.controls_enabled, "Esc resumes unfolding without prematurely enabling the player")
	await _until(func(): return game.phase == game.Phase.WORLD, 140)
	await _step(25)
	_check(game.phase == game.Phase.WORLD and game.opening == 1.0, "The transition finishes in the playable two-dimensional map")
	_check(game.player.position.distance_to(Vector2(1764, 272)) < 0.15 and game.player.is_on_floor(), "The ordinary slime stands safely at the room 14 spawn")
	_check(game.player.sprite.texture != null and game.player.sprite.hframes == 6, "The normal slime uses the imported six-pose texture")

	await _tap(KEY_Q)
	var paused_position: Vector2 = game.player.position
	frozen_clock = game.clock_time
	_key(KEY_D, true)
	_key(KEY_W, true)
	await _step(24)
	_key(KEY_D, false)
	_key(KEY_W, false)
	_check(game.player.position == paused_position and game.player.velocity == Vector2.ZERO and game.clock_time == frozen_clock, "WASD in the ability selector cannot move or jump the character")
	await _tap(KEY_R)
	_check(game.phase == game.Phase.WORLD, "R cannot restart through the ability selector")
	await _tap(KEY_ESCAPE)
	_check(not game.ability_menu.is_open and game.player.controls_enabled, "Esc returns control to the two-dimensional character")
	_key(KEY_W, true)
	await _step(2)
	_key(KEY_W, false)
	_check(game.player.velocity.y < -100.0 and game.player.position.y < 271.0, "W jumps using the input map")
	await _until(func(): return game.player.is_on_floor(), 90)
	_key(KEY_A, true)
	await _step(5)
	_key(KEY_A, false)
	_check(game.player.position.x < 1763.0, "A moves left on the start platform")
	await _step(5)
	_key(KEY_D, true)
	await _step(15)
	_check(game.player.position.x > 1765.0, "D moves right on the start platform")
	await _until(func(): return game.player.in_water, 150)
	_key(KEY_D, false)
	_check(game.player.in_water, "The slime can enter the authored right-hand pool")
	_record("pool_entry")
	_key(KEY_S, true)
	var water_y: float = game.player.position.y
	await _step(16)
	_key(KEY_S, false)
	_check(game.player.position.y > water_y + 1.0, "S swims downward in the real pool")
	_key(KEY_W, true)
	await _step(14)
	_check(game.player.velocity.y < 0.0, "W swims upward in the real pool")
	_key(KEY_W, false)
	_record("swim_up")

	# Swim to the bank using only inputs. Pulse W to perform normal swim strokes
	# and jump when the shallow bottom becomes grounded; never teleport the player.
	_key(KEY_D, true)
	for i in range(420):
		if i % 24 == 0:
			_key(KEY_W, true)
		elif i % 24 == 12:
			_key(KEY_W, false)
		await _step(1)
		if i % 60 == 0:
			_record("right_exit_%d" % i)
		if game.current_room == Vector2i(6, 1):
			break
	_key(KEY_D, false)
	_key(KEY_W, false)
	_check(game.current_room == Vector2i(6, 1) and game.player.position.x >= 1920.0, "Input-only traversal exits room 14 through its right-hand passage")
	_check(game.camera.position == Vector2(2080, 264), "Crossing the passage updates the camera to room 15")
	await _tap(KEY_R)
	_check(game.phase == game.Phase.LINE and game.current_room == Vector2i(5, 1) and not game.rift_visible, "R restarts the one-dimensional introduction in room 14")
	_check(game.ability_menu.abilities.is_empty() and game.ability_menu.selected_ability == null, "No ability is acquired during play or restart")
	_finish()


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _tap(key: Key) -> void:
	_key(key, true)
	await _step(1)
	_key(key, false)
	await _step(1)


func _step(count: int) -> void:
	for i in range(count):
		await physics_frame
		await process_frame
		frame_count += 1


func _until(predicate: Callable, limit: int) -> void:
	for i in range(limit):
		if predicate.call():
			return
		await _step(1)


func _check(condition: bool, description: String) -> void:
	results.append({"passed": condition, "check": description, "frame": frame_count})
	if not condition:
		failures += 1
		printerr("FAIL: ", description)


func _record(label: String) -> void:
	route.append({"label": label, "frame": frame_count, "position": [game.player.position.x, game.player.position.y], "velocity": [game.player.velocity.x, game.player.velocity.y], "in_water": game.player.in_water, "on_floor": game.player.is_on_floor(), "room": [game.current_room.x, game.current_room.y]})


func _finish() -> void:
	var report := {
		"engine": Engine.get_version_info().get("string", ""),
		"command": "Godot --headless --fixed-fps 60 --path . --script tools/validate_slime_game.gd",
		"scene": "res://scenes/game.tscn",
		"checks": results.size(), "failures": failures, "frames": frame_count,
		"results": results, "route": route
	}
	var file := FileAccess.open("res://docs/slime_game_validation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print("SLIME_GAME_VALIDATION checks=%d failures=%d frames=%d" % [results.size(), failures, frame_count])
	quit(1 if failures else 0)
