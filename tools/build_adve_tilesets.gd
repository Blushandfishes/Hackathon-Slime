extends "res://tools/build_combined_tilesets.gd"
## Import ADVE; --cavesofgallet and --cavesofgallet-v2 append later packs.

const ADVE_MANIFEST: String = "res://data/adve_manifest.json"
const ADVE_REPORT: String = "res://docs/adve_tilesets_build.json"
const ACTIVE_SCENE: String = "res://scenes/levels/main/main_levels.tscn"
var _pack_id: String = "adve"
var _pack_label: String = "ADVE"
var _manifest_path: String = ADVE_MANIFEST
var _standalone_root: String = "res://assets/tiles/tilesets/adve"
var _output_root: String = "res://assets/tiles/tilesets/library"
var _active_report: String = ADVE_REPORT


func _run() -> void:
	if "--cavesofgallet-v2" in OS.get_cmdline_user_args():
		_pack_id = "cavesofgallet_v2"
		_pack_label = "Caves of Gallet V2"
		_manifest_path = "res://data/cavesofgallet_v2_manifest.json"
		_standalone_root = "res://assets/tiles/tilesets/cavesofgallet/v2"
		_output_root = "res://assets/tiles/tilesets/library_all/caves_v2"
		_active_report = "res://docs/cavesofgallet_v2_tilesets_build.json"
	elif "--cavesofgallet" in OS.get_cmdline_user_args():
		_pack_id = "cavesofgallet"
		_pack_label = "Caves of Gallet"
		_manifest_path = "res://data/cavesofgallet_manifest.json"
		_standalone_root = "res://assets/tiles/tilesets/cavesofgallet"
		_output_root = "res://assets/tiles/tilesets/library_all"
		_active_report = "res://docs/cavesofgallet_tilesets_build.json"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_manifest_path))
	var packed: PackedScene = load(ACTIVE_SCENE) as PackedScene
	if not parsed is Dictionary or packed == null:
		_errors.append("Cannot load the ADVE manifest or active scene")
		_finish()
		return
	var manifest: Dictionary = parsed
	var scene: Node = packed.instantiate()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_standalone_root))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output_root))
	for raw_category: Variant in manifest["categories"]:
		var category: Dictionary = raw_category
		var key: String = str(category["key"])
		var node: TileMapLayer = scene.get_node_or_null(NodePath(str(category["scene_node"]))) as TileMapLayer
		if node == null and str(category["scene_node"]) == "40_Climb_梯子藤蔓":
			node = scene.get_node_or_null("40_Climb_梯子") as TileMapLayer
		if node == null or node.tile_set == null:
			_errors.append("Missing active material layer: %s" % key)
			continue
		var base: TileSet = node.tile_set
		_original_hashes[base.resource_path] = FileAccess.get_sha256(base.resource_path)
		var addition: TileSet = _make_adve(category, base)
		var standalone_path: String = "%s/%s.tres" % [_standalone_root, key]
		if ResourceSaver.save(addition, standalone_path) != OK:
			_errors.append("Cannot save standalone ADVE palette: %s" % key)
			continue
		_validate_schema(base, addition, key)
		var category_errors_before: int = _errors.size()
		var merged: TileSet = base.duplicate(true) as TileSet
		merged.resource_name = "素材共用 / %s" % key
		for index: int in range(base.get_source_count()):
			var id: int = base.get_source_id(index)
			var original: TileSetAtlasSource = base.get_source(id) as TileSetAtlasSource
			var copied: TileSetAtlasSource = merged.get_source(id) as TileSetAtlasSource
			if original != null and copied != null:
				copied.texture = original.texture
		var terrain_offset: int = merged.get_terrain_sets_count()
		_merge_adve(merged, addition, key)
		if _errors.size() > category_errors_before:
			continue
		var output_path: String = "%s/%s.tres" % [_output_root, key]
		if ResourceSaver.save(merged, output_path) != OK:
			_errors.append("Cannot save material library: %s" % key)
			continue
		var saved: TileSet = ResourceLoader.load(output_path, "TileSet", ResourceLoader.CACHE_MODE_IGNORE) as TileSet
		if saved == null:
			_errors.append("Cannot reload material library: %s" % key)
			continue
		_compare_sources(saved, base, 0, 0, key)
		_compare_sources(saved, addition, 0, terrain_offset, key)
		_compare_patterns(saved, base, 0, 0, key)
		_compare_patterns(saved, addition, base.get_patterns_count(), 0, key)
		_validate_adve_library(saved, key)
		_reports.append({"category": key, "standalone_path": standalone_path, "library_path": output_path, "existing_sources_preserved": base.get_source_count(), "added_sources": addition.get_source_count(), "added_tiles": _tile_count(addition), "added_patterns": addition.get_patterns_count(), "library_sources": saved.get_source_count()})
	for path: String in _original_hashes:
		if FileAccess.get_sha256(path) != str(_original_hashes[path]):
			_originals_unchanged = false
			_errors.append("Existing palette changed: %s" % path)
	if _reports.size() != 8:
		_errors.append("Expected eight ADVE categories")
	scene.free()
	_finish()


