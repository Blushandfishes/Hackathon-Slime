extends SceneTree
## Real scene, chest overlaps, mouse/key events and timed TNT explosions.

var map_sha_before := FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn")
var _checks := 0
var _errors: Array[String] = []
var game: Node2D
var player: CharacterBody2D
var ability: Node2D
var _collected := 0
var _finished: Dictionary = {}
var _detonations := 0
var _fixture: Node2D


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


func _click(point: Vector2 = Vector2(10, 10)) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		# Input.parse_input_event receives window coordinates. Headless windows
		# can be 64px wide even when the game renders a 1280px viewport.
		event.position = root.get_final_transform() * point
		event.global_position = event.position
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(1)


func _wait_explosion(charge: Node) -> void:
	for index in 160:
		if not is_instance_valid(charge) or charge.has_exploded:
			return
		await _frames(1)
	_check(false, "An unpaused charge explodes within its two-second fuse")


func _wait_flight() -> void:
	for index in 90:
		if not player.is_blast_active():
			return
		await _frames(1)
	_check(false, "Player finishes the timed TNT flight")


func _solid(at: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = at
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	shape.shape = rectangle
	body.add_child(shape)
	_fixture.add_child(body)
	return body


func _reset_fixture() -> void:
	ability.clear_charges()
	player.respawn(Vector2(5000, 100))
	player.controls_enabled = true
	ability.select(&"tnt")
	_finished.clear()
	await _frames(3)


func _run() -> void:
	game = load("res://scenes/levels/slime_adventure.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	ability = game.tnt_ability
	player.blast_finished.connect(func(displacement: Vector2, blocked: bool) -> void:
		_finished = {"displacement": displacement, "blocked": blocked})
	var chest := game.get_node("Room019/TNTChest")
	chest.collected.connect(func(_body: CharacterBody2D) -> void: _collected += 1)
	await _frames(3)
	_check(not ability.unlocked and ability.selected == &"", "New game starts without TNT")
	await _click()
	_check(ability.get_child_count() == 0 and player.dimension == 1, "Mouse click cannot place TNT before obtaining it or during 1D")
	await _tap(KEY_F9)
	await _frames(4)
	_check(game.preview_room == Vector2i(2, 2) and player.position.distance_to(Vector2(816, 488)) < 0.2,
		"F9 enters the existing room 019 at its grounded spawn")
	_check(not ability.unlocked and not chest.opened, "Entering room 019 alone does not grant the item")
	_key(KEY_A, true)
	for index in 80:
		if ability.unlocked:
			break
		await _frames(1)
	_key(KEY_A, false)
	await _frames(8)
	_check(ability.unlocked and ability.selected == &"tnt" and _collected == 1, "Touching the chest grants and selects TNT once")
	_check(chest.opened and not chest.get_node("Closed").visible and chest.get_node("Open").visible,
		"The collected chest switches to its open artwork")
	player.respawn(Vector2(816, 488))
	await _frames(3)
	player.respawn(Vector2(764, 488))
	await _frames(3)
	_check(_collected == 1, "Re-entering an opened chest does not duplicate the reward")
	await _click()
	_check(ability.get_child_count() == 1, "Physical left click places a TNT charge after collection")
	if ability.get_child_count() == 1:
		var room_charge: Node2D = ability.get_child(0)
		_check(absf(room_charge.global_position.x - player.global_position.x) < 0.1, "TNT is placed at the slime's feet")
		await _wait_explosion(room_charge)
		_check(player.is_blast_active(), "The actual room charge launches a nearby player")
		await _wait_flight()
		_check(_finished.has("displacement") and _finished.displacement.y < -10.0, "Room 019 explosion launches upward instead of damaging or resetting the player")

	# Reproduce placement while stepping off the room's eight-pixel ledge.
	# The TNT must settle with the player instead of hovering above its head.
	game.enter_tnt_room()
	player.respawn(Vector2(763.4984, 487.9813))
	await _frames(3)
	_key(KEY_D, true)
	await _frames(49)
	_key(KEY_D, false)
	await _frames(8)
	_check(not player.is_on_floor() and player.position.y < 495.0, "Real-room regression places TNT while the slime is stepping off a ledge")
	await _click()
	if ability.get_child_count() == 1:
		var falling_charge: Node2D = ability.get_child(0)
		var placed_y: float = falling_charge.position.y
		_finished.clear()
		await _wait_explosion(falling_charge)
		_check(falling_charge.position.y > placed_y + 2.0, "Airborne TNT falls onto the same lower platform as the slime")
		_check(player.is_blast_active() and player._blast_direction.y < -0.99, "Settled TNT launches the player upward rather than into the floor")
		await _wait_flight()
		_check(_finished.has("displacement") and (_finished.displacement as Vector2).distance_to(Vector2(0, -80)) < 0.1,
			"Room 019 ledge placement produces the full unobstructed eighty-pixel upward flight")
	else:
		_check(false, "Airborne placement creates exactly one charge for the room regression")

	# A controlled open region removes unrelated map walls from timing/direction tests.
	game.set_physics_process(false)
	_fixture = Node2D.new()
	game.add_child(_fixture)
	_solid(Vector2(5000, 104), Vector2(800, 8))
	await _reset_fixture()
	await _click()
	var charge: Node2D = ability.get_child(0)
	await _frames(114)
	_check(not charge.has_exploded and charge.elapsed < 2.0, "The fuse does not detonate early")
	await _wait_explosion(charge)
	_check(absf(charge.elapsed - 2.0) <= 0.017, "Fuse lasts exactly two seconds of unpaused physics time")
	await _wait_flight()
	_check(_finished.has("displacement") and (_finished.displacement as Vector2).distance_to(Vector2(0, -80)) < 0.1,
		"Standing over a real TNT travels exactly ten tiles upward in open space")
	_check(not _finished.get("blocked", true), "Unobstructed real TNT flight has no collision")

	await _reset_fixture()
	await _click()
	charge = ability.get_child(0)
	_key(KEY_D, true)
	await _frames(12)
	_key(KEY_D, false)
	await _frames(12)
	await _wait_explosion(charge)
	var outward: Vector2 = player._blast_direction
	_check(player.is_blast_active() and outward.x > 0.99 and outward.y < 0.0,
		"Moving beside TNT makes the explosion use the TNT-to-player radial direction")
	await _wait_flight()
	_check((_finished.displacement as Vector2).distance_to(outward * 80) < 0.1, "Sideways radial launch retains its full ten-tile distance")

	await _reset_fixture()
	await _click()
	charge = ability.get_child(0)
	player.controls_enabled = false
	player.respawn(Vector2(5018, 82))
	charge.exploded.connect(func(_origin: Vector2, _radius: float) -> void: player.controls_enabled = true)
	await _wait_explosion(charge)
	outward = player._blast_direction
	_check(outward.x > 0.6 and outward.y < -0.6, "Off-axis position produces a genuine diagonal launch")
	await _wait_flight()
	_check((_finished.displacement as Vector2).distance_to(outward * 80) < 0.1, "Diagonal TNT displacement is eighty pixels along its angle")

	await _reset_fixture()
	await _click()
	charge = ability.get_child(0)
	player.respawn(Vector2(5060, 100))
	await _wait_explosion(charge)
	await _frames(3)
	_check(not player.is_blast_active() and _finished.is_empty(), "A player outside the blast radius is unaffected")

	await _reset_fixture()
	await _click()
	charge = ability.get_child(0)
	var shield := _solid(Vector2(5010, 85), Vector2(1, 30))
	player.respawn(Vector2(5020, 100))
	await _frames(2)
	await _wait_explosion(charge)
	_check(not player.is_blast_active() and _finished.is_empty(), "Solid terrain between charge and player blocks the explosion")
	ability.clear_charges()
	player.respawn(Vector2(5005.73, 100))
	await _frames(3)
	await _click()
	_check(ability.get_child_count() == 0, "Placement rejects a TNT box that would overlap solid terrain")
	shield.queue_free()
	await _frames(2)

	await _reset_fixture()
	await _click()
	charge = ability.get_child(0)
	await _frames(12)
	await _tap(KEY_Q)
	var frozen_fuse: float = charge.elapsed
	await _click()
	await _frames(140)
	_check(game.ability_menu.is_open() and is_equal_approx(charge.elapsed, frozen_fuse), "Q freezes the fuse for the entire ability-selection pause")
	_check(ability.get_child_count() == 1, "Clicking while the ability menu is open does not place another TNT")
	await _tap(KEY_ESCAPE)
	await _wait_explosion(charge)
	await _frames(5)
	await _tap(KEY_Q)
	var frozen_position: Vector2 = player.position
	await _frames(80)
	_check(player.is_blast_active() and player.position == frozen_position, "Q also pauses the ongoing player knockback")
	await _tap(KEY_ESCAPE)
	await _wait_flight()
	_check((_finished.displacement as Vector2).distance_to(Vector2(0, -80)) < 0.1, "Closing the menu resumes the complete remaining launch")

	await _reset_fixture()
	await _tap(KEY_Q)
	await _frames(3)
	await _click(game.ability_menu._normal_button.get_global_rect().get_center())
	_check(not game.ability_menu.is_open() and ability.selected == &"", "Clicking ordinary form deselects TNT")
	await _click()
	_check(ability.get_child_count() == 0, "Left click cannot place TNT while ordinary form is selected")
	await _tap(KEY_Q)
	await _frames(3)
	await _click(game.ability_menu._tnt_button.get_global_rect().get_center())
	_check(not game.ability_menu.is_open() and ability.selected == &"tnt", "Clicking the TNT entry selects the acquired item")
	_check(ability.get_child_count() == 0, "The selection click is consumed by the menu rather than placing a charge")

	game.set_physics_process(true)
	for shortcut: Key in [KEY_F7, KEY_F8, KEY_F9]:
		game.enter_tnt_room()
		await _frames(3)
		await _click()
		_check(ability.get_child_count() == 1, "A charge exists before testing room shortcut cleanup")
		var old_charge: Node = ability.get_child(0)
		old_charge.exploded.connect(func(_at: Vector2, _radius: float) -> void: _detonations += 1)
		await _tap(shortcut)
		await _frames(140)
		_check(ability.get_child_count() == 0 and not is_instance_valid(old_charge) and _detonations == 0,
			"Room shortcut removes pending TNT without any delayed explosion")
		_check(ability.unlocked and ability.selected == &"tnt", "Acquired TNT remains available across room shortcuts")
	await _tap(KEY_F8)
	await _click()
	_check(ability.get_child_count() == 0, "Even an acquired TNT cannot be placed during the one-dimensional opening")

	var original: Node = load("res://scenes/levels/whitebox_test1.tscn").instantiate()
	var original_marks: TileMapLayer = original.get_node("70_Interactables_交互标记")
	var live_marks: TileMapLayer = game.get_node("70_Interactables_交互标记")
	var changed_cells: Array[Vector2i] = []
	for cell: Vector2i in original_marks.get_used_cells():
		if original_marks.get_cell_source_id(cell) != live_marks.get_cell_source_id(cell):
			changed_cells.append(cell)
	_check(changed_cells.size() == 3 and changed_cells.has(Vector2i(95, 60)) and changed_cells.has(Vector2i(195, 36)) and changed_cells.has(Vector2i(34, 15)), "Only the TNT chest, lever and room 001 dimensional gate markers are replaced in the running map")
	original.free()
	_check(FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn") == map_sha_before, "The editable source whitebox is never rewritten by TNT gameplay")
	var report := {"checks": _checks, "errors": _errors, "passed": _errors.is_empty()}
	FileAccess.open("res://docs/tnt_gameplay_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	game.queue_free()
	await process_frame
	quit(0 if _errors.is_empty() else 1)
