extends SceneTree
## Read-only checks of the applied animal relocation and prepared Caves brushes.

const MAIN := "res://scenes/levels/main/main_levels.tscn"
const PLAN := "res://docs/animals_caves_plan.json"
const ANIMALS := "40_animals_动物"
var _errors: Array[String] = []
var _checks: int = 0
var _cell_count: int = 0
var _pattern_count: int = 0
var _snake_count: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(message)
		push_error(message)


func _run() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	if not parsed is Dictionary:
		_check(false, "Migration plan is missing or invalid")
		_finish()
		return
	var plan: Dictionary = parsed
	_check(str(plan.get("status", "")) == "passed", "Preparation passed its resource checks")
	var packed: PackedScene = load(MAIN) as PackedScene
	if packed == null:
		_check(false, "MainLevels loads")
		_finish()
		return
	var scene: Node = packed.instantiate()
	var actual: Dictionary = _snapshot(scene)
	_check(_same(actual, plan["after"]), "Applied scene cells and layer settings match the prepared result")
	var expected: Dictionary = (plan["before"] as Dictionary).duplicate(true)
	var moved: Array = plan["moved"]
	_check(moved.size() == 20, "Exactly 20 placed animal cells migrated")
	for item: Dictionary in moved:
		var cell: Array = item["cell"]
		var key: String = "%d,%d" % [int(cell[0]), int(cell[1])]
		var from: String = str(item["from"])
		var old_value: Array = [int(item["source"]), int(item["atlas"][0]), int(item["atlas"][1]), int(item["alternative"])]
		_check(expected.has(from) and expected[from]["cells"].has(key) and _same(expected[from]["cells"][key], old_value), "Original animal cell matches migration record: " + key)
		expected[from]["cells"].erase(key)
		_check(not expected[ANIMALS]["cells"].has(key), "Animal target cell was empty: " + key)
		expected[ANIMALS]["cells"][key] = [int(item["target_source"]), old_value[1], old_value[2], old_value[3]]
	for name: String in expected:
		_check(actual.has(name), "Layer retained: " + name)
		if not actual.has(name):
			continue
		_check(_same(actual[name]["cells"], expected[name]["cells"]), "All unrelated cells preserved in " + name)
		if name != ANIMALS:
			for field: String in ["transform", "z_index", "visible", "modulate", "self_modulate"]:
				_check(_same(actual[name][field], expected[name][field]), "Layer setting preserved: %s / %s" % [name, field])
	for path: String in plan["original_resource_hashes"]:
		_check(FileAccess.get_sha256(path) == str(plan["original_resource_hashes"][path]), "Original palette file unchanged: " + path)
	var animals_layer: TileMapLayer = scene.get_node(ANIMALS) as TileMapLayer
	_check(animals_layer.scale == Vector2(0.5, 0.5), "Animal drawing grid uses the existing 8px world size")
	_check(animals_layer.z_index == (scene.get_node("70_Interactables_交互标记") as TileMapLayer).z_index, "Migrated animal draw order is retained")
	for node: Node in scene.get_children():
		if not node is TileMapLayer:
			continue
		var layer: TileMapLayer = node as TileMapLayer
		_check(layer.tile_set != null, "Layer has a palette: " + str(layer.name))
		if layer.tile_set == null:
			continue
		for cell: Vector2i in layer.get_used_cells():
			_cell_count += 1
			_valid_tile(layer.tile_set, layer.get_cell_source_id(cell), layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell), "%s / %s" % [layer.name, cell])
		for i: int in range(layer.tile_set.get_patterns_count()):
			var pattern: TileMapPattern = layer.tile_set.get_pattern(i)
			_pattern_count += 1
			for cell: Vector2i in pattern.get_used_cells():
				_valid_tile(layer.tile_set, pattern.get_cell_source_id(cell), pattern.get_cell_atlas_coords(cell), pattern.get_cell_alternative_tile(cell), "%s / pattern %d / %s" % [layer.name, i, cell])
	var markers: TileSet = (scene.get_node("70_Interactables_交互标记") as TileMapLayer).tile_set
	for source_id: int in [5200, 5205, 5206, 6100, 6101]:
		_check(not markers.has_source(source_id), "Animal source removed from markers: %d" % source_id)
	for name: String in ["10_BackDecor_后景装饰", "80_Foreground_前景装饰"]:
		var palette: TileSet = (scene.get_node(name) as TileMapLayer).tile_set
		for source_id: int in [4020, 4021]:
			_check(not palette.has_source(source_id), "Legacy animal source removed: %s / %d" % [name, source_id])
		for source_id: int in [35, 2050]:
			if palette.has_source(source_id):
				var atlas: TileSetAtlasSource = palette.get_source(source_id) as TileSetAtlasSource
				_check(not atlas.has_tile(Vector2i(2, 0)) and not atlas.has_tile(Vector2i(3, 0)), "Frog and firefly separated: %s / %d" % [name, source_id])
		if palette.has_source(3040):
			_check(not (palette.get_source(3040) as TileSetAtlasSource).has_tile(Vector2i(23, 0)), "Red creature separated: " + name)
	for name: String in ["00_Background_背景墙", "10_BackDecor_后景装饰"]:
		_check_fluids((scene.get_node(name) as TileMapLayer).tile_set, name)
	_check_animations(animals_layer.tile_set, plan)
	scene.free()
	_finish()