func _make_adve(category: Dictionary, schema: TileSet) -> TileSet:
	var tileset: TileSet = TileSet.new()
	tileset.resource_name = "%s / %s" % [_pack_label, str(category["key"])]
	tileset.tile_size = Vector2i(16, 16)
	for index: int in range(schema.get_physics_layers_count()):
		tileset.add_physics_layer()
		tileset.set_physics_layer_collision_layer(index, schema.get_physics_layer_collision_layer(index))
		tileset.set_physics_layer_collision_mask(index, schema.get_physics_layer_collision_mask(index))
	for index: int in range(schema.get_custom_data_layers_count()):
		tileset.add_custom_data_layer()
		tileset.set_custom_data_layer_name(index, schema.get_custom_data_layer_name(index))
		tileset.set_custom_data_layer_type(index, schema.get_custom_data_layer_type(index))
	for raw_group: Variant in category["groups"]:
		var group: Dictionary = raw_group
		var id: int = int(group["id"])
		var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
		atlas.resource_name = str(group["name"])
		atlas.texture = load(str(group["texture"])) as Texture2D
		atlas.texture_region_size = Vector2i(16, 16)
		if atlas.texture == null or id < 3000 or id > 32767 or tileset.has_source(id):
			_errors.append("Invalid ADVE source: %s" % group["name"])
			continue
		tileset.add_source(atlas, id)
		var terrain_set: int = -1
		var terrain_rect: Rect2i = Rect2i()
		if group.get("terrain_rect") is Array:
			var values: Array = group["terrain_rect"]
			terrain_rect = Rect2i(int(values[0]), int(values[1]), int(values[2]), int(values[3]))
			terrain_set = tileset.get_terrain_sets_count()
			tileset.add_terrain_set()
			tileset.set_terrain_set_mode(terrain_set, TileSet.TERRAIN_MODE_MATCH_SIDES)
			tileset.add_terrain(terrain_set)
			tileset.set_terrain_name(terrain_set, 0, str(group["name"]))
			tileset.set_terrain_color(terrain_set, 0, Color(0.6, 0.45, 0.3))
		for raw_tile: Variant in group["cells"]:
			var tile: Dictionary = raw_tile
			var coords: Vector2i = _adve_vec(tile["coords"])
			atlas.create_tile(coords, Vector2i.ONE)
			var data: TileData = atlas.get_tile_data(coords, 0)
			data.set_custom_data("asset_key", str(tile["asset_key"]))
			data.set_custom_data("display_name", str(tile["display_name"]))
			data.set_custom_data("category", str(category["key"]))
			var behavior: String = str(tile.get("behavior", category["behavior"]))
			data.set_custom_data("behavior", behavior)
			data.set_custom_data("pack", str(group.get("pack_id", _pack_id)))
			_adve_collision(data, behavior, tile["alpha_bounds"], tile.get("collision_polygon", []))
			if terrain_set >= 0:
				data.terrain_set = terrain_set
				data.terrain = 0
				data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_SIDE, 0 if coords.y > terrain_rect.position.y else -1)
				data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_RIGHT_SIDE, 0 if coords.x < terrain_rect.end.x - 1 else -1)
				data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, 0 if coords.y < terrain_rect.end.y - 1 else -1)
				data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_LEFT_SIDE, 0 if coords.x > terrain_rect.position.x else -1)
		for raw_pattern: Variant in group["patterns"]:
			var spec: Dictionary = raw_pattern
			var pattern: TileMapPattern = TileMapPattern.new()
			pattern.resource_name = str(spec["name"])
			for raw_cell: Variant in spec["cells"]:
				var cell: Dictionary = raw_cell
				pattern.set_cell(_adve_vec(cell["position"]), id, _adve_vec(cell["coords"]), 0)
			tileset.add_pattern(pattern)
	return tileset


