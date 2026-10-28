extends SceneTree
## Selective 2D integration checks. Run with --headless --path . --script this file.
## Reports are written only by the completed run; no menu, intro or 3D is loaded.

const MAP_PATH := "res://scenes/levels/main/main_levels.tscn"
const GAME_PATH := "res://scenes/levels/tests/slime_test.tscn"
const REPORT_PATH := "res://docs/slime_test_validation.json"
const SOIL_KEY := "分类/20_Solid_实体地形/vol2/terrain/sky_left.png"

var checks := 0
var errors: Array[String] = []
var sections: Dictionary = {}
var arena: Node2D
var game
var player
var blast_result: Dictionary = {}
var deaths := 0
var original_solids: Dictionary = {}
var source_hash := ""


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)


func frames(count: int) -> void:
	for index in count:
		await physics_frame
		await process_frame


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func tap(code: Key) -> void:
	key(code, true)
	await frames(1)
	key(code, false)
	await frames(1)


func click() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = Vector2(8, 8)
		event.global_position = event.position
		Input.parse_input_event(event)
		await frames(1)


func body(at: Vector2, size: Vector2, one_way: bool = false) -> StaticBody2D:
	var result := StaticBody2D.new()
	result.position = at
	result.collision_layer = 2 if one_way else 1
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	collision.shape = rectangle
	collision.one_way_collision = one_way
	result.add_child(collision)
	arena.add_child(result)
	return result


func snapshot(layer: TileMapLayer, excluded: Array = []) -> Dictionary:
	var result: Dictionary = {}
	for cell: Vector2i in layer.get_used_cells():
		if not excluded.has(cell):
			result[cell] = [layer.get_cell_source_id(cell), layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell)]
	return result


func asset_cells(layer: TileMapLayer, asset_key: String, area: Rect2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell: Vector2i in layer.get_used_cells():
		if area.has_point(cell):
			var data := layer.get_cell_tile_data(cell)
			if data != null and data.get_custom_data("asset_key") == asset_key:
				result.append(cell)
	return result


func ray(world: Node2D, start: Vector2, end: Vector2, mask: int = 1) -> Dictionary:
	return world.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(start, end, mask))


func finish_blast() -> void:
	for index in 65:
		if not player.is_blast_active():
			return
		await frames(1)
	check(false, "TNT flight finishes within its bounded duration")


func wait_charge(charge) -> void:
	for index in 130:
		if not is_instance_valid(charge) or charge.has_exploded:
			return
		await frames(1)
	check(false, "An unpaused real charge detonates after its two-second fuse")


func wait_respawn() -> void:
	for index in 90:
		if player.controls_enabled and is_equal_approx(player.modulate.a, 1.0):
			return
		await frames(1)
	print("RESPAWN DIAGNOSTIC ", {"position": player.position, "controls": player.controls_enabled,
		"alpha": player.modulate.a, "menu_open": game.ability_menu.is_open(), "respawning": game._respawning,
		"tween_elapsed": game._respawn_tween.get_total_elapsed_time(), "tween_running": game._respawn_tween.is_running()})
	check(false, "Water death completes its fade and restores controls")


func record_section(name: String, first_check: int, first_error: int) -> void:
	sections[name] = {"checks": checks - first_check, "failures": errors.size() - first_error}


