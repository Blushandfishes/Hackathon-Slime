extends SceneTree
## Build separate combined palettes without modifying either original material set.

const REPORT_PATH: String = "res://docs/combined_tilesets_build.json"
const OLD_SOURCE_OFFSET: int = 2000
const PAIRS: Array[Dictionary] = [
	{"category": "00_Background_背景墙", "old": "03_背景墙.tres"},
	{"category": "10_装饰_前后景共用", "old": "04_装饰.tres"},
	{"category": "20_Solid_实体地形", "old": "01_实体地形.tres"},
	{"category": "30_OneWay_单向平台", "old": "02_单向平台.tres"},
	{"category": "40_Climb_梯子藤蔓", "old": "05_攀爬.tres"},
	{"category": "50_Liquids_液体", "old": "06_液体.tres"},
	{"category": "60_Hazards_危险物", "old": "07_危险物.tres"},
	{"category": "70_Interactables_交互标记", "old": "08_交互标记.tres"}
]

var _errors: Array[String] = []
var _reports: Array[Dictionary] = []
var _original_hashes: Dictionary = {}
var _originals_unchanged: bool = true


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/tiles/tilesets/combined"))
	for pair: Dictionary in PAIRS:
		var category: String = str(pair["category"])
		var new_path: String = "res://assets/tiles/tilesets/jam_scene/%s.tres" % category
		var old_path: String = "res://assets/tiles/tilesets/%s" % str(pair["old"])
		_original_hashes[new_path] = FileAccess.get_sha256(new_path)
		_original_hashes[old_path] = FileAccess.get_sha256(old_path)
		var newer: TileSet = load(new_path) as TileSet
		var older: TileSet = load(old_path) as TileSet
		if newer == null or older == null:
			_errors.append("Cannot load both material sets: %s" % category)
			continue
		var error_count: int = _errors.size()
		_validate_schema(newer, older, category)
		if _errors.size() != error_count:
			continue
		var combined: TileSet = newer.duplicate(true) as TileSet
		if combined == null:
			_errors.append("Cannot duplicate new palette: %s" % category)
			continue
		combined.resource_name = "新旧素材共用 / %s" % category
		_prefix_new_sources(combined, newer)
		var old_terrain_offset: int = combined.get_terrain_sets_count()
		_append_old_terrains(combined, older)
		_append_old_sources(combined, older, old_terrain_offset, category)
		_append_old_patterns(combined, older)
		var output_path: String = "res://assets/tiles/tilesets/combined/%s.tres" % category
		if _errors.size() != error_count:
			continue
		var save_result: Error = ResourceSaver.save(combined, output_path)
		if save_result != OK:
			_errors.append("Cannot save combined palette: %s (%d)" % [output_path, save_result])
			continue
		var reloaded: TileSet = ResourceLoader.load(output_path, "TileSet", ResourceLoader.CACHE_MODE_IGNORE) as TileSet
		if reloaded == null:
			_errors.append("Cannot reload combined palette: %s" % output_path)
			continue
		_validate_combined(reloaded, newer, older, old_terrain_offset, category)
		_reports.append({"category": category, "path": output_path, "new_sources": newer.get_source_count(), "old_sources": older.get_source_count(), "new_tiles": _tile_count(newer), "old_tiles": _tile_count(older), "combined_sources": reloaded.get_source_count(), "combined_tiles": _tile_count(reloaded), "new_patterns": newer.get_patterns_count(), "old_patterns": older.get_patterns_count(), "combined_patterns": reloaded.get_patterns_count(), "terrain_sets": reloaded.get_terrain_sets_count()})
	for raw_path: Variant in _original_hashes:
		var path: String = str(raw_path)
		if FileAccess.get_sha256(path) != str(_original_hashes[path]):
			_originals_unchanged = false
			_errors.append("Original palette file was modified: %s" % path)
	if _reports.size() != PAIRS.size():
		_errors.append("Not all eight combined material categories were built")
	_finish()