func _adve_collision(data: TileData, behavior: String, bounds: Array, polygon: Array = []) -> void:
	var layer: int = -1
	var rect: Rect2 = Rect2(-8, -8, 16, 16)
	if behavior == "solid":
		layer = 0
	elif behavior == "oneway":
		layer = 1
		var top: float = clampf(float(bounds[1]) - 8.0, -8.0, 7.0)
		rect = Rect2(-8, top, 16, minf(3, 8 - top))
	elif behavior == "hazard":
		layer = 2
		rect = Rect2(float(bounds[0]) - 8, float(bounds[1]) - 8, float(bounds[2]), float(bounds[3]))
	if layer >= 0:
		data.set_collision_polygons_count(layer, 1)
		var points: PackedVector2Array = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
		if not polygon.is_empty():
			points = PackedVector2Array()
			for point: Array in polygon:
				points.append(Vector2(float(point[0]), float(point[1])))
		data.set_collision_polygon_points(layer, 0, points)
		data.set_collision_polygon_one_way(layer, 0, behavior == "oneway")
		if behavior == "oneway":
			data.set_collision_polygon_one_way_margin(layer, 0, 1)


func _merge_adve(merged: TileSet, addition: TileSet, label: String) -> void:
	var terrain_offset: int = merged.get_terrain_sets_count()
	for terrain_set: int in range(addition.get_terrain_sets_count()):
		var target_set: int = merged.get_terrain_sets_count()
		merged.add_terrain_set()
		merged.set_terrain_set_mode(target_set, addition.get_terrain_set_mode(terrain_set))
		for terrain: int in range(addition.get_terrains_count(terrain_set)):
			merged.add_terrain(target_set)
			merged.set_terrain_name(target_set, terrain, addition.get_terrain_name(terrain_set, terrain))
			merged.set_terrain_color(target_set, terrain, addition.get_terrain_color(terrain_set, terrain))
	for index: int in range(addition.get_source_count()):
		var id: int = addition.get_source_id(index)
		if merged.has_source(id):
			_errors.append("ADVE source ID conflicts with an existing source: %s / %d" % [label, id])
			continue
		var source: TileSetAtlasSource = addition.get_source(id) as TileSetAtlasSource
		var copied: TileSetAtlasSource = source.duplicate(true) as TileSetAtlasSource
		copied.texture = source.texture
		merged.add_source(copied, id)
		for tile_index: int in range(source.get_tiles_count()):
			var coords: Vector2i = source.get_tile_id(tile_index)
			for alternative_index: int in range(source.get_alternative_tiles_count(coords)):
				var alternative: int = source.get_alternative_tile_id(coords, alternative_index)
				var original: TileData = source.get_tile_data(coords, alternative)
				var data: TileData = copied.get_tile_data(coords, alternative)
				if original.terrain_set >= 0:
					data.terrain_set = original.terrain_set + terrain_offset
					data.terrain = original.terrain
					for bit: int in range(16):
						if original.is_valid_terrain_peering_bit(bit):
							data.set_terrain_peering_bit(bit, original.get_terrain_peering_bit(bit))
	for index: int in range(addition.get_patterns_count()):
		merged.add_pattern(addition.get_pattern(index).duplicate(true) as TileMapPattern)


func _validate_adve_library(tileset: TileSet, label: String) -> void:
	for index: int in range(tileset.get_source_count()):
		var id: int = tileset.get_source_id(index)
		if id < 0 or id > 32767:
			_errors.append("Source ID cannot be stored: %s / %d" % [label, id])
	for index: int in range(tileset.get_patterns_count()):
		var pattern: TileMapPattern = tileset.get_pattern(index)
		for cell: Vector2i in pattern.get_used_cells():
			var id: int = pattern.get_cell_source_id(cell)
			if not tileset.has_source(id):
				_errors.append("Pattern source is missing: %s / %s" % [label, pattern.resource_name])
				continue
			var atlas: TileSetAtlasSource = tileset.get_source(id) as TileSetAtlasSource
			var alternative: int = pattern.get_cell_alternative_tile(cell) & ~(TileSetAtlasSource.TRANSFORM_FLIP_H | TileSetAtlasSource.TRANSFORM_FLIP_V | TileSetAtlasSource.TRANSFORM_TRANSPOSE)
			if atlas == null or atlas.get_tile_data(pattern.get_cell_atlas_coords(cell), alternative) == null:
				_errors.append("Pattern tile is missing: %s / %s" % [label, pattern.resource_name])


func _adve_vec(value: Array) -> Vector2i:
	return Vector2i(int(value[0]), int(value[1]))


func _finish() -> void:
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "pack": _pack_id, "categories": _reports, "category_count": _reports.size(), "existing_palette_files_unchanged": _originals_unchanged, "errors": _errors}
	var file: FileAccess = FileAccess.open(_active_report, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t") + "\n")
		file.close()
	for message: String in _errors:
		push_error(message)
	print("%s import: %s (%d categories, %d errors)" % [_pack_label, report["status"], _reports.size(), _errors.size()])
	quit(0 if _errors.is_empty() else 1)
