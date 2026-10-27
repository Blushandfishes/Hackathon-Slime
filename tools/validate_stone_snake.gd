extends "res://tools/build_material_details.gd"
## Read-only verification of imported modules and the real animation scene.

var _snake_checks: int = 0


func _check_snake(condition: bool, message: String) -> void:
	_snake_checks += 1
	if not condition:
		_errors.append(message)
		push_error(message)


func _run() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/stone_snake_manifest.json"))
	for size: int in [16, 32]:
		for heads: bool in [false, true]:
			var path: String = "res://assets/stone_scale_snake/stone_snake_%sframes_%d.tres" % ["head_" if heads else "", size]
			var frames: SpriteFrames = load(path) as SpriteFrames
			_check_snake(frames != null, "Animation resource loads: " + path)
			if frames == null:
				continue
			for spec: Dictionary in manifest["animations"]:
				var name: StringName = StringName(str(spec["name"]))
				if int(spec["tile_size"]) != size or str(name).begins_with("head_") != heads:
					continue
				_check_snake(frames.has_animation(name), "Clip exists: %d / %s" % [size, name])
				_check_snake(frames.get_frame_count(name) == spec["frames"].size(), "Frame count matches original metadata")
				_check_snake(is_equal_approx(frames.get_animation_speed(name), float(spec["fps"])) and frames.get_animation_loop(name) == bool(spec["loop"]), "Clip timing and loop match original metadata")
				var expected_size: Vector2 = Vector2(size, size) if heads else Vector2(16 * size, 5 * size)
				for index: int in range(frames.get_frame_count(name)):
					_check_snake(frames.get_frame_texture(name, index).get_size() == expected_size, "Frame keeps its fixed canvas")
					_check_snake(is_equal_approx(frames.get_frame_duration(name, index) / frames.get_animation_speed(name), float(spec["frames"][index]["duration_seconds"])), "Frame duration matches original metadata")
	var packed: PackedScene = load(ACTIVE_SCENE) as PackedScene
	var level: Node = packed.instantiate()
	var current: TileSet = (level.get_node("70_Interactables_交互标记") as TileMapLayer).tile_set
	var before: TileSet = load("res://tilesets/library_all/classified/70_Interactables_交互标记.tres") as TileSet
	_compare_sources(current, before, 0, 0, "Retained creature sources")
	_compare_patterns(current, before, 0, 0, "Retained creature patterns")
	for id: int in [6100, 6101]:
		_check_snake(current.has_source(id), "Stone snake source exists")
		var atlas: TileSetAtlasSource = current.get_source(id) as TileSetAtlasSource
		_check_snake(atlas.get_tiles_count() == (18 if id == 6100 else 4), "All head/body/tail modules are available")
		for index: int in range(atlas.get_tiles_count()):
			var data: TileData = atlas.get_tile_data(atlas.get_tile_id(index), 0)
			_check_snake(str(data.get_custom_data("behavior")) == "ground_creature", "Snake part is classified as a creature")
			for physics: int in range(current.get_physics_layers_count()):
				_check_snake(data.get_collision_polygons_count(physics) == 0, "Imported visual module does not add gameplay collision")
	level.free()
	var visual: PackedScene = load("res://scenes/creatures/stone_scale_snake.tscn") as PackedScene
	_check_snake(visual != null, "Reusable visual scene loads")
	var snake: Node2D = visual.instantiate() as Node2D
	root.add_child(snake)
	await process_frame
	var sprite: AnimatedSprite2D = snake.get_node("AnimatedSprite2D") as AnimatedSprite2D
	_check_snake(not sprite.centered and sprite.position == Vector2.ZERO and snake.scale == Vector2(0.5, 0.5), "Visual uses fixed top-left origin and the project scale")
	_check_snake(sprite.animation == &"coiled_idle", "Visual starts in the coiled pose")
	_check_snake(snake.call("play_uncoil"), "Uncoil clip starts")
	await create_timer(1.4).timeout
	_check_snake(sprite.animation == &"straight_idle", "Uncoil plays once and holds the straight endpoint")
	_check_snake(sprite.sprite_frames.get_frame_texture(&"uncoil", 11).get_image().get_data() == sprite.sprite_frames.get_frame_texture(&"eye_to_red", 0).get_image().get_data(), "Uncoil and eye transition have pixel-identical endpoints")
	_check_snake(snake.call("play_eye_to_red"), "Red-eye clip starts")
	await create_timer(0.8).timeout
	_check_snake(sprite.animation == &"red_idle", "Red-eye transition plays once and holds red eyes")
	await create_timer(0.2).timeout
	_check_snake(sprite.animation == &"red_idle" and sprite.position == Vector2.ZERO, "The final pose stays still without shifting origin")
	snake.call("reset_pose")
	_check_snake(sprite.animation == &"coiled_idle", "Visual can be reset for another preview")
	snake.queue_free()
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "checks": _snake_checks, "errors": _errors, "static_tiles": 22, "animation_clips": 20, "uncoil_seconds": 1.2, "eye_transition_seconds": 0.64, "retained_sources_compared": before.get_source_count()}
	var file: FileAccess = FileAccess.open("res://docs/stone_snake_animation_validation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print("Stone snake animation validation: %s (%d checks, %d errors)" % [report["status"], _snake_checks, _errors.size()])
	quit(0 if _errors.is_empty() else 1)
