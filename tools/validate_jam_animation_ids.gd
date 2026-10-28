extends SceneTree
## Regression check for animation source IDs surviving Godot's signed 16-bit cells.
## Godot --headless --path <project> --script res://tools/validate_jam_animation_ids.gd

const TILESET_ROOT: String = "res://assets/tiles/tilesets/jam_scene/"
const SCENE_PATH: String = "res://scenes/levels/main/main_levels.tscn"
const REPORT_PATH: String = "res://docs/jam_animation_validation.json"
const EXPECTED_ANIMATION_IDS: Array[int] = [1000, 1001, 1002, 1003, 1004, 1005, 1006, 1007, 1008, 1009]
const TRANSFORM_MASK: int = TileSetAtlasSource.TRANSFORM_FLIP_H | TileSetAtlasSource.TRANSFORM_FLIP_V | TileSetAtlasSource.TRANSFORM_TRANSPOSE

var _errors: Array[String] = []
var _checks: int = 0
var _tilesets_checked: int = 0
var _sources_checked: int = 0
var _patterns_checked: int = 0
var _pattern_cells_checked: int = 0
var _animated_ids: Array[int] = []
var _animated_tiles_checked: int = 0
var _round_trip_tiles_checked: int = 0
var _scene_cell_count: int = 0
var _scene_layers: Array[Dictionary] = []
var _temporary_root: String = ""


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_errors.append(message)
		push_error(message)


func _valid_tile(tileset: TileSet, source_id: int, coords: Vector2i, alternative: int) -> bool:
	if tileset == null or source_id < 0 or source_id > 32767 or alternative < 0 or not tileset.has_source(source_id):
		return false
	var source: TileSetSource = tileset.get_source(source_id)
	if source is TileSetScenesCollectionSource:
		var scenes: TileSetScenesCollectionSource = source as TileSetScenesCollectionSource
		return scenes.has_scene_tile_id(alternative) and scenes.get_scene_tile_scene(alternative) != null
	var atlas: TileSetAtlasSource = tileset.get_source(source_id) as TileSetAtlasSource
	if atlas == null or not atlas.has_tile(coords):
		return false
	var base_alternative: int = alternative & ~TRANSFORM_MASK
	if not atlas.has_alternative_tile(coords, base_alternative):
		return false
	return atlas.get_tile_data(coords, base_alternative) != null


func _run() -> void:
	_temporary_root = "user://jam_animation_validation_%d" % Time.get_ticks_usec()
	var temporary_error: Error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_temporary_root))
	_check(temporary_error == OK, "Temporary validation directory can be created")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/jam_scene_manifest.json"))
	_check(parsed is Dictionary, "Material manifest loads")
	if not parsed is Dictionary:
		_finish()
		return
	var manifest: Dictionary = parsed
	for raw_category: Variant in manifest.get("categories", []):
		var category: Dictionary = raw_category
		var path: String = str(category.get("tileset_path", ""))
		_check(path.begins_with(TILESET_ROOT), "TileSet is inside the new material folder: %s" % path)
		var tileset: TileSet = load(path) as TileSet
		_check(tileset != null, "TileSet loads: %s" % path)
		if tileset == null:
			continue
		_tilesets_checked += 1
		var animations: Array[Dictionary] = []
		for source_index: int in range(tileset.get_source_count()):
			var source_id: int = tileset.get_source_id(source_index)
			_sources_checked += 1
			_check(source_id >= 0 and source_id <= 32767, "Source ID fits signed 16-bit cell storage: %s / %d" % [path, source_id])
			var atlas: TileSetAtlasSource = tileset.get_source(source_id) as TileSetAtlasSource
			_check(atlas != null, "Source is an atlas: %s / %d" % [path, source_id])
			if atlas == null:
				continue
			var source_has_animation: bool = false
			for tile_index: int in range(atlas.get_tiles_count()):
				var coords: Vector2i = atlas.get_tile_id(tile_index)
				if atlas.get_tile_animation_frames_count(coords) <= 1:
					continue
				source_has_animation = true
				_animated_tiles_checked += 1
				_check_animation(atlas, source_id, coords, path)
				animations.append({"source_id": source_id, "coords": coords})
			if source_has_animation:
				_animated_ids.append(source_id)
		for pattern_index: int in range(tileset.get_patterns_count()):
			_patterns_checked += 1
			var pattern: TileMapPattern = tileset.get_pattern(pattern_index)
			for cell: Vector2i in pattern.get_used_cells():
				_pattern_cells_checked += 1
				_check(_valid_tile(tileset, pattern.get_cell_source_id(cell), pattern.get_cell_atlas_coords(cell), pattern.get_cell_alternative_tile(cell)), "Pattern cell resolves to a valid tile: %s / pattern %d / %s" % [path, pattern_index, cell])
		if not animations.is_empty() and temporary_error == OK:
			_round_trip(tileset, animations, str(category.get("key", "category")).left(2))
	_animated_ids.sort()
	_check(_tilesets_checked == 8, "All eight category TileSets were checked")
	_check(_animated_ids == EXPECTED_ANIMATION_IDS, "The ten animated sources use IDs 1000 through 1009")
	_check(_animated_tiles_checked == 24, "All 24 animated tiles were checked")
	_check(_round_trip_tiles_checked == _animated_tiles_checked, "All animated tiles completed Pattern and PackedScene serialization checks")
	_check_scene()
	_finish()