func test_player() -> void:
	var first_check := checks
	var first_error := errors.size()
	arena = Node2D.new()
	arena.name = "SelectivePlayerArena"
	root.add_child(arena)
	current_scene = arena
	var floor_body := body(Vector2(0, 204), Vector2(800, 8))
	player = load("res://scenes/player/normal_slime.tscn").instantiate()
	arena.add_child(player)
	player.blast_finished.connect(func(displacement: Vector2, blocked: bool) -> void:
		blast_result = {"displacement": displacement, "blocked": blocked})
	player.respawn(Vector2(0, 200))
	await frames(5)
	check(player.is_on_floor(), "Standalone 2D slime rests on a real supporting floor")
	await tap(KEY_W)
	check(player.velocity.y < -130, "Physical W launches a grounded jump")
	await frames(20)
	await tap(KEY_SPACE)
	check(player.velocity.y < -130, "A fresh Space press launches the airborne second jump")
	await frames(3)
	var before_third: float = player.velocity.y
	await tap(KEY_SPACE)
	check(player.velocity.y > before_third, "A third press does not grant a third jump")
	await frames(80)
	check(player.is_on_floor(), "Double jump returns to the supporting floor")
	await tap(KEY_SPACE)
	check(player.velocity.y < -130, "Landing restores the jump allowance")
	key(KEY_SPACE, true)
	await frames(130)
	key(KEY_SPACE, false)
	await frames(2)
	check(player.is_on_floor(), "Holding jump does not repeat jumps or bounce after landing")
	floor_body.queue_free()
	await frames(2)
	for direction: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(1, -1).normalized()]:
		player.respawn(Vector2.ZERO)
		blast_result.clear()
		player.apply_blast(direction, 80.0)
		await finish_blast()
		check(blast_result.has("displacement") and Vector2(blast_result.get("displacement", Vector2.ZERO)).distance_to(direction * 80.0) < 0.1,
			"Unobstructed blast travels exactly 80 world pixels along %s" % direction)
		check(not blast_result.get("blocked", true), "Free blast reports no solid collision")
	var wall := body(Vector2(37, -20), Vector2(1, 80))
	await frames(2)
	player.respawn(Vector2.ZERO)
	blast_result.clear()
	player.apply_blast(Vector2.RIGHT, 80.0)
	await finish_blast()
	check(blast_result.get("blocked", false) and player.position.x < 33.0 and player.position.x > 31.5,
		"Swept TNT movement stops at a one-pixel wall instead of tunneling through it")
	wall.queue_free()
	await frames(2)
	player.respawn(Vector2.ZERO)
	player.apply_blast(Vector2.RIGHT, 80.0)
	await frames(8)
	var frozen: Vector2 = player.position
	player.controls_enabled = false
	await frames(35)
	check(player.position == frozen and player.is_blast_active(), "Paused player controls freeze an in-progress TNT flight")
	player.controls_enabled = true
	await finish_blast()
	check(Vector2(blast_result.get("displacement", Vector2.ZERO)).distance_to(Vector2(80, 0)) < 0.1,
		"Resuming TNT movement retains its complete 80-pixel distance")
	player.apply_blast(Vector2.UP, 80.0)
	await frames(3)
	player.respawn(Vector2(0, 200))
	check(not player.is_blast_active() and player.sprite.visible, "Respawn cancels TNT motion and restores the ordinary sprite")
	# Exercise the actual charge-to-ability-to-player path in known free geometry.
	floor_body = body(Vector2(0, 204), Vector2(800, 8))
	var ability = load("res://scripts/items/tnt_ability.gd").new()
	ability.player_path = NodePath("../NormalSlime")
	arena.add_child(ability)
	ability.acquire_tnt()
	player.respawn(Vector2(0, 200))
	await frames(5)
	blast_result.clear()
	var actual_charge = ability.try_place()
	check(actual_charge != null, "The real TNT placement action accepts a dry unobstructed floor")
	if actual_charge != null:
		await wait_charge(actual_charge)
		check(is_instance_valid(actual_charge) and actual_charge.has_exploded and absf(actual_charge.elapsed - 2.0) < 0.025,
			"An actual isolated TNT charge uses a two-second physics fuse")
		await finish_blast()
		check(blast_result.has("displacement") and Vector2(blast_result.get("displacement", Vector2.ZERO)).distance_to(Vector2(0, -80)) < 0.1,
			"A real TNT explosion launches the slime exactly 80 pixels upward in free space")
		check(not blast_result.get("blocked", true), "The actual charge's free-space launch reports no collision")
	arena.queue_free()
	await frames(2)
	record_section("player_physics", first_check, first_error)


