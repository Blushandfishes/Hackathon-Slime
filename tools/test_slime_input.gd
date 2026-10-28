extends SceneTree

var _errors: Array[String] = []
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_errors.append(description)
		push_error(description)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _frames(count: int) -> void:
	for index in count:
		await physics_frame
		await process_frame


func _run() -> void:
	var arena := Node2D.new()
	root.add_child(arena)
	var floor_body := StaticBody2D.new()
	var floor_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(320, 8)
	floor_shape.shape = rectangle
	floor_body.position = Vector2(160, 104)
	floor_body.add_child(floor_shape)
	arena.add_child(floor_body)
	var player = load("res://scenes/player/normal_slime.tscn").instantiate()
	player.position = Vector2(40, 100)
	arena.add_child(player)
	var menu = load("res://scenes/ui/ability_selector.tscn").instantiate()
	arena.add_child(menu)
	await _frames(6)
	_check(player.dimension == 2 and player.is_on_floor(), "Standalone slime starts in 2D and stands on ground")
	_key(KEY_D, true)
	await _frames(30)
	_key(KEY_D, false)
	_check(player.position.x > 78 and player.position.x < 90, "Physical D moves right at normal speed")
	_check(not player.sprite.flip_h and player.sprite.frame == 0, "Moving slime keeps the front-facing pose")
	await _frames(12)
	_key(KEY_W, true)
	await _frames(1)
	_key(KEY_W, false)
	var highest: float = player.position.y
	for index in 42:
		await _frames(1)
		highest = minf(highest, player.position.y)
	_check(highest < 76 and highest > 71, "W jumps about 26 pixels, enough for 24-pixel test steps")
	await _frames(20)
	_check(player.is_on_floor(), "Jump lands back on the floor")
	player.respawn(Vector2(40, 72))
	player.one_dimensional_bounds = Vector2(20, 80)
	player.set_dimension(1)
	_key(KEY_W, true)
	_key(KEY_D, true)
	await _frames(60)
	_key(KEY_W, false)
	_key(KEY_D, false)
	_check(player.position == Vector2(80, 72), "1D movement is horizontally bounded and ignores jumping")
	_check(player.collision_mask == 0 and not player.sprite.visible, "1D slice ignores 2D terrain and hides full sprite")
	_key(KEY_A, true)
	await _frames(60)
	_key(KEY_A, false)
	_check(player.position == Vector2(20, 72), "Physical A reaches the left 1D bound")
	player.respawn(Vector2(50, 80))
	await _frames(2)
	_check(player.position.y == 80, "Respawn updates the fixed 1D slice height")
	player.set_dimension(2)
	_check(player.collision_mask == 3 and player.sprite.visible, "Returning to 2D restores the terrain and one-way collision masks")
	await _frames(30)
	_check(player.is_on_floor(), "Slime lands normally after unfolding")
	_key(KEY_Q, true)
	await _frames(1)
	_key(KEY_Q, false)
	_check(menu.is_open(), "Q opens the empty ability selector")
	_check(player.controls_enabled, "Selector leaves host control-state ownership intact")
	_key(KEY_Q, true)
	await _frames(1)
	_key(KEY_Q, false)
	_check(not menu.is_open(), "Q closes the selector")
	menu.set_open(true)
	_key(KEY_ESCAPE, true)
	await _frames(1)
	_key(KEY_ESCAPE, false)
	_check(not menu.is_open(), "Escape closes the selector")
	_key(KEY_S, true)
	await _frames(1)
	_check(Input.is_action_pressed("move_down"), "Physical S maps to downward movement")
	_key(KEY_S, false)
	_key(KEY_Z, true)
	await _frames(1)
	_check(Input.is_action_pressed("dimension_unfold"), "Physical Z maps to dimension unfolding")
	_key(KEY_Z, false)
	var report := {"checks": _checks, "errors": _errors, "passed": _errors.is_empty()}
	FileAccess.open("res://docs/slime_input_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	arena.queue_free()
	await process_frame
	quit(0 if _errors.is_empty() else 1)
