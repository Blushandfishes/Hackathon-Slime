extends SceneTree
## Main-scene input and physics coverage for the room 001 soil doorway.

var game: Node2D
var player: CharacterBody2D
var _checks := 0
var _errors: Array[String] = []
var _flight := Vector2.ZERO

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(label)
		push_error(label)

func _frames(count: int) -> void:
	for frame in count:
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

func _load_game() -> void:
	game = load("res://scenes/levels/slime_adventure.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	player.blast_finished.connect(func(displacement: Vector2, _blocked: bool) -> void: _flight = displacement)
	await _frames(4)

func _soil_count() -> int:
	var count := 0
	var solid: TileMapLayer = game.get_node("20_Solid_实体地形")
	for cell in solid.get_used_cells():
		if Rect2i(0, 0, 40, 22).has_point(cell) and solid.get_cell_source_id(cell) == 45 and solid.get_cell_atlas_coords(cell) == Vector2i(6, 0):
			count += 1
	return count

func _other_solids() -> Dictionary:
	var result := {}
	var solid: TileMapLayer = game.get_node("20_Solid_实体地形")
	for cell in solid.get_used_cells():
		if Rect2i(0, 0, 40, 22).has_point(cell) and solid.get_cell_source_id(cell) == 45 and solid.get_cell_atlas_coords(cell) == Vector2i(6, 0):
			continue
		result[cell] = [solid.get_cell_source_id(cell), solid.get_cell_atlas_coords(cell), solid.get_cell_alternative_tile(cell)]
	return result

func _run() -> void:
	var map_hash := FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn")
	await _load_game()
	await _tap(KEY_F12)
	await _frames(4)
	_check(game.phase == 5 and game.preview_room == Vector2i.ZERO, "F12 enters playable room 001")
	_check(player.is_on_floor() and player.position.distance_to(Vector2(72, 128)) < 0.1, "Room 001 checkpoint stands on dry ground below the soil doorway")
	_check(not game.tnt_ability.unlocked, "F12 preserves the requirement to obtain TNT from the chest")
	await _click()
	_check(game.tnt_ability.get_child_count() == 0, "Clicking before acquiring TNT cannot create a charge")
	_check(_soil_count() == 66 and game.get_node("Room001").groups.size() == 29, "All sixty-six soil cells begin intact in twenty-nine independent plugs")
	var solids_before := _other_solids()
	var solid: TileMapLayer = game.get_node("20_Solid_实体地形")
	var ray := PhysicsRayQueryParameters2D.create(Vector2(72, 120), Vector2(72, 96), 1)
	_check(not game.get_world_2d().direct_space_state.intersect_ray(ray).is_empty(), "The initial soil doorway physically blocks the upward route")
	game.tnt_ability.acquire_tnt()
	await _click()
	_check(game.tnt_ability.get_child_count() == 1, "Actual left click places one selected TNT charge")
	var charge: Node = game.tnt_ability.get_child(0)
	await _frames(100)
	_check(charge.is_on_floor() and absf(charge.position.y + 10.0 / 3.0 - 128) < 0.1, "TNT rests on the doorway's actual stone landing")
	_check(not charge.has_exploded and _soil_count() == 66, "The soil remains intact while the two-second fuse is still running")
	for frame in 40:
		if charge.has_exploded:
			break
		await _frames(1)
	_check(charge.has_exploded and absf(charge.elapsed - 2.0) < 0.02, "The real charge detonates when its two-second fuse completes")
	for frame in 60:
		if not player.is_blast_active():
			break
		await _frames(1)
	_check(solid.get_cell_source_id(Vector2i(8, 13)) == -1 and solid.get_cell_source_id(Vector2i(9, 13)) == -1, "The blast clears the complete two-cell soil doorway")
	_check(player.position.y < 104 and _flight.y < -24, "The entire slime body travels upward through the destroyed soil doorway")
	_check(game.get_world_2d().direct_space_state.intersect_ray(ray).is_empty(), "The removed soil leaves no invisible collision across the doorway")
	_check(solid.get_cell_source_id(Vector2i(28, 3)) == 45, "A remote soil plug is not destroyed by the local explosion")
	_check(_other_solids() == solids_before, "Every non-soil solid, including stone walls and room 017 wood, remains unchanged")
	var stone_ray := PhysicsRayQueryParameters2D.create(Vector2(60, 120), Vector2(60, 100), 1)
	_check(not game.get_world_2d().direct_space_state.intersect_ray(stone_ray).is_empty(), "The stone bordering the doorway retains its physical collider")
	_check(not game.get_node("Room017").destroyed, "A room 001 explosion does not activate room 017's breakable passage")
	var remaining_soil := _soil_count()
	await _tap(KEY_F11)
	await _tap(KEY_F12)
	await _frames(3)
	_check(_soil_count() == remaining_soil and player.is_on_floor(), "Leaving and re-entering room 001 preserves the broken soil and safe checkpoint")
	player.respawn(Vector2(252, 480))
	game._previous_feet = player.position
	for frame in 30:
		await _frames(1)
		if game.phase == 6:
			break
	_check(game.phase == 6, "Actual water contact still enters the death sequence")
	await _frames(30)
	_check(game.phase == 5 and player.position.distance_to(Vector2(72, 128)) < 0.1 and _soil_count() == remaining_soil, "Water death returns to room 001 without reconstructing destroyed soil")
	game.queue_free()
	await _frames(3)
	await _load_game()
	await _tap(KEY_F12)
	await _frames(3)
	_check(_soil_count() == 66, "A fresh scene restores every original room 001 soil block")
	_check(FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn") == map_hash, "Runtime destruction leaves the editable source map unchanged")
	var file := FileAccess.open("res://docs/room001_gameplay_validation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": _checks, "failures": _errors.size(), "errors": _errors, "scenario": "Real main scene F12, physical mouse TNT, two-second fuse, soil traversal, stone protection and session lifecycle"}, "\t"))
	file.close()
	print("Room 001 gameplay checks: %d, failures: %d" % [_checks, _errors.size()])
	quit(0 if _errors.is_empty() else 1)
