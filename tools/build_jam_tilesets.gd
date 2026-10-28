extends SceneTree
## Run after importing the textures generated from jam_scene_manifest.json.

const MANIFEST_PATH: String = "res://data/jam_scene_manifest.json"
const REPORT_PATH: String = "res://docs/jam_tileset_build.json"
const TILE_SIZE: Vector2i = Vector2i(16, 16)
const CUSTOM_NAMES: Array[String] = ["asset_key", "display_name", "category", "behavior", "pack"]

var _errors: Array[String] = []
# TileMapLayer and TileMapPattern serialize source IDs as signed 16-bit values.
var _next_animation_source: int = 1000
var _category_reports: Array[Dictionary] = []
var _total_static_tiles: int = 0
var _total_animated_tiles: int = 0
var _total_sources: int = 0
var _total_patterns: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not parsed is Dictionary:
		_errors.append("Cannot parse manifest: %s" % MANIFEST_PATH)
		_finish()
		return
	var manifest: Dictionary = parsed
	if int(manifest.get("tile_size", 0)) != 16:
		_errors.append("Manifest tile size must be 16")
	var categories: Array = manifest.get("categories", [])
	var all_sources: Array = manifest.get("sources", [])
	if categories.size() != 8:
		_errors.append("Expected exactly eight material categories")
	for raw_category: Variant in categories:
		var category: Dictionary = raw_category
		var category_key: String = str(category.get("key", ""))
		var path: String = str(category.get("tileset_path", ""))
		if not path.begins_with("res://assets/tiles/tilesets/jam_scene/") or not path.ends_with(".tres"):
			_errors.append("Unexpected TileSet path: %s" % path)
			continue
		var tileset: TileSet = _new_tileset(category_key)
		var counts: Dictionary = {"category": category_key, "path": path, "static_sources": 0, "animation_sources": 0, "static_tiles": 0, "animated_tiles": 0, "patterns": 0, "terrain_sets": 0}
		for raw_source: Variant in all_sources:
			var spec: Dictionary = raw_source
			if str(spec.get("category", "")) != category_key:
				continue
			_add_static_source(tileset, category, spec, counts)
		if tileset.get_source_count() == 0:
			_errors.append("Category has no paintable sources: %s" % category_key)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		var save_error: Error = ResourceSaver.save(tileset, path)
		if save_error != OK:
			_errors.append("Cannot save %s: %s" % [path, save_error])
		else:
			_validate_saved(path, counts)
		counts["patterns"] = tileset.get_patterns_count()
		counts["terrain_sets"] = tileset.get_terrain_sets_count()
		_total_patterns += int(counts["patterns"])
		_total_sources += tileset.get_source_count()
		_category_reports.append(counts)
	_finish()


func _new_tileset(category_key: String) -> TileSet:
	var tileset: TileSet = TileSet.new()
	tileset.resource_name = "Jam / %s / 16x16" % category_key
	tileset.tile_size = TILE_SIZE
	for layer: int in range(3):
		tileset.add_physics_layer()
		tileset.set_physics_layer_collision_layer(layer, [1, 2, 8][layer])
		tileset.set_physics_layer_collision_mask(layer, 4)
	for layer: int in range(CUSTOM_NAMES.size()):
		tileset.add_custom_data_layer()
		tileset.set_custom_data_layer_name(layer, CUSTOM_NAMES[layer])
		tileset.set_custom_data_layer_type(layer, TYPE_STRING)
	return tileset