func test_game_start_and_audio() -> void:
	var first_check := checks
	var first_error := errors.size()
	source_hash = FileAccess.get_sha256(MAP_PATH)
	var source = load(MAP_PATH).instantiate()
	original_solids = snapshot(source.get_node("20_Solid_实体地形"))
	source.free()
	game = load(GAME_PATH).instantiate()
	root.add_child(game)
	current_scene = game
	player = game.get_node("NormalSlime")
	game.player_died.connect(func() -> void: deaths += 1)
	await frames(8)
	check(player.controls_enabled and game.preview_room == Vector2i(5, 1),
		"The selective level starts directly in playable 2D room 014")
	check(player.position.distance_to(Vector2(1764, 272)) < 0.5 and player.is_on_floor(), "Initial checkpoint is grounded in the existing whitebox")
	var camera: Camera2D = game.get_node("Camera2D")
	var world_view := Vector2(root.content_scale_size) / camera.zoom
	check(world_view.is_equal_approx(Vector2(320, 180)), "Gameplay camera retains a 320 by 180 world-pixel room frame")
	check(snapshot(game.get_node("20_Solid_实体地形")) == original_solids, "Gameplay setup preserves every original normal solid tile")
	check(game.tnt_ability.unlocked and game.tnt_ability.selected == &"tnt", "TNT is available in the test level without an intro or chest prerequisite")
	check(root.get_node_or_null("Glb") == null and root.get_node_or_null("DimensionalJourney") == null,
		"The selective 2D level runs without the remote 3D autoloads")
	var audio = game.get_node("GameAudio")
	check(audio.music_player.playing and audio.music_player.stream.get_length() > 30.0, "The supplied full BGM starts in the 2D level")
	check(audio.music_player.stream.loop, "BGM repeats automatically")
	var jump_count: int = audio.jump_play_count
	await tap(KEY_SPACE)
	check(audio.jump_play_count == jump_count + 1, "A real successful ground jump plays one jump effect")
	await frames(20)
	await tap(KEY_SPACE)
	check(audio.jump_play_count == jump_count + 2, "A real second jump plays one additional effect")
	await frames(3)
	await tap(KEY_SPACE)
	check(audio.jump_play_count == jump_count + 2, "A rejected third jump is silent")
	var playback = audio.music_player.get_stream_playback()
	game.enter_room(13)
	await frames(5)
	check(game.preview_room == Vector2i(4, 1) and camera.position.is_equal_approx(Vector2(1440, 264)),
		"Entering another room moves the camera to that room's original frame")
	check(audio.music_player.get_stream_playback() == playback, "Changing rooms does not restart background music")
	playback = null
	record_section("start_camera_audio", first_check, first_error)


