extends SceneTree
## --capture-before snapshots the user's layout before switching palettes.

const SCENE_PATH: String = "res://scenes/levels/main/main_levels.tscn"
const SNAPSHOT_PATH: String = "res://docs/combined_scene_before.json"
var _errors: Array[String] = []
var _expected_vine_moves: int = 0
var _expected_layer_rename: bool = false


func _initialize() -> void:
	call_deferred("_run")


func _snapshot(scene: Node) -> Dictionary:
	var layers: Dictionary = {}
	for node: Node in scene.get_children():
		if not node is TileMapLayer:
			continue
		var layer: TileMapLayer = node as TileMapLayer
		var cells: Dictionary = {}
		for cell: Vector2i in layer.get_used_cells():
			var atlas: Vector2i = layer.get_cell_atlas_coords(cell)
			cells["%d,%d" % [cell.x, cell.y]] = [layer.get_cell_source_id(cell), atlas.x, atlas.y, layer.get_cell_alternative_tile(cell)]
		var transform: Transform2D = layer.transform
		layers[str(layer.name)] = {"transform": [transform.x.x, transform.x.y, transform.y.x, transform.y.y, transform.origin.x, transform.origin.y], "z_index": layer.z_index, "visible": layer.visible, "modulate": layer.modulate.to_html(true), "self_modulate": layer.self_modulate.to_html(true), "cells": cells}
	var rooms: Vector2i = scene.get("map_rooms")
	var preview: Vector2i = scene.get("preview_room")
	return {"map_rooms": [rooms.x, rooms.y], "preview_room": [preview.x, preview.y], "layers": layers}