func _check_animation(atlas: TileSetAtlasSource, source_id: int, coords: Vector2i, path: String) -> void:
	var custom_liquid: bool = source_id in [1000, 1001]
	var coin: bool = source_id in [1005, 1008]
	var expected_frames: int = 4 if custom_liquid or coin else 2
	var expected_columns: int = 1 if custom_liquid else expected_frames
	var expected_separation: Vector2i = Vector2i(0, 1) if custom_liquid else Vector2i.ZERO
	var expected_speed: float = 4.0 if source_id <= 1003 else 8.0
	var label: String = "%s / source %d / %s" % [path, source_id, coords]
	_check(atlas.get_tile_animation_frames_count(coords) == expected_frames and atlas.get_tile_animation_columns(coords) == expected_columns and atlas.get_tile_animation_separation(coords) == expected_separation and is_equal_approx(atlas.get_tile_animation_speed(coords), expected_speed), "Animation frames, layout and speed are correct: %s" % label)
	var frames_valid: bool = atlas.texture != null
	if atlas.texture != null:
		var image_rect: Rect2i = Rect2i(Vector2i.ZERO, Vector2i(atlas.texture.get_width(), atlas.texture.get_height()))
		for frame: int in range(atlas.get_tile_animation_frames_count(coords)):
			var region: Rect2i = atlas.get_tile_texture_region(coords, frame)
			if region.size != Vector2i(16, 16) or not image_rect.encloses(region) or atlas.get_tile_animation_frame_duration(coords, frame) <= 0.0:
				frames_valid = false
	_check(frames_valid, "Every animation frame is a valid 16px region with positive duration: %s" % label)


func _matches(cell_store: Variant, position: Vector2i, source_id: int, coords: Vector2i, alternative: int) -> bool:
	return cell_store.get_cell_source_id(position) == source_id and cell_store.get_cell_atlas_coords(position) == coords and cell_store.get_cell_alternative_tile(position) == alternative