func _valid_tile(palette: TileSet, id: int, coord: Vector2i, alternative: int, label: String) -> void:
	_check(palette.has_source(id), "Tile source exists: " + label)
	if not palette.has_source(id):
		return
	var source: TileSetSource = palette.get_source(id)
	if source is TileSetAtlasSource:
		var atlas: TileSetAtlasSource = source as TileSetAtlasSource
		_check(atlas.has_tile(coord), "Atlas tile exists: " + label)
		if atlas.has_tile(coord):
			_check(atlas.has_alternative_tile(coord, alternative & ~28672), "Alternative and direction flags are valid: " + label)
	elif source is TileSetScenesCollectionSource:
		_check((source as TileSetScenesCollectionSource).has_scene_tile_id(alternative), "Scene tile exists: " + label)


func _check_fluids(palette: TileSet, name: String) -> void:
	var brush_patterns: int = 0
	for id: int in [4014, 4016]:
		_check(palette.has_source(id), "Caves fluid source exists: %s / %d" % [name, id])
		if not palette.has_source(id):
			continue
		var atlas: TileSetAtlasSource = palette.get_source(id) as TileSetAtlasSource
		_check(atlas != null, "Caves fluid is an atlas")
		if atlas == null:
			continue
		_check(atlas.texture_region_size == Vector2i(16, 16), "Caves fluid uses 16px cuts")
		_check(atlas.get_tiles_count() == (15 if id == 4014 else 6), "Caves fluid cut count: %s / %d" % [name, id])
		for i: int in range(atlas.get_tiles_count()):
			var coord: Vector2i = atlas.get_tile_id(i)
			_check(atlas.get_tile_animation_frames_count(coord) == 1, "Caves still art remains static")
			var region: Rect2i = atlas.get_tile_texture_region(coord)
			_check(Rect2i(Vector2i.ZERO, Vector2i(atlas.texture.get_size())).encloses(region), "Caves cut stays inside texture")
			for ai: int in range(atlas.get_alternative_tiles_count(coord)):
				var data: TileData = atlas.get_tile_data(coord, atlas.get_alternative_tile_id(coord, ai))
				_check(str(data.get_custom_data("category")) == name, "Caves cut category matches drawing layer")
				for pi: int in range(palette.get_physics_layers_count()):
					_check(data.get_collision_polygons_count(pi) == 0, "Caves background/decor cut has no collision")
	for i: int in range(palette.get_patterns_count()):
		var pattern: TileMapPattern = palette.get_pattern(i)
		if pattern.resource_name.begins_with("Caves of Gallet / 流水 /") or pattern.resource_name.begins_with("Caves of Gallet / 岩浆 /"):
			brush_patterns += 1
	_check(brush_patterns == 12, "Twelve ready-to-paint Caves fluid patterns: " + name)


