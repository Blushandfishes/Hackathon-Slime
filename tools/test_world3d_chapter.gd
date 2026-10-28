extends SceneTree
## Instantiate every imported chapter and exercise its original 3D mechanisms.

var _checks := 0
var _errors: Array[String] = []
var _scenes: Array[String] = []
var glb: Node

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(message)
		push_error(message)

func _frames(count: int) -> void:
	for tick in count:
		await physics_frame
		await process_frame

func _run() -> void:
	glb = root.get_node("Glb")
	root.content_scale_size = Vector2i(1152, 648)
	for scene_name in ["main", "room_2", "room_3", "boss", "end"]:
		var path := "res://chapters/world3d/scenes/%s.tscn" % scene_name
		var packed := load(path) as PackedScene
		_check(packed != null, "%s packed scene loads" % scene_name)
		if packed == null:
			continue
		glb.preview_mode = true
		var scene := packed.instantiate()
		root.add_child(scene)
		current_scene = scene
		await _frames(12)
		_scenes.append(path)
		if scene_name != "end":
			var player := scene.get_node_or_null("player") as CharacterBody3D
			_check(player != null, "%s contains the same slime controller" % scene_name)
			if player != null:
				_check(glb.find_player(player.get_node("SlimeVisual")) == player, "%s nested player lookup resolves locally" % scene_name)
				_check(glb.find_player(glb) == player, "%s singleton lookup resolves current scene" % scene_name)
				_check(player.get_node("SlimeVisual/Slime3D/Jelly").mesh != null, "%s creates the original volumetric slime mesh" % scene_name)
				_check(player.UI.get_node("black_rect").modulate.a == 0.0, "%s preview has no deferred black fade" % scene_name)
				_check(player.global_position.is_finite(), "%s physics spawn stays finite" % scene_name)
				if scene_name == "main":
					_check(player.BUDGET == 3 and player.is_on_floor(), "First chapter starts as a grounded 3D slime")
					var door: Node3D = scene.get_node("puzzle_pieces/button_door")
					var button: Node3D = door.get_node("button")
					player.position = Vector3(button.global_position.x, -0.5, button.global_position.z)
					player.velocity = Vector3.ZERO
					await _frames(6)
					_check(door.clicked, "Actual slime contact presses the original button")
					_check(door.get_node("fence_block/CollisionShape3D").disabled, "Button opens the matching gate collision")
					await _frames(65)
					_check(not door.has_node("fence_block"), "Gate finishes opening and leaves a clear passage")
					player.position = Vector3(-32.0, -0.5, 5.0)
					player.velocity = Vector3.ZERO
					player.CAN_MOVE = false
					await _frames(2)
					var contact := player.move_and_collide(Vector3(-10, 0, 0))
					_check(contact != null and player.position.x > -33.0, "Imported boundary collision keeps slime inside the 3D map")
		_check(glb.get_node("music").playing and glb.get_node("music").stream == glb.WORLD_THEME, "%s preview preserves the continuous global soundtrack" % scene_name)
		root.remove_child(scene)
		scene.free()
		await _frames(2)
	glb.preview_mode = false
	var report := {"checks":_checks, "errors":_errors, "passed":_errors.is_empty(), "scenes":_scenes}
	FileAccess.open("res://docs/world3d_chapter_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	quit(0 if _errors.is_empty() else 1)
