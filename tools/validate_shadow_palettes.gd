extends "res://tools/build_material_details.gd"
## Historical backups stay read-only; temporary normalized snapshots are removed.

const SHADOW_MANIFEST: String = "res://data/shadow_material_manifest.json"
const MIGRATION_MANIFEST: String = "res://data/shadow_palette_migration.json"
const SHADOW_REPORT: String = "res://docs/shadow_material_validation.json"
const BACKUP_ROOT: String = "res://.godot/shadow_material_migration_backup/"
const ORGANIZATION_MANIFEST: String = "res://docs/resource_organization_manifest.json"
const SNAPSHOT_ROOT: String = "res://.godot/shadow_resource_validation/"

var _shadow_checks: int = 0
var _shadow_textures: int = 0
var _shadow_regions: int = 0
var _shadow_cells: int = 0
var _shadow_atlases: int = 0
var _shadow_animated_tiles: int = 0
var _shadow_scene_sources: int = 0
var _image_cache: Dictionary = {}
var _current_paths: Dictionary = {}
var _historical_paths: Dictionary = {}
var _snapshot_count: int = 0


func _shadow_check(condition: bool, message: String) -> void:
	_shadow_checks += 1
	if not condition:
		_errors.append(message)


func _run() -> void:
	if not _load_organization_paths():
		_finish_shadow()
		return
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(SHADOW_MANIFEST))
	var migration: Variant = JSON.parse_string(FileAccess.get_file_as_string(MIGRATION_MANIFEST))
	_shadow_check(manifest is Dictionary and migration is Dictionary, "Both shadow migration manifests load")
	if not manifest is Dictionary or not migration is Dictionary:
		_finish_shadow()
		return
	var mapping: Dictionary = manifest.get("texture_mapping", {})
	_shadow_check(mapping.size() == 65, "All 65 old atlas textures have replacements")
	_shadow_check(migration.get("palette_changes", []).size() == 54, "Migration lists 54 existing palettes")
	for change: Dictionary in migration.get("palette_changes", []):
		var path: String = str(change["path"])
		var backup: String = _historical_backup(path)
		_shadow_check(FileAccess.get_sha256(backup) == str(change["before_sha256"]), "Original palette backup hash matches: %s" % path)
		_validate_shadow_palette(backup, path, mapping)
	for assignment: Dictionary in migration.get("assignments", []):
		var backup: String = _historical_backup(str(assignment["old_path"]))
		_validate_shadow_palette(backup, str(assignment["new_path"]), mapping)
	_validate_shadow_images(manifest)
	var runtime_mapping: Dictionary = manifest.get("runtime_textures", {})
	for change: Dictionary in migration.get("runtime_changes", []):
		var path: String = str(change["path"])
		var expected: String = _canonical_resources(FileAccess.get_file_as_string(_historical_backup(path)))
		for old_path: String in runtime_mapping:
			expected = expected.replace(old_path, str(runtime_mapping[old_path]))
		_shadow_check(_without_uids(expected) == _without_uids(FileAccess.get_file_as_string(path)), "Runtime mechanism changes only its material textures: %s" % path)
	_validate_shadow_scene(migration)
	_finish_shadow()


func _load_organization_paths() -> bool:
	if not FileAccess.file_exists(ORGANIZATION_MANIFEST):
		return true
	var organization: Variant = JSON.parse_string(FileAccess.get_file_as_string(ORGANIZATION_MANIFEST))
	if not organization is Dictionary or not organization.get("moved_files") is Array:
		_errors.append("Resource organization manifest does not contain its move records")
		return false
	for record: Dictionary in organization["moved_files"]:
		var old_path: String = "res://" + str(record["old_path"])
		var new_path: String = "res://" + str(record["new_path"])
		_current_paths[old_path] = new_path
		_historical_paths[new_path] = old_path
	return true


func _historical_backup(current_path: String) -> String:
	return BACKUP_ROOT + str(_historical_paths.get(current_path, current_path)).trim_prefix("res://")


func _canonical_resources(content: String) -> String:
	# Move only complete resource literals. Historical snapshot bytes stay intact.
	var path_pattern: RegEx = RegEx.new()
	path_pattern.compile('res://[^"\\r\\n]+')
	var matches: Array[RegExMatch] = path_pattern.search_all(content)
	matches.reverse()
	var result: String = content
	for match_result: RegExMatch in matches:
		var old_path: String = match_result.get_string()
		if _current_paths.has(old_path):
			result = result.substr(0, match_result.get_start()) + str(_current_paths[old_path]) + result.substr(match_result.get_end())
	# This is the same display-name change applied during resource organization.
	return result.replace("石鳞蛇", "Snake") if not _current_paths.is_empty() else result