func _check_animations(palette: TileSet, plan: Dictionary) -> void:
	for id: int in [6200, 6201, 6300]:
		_check(palette.has_source(id), "Animal animation palette source exists: %d" % id)
	if not palette.has_source(6200) or not palette.has_source(6201) or not palette.has_source(6300):
		return
	_check((palette.get_source(6200) as TileSetAtlasSource).get_tiles_count() == 4, "Mouse has four static source poses")
	var mouse: TileSetAtlasSource = palette.get_source(6201) as TileSetAtlasSource
	_check(mouse.get_tile_animation_columns(Vector2i.ZERO) == 4 and mouse.get_tile_animation_frames_count(Vector2i.ZERO) == 4, "Mouse loops its four original frames")
	_check(is_equal_approx(mouse.get_tile_animation_speed(Vector2i.ZERO), 4.0), "Mouse timing is 4 FPS")
	for i: int in range(4):
		_check(is_equal_approx(mouse.get_tile_animation_frame_duration(Vector2i.ZERO, i), 1.0), "Mouse frame lasts 250ms")
	var snake: TileSetScenesCollectionSource = palette.get_source(6300) as TileSetScenesCollectionSource
	_check(snake.get_scene_tiles_count() == 20, "All twenty original Snake clips are selectable")
	for spec: Dictionary in plan["animations"]["snake_clips"]:
		var id: int = int(spec["scene_id"])
		_check(snake.has_scene_tile_id(id), "Snake clip scene ID exists")
		if not snake.has_scene_tile_id(id):
			continue
		var scene: Node = snake.get_scene_tile_scene(id).instantiate()
		var sprite: AnimatedSprite2D = scene.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		_check(sprite != null, "Snake clip has an animated sprite")
		if sprite == null:
			scene.free()
			continue
		var original: SpriteFrames = load(str(spec["frames_resource"])) as SpriteFrames
		var clip: StringName = StringName(str(spec["animation"]))
		_check(sprite.autoplay == clip and sprite.animation == clip, "Snake selection preserves its clip")
		_check(sprite.sprite_frames.resource_path == original.resource_path, "Snake selection references the original frame resource")
		_check(sprite.sprite_frames.get_frame_count(clip) == original.get_frame_count(clip), "Snake clip frame count is unchanged")
		_check(is_equal_approx(sprite.sprite_frames.get_animation_speed(clip), original.get_animation_speed(clip)) and sprite.sprite_frames.get_animation_loop(clip) == original.get_animation_loop(clip), "Snake clip FPS and loop are unchanged")
		for fi: int in range(original.get_frame_count(clip)):
			_check(is_equal_approx(sprite.sprite_frames.get_frame_duration(clip, fi), original.get_frame_duration(clip, fi)), "Snake per-frame timing is unchanged")
		var size: int = int(spec["source_pixel_size"])
		_check(sprite.scale == Vector2.ONE * (16.0 / float(size)), "Snake 16px and 32px choices retain equal world size")
		if not str(clip).begins_with("head_"):
			_check(not sprite.centered and sprite.position == Vector2(-8, -8), "Whole Snake keeps the fixed top-left canvas origin")
		_snake_count += 1
		scene.free()


func _snapshot(scene: Node) -> Dictionary:
	var result: Dictionary = {}
	for node: Node in scene.get_children():
		if not node is TileMapLayer:
			continue
		var layer: TileMapLayer = node as TileMapLayer
		var cells: Dictionary = {}
		for cell: Vector2i in layer.get_used_cells():
			var coord: Vector2i = layer.get_cell_atlas_coords(cell)
			cells["%d,%d" % [cell.x, cell.y]] = [layer.get_cell_source_id(cell), coord.x, coord.y, layer.get_cell_alternative_tile(cell)]
		result[str(layer.name)] = {"cells": cells, "transform": var_to_str(layer.transform), "z_index": layer.z_index, "visible": layer.visible, "modulate": var_to_str(layer.modulate), "self_modulate": var_to_str(layer.self_modulate)}
	return result


func _same(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for key: Variant in a:
			if not b.has(key) or not _same(a[key], b[key]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i: int in range(a.size()):
			if not _same(a[i], b[i]):
				return false
		return true
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	return a == b


func _finish() -> void:
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "checks": _checks, "cells_checked": _cell_count, "patterns_checked": _pattern_count, "snake_clips_checked": _snake_count, "errors": _errors}
	var file: FileAccess = FileAccess.open("res://docs/animals_caves_validation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print("Animals/Caves verification: %s; %d checks, %d cells, %d patterns, %d Snake clips" % [report["status"], _checks, _cell_count, _pattern_count, _snake_count])
	quit(0 if _errors.is_empty() else 1)
