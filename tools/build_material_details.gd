extends "res://tools/build_adve_tilesets.gd"
## Append identified vines and ADVE foreground details; keep all painted IDs intact.

const DETAILS_ROOT: String = "res://assets/tiles/tilesets/library_all/material_details"
const DETAILS_REPORT: String = "res://docs/material_details_build.json"
const DETAIL_PACKS: Array[Dictionary] = [
	{"id": "cavesofgallet", "label": "Caves of Gallet", "manifest": "res://data/caves_vines_manifest.json", "base": "res://assets/tiles/tilesets/cavesofgallet", "output": "res://assets/tiles/tilesets/cavesofgallet/with_vines"},
	{"id": "adve", "label": "ADVE", "manifest": "res://data/adve_foreground_manifest.json", "base": "res://assets/tiles/tilesets/adve", "output": "res://assets/tiles/tilesets/adve/with_foreground"},
]
var _details_root: String = DETAILS_ROOT
var _details_report: String = DETAILS_REPORT
var _detail_packs: Array[Dictionary] = DETAIL_PACKS


func _run() -> void:
	var manifests: Array[Dictionary] = []
	for pack: Dictionary in _detail_packs:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(str(pack["manifest"])))
		if not parsed is Dictionary or parsed.get("categories", []).size() != 8:
			_errors.append("Invalid detail manifest: %s" % pack["manifest"])
		else:
			manifests.append(parsed)
	if not _errors.is_empty():
		_finish_details()
		return
	var packed: PackedScene = load(ACTIVE_SCENE) as PackedScene
	if packed == null:
		_errors.append("Cannot load active scene")
		_finish_details()
		return
	var scene: Node = packed.instantiate()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_details_root))
	for category_index: int in range(8):
		var category: Dictionary = manifests[0]["categories"][category_index]
		var key: String = str(category["key"])
		var layer: TileMapLayer = scene.get_node_or_null(NodePath(str(category["scene_node"]))) as TileMapLayer
		if layer == null and str(category["scene_node"]) == "40_Climb_梯子藤蔓":
			layer = scene.get_node_or_null("40_Climb_梯子") as TileMapLayer
		if layer == null or layer.tile_set == null:
			_errors.append("Missing active layer: %s" % key)
			continue
		var base: TileSet = layer.tile_set
		_track_original(base)
		var merged: TileSet = _copy_external(base)
		merged.resource_name = "素材共用 / %s" % key
		var additions: Array[TileSet] = []
		var terrain_offsets: Array[int] = []
		var pattern_offsets: Array[int] = []
		var sources_added: int = 0
		var tiles_added: int = 0
		var patterns_added: int = 0
		for pack_index: int in range(_detail_packs.size()):
			var pack: Dictionary = _detail_packs[pack_index]
			var spec: Dictionary = manifests[pack_index]["categories"][category_index]
			if str(spec["key"]) != key:
				_errors.append("Detail categories are out of order")
				continue
			_pack_id = str(pack["id"])
			_pack_label = str(pack["label"])
			var addition: TileSet = _make_adve(spec, base)
			_validate_details(addition, key)
			_validate_schema(base, addition, key)
			terrain_offsets.append(merged.get_terrain_sets_count())
			pattern_offsets.append(merged.get_patterns_count())
			_merge_adve(merged, addition, key)
			additions.append(addition)
			sources_added += addition.get_source_count()
			tiles_added += _tile_count(addition)
			patterns_added += addition.get_patterns_count()
			if not pack.has("base"):
				DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(str(pack["output"])))
				var added_saved: TileSet = _save_reload(addition, "%s/%s.tres" % [pack["output"], key])
				if added_saved != null:
					_compare_sources(added_saved, addition, 0, 0, key)
					_compare_patterns(added_saved, addition, 0, 0, key)
				continue
			# Also provide a full corrected standalone pack for use in other scenes.
			var standalone_base: TileSet = load("%s/%s.tres" % [pack["base"], key]) as TileSet
			if standalone_base == null:
				_errors.append("Missing standalone base: %s / %s" % [pack["id"], key])
				continue
			_track_original(standalone_base)
			var standalone: TileSet = _copy_external(standalone_base)
			var standalone_terrain: int = standalone.get_terrain_sets_count()
			var standalone_patterns: int = standalone.get_patterns_count()
			_merge_adve(standalone, addition, key)
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(str(pack["output"])))
			var saved_pack: TileSet = _save_reload(standalone, "%s/%s.tres" % [pack["output"], key])
			if saved_pack != null:
				_compare_sources(saved_pack, standalone_base, 0, 0, key)
				_compare_sources(saved_pack, addition, 0, standalone_terrain, key)
				_compare_patterns(saved_pack, standalone_base, 0, 0, key)
				_compare_patterns(saved_pack, addition, standalone_patterns, 0, key)
		var output_path: String = "%s/%s.tres" % [_details_root, key]
		var saved: TileSet = _save_reload(merged, output_path)
		if saved == null:
			continue
		_compare_sources(saved, base, 0, 0, key)
		_compare_patterns(saved, base, 0, 0, key)
		for index: int in range(additions.size()):
			_compare_sources(saved, additions[index], 0, terrain_offsets[index], key)
			_compare_patterns(saved, additions[index], pattern_offsets[index], 0, key)
		_validate_adve_library(saved, key)
		if saved.get_source_count() != base.get_source_count() + sources_added:
			_errors.append("Source counts differ: %s" % key)
		_reports.append({"category": key, "library_path": output_path, "existing_sources_preserved": base.get_source_count(), "added_sources": sources_added, "added_tiles": tiles_added, "added_patterns": patterns_added})
	for path: String in _original_hashes:
		if FileAccess.get_sha256(path) != str(_original_hashes[path]):
			_originals_unchanged = false
			_errors.append("Original palette file changed: %s" % path)
	if _reports.size() != 8:
		_errors.append("Expected eight output categories")
	scene.free()
	_finish_details()