func _load_historical_palette(backup_path: String) -> TileSet:
	if not FileAccess.file_exists(backup_path):
		_errors.append("Historical palette backup is missing: " + backup_path)
		return null
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SNAPSHOT_ROOT))
	if directory_error != OK:
		_errors.append("Cannot create temporary snapshot directory")
		return null
	_snapshot_count += 1
	var temporary_path: String = SNAPSHOT_ROOT + "%d_%d.tres" % [OS.get_process_id(), _snapshot_count]
	var temporary: FileAccess = FileAccess.open(temporary_path, FileAccess.WRITE)
	if temporary == null:
		_errors.append("Cannot create temporary palette snapshot")
		return null
	# Remove snapshot/external UIDs so the loader uses the normalized paths,
	# without aliasing an existing live resource with the snapshot's old UID.
	temporary.store_string(_without_uids(_canonical_resources(FileAccess.get_file_as_string(backup_path))))
	temporary.close()
	var palette: TileSet = ResourceLoader.load(temporary_path, "TileSet", ResourceLoader.CACHE_MODE_IGNORE) as TileSet
	if DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary_path)) != OK:
		_errors.append("Cannot remove temporary palette snapshot: " + temporary_path)
	return palette


func _renamed(label: String) -> String:
	if label.begins_with("旧素材 / "):
		return "阴影素材 / " + label.trim_prefix("旧素材 / ")
	if label.begins_with("新素材 / "):
		return "低饱和素材 / " + label.trim_prefix("新素材 / ")
	return label


func _without_uids(content: String) -> String:
	var uid_pattern: RegEx = RegEx.new()
	uid_pattern.compile(' uid="[^"]+"')
	return uid_pattern.sub(content.replace("\r\n", "\n"), "", true)


func _expected_serialized(content: String, mapping: Dictionary) -> String:
	var renamed_pattern: RegEx = RegEx.new()
	renamed_pattern.compile('(?m)^(resource_name|terrain_set_[0-9]+/terrain_[0-9]+/name) = "(旧素材|新素材) /')
	var result: String = _canonical_resources(content)
	# Only display-label properties may change; preserve custom data verbatim.
	var matches: Array[RegExMatch] = renamed_pattern.search_all(result)
	matches.reverse()
	for match_result: RegExMatch in matches:
		var replacement: String = '%s = "%s /' % [match_result.get_string(1), "阴影素材" if match_result.get_string(2) == "旧素材" else "低饱和素材"]
		result = result.substr(0, match_result.get_start()) + replacement + result.substr(match_result.get_end())
	for old_path: String in mapping:
		result = result.replace('path="%s"' % old_path, 'path="%s"' % str(mapping[old_path]))
	return _without_uids(result)


