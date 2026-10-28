extends SceneTree
## Real input, real map collision and TNT timers exercise the playable scene.

var game: Node2D
var player: CharacterBody2D
var _checks := 0
var _errors: Array[String] = []
var _deaths := 0
var _events := 0
var _blast_displacement := Vector2.ZERO
var _blast_blocked := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(label)
		push_error(label)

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

func _click() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = root.get_final_transform() * Vector2(10, 10)
		event.global_position = event.position
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(1)

func _fixture(feet: Vector2) -> void:
	player.respawn(feet)
	game._previous_feet = feet

func _load_game() -> void:
	game = load("res://scenes/levels/slime_adventure.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	game.player_died.connect(func() -> void: _deaths += 1)
	game.get_node("Room017").opened.connect(func() -> void: _events += 1)
	player.blast_finished.connect(func(displacement: Vector2, blocked: bool) -> void:
		_blast_displacement = displacement
		_blast_blocked = blocked)
	await _frames(4)

func _plug_count() -> int:
	var layer: TileMapLayer = game.get_node("20_Solid_实体地形")
	var count := 0
	for y in range(53, 55):
		for x in range(11, 16):
			if layer.get_cell_source_id(Vector2i(x, y)) != -1:
				count += 1
	return count

func _solid_snapshot() -> Dictionary:
	var layer: TileMapLayer = game.get_node("20_Solid_实体地形")
	var result := {}
	for cell in layer.get_used_cells():
		if Rect2i(11, 53, 5, 2).has_point(cell):
			continue
		result[cell] = [layer.get_cell_source_id(cell), layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell)]
	return result

func _wait_explosion(charge: Node) -> void:
	for frame in 150:
		if not is_instance_valid(charge) or charge.has_exploded:
			return
		await _frames(1)
	_check(false, "Unpaused TNT explodes within its two-second fuse")

func _wait_flight() -> void:
	for frame in 60:
		if not player.is_blast_active():
			return
		await _frames(1)
	_check(false, "TNT flight finishes without sticking")

