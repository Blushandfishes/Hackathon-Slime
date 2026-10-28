extends SceneTree
## Physical input through room 001's rift and into the imported playable chapter.

var game: Node2D
var player: CharacterBody2D
var gate: Node2D
var journey: Node
var _checks := 0
var _errors: Array[String] = []
var _entries := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(message)
		push_error(message)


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


func _markers(map: Node) -> Dictionary:
	var layer: TileMapLayer = map.get_node("70_Interactables_交互标记")
	var result := {}
	for cell in layer.get_used_cells():
		result[cell] = [layer.get_cell_source_id(cell), layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell)]
	return result


func _place(feet: Vector2) -> void:
	player.respawn(feet)
	game._previous_feet = feet


func _finish() -> void:
	var report := {
		"checks": _checks, "failures": _errors.size(), "errors": _errors,
		"scenario": "Actual room 001 marker replacement, physical approach and Z, preview/Q pause, single same-instance 3D promotion, WASD and preserved 2D progress",
	}
	FileAccess.open("res://docs/dimension_gate_3d_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print("Dimension gate 3D checks: %d, failures: %d" % [_checks, _errors.size()])
	# The source chapter's footsteps have six-second asynchronous lifetimes.
	# Let those normal effects finish before tearing down the promoted world.
	if journey.in_3d:
		current_scene.get_node("player").CAN_MOVE = false
		await _frames(380)
	var active := current_scene
	current_scene = null
	if is_instance_valid(active):
		active.queue_free()
	await _frames(3)
	if is_instance_valid(journey.saved_2d_scene):
		journey.saved_2d_scene.free()
		journey.saved_2d_scene = null
	for audio in root.get_node("Glb").get_children():
		if audio is AudioStreamPlayer:
			audio.stop()
			audio.stream = null
	# Give the audio mixer a wall-clock opportunity to release stopped decoders.
	OS.delay_msec(50)
	await _frames(3)
	quit(0 if _errors.is_empty() else 1)


func _run() -> void:
	var map_hash := FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn")
	var map: Node2D = load("res://scenes/levels/whitebox_test1.tscn").instantiate()
	var original_marks := _markers(map)
	map.free()
	game = load("res://scenes/levels/slime_adventure.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	gate = game.get_node("DimensionGate")
	journey = root.get_node("DimensionalJourney")
	journey.entered_3d.connect(func() -> void: _entries += 1)
	await _frames(4)
	_check(player.dimension == 1 and game.preview_room == Vector2i(5, 1), "The merged game still starts in room 014's one-dimensional opening")
	_check(not gate.can_enter() and not gate.begin_unfold(), "Room 001 cannot be entered during the one-dimensional intro")
	_check(gate.position.is_equal_approx(Vector2(276, 124)), "The rift occupies the actual original room 001 chest position")
	var expected_marks := original_marks.duplicate(true)
	for cell in [Vector2i(34, 15), Vector2i(95, 60), Vector2i(195, 36)]:
		expected_marks.erase(cell)
	_check(_markers(game) == expected_marks, "Only the room 001 chest and existing room 013/019 runtime replacements are removed")
	await _tap(KEY_F12)
	_check(game.phase == game.Intro.PLAY and player.dimension == 2, "F12 enters playable two-dimensional room 001")
	await _tap(KEY_Z)
	_check(not gate.opening and current_scene == game, "Z away from the rift does not change dimensions")
	for frame in 2000:
		if gate.preview_ready:
			break
		await _frames(1)
		# Allow the background loader wall-clock time under an uncapped headless run.
		OS.delay_msec(1)
	_check(gate.preview_ready, "The self-contained imported 3D scene loads as a real preview")
	if not gate.preview_ready:
		await _finish()
		return
	var stage: Node3D = gate._stage
	var hero: CharacterBody3D = stage.get_node("player")
	var preview_origin := hero.position
	_check(stage.get_viewport() != root and not hero.CAN_MOVE, "The preview is isolated in its own viewport and cannot move")
	var far_proximity: float = gate.proximity
	var ripple_clock: float = gate._clock
	await _frames(10)
	_check(gate._clock > ripple_clock and game._hint.text.contains("曲翘点"), "The rift continuously animates and guides the player toward it")
	# Cell x=31 is the solid left wall; x=260 is inside the chest's dry chamber.
	_place(Vector2(260, 128))
	await _frames(4)
	var approach_proximity: float = gate.proximity
	_check(approach_proximity > far_proximity and approach_proximity > 0.7, "Approaching the rift strengthens the distortion and preview")
	_key(KEY_D, true)
	for frame in 30:
		await _frames(1)
		if gate.can_enter():
			break
	_key(KEY_D, false)
	await _frames(2)
	_check(gate.can_enter() and game._hint.text.contains("Z"), "Walking into the rift displays the Z prompt")
	_check(hero.position.is_equal_approx(preview_origin), "Moving the 2D slime does not move the preview's 3D slime")
	var near_clock: float = gate._clock
	await _tap(KEY_Q)
	var paused_clock: float = gate._clock
	await _frames(20)
	_check(game.ability_menu.is_open() and is_equal_approx(gate._clock, paused_clock), "Q freezes the nearby rift's ripple and camera animation")
	_check(not gate.can_enter(), "The ability menu prevents accidental portal activation")
	await _tap(KEY_Q)
	await _frames(2)
	_check(gate._clock > near_clock and gate.can_enter(), "Closing Q resumes the rift and restores its interaction")
	game.tnt_ability.acquire_tnt()
	var source_player_position := player.position
	await _tap(KEY_Z)
	_check(gate.opening and game.phase == game.Intro.ASCEND and not player.controls_enabled, "One actual Z press begins unfolding and freezes 2D movement")
	await _tap(KEY_Z)
	_check(_entries == 0 and not gate.begin_unfold(), "Repeated Z cannot create a second transition")
	await _frames(14)
	_check(gate.openness > 0.0 and gate.openness < 1.0, "The transition has a real intermediate unfolding state")
	var early_openness: float = gate.openness
	await _tap(KEY_Q)
	var paused_open: float = gate.openness
	await _frames(30)
	_check(game.ability_menu.is_open() and is_equal_approx(gate.openness, paused_open), "Q pauses unfolding without transferring to 3D in the background")
	await _tap(KEY_Q)
	_check(not player.controls_enabled, "Closing Q during unfolding does not prematurely restore 2D control")
	await _frames(14)
	_check(gate.openness > early_openness, "Unfolding continues after the menu closes")
	for frame in 180:
		if journey.in_3d:
			break
		await _frames(1)
	_check(journey.in_3d and _entries == 1, "The transition completes exactly once")
	if not journey.in_3d:
		await _finish()
		return
	_check(current_scene == stage and stage.scene_file_path == "res://chapters/world3d/scenes/main.tscn", "The preview's exact scene instance becomes the current playable 3D chapter")
	_check(stage.get_parent() == root and stage.get_viewport() == root, "The 3D level is promoted to the main viewport")
	_check(journey.saved_2d_scene == game and not game.is_inside_tree(), "The first chapter's live progress remains stored outside active processing")
	_check(journey.carried_tnt and game.tnt_ability.unlocked, "The acquired TNT inventory is preserved across the chapter transition")
	_check(player.position.is_equal_approx(source_player_position), "The inactive 2D slime remains at its portal position")
	_check(hero.BUDGET == 3 and hero.CAN_MOVE and hero.UI.visible, "The destination starts in three dimensions with the existing slime and controls enabled")
	_check(is_zero_approx(hero.UI.get_node("black_rect").modulate.a), "The promoted preview does not insert a second black loading fade")
	await _frames(12)
	_check(hero.is_on_floor(), "The 3D slime arrives grounded on the source level's actual floor")
	var glb: Node = root.get_node("Glb")
	var shadows_before: bool = glb.SHADOWS
	for key in [KEY_D, KEY_A, KEY_W, KEY_S]:
		var before := hero.position
		var camera: Camera3D = hero.CAM_ROOT.get_node("cam-root-2/Camera3D")
		var expected: Vector3 = camera.global_basis.x if key in [KEY_D, KEY_A] else camera.global_basis.y
		if key in [KEY_A, KEY_S]:
			expected = -expected
		_key(key, true)
		await _frames(14)
		_key(key, false)
		await _frames(3)
		_check(hero.position.distance_to(before) > 0.1, "The promoted 3D slime responds to physical %s input" % OS.get_keycode_string(key))
		_check((hero.position - before).dot(expected) > 0.1, "Physical %s moves toward its matching screen direction" % OS.get_keycode_string(key))
	_check(glb.SHADOWS == shadows_before, "S moves the 3D slime without toggling shadows")
	_check(player.position.is_equal_approx(source_player_position), "3D WASD input cannot move the preserved 2D slime")
	_check(FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn") == map_hash, "The current user-edited whitebox remains byte-for-byte intact")
	await _finish()