func _validate_shadow_palette(backup_path: String, path: String, mapping: Dictionary) -> void:
	var errors_before: int = _errors.size()
	var before: TileSet = _load_historical_palette(backup_path)
	var after: TileSet = ResourceLoader.load(path, "TileSet", ResourceLoader.CACHE_MODE_IGNORE) as TileSet
	_shadow_check(before != null and after != null, "Original and migrated palette load: %s" % path)
	if before == null or after == null:
		return
	_shadow_check(_expected_serialized(FileAccess.get_file_as_string(backup_path), mapping) == _without_uids(FileAccess.get_file_as_string(path)), "Serialized fields differ only in material names, texture paths and resource UIDs: %s" % path)
	var expected: TileSet = _copy_external(before)
	expected.resource_name = _renamed(expected.resource_name)
	_shadow_check(after.resource_name == expected.resource_name, "Palette label matches: %s" % path)
	_shadow_check(after.get_source_count() == before.get_source_count(), "Source count preserved: %s" % path)
	_shadow_check(after.get_patterns_count() == before.get_patterns_count(), "Pattern count preserved: %s" % path)
	_validate_schema(after, expected, path)
	_shadow_check(after.get_terrain_sets_count() == before.get_terrain_sets_count(), "Terrain set count preserved: %s" % path)
	for terrain_set: int in range(before.get_terrain_sets_count()):
		_shadow_check(after.get_terrain_set_mode(terrain_set) == before.get_terrain_set_mode(terrain_set) and after.get_terrains_count(terrain_set) == before.get_terrains_count(terrain_set), "Terrain schema preserved: %s / %d" % [path, terrain_set])
		for terrain: int in range(before.get_terrains_count(terrain_set)):
			_shadow_check(after.get_terrain_name(terrain_set, terrain) == _renamed(before.get_terrain_name(terrain_set, terrain)) and after.get_terrain_color(terrain_set, terrain) == before.get_terrain_color(terrain_set, terrain), "Terrain label and color preserved: %s / %d / %d" % [path, terrain_set, terrain])
	for index: int in range(before.get_patterns_count()):
		_shadow_check(index < after.get_patterns_count() and after.get_pattern(index).resource_name == _renamed(before.get_pattern(index).resource_name), "Pattern label matches: %s / %d" % [path, index])
	var scenes_safe: bool = true
	for index: int in range(expected.get_source_count()):
		var id: int = expected.get_source_id(index)
		_shadow_check(id >= 0 and id <= 32767 and after.has_source(id), "Stored source ID preserved: %s / %d" % [path, id])
		if not after.has_source(id):
			continue
		var old_source: TileSetSource = before.get_source(id)
		var source: TileSetSource = expected.get_source(id)
		var actual: TileSetSource = after.get_source(id)
		_shadow_check(actual.get_class() == old_source.get_class() and actual.resource_name == _renamed(old_source.resource_name), "Source type and label preserved: %s / %d" % [path, id])
		if source is TileSetAtlasSource:
			_shadow_atlases += 1
			var atlas: TileSetAtlasSource = source as TileSetAtlasSource
			var original_atlas: TileSetAtlasSource = old_source as TileSetAtlasSource
			var old_texture_path: String = original_atlas.texture.resource_path
			var new_texture_path: String = str(mapping.get(old_texture_path, old_texture_path))
			atlas.texture = load(new_texture_path) as Texture2D
			_shadow_check(atlas.texture != null and atlas.texture.get_size() == original_atlas.texture.get_size(), "Replacement atlas dimensions preserved: %s / %d" % [path, id])
			for tile_index: int in range(atlas.get_tiles_count()):
				if atlas.get_tile_animation_frames_count(atlas.get_tile_id(tile_index)) > 1:
					_shadow_animated_tiles += 1
		elif source is TileSetScenesCollectionSource:
			_shadow_scene_sources += 1
			var scenes: TileSetScenesCollectionSource = source as TileSetScenesCollectionSource
			var actual_scenes: TileSetScenesCollectionSource = actual as TileSetScenesCollectionSource
			for scene_index: int in range(scenes.get_scene_tiles_count()):
				var scene_id: int = scenes.get_scene_tile_id(scene_index)
				var safe: bool = actual_scenes != null and actual_scenes.has_scene_tile_id(scene_id) and actual_scenes.get_scene_tile_scene(scene_id) != null and scenes.get_scene_tile_scene(scene_id) != null
				_shadow_check(safe, "Scene collection tile remains loadable: %s / %d / %d" % [path, id, scene_id])
				scenes_safe = scenes_safe and safe
	if scenes_safe:
		_compare_sources(after, expected, 0, 0, path)
	if after.get_patterns_count() == expected.get_patterns_count():
		_compare_patterns(after, expected, 0, 0, path)
	_reports.append({"path": path, "sources": after.get_source_count(), "tile_entries": _tile_count(after), "patterns": after.get_patterns_count(), "terrain_sets": after.get_terrain_sets_count(), "preserved": _errors.size() == errors_before})


func _image(path: String) -> Image:
	if not _image_cache.has(path):
		var loaded: Image = Image.new()
		if loaded.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
			loaded = null
		if loaded != null:
			loaded.convert(Image.FORMAT_RGBA8)
		_image_cache[path] = loaded
	return _image_cache[path] as Image