func _run() -> void:
	var map_hash := FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn")
	await _load_game()
	await _tap(KEY_F11)
	await _frames(4)
	_check(game.phase == 5 and game.preview_room == Vector2i(0, 2), "F11 enters playable room 017")
	_check(player.is_on_floor() and player.position.distance_to(Vector2(112, 472)) < 0.1, "Room 017 starts on its permanent wooden landing")
	_check(not game.tnt_ability.unlocked, "Room shortcut does not silently grant TNT")
	_check(_plug_count() == 10, "The upper ten-cell wooden blockage initially exists")
	var original_solids := _solid_snapshot()
	game.tnt_ability.acquire_tnt()

	# A real room 009 scaffold: jump upward through it, then land and drop down.
	_fixture(Vector2(60, 284))
	await _frames(1)
	await _tap(KEY_SPACE)
	var highest := player.position.y
	for frame in 60:
		await _frames(1)
		highest = minf(highest, player.position.y)
	_check(highest < 264, "A fresh jump passes upward through the actual wooden scaffold")
	_check(player.is_on_floor() and absf(player.position.y - 272) < 0.1, "The returning slime stands on the visible scaffold top")
	await _tap(KEY_W)
	await _frames(15)
	await _tap(KEY_SPACE)
	_check(player.velocity.y < -130, "Landing on a scaffold restores the second jump")
	await _frames(8)
	var before: float = player.velocity.y
	await _tap(KEY_W)
	_check(player.velocity.y > before, "A scaffold does not grant an unintended third jump")
	await _frames(80)
	await _tap(KEY_S)
	await _frames(10)
	_check(player.position.y > 275, "S drops the slime through the scaffold")
	_fixture(Vector2(60, 272))
	await _frames(4)
	await _click()
	_check(game.tnt_ability.get_child_count() == 1, "Left click places TNT on the scaffold")
	var charge: Node = game.tnt_ability.get_child(0)
	await _frames(30)
	_check(charge.is_on_floor() and absf(charge.position.y + 10.0 / 3.0 - 272) < 0.1, "The wooden scaffold supports a falling TNT charge")
	await _wait_explosion(charge)
	await _wait_flight()
	_check(_blast_displacement.y < -60 and absf(_blast_displacement.x) < 0.1 and _blast_blocked and player.position.y >= 207.49, "TNT launches upward off the scaffold and stops against the actual stone ceiling")

	# Far-away actual TNT must leave the upper plug intact.
	await _tap(KEY_F11)
	_fixture(Vector2(184, 472))
	await _frames(4)
	await _click()
	charge = game.tnt_ability.get_child(0)
	_fixture(Vector2(112, 472))
	await _wait_explosion(charge)
	_check(_plug_count() == 10 and _events == 0, "A TNT blast outside the wooden blockage's radius does not destroy it")
	game.tnt_ability.clear_charges()
	await _frames(2)

	# Place at the doorway, pause with Q, then walk clear of the blast.
	_fixture(Vector2(112, 472))
	await _frames(3)
	await _click()
	charge = game.tnt_ability.get_child(0)
	await _frames(40)
	await _tap(KEY_Q)
	var elapsed: float = charge.elapsed
	await _frames(130)
	_check(game.ability_menu.is_open() and absf(charge.elapsed - elapsed) < 0.001 and _plug_count() == 10, "Q pauses the fuse and keeps the blockage intact past two seconds of paused time")
	await _tap(KEY_Q)
	_key(KEY_D, true)
	await _frames(36)
	_key(KEY_D, false)
	await _frames(3)
	_check(player.position.x > 158, "The slime walks beyond the TNT blast radius before detonation")
	await _wait_explosion(charge)
	_check(_plug_count() == 0 and _events == 1, "A real two-second TNT clears the whole upper wooden plug while the player is away")
	_check(not player.is_blast_active(), "An out-of-range slime is unaffected by the terrain-breaking explosion")
	_check(_solid_snapshot() == original_solids, "All other solid cells, including stone walls and the lower wooden landing, remain unchanged")
	var ray := PhysicsRayQueryParameters2D.create(Vector2(112, 460), Vector2(112, 408), 1)
	_check(game.get_world_2d().direct_space_state.intersect_ray(ray).is_empty(), "The opened passage has no invisible residual solid collider")
	game.tnt_ability.clear_charges()

	# A second physical TNT launch crosses the opened plug with the complete body.
	_fixture(Vector2(112, 472))
	await _frames(4)
	await _click()
	charge = game.tnt_ability.get_child(0)
	await _wait_explosion(charge)
	await _wait_flight()
	_check(player.position.y < 408 and _blast_displacement.y < -79.9 and not _blast_blocked, "The complete slime body flies upward through the opened doorway")
	await _frames(2)
	await _tap(KEY_SPACE)
	_check(player.position.y >= 391.49, "Jumping after the launch cannot penetrate the stone ceiling above the passage")
	await _tap(KEY_F11)
	await _frames(4)
	_check(_plug_count() == 0 and player.is_on_floor(), "Re-entering room 017 preserves the open passage and a safe checkpoint")

	# The retained landing is enclosed by stone; use the nearby actual water basin.
	_fixture(Vector2(252, 480))
	for frame in 30:
		await _frames(1)
		if game.phase == 6:
			break
	_check(game.phase == 6 and _deaths == 1, "Falling onto room 017's actual water surface triggers death")
	await _frames(30)
	_check(game.phase == 5 and player.position.distance_to(Vector2(112, 472)) < 0.1 and _plug_count() == 0, "Death returns to the safe checkpoint without reconstructing the destroyed plug")
	_check(game.tnt_ability.unlocked, "Death preserves the acquired TNT ability")
	game.queue_free()
	await _frames(3)
	await _load_game()
	await _tap(KEY_F11)
	await _frames(3)
	_check(_plug_count() == 10 and not game.get_node("Room017").destroyed, "A fresh main-scene instance restores the original wooden blockage")
	_check(FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn") == map_hash, "Gameplay destruction leaves the editable source map byte-identical")
	var report := {"checks": _checks, "failures": _errors.size(), "errors": _errors, "scenario": "Real main-scene physical input, one-way scaffold, TNT fuse/pause, room017 destruction and session lifecycle"}
	var file := FileAccess.open("res://docs/scaffold017_gameplay_validation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("Scaffold / room 017 gameplay checks: %d, failures: %d" % [_checks, _errors.size()])
	quit(0 if _errors.is_empty() else 1)
