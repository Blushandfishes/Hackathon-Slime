extends "res://tools/build_material_details.gd"
## Prepare two replacement palettes; the editor applies the cell move separately.

const OLD_CLIMB: String = "40_Climb_梯子藤蔓"
const NEW_CLIMB: String = "40_Climb_梯子"
const FOREGROUND: String = "80_Foreground_前景装饰"
const VINE_ROOT: String = "res://assets/tiles/tilesets/library_all/vines_foreground"
const VINES: Dictionary = {58: [Vector2i(1, 0)], 59: [Vector2i(3, 0)], 60: [Vector2i(3, 0)], 2009: [Vector2i(9, 0)], 2017: [Vector2i(3, 0)], 2037: [Vector2i(3, 0)], 5000: [Vector2i(5, 10), Vector2i(6, 10), Vector2i(7, 10)]}


func _run() -> void:
	var packed: PackedScene = load(ACTIVE_SCENE) as PackedScene
	var scene: Node = packed.instantiate()
	var climb_node: TileMapLayer = scene.get_node(OLD_CLIMB) as TileMapLayer
	var front_node: TileMapLayer = scene.get_node(FOREGROUND) as TileMapLayer
	var old_climb: TileSet = climb_node.tile_set
	var old_front: TileSet = front_node.tile_set
	_track_original(old_climb)
	_track_original(old_front)
	_validate_schema(old_climb, old_front, "Vine relocation")
	var climb: TileSet = _copy_external(old_climb)
	var front: TileSet = _copy_external(old_front)
	var moved_tiles: int = 0
	for raw_id: Variant in VINES:
		var id: int = int(raw_id)
		var original: TileSetAtlasSource = old_climb.get_source(id) as TileSetAtlasSource
		var remaining: TileSetAtlasSource = climb.get_source(id) as TileSetAtlasSource
		if front.has_source(id):
			var target: TileSetAtlasSource = front.get_source(id) as TileSetAtlasSource
			if target.texture != original.texture or target.texture_region_size != original.texture_region_size or target.margins != original.margins or target.separation != original.separation:
				_errors.append("Conflicting foreground source: %d" % id)
				continue
			for coords: Vector2i in VINES[id]:
				if target.has_tile(coords):
					_errors.append("Foreground already occupies vine tile: %d / %s" % [id, coords])
					continue
				_copy_one_tile(original, target, coords)
		else:
			var target: TileSetAtlasSource = original.duplicate(true) as TileSetAtlasSource
			target.texture = original.texture
			for index: int in range(target.get_tiles_count() - 1, -1, -1):
				var coords: Vector2i = target.get_tile_id(index)
				if coords not in VINES[id]:
					target.remove_tile(coords)
			front.add_source(target, id)
		for coords: Vector2i in VINES[id]:
			var target: TileSetAtlasSource = front.get_source(id) as TileSetAtlasSource
			for alternative_index: int in range(target.get_alternative_tiles_count(coords)):
				var alternative: int = target.get_alternative_tile_id(coords, alternative_index)
				var data: TileData = target.get_tile_data(coords, alternative)
				data.set_custom_data("category", FOREGROUND)
				data.set_custom_data("behavior", "decoration")
			remaining.remove_tile(coords)
			moved_tiles += 1
		if remaining.get_tiles_count() == 0:
			climb.remove_source(id)
	# Move complete vine patterns; no ladder pattern refers to removed tiles.
	var moved_patterns: int = 0
	for index: int in range(climb.get_patterns_count() - 1, -1, -1):
		var pattern: TileMapPattern = climb.get_pattern(index)
		var vine_cells: int = 0
		for cell: Vector2i in pattern.get_used_cells():
			if _is_vine(pattern.get_cell_source_id(cell), pattern.get_cell_atlas_coords(cell)):
				vine_cells += 1
		if vine_cells == 0:
			continue
		if vine_cells != pattern.get_used_cells().size():
			_errors.append("Mixed vine/ladder pattern needs an explicit split")
			continue
		climb.remove_pattern(index)
		front.add_pattern(pattern.duplicate(true) as TileMapPattern)
		moved_patterns += 1
	for index: int in range(climb.get_source_count()):
		var atlas: TileSetAtlasSource = climb.get_source(climb.get_source_id(index)) as TileSetAtlasSource
		for tile_index: int in range(atlas.get_tiles_count()):
			var coords: Vector2i = atlas.get_tile_id(tile_index)
			for alternative_index: int in range(atlas.get_alternative_tiles_count(coords)):
				atlas.get_tile_data(coords, atlas.get_alternative_tile_id(coords, alternative_index)).set_custom_data("category", NEW_CLIMB)
	climb.resource_name = "素材共用 / " + NEW_CLIMB
	front.resource_name = "素材共用 / " + FOREGROUND
	_validate_adve_library(climb, NEW_CLIMB)
	_validate_adve_library(front, FOREGROUND)
	if moved_tiles != 9 or moved_patterns != 3:
		_errors.append("Expected nine vine tiles and three patterns")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VINE_ROOT))
	var climb_saved: TileSet = _save_reload(climb, VINE_ROOT + "/" + NEW_CLIMB + ".tres")
	var front_saved: TileSet = _save_reload(front, VINE_ROOT + "/" + FOREGROUND + ".tres")
	if climb_saved != null and front_saved != null:
		_compare_sources(climb_saved, climb, 0, 0, NEW_CLIMB)
		_compare_patterns(climb_saved, climb, 0, 0, NEW_CLIMB)
		_compare_sources(front_saved, front, 0, 0, FOREGROUND)
		_compare_patterns(front_saved, front, 0, 0, FOREGROUND)
		var original_front_only: TileSet = _copy_external(front_saved)
		for raw_id: Variant in VINES:
			var id: int = int(raw_id)
			if old_front.has_source(id):
				var atlas: TileSetAtlasSource = original_front_only.get_source(id) as TileSetAtlasSource
				for coords: Vector2i in VINES[id]:
					atlas.remove_tile(coords)
			else:
				original_front_only.remove_source(id)
		_compare_sources(original_front_only, old_front, 0, 0, "Original foreground")
		_compare_patterns(front_saved, old_front, 0, 0, "Original foreground")
		for raw_id: Variant in VINES:
			var id: int = int(raw_id)
			for coords: Vector2i in VINES[id]:
				if climb_saved.has_source(id) and (climb_saved.get_source(id) as TileSetAtlasSource).has_tile(coords):
					_errors.append("Vine still exists in ladder palette")
	for path: String in _original_hashes:
		if FileAccess.get_sha256(path) != str(_original_hashes[path]):
			_errors.append("Original palette changed: %s" % path)
	var cells: Array[Dictionary] = []
	for cell: Vector2i in climb_node.get_used_cells():
		var id: int = climb_node.get_cell_source_id(cell)
		var coords: Vector2i = climb_node.get_cell_atlas_coords(cell)
		if not _is_vine(id, coords):
			continue
		if climb_node.transform != front_node.transform or front_node.get_cell_source_id(cell) != -1 or climb_node.get_cell_alternative_tile(cell) != 0:
			_errors.append("Placed vine needs special handling: %s" % cell)
		cells.append({"map_x": cell.x, "map_y": cell.y, "source_id": id, "atlas_col": coords.x, "atlas_row": coords.y})
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "moved_palette_tiles": moved_tiles, "moved_patterns": moved_patterns, "ladder_path": VINE_ROOT + "/" + NEW_CLIMB + ".tres", "foreground_path": VINE_ROOT + "/" + FOREGROUND + ".tres", "placed_vines": cells, "errors": _errors}
	var file: FileAccess = FileAccess.open("res://docs/vines_foreground_build.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	for message: String in _errors:
		push_error(message)
	scene.free()
	print("Vines to foreground: %s (%d palette tiles, %d placed cells)" % [report["status"], moved_tiles, cells.size()])
	quit(0 if _errors.is_empty() else 1)


func _is_vine(id: int, coords: Vector2i) -> bool:
	return VINES.has(id) and coords in VINES[id]


func _copy_one_tile(original: TileSetAtlasSource, target: TileSetAtlasSource, coords: Vector2i) -> void:
	if original.get_tile_animation_frames_count(coords) != 1:
		_errors.append("Unexpected animated vine")
		return
	target.create_tile(coords, original.get_tile_size_in_atlas(coords))
	for index: int in range(original.get_alternative_tiles_count(coords)):
		var alternative: int = original.get_alternative_tile_id(coords, index)
		if alternative != 0:
			target.create_alternative_tile(coords, alternative)
		var before: TileData = original.get_tile_data(coords, alternative)
		var after: TileData = target.get_tile_data(coords, alternative)
		for property: Dictionary in before.get_property_list():
			if int(property["usage"]) & PROPERTY_USAGE_STORAGE and str(property["name"]) not in ["script", "resource_path"]:
				after.set(str(property["name"]), before.get(str(property["name"])))
