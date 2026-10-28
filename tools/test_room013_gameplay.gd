extends SceneTree
## Real room interaction plus lethal-water integration in the playable scene.

var game: Node2D
var player: CharacterBody2D
var _checks := 0
var _errors: Array[String] = []
var _deaths := 0
var _activations := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_errors.append(description)
		push_error(description)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func _tap(key: Key) -> void:
	_key(key, true)
	await _frames(1)
	_key(key, false)
	await _frames(1)


func _fixture(feet: Vector2) -> void:
	player.respawn(feet)
	game._previous_feet = feet


func _until_phase(target: int, limit: int = 60) -> bool:
	for i in limit:
		if game.phase == target:
			return true
		await _frames(1)
	return game.phase == target


func _run() -> void:
	var hash_before := FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn")
	game = load("res://scenes/levels/slime_adventure.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	var lift: Node2D = game.get_node("Room013")
	game.player_died.connect(func() -> void: _deaths += 1)
	lift.activated.connect(func() -> void: _activations += 1)
	await _frames(4)
	_check(root.content_scale_size == Vector2i(1280, 720), "Gameplay renders at 1280 by 720")
	_check(game.get_node("Camera2D").zoom == Vector2(4, 4), "Camera preserves the original 320-world-pixel room framing")
	_check(is_equal_approx(player.LINE_SPEED, 100.0), "One-dimensional movement is reduced to 100 pixels per second")
	await _tap(KEY_F10)
	await _frames(8)
	_check(game.phase == 5 and game.preview_room == Vector2i(4, 1), "F10 enters room 013 in playable 2D")
	_check(player.is_on_floor() and player.position.distance_to(Vector2(1580, 296)) < 0.2, "Room 013 test checkpoint is on dry ground")
	_check(not lift.triggered and not lift.is_raised, "The lever starts inactive and its platform remains underwater")
	game.tnt_ability.acquire_tnt()
	_key(KEY_A, true)
	await _frames(14)
	_key(KEY_A, false)
	await _frames(2)
	_check(lift.triggered and _activations == 1, "Touching the lever while walking activates it once without another key")
	_check(_deaths == 0, "Approaching the lever from the bank is dry")
	await _tap(KEY_Q)
	var paused_progress: float = lift.raise_progress
	var paused_y: float = lift.platform.position.y
	await _frames(40)
	_check(lift.raise_progress == paused_progress and lift.platform.position.y == paused_y, "Q freezes the actual rising platform")
	await _tap(KEY_Q)
	await _frames(130)
	_check(lift.is_raised and absf(lift.platform.global_position.y - 319.0) < 0.02, "The platform rises to one pixel above the water surface")
	var hit := game.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(Vector2(1496, 310), Vector2(1496, 337), 2))
	_check(not hit.is_empty() and absf(hit.position.y - 319.0) < 0.02, "Physical platform support and the visual end position agree")
	_fixture(Vector2(1496, 309))
	await _frames(30)
	_check(player.is_on_floor() and absf(player.position.y - 319.0) < 0.2, "The slime can land on the raised platform")
	await _frames(60)
	_check(game.phase == 5 and _deaths == 0, "Standing on the surfaced platform never counts as touching the water below")
	_key(KEY_A, true)
	_check(await _until_phase(6), "Walking off the raised platform into water starts death immediately")
	_key(KEY_A, false)
	_check(_deaths == 1 and not player.controls_enabled, "One water contact emits one death and locks movement")
	await _tap(KEY_Q)
	var paused_alpha: float = player.modulate.a
	await _frames(30)
	_check(game.phase == 6 and is_equal_approx(player.modulate.a, paused_alpha), "Q pauses the death fade before respawn")
	await _tap(KEY_Q)
	_check(not player.controls_enabled, "Closing Q during death does not prematurely restore movement")
	_check(await _until_phase(5), "Death resumes and returns to the checkpoint")
	await _frames(8)
	_check(player.position.distance_to(Vector2(1580, 296)) < 0.2 and player.is_on_floor(), "F10 testing respawns at its room 013 dry checkpoint")
	_check(player.controls_enabled and is_equal_approx(player.modulate.a, 1.0), "Respawn restores control and full visibility")
	_check(lift.triggered and lift.is_raised and _activations == 1 and game.tnt_ability.unlocked, "Death preserves the latched lever and acquired TNT")
	# A TNT-sized sweep crosses the lethal surface in one physics movement.
	_fixture(Vector2(1472, 314))
	player.apply_blast(Vector2.DOWN, 80.0)
	_check(await _until_phase(6, 5), "TNT movement into water is caught by the swept body test")
	_check(_deaths == 2, "The blast's water contact emits exactly one additional death")
	await _until_phase(5)
	_check(not player.is_blast_active(), "Respawn clears the previous TNT launch")
	# Natural traversal keeps the original room 014 spawn as its checkpoint.
	game._checkpoint = Vector2(1764, 272)
	_fixture(Vector2(1472, 320))
	_check(await _until_phase(6, 5), "A foot on the water surface dies without needing to submerge the center")
	await _until_phase(5)
	await _frames(8)
	_check(player.position.distance_to(Vector2(1764, 272)) < 0.2 and game.preview_room == Vector2i(5, 1), "Natural-play water death returns to the original room 014 spawn")
	_fixture(Vector2(1472, 320))
	await _until_phase(6, 5)
	await _tap(KEY_F8)
	await _frames(50)
	_check(game.phase == 0 and player.dimension == 1 and player.position == Vector2(1632, 272), "Restarting the intro cancels a pending death callback")
	_check(is_equal_approx(player.modulate.a, 1.0) and player.controls_enabled, "Restart after death leaves the one-dimensional player visible and controllable")
	_check(FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn") == hash_before, "Gameplay never rewrites the original editable room layout")
	var report := {"checks": _checks, "errors": _errors, "passed": _errors.is_empty(), "deaths_observed": _deaths}
	FileAccess.open("res://docs/room013_gameplay_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	game.queue_free()
	await process_frame
	quit(0 if _errors.is_empty() else 1)