func _round_trip(tileset: TileSet, records: Array[Dictionary], category_prefix: String) -> void:
	var layer: TileMapLayer = TileMapLayer.new()
	layer.name = "AnimationRoundTrip"
	layer.tile_set = tileset
	var pattern: TileMapPattern = TileMapPattern.new()
	for index: int in range(records.size()):
		var record: Dictionary = records[index]
		var position: Vector2i = Vector2i(index, 0)
		var source_id: int = int(record["source_id"])
		var coords: Vector2i = record["coords"]
		# Include transform bits as well as alternative 0 in the storage checks.
		var alternative: int = [0, TileSetAtlasSource.TRANSFORM_FLIP_H, TileSetAtlasSource.TRANSFORM_FLIP_V | TileSetAtlasSource.TRANSFORM_TRANSPOSE][index % 3]
		record["alternative"] = alternative
		records[index] = record
		layer.set_cell(position, source_id, coords, alternative)
		pattern.set_cell(position, source_id, coords, alternative)
		_check(_matches(layer, position, source_id, coords, alternative) and _matches(pattern, position, source_id, coords, alternative), "Setting an animated cell preserves source/atlas/alternative: %s / %d / %s" % [category_prefix, source_id, coords])
	var pattern_path: String = _temporary_root.path_join(category_prefix + "_pattern.tres")
	var pattern_save: Error = ResourceSaver.save(pattern, pattern_path)
	_check(pattern_save == OK, "Temporary TileMapPattern saves: %s" % category_prefix)
	var restored_pattern: TileMapPattern = null
	if pattern_save == OK:
		restored_pattern = ResourceLoader.load(pattern_path, "TileMapPattern", ResourceLoader.CACHE_MODE_IGNORE) as TileMapPattern
	_check(restored_pattern != null, "Temporary TileMapPattern reloads: %s" % category_prefix)
	var scene: Node2D = Node2D.new()
	scene.add_child(layer)
	layer.owner = scene
	var packed: PackedScene = PackedScene.new()
	var pack_error: Error = packed.pack(scene)
	_check(pack_error == OK, "Temporary TileMapLayer packs: %s" % category_prefix)
	var scene_path: String = _temporary_root.path_join(category_prefix + "_scene.tscn")
	var scene_save: Error = ResourceSaver.save(packed, scene_path) if pack_error == OK else pack_error
	_check(scene_save == OK, "Temporary TileMapLayer scene saves: %s" % category_prefix)
	var restored_scene: Node2D = null
	if scene_save == OK:
		var restored_packed: PackedScene = ResourceLoader.load(scene_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		if restored_packed != null:
			restored_scene = restored_packed.instantiate() as Node2D
	var restored_layer: TileMapLayer = null
	if restored_scene != null:
		restored_layer = restored_scene.get_node_or_null("AnimationRoundTrip") as TileMapLayer
	_check(restored_layer != null, "Temporary TileMapLayer scene reloads: %s" % category_prefix)
	if restored_pattern != null and restored_layer != null:
		_check(restored_pattern.get_used_cells().size() == records.size() and restored_layer.get_used_cells().size() == records.size(), "Serialization preserves all animated cells: %s" % category_prefix)
		for index: int in range(records.size()):
			var record: Dictionary = records[index]
			var position: Vector2i = Vector2i(index, 0)
			var source_id: int = int(record["source_id"])
			var coords: Vector2i = record["coords"]
			var alternative: int = int(record["alternative"])
			_check(_matches(restored_pattern, position, source_id, coords, alternative) and _matches(restored_layer, position, source_id, coords, alternative), "Saved Pattern and scene preserve source/atlas/alternative: %s / %d / %s" % [category_prefix, source_id, coords])
			_check(_valid_tile(tileset, restored_layer.get_cell_source_id(position), restored_layer.get_cell_atlas_coords(position), restored_layer.get_cell_alternative_tile(position)), "Reloaded animated cell resolves to TileData: %s / %d / %s" % [category_prefix, source_id, coords])
			_round_trip_tiles_checked += 1
	if restored_scene != null:
		restored_scene.free()
	scene.free()


func _check_scene() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	_check(packed != null, "Current whitebox scene loads")
	if packed == null:
		return
	var scene: Node = packed.instantiate()
	for child: Node in scene.get_children():
		if not child is TileMapLayer:
			continue
		var layer: TileMapLayer = child as TileMapLayer
		var cells: Array[Vector2i] = layer.get_used_cells()
		_scene_layers.append({"name": str(layer.name), "cell_count": cells.size()})
		_scene_cell_count += cells.size()
		for cell: Vector2i in cells:
			_check(_valid_tile(layer.tile_set, layer.get_cell_source_id(cell), layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell)), "Existing whitebox cell remains valid: %s / %s" % [layer.name, cell])
	scene.free()


func _finish() -> void:
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "checks": _checks, "tilesets_checked": _tilesets_checked, "sources_checked": _sources_checked, "patterns_checked": _patterns_checked, "pattern_cells_checked": _pattern_cells_checked, "animated_sources_checked": _animated_ids.size(), "animated_source_ids": _animated_ids, "animated_tiles_checked": _animated_tiles_checked, "round_trip_tiles_checked": _round_trip_tiles_checked, "scene_cell_count": _scene_cell_count, "scene_layers": _scene_layers, "errors": _errors}
	var file: FileAccess = FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Cannot save animation validation report: %s" % REPORT_PATH)
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print("Jam animation regression: %s (%d animated tiles, %d scene cells, %d errors)" % [report["status"], _animated_tiles_checked, _scene_cell_count, _errors.size()])
	quit(0 if _errors.is_empty() else 1)
