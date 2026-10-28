extends SceneTree
## Verify the physical displacement independently of the TNT fuse and pickup.

var _checks := 0
var _errors: Array[String] = []
var _arena: Node2D
var player: CharacterBody2D
var _finished: Dictionary = {}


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


func _body(at: Vector2, size: Vector2, one_way: bool = false) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = at
	body.collision_layer = 2 if one_way else 1
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	shape.shape = rectangle
	shape.one_way_collision = one_way
	body.add_child(shape)
	_arena.add_child(body)
	return body


func _begin(direction: Vector2, start: Vector2 = Vector2.ZERO) -> void:
	player.respawn(start)
	_finished.clear()
	player.apply_blast(direction, 80.0)


func _wait_blast() -> void:
	for index in 60:
		if not player.is_blast_active():
			return
		await _frames(1)
	_check(false, "Blast finishes within one second")


func _on_finished(displacement: Vector2, blocked: bool) -> void:
	_finished = {"displacement": displacement, "blocked": blocked}


func _run() -> void:
	_arena = Node2D.new()
	root.add_child(_arena)
	player = load("res://scenes/player/normal_slime.tscn").instantiate()
	_arena.add_child(player)
	player.blast_finished.connect(_on_finished)
	await _frames(2)
	var normal_texture: Texture2D = player.sprite.texture
	for direction: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN,
		Vector2(1, -1).normalized(), Vector2(-2, 1).normalized()]:
		_begin(direction)
		await _wait_blast()
		_check(_finished.has("displacement") and (_finished.displacement as Vector2).distance_to(direction * 80.0) < 0.05,
			"Free blast travels exactly ten 8px tiles along %s" % direction)
		_check(not _finished.get("blocked", true), "Free blast reports no collision")
		_check(player.rotation == 0.0 and player._blast_sprite.rotation == 0.0, "Four-way blast never rolls the body or face")
		var frame_size: Vector2 = player._blast_sprite.texture.get_size() * player._blast_sprite.scale
		_check(frame_size.is_equal_approx(Vector2(15, 15)), "Blast pose keeps the requested 15x15 display size")
	await _frames(20)
	_check(player.sprite.visible and not player._blast_sprite.visible and player.sprite.texture == normal_texture,
		"Recovery restores the same front-facing normal sprite")
	_check(player.get_node("CollisionShape2D").shape.size == Vector2(7.5, 7.5), "Blast animation never changes the collision box")

	_begin(Vector2.RIGHT)
	await _frames(15)
	_check(player.position.x > 60.0 and player.position.x < 80.0, "Distance easing starts fast and slows toward the target")
	var paused_position: Vector2 = player.position
	var paused_frame: Texture2D = player._blast_sprite.texture
	player.controls_enabled = false
	await _frames(45)
	_check(player.position == paused_position and player._blast_sprite.texture == paused_frame and player.is_blast_active(),
		"Ability menu pause freezes both travel and animation")
	player.controls_enabled = true
	await _wait_blast()
	_check((_finished.displacement as Vector2).distance_to(Vector2(80, 0)) < 0.05, "Resuming a paused blast preserves its full distance")

	var wall := _body(Vector2(37, -20), Vector2(1, 80))
	await _frames(2)
	_begin(Vector2.RIGHT)
	await _wait_blast()
	_check(_finished.get("blocked", false), "A thin solid wall ends the blast")
	_check(player.position.x > 32.0 and player.position.x < 32.8, "Swept collision prevents tunneling through a one-pixel wall")
	wall.queue_free()
	await _frames(2)

	var floor_body := _body(Vector2(0, 104), Vector2(400, 8))
	player.respawn(Vector2(0, 100))
	await _frames(3)
	_begin(Vector2.RIGHT, player.position)
	await _wait_blast()
	_check(not _finished.get("blocked", true) and absf(_finished.displacement.x - 80.0) < 0.05,
		"A horizontal blast moves along a supporting floor without being canceled")
	_begin(Vector2.DOWN, Vector2(0, 80))
	await _wait_blast()
	_check(_finished.get("blocked", false) and player.position.y <= 100.05, "A downward blast stops at the floor")
	floor_body.queue_free()
	await _frames(2)

	var ledge := _body(Vector2(0, 40), Vector2(80, 2), true)
	await _frames(2)
	_begin(Vector2.UP, Vector2(0, 80))
	await _wait_blast()
	_check(not _finished.get("blocked", true) and absf(_finished.displacement.y + 80.0) < 0.05,
		"An upward blast passes through the underside of a one-way platform")
	_begin(Vector2.DOWN, Vector2(0, 0))
	await _wait_blast()
	_check(_finished.get("blocked", false) and player.position.y < 40.0, "A downward blast lands on a one-way platform")
	ledge.queue_free()
	await _frames(2)

	_begin(Vector2.RIGHT)
	await _frames(6)
	var new_origin: Vector2 = player.position
	_finished.clear()
	player.apply_blast(Vector2.UP, 80)
	await _wait_blast()
	_check((_finished.displacement as Vector2).distance_to(Vector2(0, -80)) < 0.05
		and absf(player.position.x - new_origin.x) < 0.05, "A second blast starts a fresh distance in its new direction")
	_begin(Vector2.LEFT)
	await _frames(6)
	player.respawn(Vector2(160, 100))
	_check(not player.is_blast_active() and player.sprite.visible and not player._blast_sprite.visible,
		"Respawn cancels blast motion and restores the ordinary pose")
	_begin(Vector2.RIGHT)
	player.set_dimension(1)
	_check(not player.is_blast_active() and not player._blast_sprite.visible and not player.sprite.visible,
		"Returning to the one-dimensional opening cancels the blast")
	player.apply_blast(Vector2.RIGHT)
	_check(not player.is_blast_active(), "TNT cannot activate two-dimensional knockback in one dimension")
	player.set_dimension(2)

	var report := {"checks": _checks, "errors": _errors, "passed": _errors.is_empty(), "tile_size": 8, "free_distance": 80}
	FileAccess.open("res://docs/tnt_knockback_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	_arena.queue_free()
	await process_frame
	quit(0 if _errors.is_empty() else 1)
