extends "res://tools/build_material_details.gd"
## Prepare new palettes and a guarded scene patch, preserving original resources.

const OUTPUT := "res://assets/tiles/tilesets/library_all/animals_and_caves"
const ANIMALS := "40_animals_动物"
const CAVES = preload("res://tools/caves_fluid_palette.gd")
const ANIMATION_PALETTE = preload("res://tools/animal_animation_palette.gd")
const ANIMAL_IDS: Array[int] = [5200, 5205, 5206, 6100, 6101]
const CHANGED: Array[String] = ["00_Background_背景墙", "10_BackDecor_后景装饰", "70_Interactables_交互标记", "80_Foreground_前景装饰"]
var _pattern_signatures: Dictionary = {}
var _animal_pattern_count := 0
var _moved: Array[Dictionary] = []


func _run() -> void:
	var scene: Node = (load(ACTIVE_SCENE) as PackedScene).instantiate()
	var animals_node: TileMapLayer = scene.get_node(ANIMALS) as TileMapLayer
	if animals_node.tile_set != null or not animals_node.get_used_cells().is_empty():
		push_error("Animal layer is already populated; refusing to repeat migration")
		scene.free()
		quit(1)
		return
	var before: Dictionary = _snapshot(scene)
	var marker: TileSet = (scene.get_node("70_Interactables_交互标记") as TileMapLayer).tile_set
	var liquid: TileSet = (scene.get_node("50_Liquids_液体") as TileMapLayer).tile_set
	var animals: TileSet = _copy_external(marker)
	for i: int in range(animals.get_source_count() - 1, -1, -1):
		animals.remove_source(animals.get_source_id(i))
	for i: int in range(animals.get_patterns_count() - 1, -1, -1):
		animals.remove_pattern(i)
	animals.resource_name = "动物 / 静态拼接与原版动画"
	animals_node.scale = Vector2(0.5, 0.5)
	animals_node.z_index = (scene.get_node("70_Interactables_交互标记") as TileMapLayer).z_index
	for id: int in ANIMAL_IDS:
		_add_animal_source(animals, marker.get_source(id) as TileSetAtlasSource, id, [])
	var outputs: Dictionary = {}
	var fluids: Dictionary = {}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	for name: String in CHANGED:
		var layer: TileMapLayer = scene.get_node(name) as TileMapLayer
		var original: TileSet = layer.tile_set
		_track_original(original)
		var cleaned: TileSet = _copy_external(original)
		if name == "10_BackDecor_后景装饰" or name == "80_Foreground_前景装饰":
			for id: int in [35, 2050]:
				_add_animal_source(animals, original.get_source(id) as TileSetAtlasSource, id, [Vector2i(2, 0), Vector2i(3, 0)])
		_split_patterns(cleaned, animals)
		for i: int in range(cleaned.get_source_count() - 1, -1, -1):
			var id: int = cleaned.get_source_id(i)
			var atlas: TileSetAtlasSource = cleaned.get_source(id) as TileSetAtlasSource
			if atlas == null:
				continue
			for ti: int in range(atlas.get_tiles_count() - 1, -1, -1):
				var coord: Vector2i = atlas.get_tile_id(ti)
				if _animal_id(id, coord) >= 0:
					atlas.remove_tile(coord)
			if atlas.get_tiles_count() == 0:
				cleaned.remove_source(id)
		# Verify every non-animal source and pattern stayed identical before additions.
		var remaining: TileSet = _copy_external(original)
		_remove_animals_only(remaining)
		_compare_sources(cleaned, remaining, 0, 0, name + " retained sources")
		_compare_patterns(cleaned, remaining, 0, 0, name + " retained patterns")
		if name == "00_Background_背景墙" or name == "10_BackDecor_后景装饰":
			fluids[name] = CAVES.add_to_palette(cleaned, liquid, name)
			for error: String in fluids[name]["errors"]:
				_errors.append(error)
		_move_cells(layer, animals_node)
		var path: String = OUTPUT + "/" + name + ".tres"
		var saved: TileSet = _save_reload(cleaned, path)
		if saved != null:
			_compare_sources(saved, cleaned, 0, 0, name + " save roundtrip")
			_compare_patterns(saved, cleaned, 0, 0, name + " save roundtrip")
		outputs[name] = {"path": path, "data": Marshalls.raw_to_base64(layer.get("tile_map_data"))}
		layer.tile_set = cleaned
	var animations: Dictionary = ANIMATION_PALETTE.add_to_palette(animals)
	for error: String in animations["errors"]:
		_errors.append(error)
	# Single stamps make the separated frog/firefly entries readily discoverable.
	for id: int in [35, 2050]:
		var atlas: TileSetAtlasSource = animals.get_source(id) as TileSetAtlasSource
		for i: int in range(atlas.get_tiles_count()):
			var coord: Vector2i = atlas.get_tile_id(i)
			var pattern: TileMapPattern = TileMapPattern.new()
			pattern.resource_name = atlas.resource_name + (" / 萤火虫" if coord.x == 2 else " / 青蛙")
			pattern.set_cell(Vector2i.ZERO, id, coord, 0)
			animals.add_pattern(pattern)
	var animal_path := OUTPUT + "/" + ANIMALS + ".tres"
	var saved_animals: TileSet = _save_reload(animals, animal_path)
	if saved_animals != null:
		_compare_sources(saved_animals, animals, 0, 0, "Animals save roundtrip")
		_compare_patterns(saved_animals, animals, 0, 0, "Animals save roundtrip")
	animals_node.tile_set = animals
	outputs[ANIMALS] = {"path": animal_path, "data": Marshalls.raw_to_base64(animals_node.get("tile_map_data"))}
	for path: String in _original_hashes:
		if FileAccess.get_sha256(path) != str(_original_hashes[path]):
			_errors.append("Original resource was modified: " + path)
	for node: Node in scene.get_children():
		if node is TileMapLayer and (node as TileMapLayer).tile_set != null:
			_validate_patterns((node as TileMapLayer).tile_set, str(node.name))
	var plan := {"status": "passed" if _errors.is_empty() else "failed", "scene_sha256": FileAccess.get_sha256(ACTIVE_SCENE), "outputs": outputs, "before": before, "after": _snapshot(scene), "moved": _moved, "animal_static_tiles": _tile_count(animals), "animal_sources": animals.get_source_count(), "animal_patterns": animals.get_patterns_count(), "migrated_patterns": _animal_pattern_count, "fluids": fluids, "animations": animations, "original_resource_hashes": _original_hashes, "errors": _errors}
	var file := FileAccess.open("res://docs/animals_caves_plan.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(plan, "\t") + "\n")
	file.close()
	for error: String in _errors:
		push_error(error)
	scene.free()
	print("Animal/Caves palette preparation: %s; %d placed animals, %d atlas tiles, %d patterns" % [plan["status"], _moved.size(), _tile_count(animals), animals.get_patterns_count()])
	quit(0 if _errors.is_empty() else 1)


func _animal_id(id: int, coord: Vector2i) -> int:
	if id in ANIMAL_IDS:
		return id
	if id in [35, 2050] and coord in [Vector2i(2, 0), Vector2i(3, 0)]:
		return id
	if id == 3040 and coord == Vector2i(23, 0):
		return 5200
	if id == 4020:
		return 5205
	if id == 4021:
		return 5206
	return -1


func _add_animal_source(animals: TileSet, original: TileSetAtlasSource, id: int, coords: Array) -> void:
	if original == null:
		_errors.append("Missing animal source %d" % id)
		return
	if animals.has_source(id):
		return
	var copied: TileSetAtlasSource = original.duplicate(true) as TileSetAtlasSource
	copied.texture = original.texture
	if not coords.is_empty():
		for i: int in range(copied.get_tiles_count() - 1, -1, -1):
			if copied.get_tile_id(i) not in coords:
				copied.remove_tile(copied.get_tile_id(i))
		copied.resource_name = ("阴影素材" if id == 35 else "低饱和素材") + " / 动物 / 萤火虫与青蛙"
	animals.add_source(copied, id)
	for i: int in range(copied.get_tiles_count()):
		var coord: Vector2i = copied.get_tile_id(i)
		for ai: int in range(copied.get_alternative_tiles_count(coord)):
			var data: TileData = copied.get_tile_data(coord, copied.get_alternative_tile_id(coord, ai))
			data.set_custom_data("category", ANIMALS)
			if id in [35, 2050]:
				data.set_custom_data("behavior", "flying_creature" if coord.x == 2 else "ground_creature")


func _split_patterns(palette: TileSet, animals: TileSet) -> void:
	for i: int in range(palette.get_patterns_count() - 1, -1, -1):
		var original: TileMapPattern = palette.get_pattern(i)
		var staying := TileMapPattern.new()
		var moving := TileMapPattern.new()
		staying.resource_name = original.resource_name
		moving.resource_name = original.resource_name
		for cell: Vector2i in original.get_used_cells():
			var id := original.get_cell_source_id(cell)
			var coord := original.get_cell_atlas_coords(cell)
			var alternative := original.get_cell_alternative_tile(cell)
			var mapped := _animal_id(id, coord)
			if mapped >= 0:
				moving.set_cell(cell, mapped, coord, alternative)
			else:
				staying.set_cell(cell, id, coord, alternative)
		if moving.get_used_cells().is_empty():
			continue
		palette.remove_pattern(i)
		if not staying.get_used_cells().is_empty():
			palette.add_pattern(staying, i)
		var mapping: Array = []
		for cell: Vector2i in moving.get_used_cells():
			mapping.append([cell, moving.get_cell_source_id(cell), moving.get_cell_atlas_coords(cell), moving.get_cell_alternative_tile(cell)])
		var signature := var_to_str(mapping) + moving.resource_name
		if not _pattern_signatures.has(signature):
			animals.add_pattern(moving)
			_pattern_signatures[signature] = true
			_animal_pattern_count += 1


func _remove_animals_only(palette: TileSet) -> void:
	for i: int in range(palette.get_patterns_count() - 1, -1, -1):
		var original := palette.get_pattern(i)
		var staying := TileMapPattern.new()
		staying.resource_name = original.resource_name
		for cell: Vector2i in original.get_used_cells():
			var id := original.get_cell_source_id(cell)
			var coord := original.get_cell_atlas_coords(cell)
			if _animal_id(id, coord) < 0:
				staying.set_cell(cell, id, coord, original.get_cell_alternative_tile(cell))
		if staying.get_used_cells().size() != original.get_used_cells().size():
			palette.remove_pattern(i)
			if not staying.get_used_cells().is_empty():
				palette.add_pattern(staying, i)
	for i: int in range(palette.get_source_count() - 1, -1, -1):
		var id := palette.get_source_id(i)
		var atlas := palette.get_source(id) as TileSetAtlasSource
		if atlas == null:
			continue
		for ti: int in range(atlas.get_tiles_count() - 1, -1, -1):
			if _animal_id(id, atlas.get_tile_id(ti)) >= 0:
				atlas.remove_tile(atlas.get_tile_id(ti))
		if atlas.get_tiles_count() == 0:
			palette.remove_source(id)


func _move_cells(layer: TileMapLayer, target: TileMapLayer) -> void:
	for cell: Vector2i in layer.get_used_cells():
		var id := layer.get_cell_source_id(cell)
		var coord := layer.get_cell_atlas_coords(cell)
		var mapped := _animal_id(id, coord)
		if mapped < 0:
			continue
		if layer.transform != target.transform or target.get_cell_source_id(cell) != -1:
			_errors.append("Animal cell transform/conflict requires manual handling: %s / %s" % [layer.name, cell])
			continue
		var alt := layer.get_cell_alternative_tile(cell)
		target.set_cell(cell, mapped, coord, alt)
		layer.erase_cell(cell)
		_moved.append({"from": str(layer.name), "cell": [cell.x, cell.y], "source": id, "target_source": mapped, "atlas": [coord.x, coord.y], "alternative": alt})


func _validate_patterns(palette: TileSet, label: String) -> void:
	for i: int in range(palette.get_patterns_count()):
		var pattern := palette.get_pattern(i)
		for cell: Vector2i in pattern.get_used_cells():
			var id := pattern.get_cell_source_id(cell)
			if not palette.has_source(id):
				_errors.append("Dangling pattern source: %s / %d" % [label, i])
				continue
			var atlas := palette.get_source(id) as TileSetAtlasSource
			if atlas != null and not atlas.has_tile(pattern.get_cell_atlas_coords(cell)):
				_errors.append("Dangling pattern tile: %s / %d" % [label, i])


func _snapshot(scene: Node) -> Dictionary:
	var result: Dictionary = {}
	for node: Node in scene.get_children():
		if not node is TileMapLayer:
			continue
		var layer := node as TileMapLayer
		var cells: Dictionary = {}
		for cell: Vector2i in layer.get_used_cells():
			var coord := layer.get_cell_atlas_coords(cell)
			cells["%d,%d" % [cell.x, cell.y]] = [layer.get_cell_source_id(cell), coord.x, coord.y, layer.get_cell_alternative_tile(cell)]
		result[str(layer.name)] = {"cells": cells, "transform": var_to_str(layer.transform), "z_index": layer.z_index, "visible": layer.visible, "modulate": var_to_str(layer.modulate), "self_modulate": var_to_str(layer.self_modulate)}
	return result