func _validate_schema(newer: TileSet, older: TileSet, category: String) -> void:
	if newer.tile_size != older.tile_size or newer.tile_size != Vector2i(16, 16):
		_errors.append("Different tile dimensions: %s" % category)
	if newer.get_physics_layers_count() != older.get_physics_layers_count():
		_errors.append("Different physics layer counts: %s" % category)
		return
	for index: int in range(newer.get_physics_layers_count()):
		if newer.get_physics_layer_collision_layer(index) != older.get_physics_layer_collision_layer(index) or newer.get_physics_layer_collision_mask(index) != older.get_physics_layer_collision_mask(index):
			_errors.append("Different physics layer schema: %s / %d" % [category, index])
	if newer.get_custom_data_layers_count() != older.get_custom_data_layers_count():
		_errors.append("Different custom data layer counts: %s" % category)
		return
	for index: int in range(newer.get_custom_data_layers_count()):
		if newer.get_custom_data_layer_name(index) != older.get_custom_data_layer_name(index) or newer.get_custom_data_layer_type(index) != older.get_custom_data_layer_type(index):
			_errors.append("Different custom data schema: %s / %d" % [category, index])


func _prefix_new_sources(combined: TileSet, newer: TileSet) -> void:
	for index: int in range(combined.get_source_count()):
		var id: int = combined.get_source_id(index)
		var atlas: TileSetAtlasSource = combined.get_source(id) as TileSetAtlasSource
		var original: TileSetAtlasSource = newer.get_source(id) as TileSetAtlasSource
		if atlas == null or original == null:
			_errors.append("Unsupported new palette source: %d" % id)
			continue
		# Restore external texture identity after deep duplication.
		atlas.texture = original.texture
		atlas.resource_name = "新素材 / %s" % original.resource_name
	for terrain_set: int in range(combined.get_terrain_sets_count()):
		for terrain: int in range(combined.get_terrains_count(terrain_set)):
			combined.set_terrain_name(terrain_set, terrain, "新素材 / %s" % newer.get_terrain_name(terrain_set, terrain))
	for index: int in range(combined.get_patterns_count()):
		combined.get_pattern(index).resource_name = "新素材 / %s" % newer.get_pattern(index).resource_name


func _append_old_terrains(combined: TileSet, older: TileSet) -> void:
	for old_set: int in range(older.get_terrain_sets_count()):
		var new_set: int = combined.get_terrain_sets_count()
		combined.add_terrain_set()
		combined.set_terrain_set_mode(new_set, older.get_terrain_set_mode(old_set))
		for terrain: int in range(older.get_terrains_count(old_set)):
			combined.add_terrain(new_set)
			combined.set_terrain_name(new_set, terrain, "旧素材 / %s" % older.get_terrain_name(old_set, terrain))
			combined.set_terrain_color(new_set, terrain, older.get_terrain_color(old_set, terrain))


func _append_old_sources(combined: TileSet, older: TileSet, terrain_offset: int, category: String) -> void:
	for index: int in range(older.get_source_count()):
		var old_id: int = older.get_source_id(index)
		var new_id: int = OLD_SOURCE_OFFSET + old_id
		if new_id < 0 or new_id > 32767 or combined.has_source(new_id):
			_errors.append("Old source ID conflicts or cannot be stored: %s / %d" % [category, new_id])
			continue
		var original: TileSetAtlasSource = older.get_source(old_id) as TileSetAtlasSource
		if original == null:
			_errors.append("Unsupported old source type: %s / %d" % [category, old_id])
			continue
		var copied: TileSetAtlasSource = original.duplicate(true) as TileSetAtlasSource
		if copied == null:
			_errors.append("Cannot duplicate old source: %s / %d" % [category, old_id])
			continue
		copied.texture = original.texture
		copied.resource_name = "旧素材 / %s" % original.resource_name
		combined.add_source(copied, new_id)
		for tile_index: int in range(original.get_tiles_count()):
			var coords: Vector2i = original.get_tile_id(tile_index)
			for alternative_index: int in range(original.get_alternative_tiles_count(coords)):
				var alternative: int = original.get_alternative_tile_id(coords, alternative_index)
				var original_data: TileData = original.get_tile_data(coords, alternative)
				var copied_data: TileData = copied.get_tile_data(coords, alternative)
				if original_data == null or copied_data == null:
					_errors.append("Missing tile data while copying old source: %s / %d" % [category, old_id])
					continue
				if original_data.terrain_set >= 0:
					# A terrain-set assignment can clear center/peering values.
					# Read every value from the unmodified original and restore it.
					copied_data.terrain_set = original_data.terrain_set + terrain_offset
					copied_data.terrain = original_data.terrain
					for bit: int in range(16):
						if original_data.is_valid_terrain_peering_bit(bit) and copied_data.is_valid_terrain_peering_bit(bit):
							copied_data.set_terrain_peering_bit(bit, original_data.get_terrain_peering_bit(bit))


