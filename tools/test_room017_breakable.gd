extends SceneTree

var _checks := 0
var _errors: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(message)
		push_error(message)

func _frames(count: int) -> void:
	for index in count:
		await physics_frame
		await process_frame

func _ray(world: Node2D, from: Vector2, to: Vector2) -> Dictionary:
	return world.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, 1))

func _run() -> void:
	var hash_before := FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn")
	var world: Node2D = load("res://scenes/levels/whitebox_test1.tscn").instantiate()
	world.show_guides_in_game = false
	world.show_preview_hud = false
	root.add_child(world)
	current_scene = world
	var solid: TileMapLayer = world.get_node("20_Solid_实体地形")
	var count_before := solid.get_used_cells().size()
	var plug = load("res://scenes/levels/room_017_breakable.tscn").instantiate()
	plug.position = Vector2(0, 352)
	world.add_child(plug)
	plug.setup(world)
	plug.setup(world)
	await _frames(3)
	_check(plug._cells.size() == 10 and not plug.destroyed, "Only the ten upper wooden cells form the unopened plug")
	_check(solid.get_used_cells().size() == count_before, "Setup is idempotent and retains the original art and collision")
	var player = load("res://scenes/player/normal_slime.tscn").instantiate()
	player.position = plug.get_node("Spawn").global_position
	world.add_child(player)
	await _frames(5)
	_check(player.is_on_floor() and absf(player.position.y - 472) < 0.1, "Room 017 spawn is grounded on a dry original wooden floor")
	player.apply_blast(Vector2.UP, 80)
	await _frames(32)
	_check(player.position.y > 440, "The unopened plug physically blocks a full upward TNT launch")
	player.respawn(Vector2(112, 472))
	await _frames(5)
	plug.explode(Vector2(112, 473), 32)
	_check(not plug.destroyed, "A blast more than 32 pixels from the exposed wood does not damage it")
	plug.explode(Vector2(112, 468.6667), 0)
	_check(not plug.destroyed, "Zero-radius explosions cannot open the passage")
	# A temporary stone barrier tests occlusion independently of the wood itself.
	var shield := StaticBody2D.new()
	shield.collision_layer = 1
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(60, 4)
	collider.shape = shape
	shield.add_child(collider)
	world.add_child(shield)
	shield.position = Vector2(112, 450)
	await _frames(3)
	plug.explode(Vector2(112, 468.6667), 32)
	_check(not plug.destroyed, "Solid stone shields the wood from nearby explosions")
	shield.free()
	await _frames(2)
	var opened_count := [0]
	plug.opened.connect(func() -> void: opened_count[0] += 1)
	plug.explode(Vector2(112, 468.6667), 32)
	_check(plug.destroyed and opened_count[0] == 1, "A floor TNT reaches the exposed lower face and breaks the complete two-row plug")
	_check(solid.get_used_cells().size() == count_before - 10, "Exactly ten blocking wooden cells disappear, with the floor and stone retained")
	for y in [53, 54]:
		for x in range(11, 16):
			_check(solid.get_cell_source_id(Vector2i(x,y)) == -1, "Opening cell %d,%d has no visible tile remaining" % [x,y])
	var floor_intact := true
	for x in range(11, 25):
		floor_intact = floor_intact and solid.get_cell_source_id(Vector2i(x,59)) != -1
	_check(floor_intact, "All fourteen lower wooden floor cells remain as a safe landing")
	# Start the launch in the same callback turn as destruction, as TNTAbility does.
	player.apply_blast(Vector2.UP, 80)
	await _frames(31)
	_check(player.position.y < 424 and player.position.y >= 390, "The real 7.5-pixel body passes through the opened ceiling into the upper room area")
	_check(absf(player.position.x - 112) < 0.1, "Opening the passage does not displace the upward launch sideways")
	var opening_ray := _ray(world, Vector2(112, 448), Vector2(112, 412))
	_check(opening_ray.is_empty(), "No invisible collision remains in the removed two-row plug")
	var stone_ray := _ray(world, Vector2(112, 412), Vector2(112, 376))
	_check(not stone_ray.is_empty(), "Permanent stone ceiling remains solid")
	await _frames(90)
	_check(player.is_on_floor() and absf(player.position.y - 472) < 0.1, "The player can land safely on the preserved wooden floor after flying up")
	player.apply_blast(Vector2.UP, 80)
	await _frames(31)
	var left := InputEventKey.new()
	left.keycode = KEY_A
	left.physical_keycode = KEY_A
	left.pressed = true
	Input.parse_input_event(left)
	await _frames(30)
	left = InputEventKey.new()
	left.keycode = KEY_A
	left.physical_keycode = KEY_A
	left.pressed = false
	Input.parse_input_event(left)
	await _frames(4)
	_check(player.position.x < 84 and player.is_on_floor() and absf(player.position.y - 424) < 0.1, "The player can move left after the upward launch and land on the upper passage floor")
	plug.explode(Vector2(112, 468.6667), 32)
	plug.setup(world)
	_check(opened_count[0] == 1 and solid.get_used_cells().size() == count_before - 10, "Repeated blasts and room setup cannot restore or repeatedly destroy the opening")
	_check(FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn") == hash_before, "Editable source map is byte-for-byte unchanged")
	var file := FileAccess.open("res://docs/room017_breakable_validation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":_checks,"passed":_checks-_errors.size(),"errors":_errors}, "\t"))
	file.close()
	print("ROOM017 BREAKABLE ", _checks - _errors.size(), "/", _checks)
	quit(0 if _errors.is_empty() else 1)
