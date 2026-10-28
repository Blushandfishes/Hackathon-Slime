extends SceneTree
## Actual key presses and collision contacts verify the extra airborne jump.

var _checks := 0
var _errors: Array[String] = []
var arena: Node2D
var player: CharacterBody2D

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(label)
		push_error(label)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)

func _tap(key: Key = KEY_SPACE) -> void:
	_key(key, true)
	await _frames(1)
	_key(key, false)
	await _frames(1)

func _floor(x: float, width: float, one_way: bool = false) -> void:
	var body := StaticBody2D.new()
	body.position = Vector2(x, 204)
	body.collision_layer = 2 if one_way else 1
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(width, 8)
	shape.shape = box
	shape.one_way_collision = one_way
	body.add_child(shape)
	arena.add_child(body)

func _ground(x: float = 0) -> void:
	player.controls_enabled = true
	player.on_climbable = false
	player.set_dimension(2)
	player.respawn(Vector2(x, 200))
	await _frames(3)

func _wait_blast() -> void:
	for i in 60:
		if not player.is_blast_active():
			return
		await _frames(1)

func _run() -> void:
	arena = Node2D.new()
	root.add_child(arena)
	_floor(0, 800)
	_floor(500, 40)
	_floor(1000, 60, true)
	player = load("res://scenes/player/normal_slime.tscn").instantiate()
	arena.add_child(player)
	await _ground()
	await _tap(KEY_W)
	_check(player.velocity.y < -130 and not player.is_on_floor(), "W performs the normal grounded jump")
	await _frames(18)
	await _tap(KEY_SPACE)
	_check(player.velocity.y < -130, "A fresh Space press launches the second jump near the apex")
	await _frames(8)
	var velocity_before := player.velocity.y
	await _tap(KEY_W)
	_check(player.velocity.y > velocity_before, "A third press does not launch a third jump")
	var highest := player.position.y
	for i in 45:
		await _frames(1)
		highest = minf(highest, player.position.y)
	_check(highest < 155, "The second jump reaches higher than a single 27-pixel jump")
	await _frames(35)
	_check(player.is_on_floor(), "Double jump returns to the supporting floor")
	await _tap()
	await _frames(12)
	await _tap()
	_check(player.velocity.y < -130, "Landing restores the extra jump")

	await _ground()
	_key(KEY_SPACE, true)
	await _frames(75)
	_check(player.is_on_floor() and absf(player.position.y - 200) < 0.1, "Holding jump does not automatically double jump or bounce after landing")
	_key(KEY_SPACE, false)
	await _frames(2)

	await _ground(515)
	_key(KEY_D, true)
	for i in 20:
		await _frames(1)
		if not player.is_on_floor():
			break
	_key(KEY_D, false)
	await _tap()
	_check(player.velocity.y < -130, "Coyote-time press still performs the first jump after leaving a ledge")
	await _frames(12)
	await _tap()
	_check(player.velocity.y < -130, "Coyote jump preserves the extra airborne jump")

	await _ground(515)
	_key(KEY_D, true)
	await _frames(24)
	_key(KEY_D, false)
	await _tap()
	_check(player.velocity.y < -130, "Walking off a ledge beyond coyote time permits one airborne jump")
	await _frames(8)
	velocity_before = player.velocity.y
	await _tap()
	_check(player.velocity.y > velocity_before, "Walking off a ledge does not grant two extra airborne jumps")

	await _ground(1000)
	await _tap()
	await _frames(12)
	await _tap()
	await _frames(100)
	_check(player.is_on_floor(), "One-way platform catches the returning slime")
	await _tap()
	await _frames(12)
	await _tap()
	_check(player.velocity.y < -130, "Landing on a one-way platform also restores the extra jump")

	player.respawn(Vector2(0, 100))
	await _frames(3)
	player.controls_enabled = false
	var paused_position := player.position
	await _tap()
	await _frames(8)
	_check(player.position == paused_position, "Paused controls do not move the slime on a jump press")
	player.controls_enabled = true
	await _tap()
	_check(player.velocity.y < -130, "A pause does not consume the available airborne jump")
	player.respawn(Vector2(0, 100))
	await _frames(3)
	await _tap()
	_check(player.velocity.y < -130, "Respawning restores the available jump")
	player.set_dimension(1)
	var line_y := player.position.y
	await _tap(KEY_W)
	_check(player.position.y == line_y, "One-dimensional movement still cannot jump")
	player.set_dimension(2)
	await _frames(2)
	await _tap()
	_check(player.velocity.y < -130, "Returning to 2D restores the airborne jump")

	await _ground()
	player.on_climbable = true
	_key(KEY_W, true)
	await _frames(10)
	_key(KEY_W, false)
	_check(player.velocity.y >= -49 and player.position.y > 190, "W on a ladder retains climbing speed instead of launching a jump")
	player.on_climbable = false
	await _frames(2)
	await _tap()
	_check(player.velocity.y < -130, "Climbing does not consume the airborne jump")

	await _ground()
	var blast_start := player.position
	player.apply_blast(Vector2.UP)
	await _frames(10)
	await _tap()
	await _wait_blast()
	_check(absf(player.position.y - (blast_start.y - 80)) < 0.1, "Jump presses cannot interrupt or shorten TNT's eighty-pixel flight")
	await _frames(2)
	await _tap()
	_check(player.velocity.y < -130, "An unspent airborne jump remains usable after TNT flight")
	await _frames(8)
	velocity_before = player.velocity.y
	await _tap()
	_check(player.velocity.y > velocity_before, "TNT does not grant a second extra jump after its flight")

	await _ground()
	await _tap()
	await _frames(12)
	await _tap()
	player.apply_blast(Vector2.UP)
	await _wait_blast()
	await _frames(2)
	await _tap()
	_check(player.velocity.y >= 0, "TNT does not refill an already spent airborne jump")
	_check(not player.sprite.flip_h and player.rotation == 0, "Double jumping retains the front-facing slime")
	var report := {"checks": _checks, "errors": _errors, "passed": _errors.is_empty()}
	FileAccess.open("res://docs/double_jump_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	arena.queue_free()
	await process_frame
	quit(0 if _errors.is_empty() else 1)