func _append_old_patterns(combined: TileSet, older: TileSet) -> void:
	for index: int in range(older.get_patterns_count()):
		var original: TileMapPattern = older.get_pattern(index)
		var copied: TileMapPattern = original.duplicate(true) as TileMapPattern
		if copied == null:
			_errors.append("Cannot duplicate old pattern: %s" % original.resource_name)
			continue
		copied.resource_name = "旧素材 / %s" % original.resource_name
		for cell: Vector2i in original.get_used_cells():
			copied.set_cell(cell, original.get_cell_source_id(cell) + OLD_SOURCE_OFFSET, original.get_cell_atlas_coords(cell), original.get_cell_alternative_tile(cell))
		combined.add_pattern(copied)


func _validate_combined(combined: TileSet, newer: TileSet, older: TileSet, terrain_offset: int, category: String) -> void:
	if combined.get_source_count() != newer.get_source_count() + older.get_source_count():
		_errors.append("Combined source count differs: %s" % category)
	if combined.get_patterns_count() != newer.get_patterns_count() + older.get_patterns_count():
		_errors.append("Combined pattern count differs: %s" % category)
	if combined.get_terrain_sets_count() != newer.get_terrain_sets_count() + older.get_terrain_sets_count():
		_errors.append("Combined terrain count differs: %s" % category)
	_compare_sources(combined, newer, 0, 0, category)
	_compare_sources(combined, older, OLD_SOURCE_OFFSET, terrain_offset, category)
	for index: int in range(combined.get_source_count()):
		var source_id: int = combined.get_source_id(index)
		if source_id < 0 or source_id > 32767:
			_errors.append("Combined source exceeds signed 16-bit range: %s / %d" % [category, source_id])
		var atlas: TileSetAtlasSource = combined.get_source(source_id) as TileSetAtlasSource
		if atlas == null or atlas.texture == null or atlas.texture.resource_path.is_empty():
			_errors.append("Combined source lost its external texture: %s / %d" % [category, source_id])
		elif not ResourceLoader.exists(atlas.texture.resource_path):
			_errors.append("Combined source texture cannot load: %s" % atlas.texture.resource_path)
	for index: int in range(combined.get_patterns_count()):
		var pattern: TileMapPattern = combined.get_pattern(index)
		for cell: Vector2i in pattern.get_used_cells():
			var source_id: int = pattern.get_cell_source_id(cell)
			if not combined.has_source(source_id):
				_errors.append("Combined pattern has missing source: %s / %s" % [category, pattern.resource_name])
				continue
			var atlas: TileSetAtlasSource = combined.get_source(source_id) as TileSetAtlasSource
			if atlas == null or atlas.get_tile_data(pattern.get_cell_atlas_coords(cell), pattern.get_cell_alternative_tile(cell)) == null:
				_errors.append("Combined pattern has missing tile: %s / %s" % [category, pattern.resource_name])
	_compare_patterns(combined, newer, 0, 0, category)
	_compare_patterns(combined, older, newer.get_patterns_count(), OLD_SOURCE_OFFSET, category)