func _add_static_source(tileset: TileSet, category: Dictionary, spec: Dictionary, counts: Dictionary) -> void:
	var texture_path: String = str(spec.get("texture", ""))
	if not texture_path.begins_with("res://assets/tiles/jam_scene/"):
		_errors.append("Texture is outside the new material directory: %s" % texture_path)
		return
	var texture: Texture2D = load(texture_path) as Texture2D
	if texture == null:
		_errors.append("Cannot load imported texture: %s" % texture_path)
		return
	if texture.get_width() % 16 != 0 or texture.get_height() % 16 != 0:
		_errors.append("Texture dimensions are not multiples of 16: %s" % texture_path)
		return
	var source_id: int = int(spec.get("id", -1))
	if source_id < 0 or tileset.has_source(source_id):
		_errors.append("Invalid or repeated source id: %s" % source_id)
		return
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.resource_name = str(spec.get("name", "Jam material"))
	atlas.texture = texture
	atlas.texture_region_size = TILE_SIZE
	tileset.add_source(atlas, source_id)
	var tiles: Array = spec.get("tiles", [])
	var terrain_set: int = _add_terrain_set(tileset, spec)
	for raw_tile: Variant in tiles:
		var tile: Dictionary = raw_tile
		var coords: Vector2i = _vec(tile.get("coords", [0, 0]))
		if coords.x < 0 or coords.y < 0 or (coords.x + 1) * 16 > texture.get_width() or (coords.y + 1) * 16 > texture.get_height():
			_errors.append("Tile outside texture: %s at %s" % [texture_path, coords])
			continue
		if atlas.has_tile(coords):
			_errors.append("Repeated static tile: %s at %s" % [texture_path, coords])
			continue
		atlas.create_tile(coords, Vector2i.ONE)
		var data: TileData = atlas.get_tile_data(coords, 0)
		if data == null:
			_errors.append("Cannot create static tile: %s at %s" % [texture_path, coords])
			continue
		_apply_data(data, category, spec, tile)
		if terrain_set >= 0:
			_apply_terrain(data, terrain_set, str(tile.get("asset_name", "")))
	if atlas.get_tiles_count() != tiles.size():
		_errors.append("Static tile count mismatch: %s" % atlas.resource_name)
	for index: int in range(atlas.get_tiles_count()):
		var coords: Vector2i = atlas.get_tile_id(index)
		if atlas.get_tile_size_in_atlas(coords) != Vector2i.ONE:
			_errors.append("Static atlas tile is not a single 16x16 cell: %s" % atlas.resource_name)
	counts["static_sources"] = int(counts["static_sources"]) + 1
	counts["static_tiles"] = int(counts["static_tiles"]) + atlas.get_tiles_count()
	_total_static_tiles += atlas.get_tiles_count()
	_add_manifest_patterns(tileset, source_id, spec, atlas)
	if terrain_set >= 0:
		_add_terrain_pattern(tileset, source_id, spec)
	for raw_animation: Variant in spec.get("animations", []):
		var animation: Dictionary = raw_animation
		_add_animation_source(tileset, category, spec, animation, texture, counts)


func _apply_data(data: TileData, category: Dictionary, spec: Dictionary, tile: Dictionary) -> void:
	var category_key: String = str(category.get("key", ""))
	var behavior: String = str(category.get("behavior", "decoration"))
	data.set_custom_data("asset_key", str(tile.get("asset_key", "")))
	data.set_custom_data("display_name", str(tile.get("display_name", tile.get("asset_name", "tile"))))
	data.set_custom_data("category", category_key)
	data.set_custom_data("behavior", behavior)
	data.set_custom_data("pack", str(spec.get("pack", "")))
	if category_key.begins_with("20_"):
		_add_collision(data, 0, Rect2(-8.0, -8.0, 16.0, 16.0), false)
	elif category_key.begins_with("30_"):
		var bounds: Array = tile.get("alpha_bounds", [0, 0, 16, 16])
		var top: float = clampf(float(bounds[1]) - 8.0, -8.0, 7.0)
		var height: float = minf(3.0, 8.0 - top)
		_add_collision(data, 1, Rect2(-8.0, top, 16.0, height), true)
	elif category_key.begins_with("60_"):
		var bounds: Array = tile.get("alpha_bounds", [0, 0, 16, 16])
		var rect: Rect2 = Rect2(float(bounds[0]) - 8.0, float(bounds[1]) - 8.0, float(bounds[2]), float(bounds[3]))
		if rect.size.x > 0.0 and rect.size.y > 0.0:
			_add_collision(data, 2, rect, false)


func _add_collision(data: TileData, layer: int, rect: Rect2, one_way: bool) -> void:
	data.set_collision_polygons_count(layer, 1)
	data.set_collision_polygon_points(layer, 0, PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]))
	data.set_collision_polygon_one_way(layer, 0, one_way)
	if one_way:
		data.set_collision_polygon_one_way_margin(layer, 0, 1.0)


func _add_manifest_patterns(tileset: TileSet, source_id: int, spec: Dictionary, atlas: TileSetAtlasSource) -> void:
	for raw_pattern: Variant in spec.get("patterns", []):
		var pattern_spec: Dictionary = raw_pattern
		var pattern: TileMapPattern = TileMapPattern.new()
		pattern.resource_name = str(pattern_spec.get("name", "Complete object"))
		for raw_cell: Variant in pattern_spec.get("cells", []):
			var cell: Dictionary = raw_cell
			var atlas_coords: Vector2i = _vec(cell.get("atlas_coords", [0, 0]))
			if not atlas.has_tile(atlas_coords):
				_errors.append("Pattern refers to a missing tile: %s at %s" % [pattern.resource_name, atlas_coords])
				continue
			pattern.set_cell(_vec(cell.get("position", [0, 0])), source_id, atlas_coords, 0)
		if pattern.get_used_cells().size() > 0:
			tileset.add_pattern(pattern)