func test_lift_and_water() -> void:
	var first_check := checks
	var first_error := errors.size()
	var lift = game.get_node("Room013")
	game.enter_room(13)
	await frames(5)
	check(not lift.triggered and not lift.is_raised and is_equal_approx(lift.rise_seconds, 2.0), "Room 013 starts with an inactive two-second underwater lift")
	check(player.is_on_floor() and player.position.distance_to(Vector2(1580, 296)) < 0.2, "Room 013 checkpoint is on dry ground")
	key(KEY_A, true)
	await frames(14)
	key(KEY_A, false)
	await frames(2)
	check(lift.triggered, "Physical contact with the original lever starts the lift")
	await tap(KEY_Q)
	var paused_progress: float = lift.raise_progress
	var paused_y: float = lift.platform.position.y
	await frames(140)
	check(game.ability_menu.is_open() and lift.raise_progress == paused_progress and lift.platform.position.y == paused_y,
		"Q freezes the lift for longer than its full rise time")
	await tap(KEY_Q)
	await frames(125)
	check(lift.is_raised and absf(lift.platform.global_position.y - 319.0) < 0.05, "The lift rises to one pixel above the actual water surface")
	var support := ray(game, Vector2(1496, 310), Vector2(1496, 337), 2)
	check(not support.is_empty() and absf(support.get("position", Vector2.ZERO).y - 319.0) < 0.05,
		"The raised visual platform and its physical support agree")
	check(ray(game, Vector2(1496, 322), Vector2(1496, 337), 2).is_empty(), "The old underwater platform leaves no invisible collider")
	player.respawn(Vector2(1496, 319))
	await frames(5)
	check(player.is_on_floor() and deaths == 0, "Standing on the surfaced lift stays dry")
	var audio = game.get_node("GameAudio")
	var playback = audio.music_player.get_stream_playback()
	player.respawn(Vector2(1472, 320))
	await frames(2)
	check(deaths == 1 and not player.controls_enabled, "Body contact with the water surface starts exactly one death")
	await tap(KEY_Q)
	var alpha: float = player.modulate.a
	await frames(30)
	check(not player.controls_enabled and is_equal_approx(player.modulate.a, alpha), "Q pauses an ongoing water-death fade")
	await tap(KEY_Q)
	# Recover the fixture if an earlier pause assertion failed, so later water
	# checks do not merely fail because that unexpected Q left a menu open.
	if game.ability_menu.is_open():
		game.ability_menu.set_open(false)
	await wait_respawn()
	check(player.position.distance_to(Vector2(1580, 296)) < 0.5 and player.controls_enabled,
		"Water death returns to the active room's dry checkpoint")
	check(lift.is_raised and game.tnt_ability.unlocked, "Death preserves the latched lift and TNT inventory")
	check(audio.music_player.get_stream_playback() == playback, "Water death and respawn preserve BGM playback")
	playback = null
	player.respawn(Vector2(1472, 314))
	await frames(1)
	player.apply_blast(Vector2.DOWN, 80.0)
	await frames(6)
	check(deaths == 2 and not player.controls_enabled, "A fast TNT sweep into water is lethal before it can tunnel through")
	await wait_respawn()
	check(not player.is_blast_active(), "Water respawn clears the previous blast")
	check(snapshot(game.get_node("20_Solid_实体地形")) == original_solids, "Lift and water gameplay never modify ordinary solid terrain")
	record_section("lift_water", first_check, first_error)


