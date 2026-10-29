extends SceneTree
## Verify grid sizing, reusable art, background ordering, and saved level placement.

const MAIN := "res://scenes/levels/main/main_levels.tscn"
const MANIFEST := "res://data/murals_manifest.json"
var _errors: Array[String] = []
var _checks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_errors.append(message)
		push_error(message)


func _no_collision(node: Node) -> bool:
	if node is CollisionObject2D or node is CollisionShape2D or node is CollisionPolygon2D:
		return false
	for child: Node in node.get_children():
		if not _no_collision(child):
			return false
	return true


func _run() -> void:
	var initial_hash: String = FileAccess.get_sha256(MAIN)
	var registry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	for entry: Dictionary in registry["murals"]:
		_check(FileAccess.get_sha256(str(entry["texture"])) == str(entry["sha256"]), "Imported PNG bytes match the original")
		var packed: PackedScene = load(str(entry["scene"])) as PackedScene
		_check(packed != null, "Reusable mural scene loads")
		if packed == null:
			continue
		var mural: Node2D = packed.instantiate() as Node2D
		root.add_child(mural)
		await process_frame
		var sprite: Sprite2D = mural.get_node("Artwork") as Sprite2D
		var footprint: Vector2 = Vector2(float(entry["world_size_px"][0]), float(entry["world_size_px"][1]))
		_check(Vector2(mural.call("get_footprint_size")).is_equal_approx(footprint), "Cell footprint is measured in world pixels")
		_check(sprite.texture.resource_path == str(entry["texture"]) and not sprite.centered, "Original texture uses a top-left footprint anchor")
		var drawn: Rect2 = sprite.global_transform * sprite.get_rect()
		var source_size: Vector2 = sprite.texture.get_size()
		var fitted_size: Vector2 = source_size * minf(footprint.x / source_size.x, footprint.y / source_size.y)
		_check(drawn.size.is_equal_approx(fitted_size) and sprite.position.is_equal_approx((footprint - fitted_size) * 0.5), "Artwork fits its world-grid footprint without distortion")
		_check(_no_collision(mural), "Mural contains no gameplay collision")
		mural.set("footprint_cells", Vector2i(3, 4))
		_check(Vector2(mural.call("get_footprint_size")).is_equal_approx(Vector2(24, 32)), "Future artwork supports independently configured grid dimensions")
		var smaller_fit: Vector2 = source_size * minf(24.0 / source_size.x, 32.0 / source_size.y)
		_check((sprite.get_rect().size * sprite.scale).is_equal_approx(smaller_fit) and sprite.position.is_equal_approx((Vector2(24, 32) - smaller_fit) * 0.5), "Non-square footprints keep the artwork aspect ratio")
		var rectangular_art: GradientTexture2D = GradientTexture2D.new()
		rectangular_art.gradient = Gradient.new()
		rectangular_art.width = 32
		rectangular_art.height = 16
		mural.set("artwork", rectangular_art)
		_check((sprite.get_rect().size * sprite.scale).is_equal_approx(Vector2(24, 12)) and sprite.position.is_equal_approx(Vector2(0, 10)), "Future rectangular artwork also fits and centers correctly")
		mural.queue_free()
		await process_frame
	var level: Node2D = (load(MAIN) as PackedScene).instantiate() as Node2D
	level.set("preview_room", Vector2i(1, 0))
	level.set("show_guides_in_game", false)
	level.set("show_preview_hud", false)
	root.add_child(level)
	current_scene = level
	await process_frame
	var placed: Node2D = level.get_node("11_Mural_壁画/SlimeKing_Room002") as Node2D
	var placed_sprite: Sprite2D = placed.get_node("Artwork") as Sprite2D
	var world_rect: Rect2 = placed_sprite.global_transform * placed_sprite.get_rect()
	_check(placed.global_position.is_equal_approx(Vector2(440, 64)) and world_rect.size.is_equal_approx(Vector2(48, 48)), "MainLevels places the 6 by 6 mural in room 002")
	_check(placed.z_index == -20 and not placed.z_as_relative, "Mural uses a stable background depth")
	_check(placed.z_index > (level.get_node("10_BackDecor_后景装饰") as Node2D).z_index and placed.z_index < (level.get_node("20_Solid_实体地形") as Node2D).z_index, "Mural is in front of back decoration and behind solid terrain")
	var solid: TileMapLayer = level.get_node("20_Solid_实体地形") as TileMapLayer
	for y: int in range(8, 14):
		for x: int in range(55, 61):
			_check(solid.get_cell_source_id(Vector2i(x, y)) == -1, "Initial mural area has no obscuring solid cell")
	var capture: String = ""
	if "--capture" in OS.get_cmdline_user_args():
		root.size = Vector2i(960, 540)
		for index: int in range(4):
			await process_frame
		await RenderingServer.frame_post_draw
		var screenshot: Image = root.get_texture().get_image()
		_check(screenshot != null and not screenshot.is_empty(), "Rendered room preview is available")
		if screenshot != null and not screenshot.is_empty():
			capture = "res://docs/murals/slime_king_room002.png"
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(capture.get_base_dir()))
			_check(screenshot.save_png(capture) == OK, "Rendered preview is saved")
	level.queue_free()
	await process_frame
	_check(FileAccess.get_sha256(MAIN) == initial_hash, "Validation does not change the saved level")
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "checks": _checks, "errors": _errors,
		"world_cell_size_px": 8, "mural_size_cells": [6, 6], "mural_size_world_px": [48, 48], "room": 2,
		"top_left_world_px": [440, 64], "collision": false, "scene_written": false, "capture": capture}
	var file: FileAccess = FileAccess.open("res://docs/murals_validation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print(JSON.stringify(report))
	quit(0 if _errors.is_empty() else 1)