func _add_terrain_set(tileset: TileSet, spec: Dictionary) -> int:
	if not str(spec.get("group", "")).begins_with("terrain/"):
		return -1
	var index: int = tileset.get_terrain_sets_count()
	tileset.add_terrain_set()
	tileset.set_terrain_set_mode(index, TileSet.TERRAIN_MODE_MATCH_SIDES)
	tileset.add_terrain(index)
	tileset.set_terrain_name(index, 0, str(spec.get("name", "Terrain")))
	tileset.set_terrain_color(index, 0, Color(0.55, 0.72, 0.42, 1.0))
	return index


func _terrain_suffix(asset_name: String) -> String:
	for suffix: String in ["top_alt", "fill_a", "fill_b", "bottom", "center", "block", "right", "left", "top", "tl", "tr", "bl", "br"]:
		if asset_name.ends_with("_" + suffix) or asset_name == suffix:
			return suffix
	return ""


func _apply_terrain(data: TileData, terrain_set: int, asset_name: String) -> void:
	var suffix: String = _terrain_suffix(asset_name)
	if suffix.is_empty():
		return
	var top: bool = not (suffix in ["tl", "top", "top_alt", "tr", "block"])
	var right: bool = not (suffix in ["tr", "right", "br", "block"])
	var bottom: bool = not (suffix in ["bl", "bottom", "br", "block"])
	var left: bool = not (suffix in ["tl", "left", "bl", "block"])
	data.terrain_set = terrain_set
	data.terrain = 0
	data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_TOP_SIDE, 0 if top else -1)
	data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_RIGHT_SIDE, 0 if right else -1)
	data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, 0 if bottom else -1)
	data.set_terrain_peering_bit(TileSet.CELL_NEIGHBOR_LEFT_SIDE, 0 if left else -1)


func _add_terrain_pattern(tileset: TileSet, source_id: int, spec: Dictionary) -> void:
	var by_suffix: Dictionary = {}
	for raw_tile: Variant in spec.get("tiles", []):
		var tile: Dictionary = raw_tile
		var suffix: String = _terrain_suffix(str(tile.get("asset_name", "")))
		if not suffix.is_empty():
			by_suffix[suffix] = _vec(tile.get("coords", [0, 0]))
	if not by_suffix.has("center"):
		if by_suffix.has("fill_a"):
			by_suffix["center"] = by_suffix["fill_a"]
		elif by_suffix.has("fill_b"):
			by_suffix["center"] = by_suffix["fill_b"]
	for key: String in ["tl", "top", "tr", "left", "center", "right", "bl", "bottom", "br"]:
		if not by_suffix.has(key):
			return
	var pattern: TileMapPattern = TileMapPattern.new()
	pattern.resource_name = "%s / 6x4" % str(spec.get("name", "Terrain"))
	for y: int in range(4):
		for x: int in range(6):
			var key: String = "center"
			if y == 0:
				key = "tl" if x == 0 else ("tr" if x == 5 else "top")
			elif y == 3:
				key = "bl" if x == 0 else ("br" if x == 5 else "bottom")
			elif x == 0:
				key = "left"
			elif x == 5:
				key = "right"
			pattern.set_cell(Vector2i(x, y), source_id, by_suffix[key], 0)
	tileset.add_pattern(pattern)


func _add_animation_source(tileset: TileSet, category: Dictionary, spec: Dictionary, animation: Dictionary, texture: Texture2D, counts: Dictionary) -> void:
	while tileset.has_source(_next_animation_source):
		_next_animation_source += 1
	var source_id: int = _next_animation_source
	_next_animation_source += 1
	if source_id > 32767:
		_errors.append("Animation source ID exceeds TileMap storage range: %s" % source_id)
		return
	var atlas: TileSetAtlasSource = TileSetAtlasSource.new()
	atlas.resource_name = "%s / 动画 / %s" % [str(spec.get("pack", "")), str(animation.get("name", "preview"))]
	atlas.texture = texture
	atlas.texture_region_size = TILE_SIZE
	tileset.add_source(atlas, source_id)
	var origin: Vector2i = _vec(animation.get("origin", [0, 0]))
	var frames: int = int(animation.get("frames", 4))
	var fps: float = float(animation.get("fps", 4.0))
	var kind: String = str(animation.get("kind", "strip"))
	var count: int = 0
	var pattern: TileMapPattern = TileMapPattern.new()
	pattern.resource_name = atlas.resource_name
	if kind == "custom_liquid":
		for phase: int in range(4):
			for part: int in range(2):
				var coords: Vector2i = origin + Vector2i(phase, part)
				_create_animation_tile(atlas, coords, 1, Vector2i(0, 1), 4, fps)
				var data: TileData = atlas.get_tile_data(coords, 0)
				if data != null:
					_apply_data(data, category, spec, {"asset_key": "%s#phase%d_%s" % [str(animation.get("name", "liquid")), phase, "surface" if part == 0 else "body"], "display_name": "%s / %s / %d" % [str(animation.get("name", "liquid")), "surface" if part == 0 else "body", phase]})
					pattern.set_cell(Vector2i(phase, part), source_id, coords, 0)
					count += 1
	elif kind == "strip":
		_create_animation_tile(atlas, origin, frames, Vector2i.ZERO, frames, fps)
		var data: TileData = atlas.get_tile_data(origin, 0)
		if data != null:
			_apply_data(data, category, spec, {"asset_key": str(animation.get("name", "animation")), "display_name": str(animation.get("name", "animation"))})
			pattern.set_cell(Vector2i.ZERO, source_id, origin, 0)
			count = 1
	else:
		_errors.append("Unknown animation kind: %s" % kind)
	if count > 0:
		tileset.add_pattern(pattern)
	counts["animation_sources"] = int(counts["animation_sources"]) + 1
	counts["animated_tiles"] = int(counts["animated_tiles"]) + count
	_total_animated_tiles += count


