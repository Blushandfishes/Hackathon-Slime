extends SceneTree

var _checks := 0
var _errors: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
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

func _ray(world: Node2D, from: Vector2, to: Vector2, mask: int) -> Dictionary:
	return world.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, mask))

func _run() -> void:
	var hash_before := FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn")
	var world: Node2D = load("res://scenes/levels/whitebox_test1.tscn").instantiate()
	world.show_guides_in_game = false
	world.show_preview_hud = false
	root.add_child(world)
	current_scene = world
	var old_platforms: TileMapLayer = world.get_node("30_OneWay_单向平台")
	var marks: TileMapLayer = world.get_node("70_Interactables_交互标记")
	var old_count := old_platforms.get_used_cells().size()
	var old_marks := marks.get_used_cells().size()
	var lift = load("res://scenes/levels/room_013_lift.tscn").instantiate()
	lift.position = Vector2(1280, 176)
	world.add_child(lift)
	lift.setup(world)
	lift.setup(world)
	await _frames(3)
	_check(old_platforms.get_used_cells().size() == old_count - 4, "Exactly four original underwater platform cells replaced")
	_check(marks.get_used_cells().size() == old_marks - 1 and marks.get_cell_source_id(Vector2i(195,36)) == -1, "Only original lever cell replaced, setup is idempotent")
	_check(not lift.triggered and not lift.is_raised, "Platform starts submerged and lever is idle")
	var original_hit := _ray(world, Vector2(1496, 325), Vector2(1496, 339), 2)
	_check(not original_hit.is_empty() and absf(original_hit.position.y - 329.5) < 0.05, "Replacement collision starts at exact original platform top")
	var player = load("res://scenes/player/normal_slime.tscn").instantiate()
	player.position = lift.get_node("Spawn").global_position
	world.add_child(player)
	await _frames(10)
	_check(player.is_on_floor() and absf(player.position.y - 296) < 0.1, "Room 013 shortcut spawn is dry and grounded")
	var activations := [0]
	lift.activated.connect(func() -> void: activations[0] += 1)
	_key(KEY_A, true)
	await _frames(14)
	_key(KEY_A, false)
	await _frames(2)
	_check(lift.triggered and activations[0] == 1, "Real slime contact activates existing lever once")
	lift.set_paused(true)
	var paused_y: float = lift.platform.position.y
	var paused_progress: float = lift.raise_progress
	await _frames(30)
	_check(lift.platform.position.y == paused_y and lift.raise_progress == paused_progress, "Menu pause freezes platform movement and elapsed time")
	# A rider is carried by the moving body; water lethality is tested by the host.
	player.respawn(Vector2(1496, lift.platform.global_position.y - 1.0))
	await _frames(10)
	_check(player.is_on_floor(), "Player lands on paused moving platform")
	lift.set_paused(false)
	await _frames(130)
	_check(lift.is_raised and is_equal_approx(lift.platform.global_position.y, 319.0), "Platform finishes one pixel above lethal water surface")
	_check(player.is_on_floor() and absf(player.position.y - 319) < 0.2, "Moving collision carries rider to final water-safe top")
	var final_hit := _ray(world, Vector2(1496,310), Vector2(1496,337), 2)
	_check(not final_hit.is_empty() and absf(final_hit.position.y - 319) < 0.05, "Final collision follows the raised visible platform")
	var ghost_hit := _ray(world, Vector2(1496,322), Vector2(1496,337), 2)
	_check(ghost_hit.is_empty(), "Old submerged collision is removed without a ghost platform")
	lift.activate()
	_check(activations[0] == 1 and lift.is_raised, "Lever remains latched and cannot restart the lift")
	player.respawn(Vector2(1506,319))
	await _frames(4)
	_key(KEY_W, true)
	_key(KEY_D, true)
	await _frames(1)
	_key(KEY_W, false)
	await _frames(40)
	_key(KEY_D, false)
	await _frames(10)
	_check(player.position.x > 1544 and player.is_on_floor() and absf(player.position.y - 296) < 0.2, "Normal jump reaches the right bank from surfaced platform")
	var bomb = load("res://scenes/items/tnt_charge.tscn").instantiate()
	bomb.position = Vector2(1496,310)
	bomb.fuse_seconds = 10.0
	world.add_child(bomb)
	await _frames(30)
	_check(bomb.is_on_floor() and absf(bomb.position.y + bomb.PLACEMENT_HALF_EXTENTS.y - 319) < 0.2, "TNT also lands on the raised one-way platform")
	_check(FileAccess.get_sha256("res://scenes/levels/whitebox_test1.tscn") == hash_before, "Original editable map remains unchanged")
	var report := {"checks": _checks, "errors": _errors, "passed": _errors.is_empty(), "platform_initial_top":329.5,"platform_final_top":319.0,"water_surface":320.0}
	FileAccess.open("res://docs/room013_lift_validation.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report))
	world.queue_free()
	await process_frame
	quit(0 if _errors.is_empty() else 1)
