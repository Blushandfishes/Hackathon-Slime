extends SceneTree
## Real rendering regression: Godot --path . --rendering-driver opengl3_angle
## --fixed-fps 60 --script tools/validate_slime_face.gd (do not use --headless).

const GAME_SCENE = preload("res://scenes/game.tscn")
const EYE_COLOR := "163849"
var game: Control
var checks: Array[Dictionary] = []
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = GAME_SCENE.instantiate()
	root.add_child(game)
	await _step(3)
	Input.action_press("move_right")
	await _until(func(): return game.rift_visible, 120)
	Input.action_release("move_right")
	await _until(func(): return game.wall_age >= game.WALL_DIALOG_TIME, 180)
	Input.action_press("move_left")
	await _until(func(): return game.at_rift(), 90)
	Input.action_release("move_left")
	var turn := InputEventKey.new()
	turn.keycode = KEY_Z
	turn.physical_keycode = KEY_Z
	turn.pressed = true
	Input.parse_input_event(turn)
	await _step(1)
	turn.pressed = false
	Input.parse_input_event(turn)
	await _until(func(): return game.phase == game.Phase.WORLD, 180)
	_check(game.phase == game.Phase.WORLD, "The real introduction reaches the first two-dimensional frame")
	await RenderingServer.frame_post_draw
	_inspect_eyes("first_2d_frame")
	await _step(20)
	await RenderingServer.frame_post_draw
	_inspect_eyes("settled_spawn")
	_check(game.map_viewport.size == Vector2i(640,360), "Room renders original sprite pixels at twice the logical resolution")
	_check(game.camera.zoom == Vector2(2,2), "Camera preserves the logical room view at double render resolution")
	game.set_process(false)
	game.set_physics_process(false)
	game.player.controls_enabled = false
	# All visible poses must keep two distinct eyes, even at exact integer
	# spawn coordinates where the previous half-resolution raster lost one.
	for frame in [0,3,4,5]:
		for x in [1764.0,1763.98,1754.0]:
			for y in [272.0,271.98]:
				game.player.position = Vector2(x,y)
				game.player.sprite.frame = frame
				await _step(2)
				await RenderingServer.frame_post_draw
				_inspect_eyes("frame_%d_at_%.2f_%.2f" % [frame,x,y])
	# Exercise the controller with actual input while afloat so no landing
	# animation obscures the choice of facing during left/right movement.
	game.player.position = Vector2(1764,250)
	game.player.in_water = true
	game.player.controls_enabled = true
	for action in ["move_left","move_right"]:
		Input.action_press(action)
		await _step(8)
		Input.action_release(action)
		_check(game.player.sprite.frame == 0 and not game.player.sprite.flip_h and not game.player.sprite.flip_v,
			"%s keeps the normal front-facing pose" % action)
		await RenderingServer.frame_post_draw
		_inspect_eyes(action)
	var report := {
		"engine": Engine.get_version_info().get("string", ""),
		"command": "Godot --path . --rendering-driver opengl3_angle --fixed-fps 60 --script tools/validate_slime_face.gd",
		"render_size": [game.map_viewport.size.x,game.map_viewport.size.y],
		"checks": checks.size(), "failures": failures, "results": checks
	}
	FileAccess.open("res://docs/slime_face_validation.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t")+"\n")
	print("SLIME_FACE_VALIDATION checks=%d failures=%d" % [checks.size(),failures])
	quit(1 if failures else 0)


func _inspect_eyes(label: String) -> void:
	var sprite: Sprite2D = game.player.sprite
	var image: Image = game.map_viewport.get_texture().get_image()
	var bounds: Rect2 = sprite.get_global_transform_with_canvas() * sprite.get_rect()
	var pixels := {}
	for y in range(maxi(0,floori(bounds.position.y)),mini(image.get_height(),ceili(bounds.end.y))):
		for x in range(maxi(0,floori(bounds.position.x)),mini(image.get_width(),ceili(bounds.end.x))):
			if image.get_pixel(x,y).to_html(false) == EYE_COLOR:
				pixels[Vector2i(x,y)] = true
	var components: Array[int] = []
	while not pixels.is_empty():
		var queue: Array[Vector2i] = [pixels.keys()[0]]
		pixels.erase(queue[0])
		var count := 0
		while not queue.is_empty():
			var point := queue.pop_back() as Vector2i
			count += 1
			for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var neighbor: Vector2i = point + offset
				if pixels.has(neighbor):
					pixels.erase(neighbor)
					queue.append(neighbor)
		components.append(count)
	var passed := components.size() == 2
	checks.append({"check":label,"passed":passed,"frame":sprite.frame,"eye_components":components,
		"position":[game.player.position.x,game.player.position.y]})
	if not passed:
		failures += 1
		printerr("FAIL ",label,": eye components ",components)


func _check(condition: bool, label: String) -> void:
	checks.append({"check":label,"passed":condition})
	if not condition:
		failures += 1
		printerr("FAIL ",label)


func _step(count: int) -> void:
	for i in range(count):
		await physics_frame
		await process_frame


func _until(predicate: Callable, limit: int) -> void:
	for i in range(limit):
		if predicate.call():
			return
		await _step(1)