func _compare_sources(combined: TileSet, original: TileSet, source_offset: int, terrain_offset: int, category: String) -> void:
	for index: int in range(original.get_source_count()):
		var old_id: int = original.get_source_id(index)
		var new_id: int = old_id + source_offset
		if not combined.has_source(new_id):
			_errors.append("Source was lost: %s / %d" % [category, new_id])
			continue
		if original.get_source(old_id) is TileSetScenesCollectionSource:
			var old_scenes: TileSetScenesCollectionSource = original.get_source(old_id) as TileSetScenesCollectionSource
			var new_scenes: TileSetScenesCollectionSource = combined.get_source(new_id) as TileSetScenesCollectionSource
			if new_scenes == null or old_scenes.get_scene_tiles_count() != new_scenes.get_scene_tiles_count():
				_errors.append("Scene collection changed: %s / %d" % [category, new_id])
				continue
			for scene_index: int in range(old_scenes.get_scene_tiles_count()):
				var scene_id: int = old_scenes.get_scene_tile_id(scene_index)
				if not new_scenes.has_scene_tile_id(scene_id):
					_errors.append("Scene tile was lost")
					continue
				if new_scenes.get_scene_tile_scene(scene_id).resource_path != old_scenes.get_scene_tile_scene(scene_id).resource_path or new_scenes.get_scene_tile_display_placeholder(scene_id) != old_scenes.get_scene_tile_display_placeholder(scene_id):
					_errors.append("Scene tile resource identity changed")
			continue
		var before: TileSetAtlasSource = original.get_source(old_id) as TileSetAtlasSource
		var after: TileSetAtlasSource = combined.get_source(new_id) as TileSetAtlasSource
		if before == null or after == null:
			_errors.append("Unexpected source type: %s / %d" % [category, new_id])
			continue
		var label: String = "%s / %d" % [category, new_id]
		if before.texture == null or after.texture == null or before.texture.resource_path != after.texture.resource_path:
			_errors.append("Texture identity changed: %s" % label)
		if before.texture_region_size != after.texture_region_size or before.margins != after.margins or before.separation != after.separation:
			_errors.append("Atlas geometry changed: %s" % label)
		if before.get_tiles_count() != after.get_tiles_count():
			_errors.append("Tile count changed: %s" % label)
		for tile_index: int in range(before.get_tiles_count()):
			var coords: Vector2i = before.get_tile_id(tile_index)
			if not after.has_tile(coords):
				_errors.append("Tile coordinates changed: %s / %s" % [label, coords])
				continue
			if before.get_tile_size_in_atlas(coords) != after.get_tile_size_in_atlas(coords):
				_errors.append("Multi-cell object size changed: %s / %s" % [label, coords])
			if before.get_tile_animation_columns(coords) != after.get_tile_animation_columns(coords) or before.get_tile_animation_separation(coords) != after.get_tile_animation_separation(coords) or before.get_tile_animation_frames_count(coords) != after.get_tile_animation_frames_count(coords) or not is_equal_approx(before.get_tile_animation_speed(coords), after.get_tile_animation_speed(coords)):
				_errors.append("Animation settings changed: %s / %s" % [label, coords])
			for frame: int in range(before.get_tile_animation_frames_count(coords)):
				if not is_equal_approx(before.get_tile_animation_frame_duration(coords, frame), after.get_tile_animation_frame_duration(coords, frame)):
					_errors.append("Animation timing changed: %s / %s" % [label, coords])
			if before.get_alternative_tiles_count(coords) != after.get_alternative_tiles_count(coords):
				_errors.append("Alternative count changed: %s / %s" % [label, coords])
			for alternative_index: int in range(before.get_alternative_tiles_count(coords)):
				var alternative: int = before.get_alternative_tile_id(coords, alternative_index)
				var old_data: TileData = before.get_tile_data(coords, alternative)
				var new_data: TileData = after.get_tile_data(coords, alternative)
				if old_data == null or new_data == null:
					_errors.append("Alternative data missing: %s / %s" % [label, coords])
					continue
				_compare_data(original, old_data, new_data, terrain_offset, "%s / %s / %d" % [label, coords, alternative])