func _track_original(tileset: TileSet) -> void:
	_original_hashes[tileset.resource_path] = FileAccess.get_sha256(tileset.resource_path)


func _copy_external(original: TileSet) -> TileSet:
	var copied: TileSet = original.duplicate(true) as TileSet
	for index: int in range(original.get_source_count()):
		var id: int = original.get_source_id(index)
		var old_atlas: TileSetAtlasSource = original.get_source(id) as TileSetAtlasSource
		var new_atlas: TileSetAtlasSource = copied.get_source(id) as TileSetAtlasSource
		if old_atlas != null and new_atlas != null:
			new_atlas.texture = old_atlas.texture
		var old_scenes: TileSetScenesCollectionSource = original.get_source(id) as TileSetScenesCollectionSource
		var new_scenes: TileSetScenesCollectionSource = copied.get_source(id) as TileSetScenesCollectionSource
		if old_scenes != null and new_scenes != null:
			for scene_index: int in range(old_scenes.get_scene_tiles_count()):
				var scene_id: int = old_scenes.get_scene_tile_id(scene_index)
				new_scenes.set_scene_tile_scene(scene_id, old_scenes.get_scene_tile_scene(scene_id))
	return copied


func _save_reload(tileset: TileSet, path: String) -> TileSet:
	if ResourceSaver.save(tileset, path) != OK:
		_errors.append("Cannot save palette: %s" % path)
		return null
	var saved: TileSet = ResourceLoader.load(path, "TileSet", ResourceLoader.CACHE_MODE_IGNORE) as TileSet
	if saved == null:
		_errors.append("Cannot reload palette: %s" % path)
	return saved


func _validate_details(tileset: TileSet, key: String) -> void:
	for index: int in range(tileset.get_source_count()):
		var atlas: TileSetAtlasSource = tileset.get_source(tileset.get_source_id(index)) as TileSetAtlasSource
		if atlas == null or atlas.texture == null:
			_errors.append("Missing detail texture: %s" % key)
			continue
		var image: Image = atlas.texture.get_image()
		for tile_index: int in range(atlas.get_tiles_count()):
			var coords: Vector2i = atlas.get_tile_id(tile_index)
			var data: TileData = atlas.get_tile_data(coords, 0)
			for physics: int in range(tileset.get_physics_layers_count()):
				if data.get_collision_polygons_count(physics) != 0:
					_errors.append("Foreground or vine has solid collision: %s / %s" % [atlas.resource_name, coords])
			if data.terrain_set != -1 or atlas.get_tile_size_in_atlas(coords) != Vector2i.ONE:
				_errors.append("Detail is not an independent 16px decoration: %s / %s" % [atlas.resource_name, coords])
			var has_visible: bool = false
			var has_transparent: bool = false
			for y: int in range(16):
				for x: int in range(16):
					var alpha: float = image.get_pixelv(coords * 16 + Vector2i(x, y)).a
					has_visible = has_visible or alpha > 0
					has_transparent = has_transparent or alpha == 0
			if not has_visible or not has_transparent:
				_errors.append("Detail is blank or has an opaque background: %s / %s" % [atlas.resource_name, coords])


func _finish_details() -> void:
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "categories": _reports, "category_count": _reports.size(), "original_palette_files_unchanged": _originals_unchanged, "errors": _errors}
	var file: FileAccess = FileAccess.open(_details_report, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t") + "\n")
		file.close()
	for message: String in _errors:
		push_error(message)
	print("Material details: %s (%d categories, %d errors)" % [report["status"], _reports.size(), _errors.size()])
	quit(0 if _errors.is_empty() else 1)