func _run() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Scene cannot load")
		quit(1)
		return
	var scene: Node = packed.instantiate()
	var snapshot: Dictionary = _snapshot(scene)
	if "--capture-before" in OS.get_cmdline_user_args():
		var capture: FileAccess = FileAccess.open(SNAPSHOT_PATH, FileAccess.WRITE)
		capture.store_string(JSON.stringify(snapshot, "\t") + "\n")
		capture.close()
		scene.free()
		print("User scene snapshot captured")
		quit(0)
		return
	var before: Variant = JSON.parse_string(FileAccess.get_file_as_string(SNAPSHOT_PATH))
	var normalized: Variant = JSON.parse_string(JSON.stringify(snapshot))
	if before is Dictionary and normalized is Dictionary and before["layers"].has("40_Climb_梯子藤蔓") and normalized["layers"].has("40_Climb_梯子"):
		# Account only for the user-requested rename and exact vine relocation.
		var vine_coords: Dictionary = {58: [[1, 0]], 59: [[3, 0]], 60: [[3, 0]], 2009: [[9, 0]], 2017: [[3, 0]], 2037: [[3, 0]], 5000: [[5, 10], [6, 10], [7, 10]]}
		var ladder: Dictionary = before["layers"]["40_Climb_梯子藤蔓"]
		var front_cells: Dictionary = before["layers"]["80_Foreground_前景装饰"]["cells"]
		for coord: String in ladder["cells"].keys():
			var tile: Array = ladder["cells"][coord]
			var id: int = int(tile[0])
			if vine_coords.has(id) and [int(tile[1]), int(tile[2])] in vine_coords[id]:
				if front_cells.has(coord):
					_errors.append("Vine relocation collided with an existing foreground cell")
				front_cells[coord] = tile
				ladder["cells"].erase(coord)
				_expected_vine_moves += 1
		before["layers"].erase("40_Climb_梯子藤蔓")
		before["layers"]["40_Climb_梯子"] = ladder
		_expected_layer_rename = true
	if before is Dictionary and normalized is Dictionary and not before["layers"].has("35_Bubbles_泡泡") and normalized["layers"].has("35_Bubbles_泡泡"):
		# Normalize only the requested relocation; keep checking every old cell.
		var platform_before: Dictionary = before["layers"]["30_OneWay_单向平台"]
		var bubble_before: Dictionary = platform_before.duplicate(true)
		bubble_before["cells"] = {}
		for coordinate: String in platform_before["cells"].keys():
			var tile: Array = platform_before["cells"][coordinate]
			if int(tile[0]) in [6000,6001]:
				bubble_before["cells"][coordinate] = tile
				platform_before["cells"].erase(coordinate)
		before["layers"]["35_Bubbles_泡泡"] = bubble_before
	var exact_match: bool = before == normalized
	var preserved: bool = before is Dictionary and normalized is Dictionary
	var added_cells: int = 0
	if preserved:
		preserved = before.get("map_rooms") == normalized.get("map_rooms") and before.get("preview_room") == normalized.get("preview_room")
		for layer_name: String in before["layers"]:
			var old_layer: Dictionary = before["layers"][layer_name]
			var current_layer: Dictionary = normalized["layers"].get(layer_name, {})
			for property: String in old_layer:
				if property == "cells":
					var old_cells: Dictionary = old_layer["cells"]
					var new_cells: Dictionary = current_layer.get("cells", {})
					for coord: String in old_cells:
						if old_cells[coord] != new_cells.get(coord):
							preserved = false
					added_cells += maxi(new_cells.size() - old_cells.size(), 0)
				elif old_layer[property] != current_layer.get(property):
					preserved = false
	var differences: Array[Dictionary] = []
	if before is Dictionary and normalized is Dictionary:
		for layer_name: String in normalized["layers"]:
			var current_layer: Dictionary = normalized["layers"][layer_name]
			var old_layer: Dictionary = before["layers"].get(layer_name, {})
			for property: String in current_layer:
				if old_layer.get(property) != current_layer[property]:
					if property == "cells":
						var old_cells: Dictionary = old_layer.get("cells", {})
						var new_cells: Dictionary = current_layer["cells"]
						var changed: Dictionary = {}
						for coord: String in old_cells.keys() + new_cells.keys():
							if old_cells.get(coord) != new_cells.get(coord):
								changed[coord] = {"before": old_cells.get(coord), "after": new_cells.get(coord)}
						differences.append({"layer": layer_name, "property": property, "before_count": old_cells.size(), "after_count": new_cells.size(), "changed": changed})
					else:
						differences.append({"layer": layer_name, "property": property, "before": old_layer.get(property), "after": current_layer[property]})
	if not preserved:
		_errors.append("Existing user tiles or layer transforms changed")
	var unique_tilesets: Dictionary = {}
	var layer_counts: Dictionary = {}
	for node: Node in scene.get_children():
		if not node is TileMapLayer:
			continue
		var layer: TileMapLayer = node as TileMapLayer
		layer_counts[str(layer.name)] = layer.get_used_cells().size()
		var tileset: TileSet = layer.tile_set
		if not tileset.resource_path.begins_with("res://assets/tiles/tilesets/library_all/"):
			_errors.append("Layer is not using the combined palette: %s" % layer.name)
		for cell: Vector2i in layer.get_used_cells():
			if not _valid_layer_cell(layer, cell):
				_errors.append("Placed tile is invalid: %s %s" % [layer.name, cell])
		if unique_tilesets.has(tileset.resource_path):
			continue
		var new_sources: int = 0
		var old_sources: int = 0
		var adve_sources: int = 0
		var caves_sources: int = 0
		var snake_sources: int = 0
		var scene_sources: int = 0
		for index: int in range(tileset.get_source_count()):
			var id: int = tileset.get_source_id(index)
			var source: TileSetSource = tileset.get_source(id)
			if source is TileSetScenesCollectionSource:
				var scenes: TileSetScenesCollectionSource = source as TileSetScenesCollectionSource
				if id < 0 or id > 32767 or not (source.resource_name.begins_with("Graksyn / ") or source.resource_name.begins_with("SlowDevelopment / ") or source.resource_name.begins_with("泡泡 / ")) or scenes.get_scene_tiles_count() == 0:
					_errors.append("Invalid interactive scene source")
				for scene_index: int in range(scenes.get_scene_tiles_count()):
					if scenes.get_scene_tile_scene(scenes.get_scene_tile_id(scene_index)) == null:
						_errors.append("Interactive scene source has a missing scene")
				scene_sources += 1
				continue
			var atlas: TileSetAtlasSource = tileset.get_source(id) as TileSetAtlasSource
			if id < 0 or id > 32767 or atlas == null or atlas.texture == null:
				_errors.append("Invalid combined source: %s %s" % [tileset.resource_path, id])
				continue
			if atlas.resource_name.begins_with("低饱和素材 / ") or atlas.resource_name.begins_with("新素材 / "):
				new_sources += 1
			elif atlas.resource_name.begins_with("阴影素材 / ") or atlas.resource_name.begins_with("旧素材 / "):
				old_sources += 1
				if atlas.resource_name.begins_with("阴影素材 / ") and not atlas.texture.resource_path.begins_with("res://assets/tiles/shadow_materials/"):
					_errors.append("Shadow palette source is not using the imported shadow texture: %s / %d" % [tileset.resource_path, id])
			elif atlas.resource_name.begins_with("ADVE / "):
				adve_sources += 1
			elif atlas.resource_name.begins_with("Caves of Gallet / "):
				caves_sources += 1
			elif atlas.resource_name.begins_with("Snake / "):
				snake_sources += 1
			else:
				_errors.append("Palette source is not labelled: %s" % atlas.resource_name)
		var dedicated_bubbles: bool = str(layer.name) == "35_Bubbles_泡泡" and scene_sources == 2 and tileset.get_source_count() == 2
		if not dedicated_bubbles and (new_sources == 0 or old_sources == 0 or adve_sources == 0 or caves_sources == 0):
			_errors.append("Palette is missing one material family: %s" % tileset.resource_path)
		unique_tilesets[tileset.resource_path] = {"new_sources": new_sources, "old_sources": old_sources, "adve_sources": adve_sources, "cavesofgallet_sources": caves_sources, "stone_snake_sources": snake_sources, "interactive_scene_sources": scene_sources}
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "existing_layout_preserved": preserved, "exact_layout_match": exact_match, "expected_vine_moves": _expected_vine_moves, "expected_layer_rename": _expected_layer_rename, "additional_cells_since_snapshot": added_cells, "room_grid": snapshot["map_rooms"], "layer_cell_counts": layer_counts, "palettes": unique_tilesets, "layout_differences": differences, "errors": _errors}
	var file: FileAccess = FileAccess.open("res://docs/combined_scene_validation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	for message: String in _errors:
		push_error(message)
	scene.free()
	print("Combined scene validation: %s (%d palettes, layout preserved=%s)" % [report["status"], unique_tilesets.size(), preserved])
	quit(0 if _errors.is_empty() else 1)


func _valid_layer_cell(layer: TileMapLayer, cell: Vector2i) -> bool:
	if layer.get_cell_tile_data(cell) != null:
		return true
	var id: int = layer.get_cell_source_id(cell)
	if layer.tile_set == null or not layer.tile_set.has_source(id):
		return false
	var scenes: TileSetScenesCollectionSource = layer.tile_set.get_source(id) as TileSetScenesCollectionSource
	var scene_id: int = layer.get_cell_alternative_tile(cell)
	return scenes != null and scenes.has_scene_tile_id(scene_id) and scenes.get_scene_tile_scene(scene_id) != null