func _compare_data(schema: TileSet, before: TileData, after: TileData, terrain_offset: int, label: String) -> void:
	for custom: int in range(schema.get_custom_data_layers_count()):
		if before.get_custom_data_by_layer_id(custom) != after.get_custom_data_by_layer_id(custom):
			_errors.append("Custom data changed: %s / %d" % [label, custom])
	var expected_set: int = before.terrain_set + terrain_offset if before.terrain_set >= 0 else -1
	if after.terrain_set != expected_set or after.terrain != before.terrain:
		_errors.append("Terrain assignment changed: %s" % label)
	if before.terrain_set >= 0:
		for bit: int in range(16):
			if before.is_valid_terrain_peering_bit(bit):
				if not after.is_valid_terrain_peering_bit(bit) or before.get_terrain_peering_bit(bit) != after.get_terrain_peering_bit(bit):
					_errors.append("Terrain peering changed: %s / %d" % [label, bit])
	for layer: int in range(schema.get_physics_layers_count()):
		if before.get_collision_polygons_count(layer) != after.get_collision_polygons_count(layer):
			_errors.append("Collision polygon count changed: %s / %d" % [label, layer])
			continue
		for polygon: int in range(before.get_collision_polygons_count(layer)):
			if before.get_collision_polygon_points(layer, polygon) != after.get_collision_polygon_points(layer, polygon) or before.is_collision_polygon_one_way(layer, polygon) != after.is_collision_polygon_one_way(layer, polygon) or not is_equal_approx(before.get_collision_polygon_one_way_margin(layer, polygon), after.get_collision_polygon_one_way_margin(layer, polygon)):
				_errors.append("Collision geometry changed: %s / %d / %d" % [label, layer, polygon])


func _compare_patterns(combined: TileSet, original: TileSet, index_offset: int, source_offset: int, category: String) -> void:
	for index: int in range(original.get_patterns_count()):
		var before: TileMapPattern = original.get_pattern(index)
		var after: TileMapPattern = combined.get_pattern(index + index_offset)
		if before.get_size() != after.get_size() or before.get_used_cells().size() != after.get_used_cells().size():
			_errors.append("Pattern dimensions changed: %s / %d" % [category, index])
		for cell: Vector2i in before.get_used_cells():
			if after.get_cell_source_id(cell) != before.get_cell_source_id(cell) + source_offset or after.get_cell_atlas_coords(cell) != before.get_cell_atlas_coords(cell) or after.get_cell_alternative_tile(cell) != before.get_cell_alternative_tile(cell):
				_errors.append("Pattern mapping changed: %s / %d / %s" % [category, index, cell])


func _tile_count(tileset: TileSet) -> int:
	var count: int = 0
	for index: int in range(tileset.get_source_count()):
		var atlas: TileSetAtlasSource = tileset.get_source(tileset.get_source_id(index)) as TileSetAtlasSource
		if atlas != null:
			count += atlas.get_tiles_count()
	return count


func _finish() -> void:
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "category_count": _reports.size(), "old_source_offset": OLD_SOURCE_OFFSET, "new_source_ids_unchanged": _errors.is_empty(), "original_palette_files_unchanged": _originals_unchanged, "categories": _reports, "errors": _errors}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var file: FileAccess = FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file == null:
		_errors.append("Cannot write combined palette report")
	else:
		file.store_string(JSON.stringify(report, "\t") + "\n")
		file.close()
	for message: String in _errors:
		push_error(message)
	print("Combined palettes: %s (%d categories, %d errors)" % ["passed" if _errors.is_empty() else "failed", _reports.size(), _errors.size()])
	quit(0 if _errors.is_empty() else 1)