func test_tnt_and_targeted_terrain() -> void:
	var first_check := checks
	var first_error := errors.size()
	game.enter_room(17)
	await frames(6)
	var solid: TileMapLayer = game.get_node("20_Solid_实体地形")
	var wood = game.get_node("Room017")
	var wood_cells: Array = wood._cells.duplicate()
	var other_before := snapshot(solid, wood_cells)
	check(wood_cells.size() == 10 and not wood.destroyed, "Room 017 starts with its specific ten-cell wooden plug intact")
	check(player.is_on_floor() and player.position.distance_to(Vector2(112, 472)) < 0.2, "Room 017 keeps its permanent wooden landing")
	await click()
	check(game.tnt_ability.get_child_count() == 1, "Physical left click places exactly one TNT charge")
	if game.tnt_ability.get_child_count() == 0:
		record_section("tnt_targeted_terrain", first_check, first_error)
		return
	var charge = game.tnt_ability.get_child(0)
	await frames(45)
	check(not charge.has_exploded and not wood.destroyed and charge.elapsed < 2.0, "The fuse does not detonate or break wood early")
	await tap(KEY_Q)
	var frozen_elapsed: float = charge.elapsed
	var frozen_position: Vector2 = player.position
	await frames(140)
	check(game.ability_menu.is_open() and is_equal_approx(charge.elapsed, frozen_elapsed) and player.position == frozen_position,
		"Q pauses both the live TNT fuse and player for more than two seconds")
	await click()
	check(game.tnt_ability.get_child_count() == 1, "Clicks over an open ability selector never place extra charges")
	await tap(KEY_Q)
	await wait_charge(charge)
	check(is_instance_valid(charge) and charge.has_exploded and absf(charge.elapsed - 2.0) < 0.025,
		"The real charge explodes after exactly two seconds of unpaused physics")
	check(wood.destroyed, "A real nearby TNT blast clears the room 017 wooden blockage")
	var removed := 0
	for cell: Vector2i in wood_cells:
		removed += int(solid.get_cell_source_id(cell) == -1)
	check(removed == wood_cells.size(), "All cells of the intended wooden plug disappear together")
	check(snapshot(solid, wood_cells) == other_before, "Every non-target solid, including stone and the lower landing, survives the wood blast")
	check(ray(game, Vector2(108, 446), Vector2(108, 416)).is_empty(), "The opened wooden passage has no ghost collider")
	game.enter_room(1)
	await frames(6)
	var soil = game.get_node("Room001")
	var soil_cells := asset_cells(solid, SOIL_KEY, Rect2i(0, 0, 40, 22))
	var not_soil_before := snapshot(solid, soil_cells)
	check(soil_cells.size() == 66 and soil.groups.size() == 29, "Room 001 has sixty-six soil cells in twenty-nine independent plugs")
	check(player.is_on_floor() and player.position.distance_to(Vector2(72, 128)) < 0.2, "Room 001 starts at the existing dry stone landing")
	check(not ray(game, Vector2(72, 126), Vector2(72, 100)).is_empty(), "The initial soil doorway has its real blocking collision")
	await click()
	check(game.tnt_ability.get_child_count() == 1, "The same left-click TNT action works in room 001")
	if game.tnt_ability.get_child_count() > 0:
		charge = game.tnt_ability.get_child(0)
		await wait_charge(charge)
		check(solid.get_cell_source_id(Vector2i(8, 13)) == -1 and solid.get_cell_source_id(Vector2i(9, 13)) == -1,
			"The actual explosion removes both cells of the exposed soil doorway")
		var remaining := asset_cells(solid, SOIL_KEY, Rect2i(0, 0, 40, 22))
		check(remaining.size() < soil_cells.size() and not remaining.is_empty(), "A local explosion destroys nearby plugs while leaving distant soil intact")
		check(snapshot(solid, soil_cells) == not_soil_before, "The soil blast preserves every non-soil solid and the previously opened wooden passage")
		check(ray(game, Vector2(72, 126), Vector2(72, 100)).is_empty(), "The destroyed soil doorway leaves no invisible blocking collider")
		check(not ray(game, Vector2(60, 126), Vector2(60, 100)).is_empty(), "The stone edge beside the doorway retains its collider")
	game.enter_room(17)
	await frames(4)
	check(wood.destroyed and solid.get_cell_source_id(Vector2i(11, 53)) == -1, "Changing rooms preserves the opened wooden passage within the session")
	check(FileAccess.get_sha256(MAP_PATH) == source_hash, "Gameplay destruction never rewrites the editable whitebox source")
	record_section("tnt_targeted_terrain", first_check, first_error)


func run() -> void:
	await test_player()
	await test_game_start_and_audio()
	await test_lift_and_water()
	await test_tnt_and_targeted_terrain()
	check(sections.size() == 4, "All four selective validation sections completed without a script error")
	game.tnt_ability.clear_charges()
	game.queue_free()
	await frames(3)
	# Fixed-FPS tests accelerate physics, while the audio mixer uses wall time.
	# Drain only during teardown; this does not affect any gameplay assertion.
	OS.delay_msec(100)
	var report := {
		"scene": GAME_PATH,
		"engine": Engine.get_version_info().string,
		"checks": checks,
		"errors": errors,
		"passed": errors.is_empty(),
		"sections": sections,
		"world_view_size": [320, 180],
		"unobstructed_blast_distance": 80,
		"water_deaths_observed": deaths,
		"whitebox_sha256_before": source_hash,
		"whitebox_sha256_after": FileAccess.get_sha256(MAP_PATH),
		"scope": "Selective 2D only; no intro, menu, 3D chapter or release executable is loaded."
	}
	var output := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if output != null:
		output.store_string(JSON.stringify(report, "\t"))
	else:
		push_error("Could not write selective 2D validation report")
	print(JSON.stringify(report))
	quit(0 if errors.is_empty() else 1)