func _validate_shadow_images(manifest: Dictionary) -> void:
	for record: Dictionary in manifest.get("images", []):
		_shadow_check(FileAccess.get_sha256(str(record["source_copy"])) == str(record["sha256"]), "Supplied image copy is byte identical: %s" % record["source_file"])
	for record: Dictionary in manifest.get("textures", []):
		var path: String = str(record["new_texture"])
		var image: Image = _image(path)
		var original: Image = _image(str(record["old_texture"]))
		var texture: Texture2D = load(path) as Texture2D
		_shadow_check(image != null and original != null and texture != null, "Shadow texture loads: %s" % path)
		if image == null or original == null or texture == null:
			continue
		_shadow_textures += 1
		var dimensions: Array = record["size_px"]
		_shadow_check(image.get_size() == Vector2i(int(dimensions[0]), int(dimensions[1])) and image.get_size() == original.get_size() and texture.get_size() == Vector2(image.get_size()), "PNG and imported atlas dimensions match the original: %s" % path)
		_shadow_check(FileAccess.get_sha256(path) == str(record["sha256"]), "Generated shadow atlas hash matches: %s" % path)
		for region: Dictionary in record.get("regions", []):
			var source: Image = _image("res://assets/tiles/shadow_materials/source/" + str(region["source_file"]))
			var position: Array = region["position_px"]
			var size: Array = region["size_px"]
			var rect: Rect2i = Rect2i(int(position[0]), int(position[1]), int(size[0]), int(size[1]))
			_shadow_check(source != null and source.get_size() == rect.size and image.get_region(rect).get_data() == source.get_data(), "Atlas pixels equal supplied image: %s / %s" % [path, region["source_file"]])
			_shadow_regions += 1
	for old_path: String in manifest.get("runtime_textures", {}):
		var path: String = str(manifest["runtime_textures"][old_path])
		var texture: Texture2D = load(path) as Texture2D
		var original: Image = _image(old_path)
		_shadow_check(texture != null and original != null and texture.get_size() == Vector2(original.get_size()), "Runtime replacement texture retains its dimensions: %s" % path)


func _validate_shadow_scene(migration: Dictionary) -> void:
	var packed: PackedScene = load(ACTIVE_SCENE) as PackedScene
	_shadow_check(packed != null, "Current whitebox scene loads")
	if packed == null:
		return
	var scene: Node = packed.instantiate()
	var required: Dictionary = {}
	for assignment: Dictionary in migration.get("assignments", []):
		required[str(assignment["new_path"])] = false
	var independent_bubbles: bool = scene.has_node("35_Bubbles_泡泡")
	if independent_bubbles:
		required.erase("res://assets/tiles/tilesets/library_all/shadow_low_saturation/30_OneWay_单向平台.tres")
		required["res://assets/tiles/tilesets/library_all/platforms_without_bubbles/30_OneWay_单向平台.tres"] = false
		required["res://assets/tiles/tilesets/library_all/bubbles/35_Bubbles_泡泡.tres"] = false
	var layers: int = 0
	for child: Node in scene.get_children():
		if not child is TileMapLayer:
			continue
		var layer: TileMapLayer = child as TileMapLayer
		layers += 1
		_shadow_check(layer.tile_set != null and required.has(layer.tile_set.resource_path), "Active layer uses a migrated library: %s" % layer.name)
		if layer.tile_set == null:
			continue
		required[layer.tile_set.resource_path] = true
		for cell: Vector2i in layer.get_used_cells():
			_shadow_cells += 1
			var valid: bool = layer.get_cell_tile_data(cell) != null
			if not valid:
				var id: int = layer.get_cell_source_id(cell)
				if layer.tile_set.has_source(id):
					var collection: TileSetScenesCollectionSource = layer.tile_set.get_source(id) as TileSetScenesCollectionSource
					var scene_id: int = layer.get_cell_alternative_tile(cell)
					valid = collection != null and collection.has_scene_tile_id(scene_id) and collection.get_scene_tile_scene(scene_id) != null
			_shadow_check(valid, "Current placed tile resolves: %s / %s" % [layer.name, cell])
	_shadow_check(layers == (10 if independent_bubbles else 9) and required.size() == layers and not false in required.values(), "All active palette assignments include the separated ordinary platforms and bubbles")
	scene.free()


func _finish_shadow() -> void:
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "checks": _shadow_checks, "palette_count": _reports.size(), "palettes": _reports, "atlas_sources_compared": _shadow_atlases, "animated_tiles_compared": _shadow_animated_tiles, "scene_sources_compared": _shadow_scene_sources, "shadow_textures_checked": _shadow_textures, "supplied_image_regions_checked": _shadow_regions, "current_cells_validated": _shadow_cells, "scene_written": false, "historical_layout_comparison": false, "errors": _errors}
	var file: FileAccess = FileAccess.open(SHADOW_REPORT, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write shadow migration validation report")
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	for message: String in _errors:
		push_error(message)
	print("Shadow material validation: %s (%d palettes, %d checks, %d errors)" % [report["status"], _reports.size(), _shadow_checks, _errors.size()])
	quit(0 if _errors.is_empty() else 1)