func _create_animation_tile(atlas: TileSetAtlasSource, coords: Vector2i, columns: int, separation: Vector2i, frames: int, fps: float) -> void:
	atlas.create_tile(coords, Vector2i.ONE)
	if not atlas.has_tile(coords):
		_errors.append("Could not create animation tile: %s at %s" % [atlas.resource_name, coords])
		return
	atlas.set_tile_animation_columns(coords, columns)
	atlas.set_tile_animation_separation(coords, separation)
	atlas.set_tile_animation_frames_count(coords, frames)
	atlas.set_tile_animation_speed(coords, fps)
	if atlas.get_tile_animation_frames_count(coords) != frames:
		_errors.append("Animation frame count mismatch: %s at %s" % [atlas.resource_name, coords])


func _validate_saved(path: String, counts: Dictionary) -> void:
	var saved: TileSet = ResourceLoader.load(path, "TileSet", ResourceLoader.CACHE_MODE_IGNORE) as TileSet
	if saved == null:
		_errors.append("Cannot reload generated TileSet: %s" % path)
		return
	if saved.tile_size != TILE_SIZE:
		_errors.append("Generated TileSet does not use 16x16 cells: %s" % path)
	var count: int = 0
	for index: int in range(saved.get_source_count()):
		var source_id: int = saved.get_source_id(index)
		if source_id < 0 or source_id > 32767:
			_errors.append("Source ID cannot survive TileMap serialization: %s / %d" % [path, source_id])
		var atlas: TileSetAtlasSource = saved.get_source(source_id) as TileSetAtlasSource
		if atlas == null or atlas.texture == null:
			_errors.append("Invalid generated source: %s" % path)
			continue
		if not atlas.texture.resource_path.begins_with("res://assets/tiles/jam_scene/") or atlas.texture_region_size != TILE_SIZE:
			_errors.append("Generated source uses old material or a wrong tile size: %s" % path)
		count += atlas.get_tiles_count()
	for index: int in range(saved.get_patterns_count()):
		var pattern: TileMapPattern = saved.get_pattern(index)
		for cell: Vector2i in pattern.get_used_cells():
			var source_id: int = pattern.get_cell_source_id(cell)
			if not saved.has_source(source_id):
				_errors.append("Serialized pattern refers to a missing source: %s / %s" % [path, pattern.resource_name])
	if count != int(counts["static_tiles"]) + int(counts["animated_tiles"]):
		_errors.append("Reloaded tile count differs from manifest: %s" % path)


func _vec(value: Variant) -> Vector2i:
	var values: Array = value
	return Vector2i(int(values[0]), int(values[1]))


func _finish() -> void:
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "manifest": MANIFEST_PATH, "tile_size_px": [16, 16], "category_count": _category_reports.size(), "source_count": _total_sources, "static_tiles": _total_static_tiles, "animated_tiles": _total_animated_tiles, "patterns": _total_patterns, "categories": _category_reports, "errors": _errors}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var file: FileAccess = FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t") + "\n")
		file.close()
	else:
		_errors.append("Cannot write report: %s" % REPORT_PATH)
	for message: String in _errors:
		push_error(message)
	print("Jam TileSets: %s (%d categories, %d static tiles, %d animated tiles, %d patterns)" % ["passed" if _errors.is_empty() else "failed", _category_reports.size(), _total_static_tiles, _total_animated_tiles, _total_patterns])
	quit(0 if _errors.is_empty() else 1)
