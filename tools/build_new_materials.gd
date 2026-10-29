extends "res://tools/build_material_details.gd"
## Build additive palettes; a separate guarded patch assigns them to MainLevels.

const NEW_MANIFEST := "res://data/new_materials_manifest.json"
const NEW_LIBRARY := "res://assets/tiles/tilesets/library_all/new_materials"
const NEW_STANDALONE := "res://assets/tiles/tilesets/new_materials"
const NEW_REPORT := "res://docs/new_materials_build.json"


func _run() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NEW_MANIFEST))
	var scene: Node = (load(ACTIVE_SCENE) as PackedScene).instantiate()
	var outputs: Dictionary = {}
	var standalone: Array[Dictionary] = []
	var prior: Dictionary = {}
	if FileAccess.file_exists(NEW_REPORT):
		var parsed_prior: Variant = JSON.parse_string(FileAccess.get_file_as_string(NEW_REPORT))
		if parsed_prior is Dictionary:
			prior = parsed_prior
	_pack_id = "new_materials"
	_pack_label = "新增素材"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(NEW_LIBRARY))
	for category: Dictionary in manifest["categories"]:
		var layer: TileMapLayer = _find_layer(scene, str(category["scene_prefix"]))
		if layer == null or layer.tile_set == null:
			_errors.append("Missing target layer: " + str(category["key"]))
			continue
		var base: TileSet = layer.tile_set
		if base.resource_path.begins_with(NEW_LIBRARY + "/"):
			var recorded: Dictionary = prior.get("outputs", {}).get(str(layer.name), {})
			if recorded.is_empty():
				_errors.append("Original palette provenance is missing for rebuild: " + str(layer.name))
				continue
			base = load(str(recorded["original_path"])) as TileSet
			if base == null:
				_errors.append("Original palette is missing for rebuild: " + str(layer.name))
				continue
		_track_original(base)
		var merged: TileSet = _copy_external(base)
		merged.resource_name = "素材共用 / " + str(category["key"])
		var addition: TileSet = _make_adve(category, base)
		_validate_schema(base, addition, str(category["key"]))
		var terrain_offset: int = merged.get_terrain_sets_count()
		var pattern_offset: int = merged.get_patterns_count()
		_merge_adve(merged, addition, str(category["key"]))
		_add_alias_patterns(merged, category.get("alias_patterns", []))
		_validate_adve_library(merged, str(category["key"]))
		var path: String = NEW_LIBRARY + "/" + str(category["key"]) + ".tres"
		var saved: TileSet = _save_reload(merged, path)
		if saved == null:
			continue
		_compare_sources(saved, base, 0, 0, str(category["key"]) + " existing sources")
		_compare_sources(saved, addition, 0, terrain_offset, str(category["key"]) + " added sources")
		_compare_patterns(saved, base, 0, 0, str(category["key"]) + " existing patterns")
		_compare_patterns(saved, addition, pattern_offset, 0, str(category["key"]) + " added patterns")
		outputs[str(layer.name)] = {"path": path, "original_path": base.resource_path,
			"existing_sources": base.get_source_count(), "added_sources": addition.get_source_count(),
			"added_tiles": _tile_count(addition), "added_patterns": saved.get_patterns_count() - base.get_patterns_count()}
		for pack: Dictionary in manifest["packs"]:
			var group_list: Array = []
			for group: Dictionary in category["groups"]:
				if str(group["pack_id"]) == str(pack["id"]):
					group_list.append(group)
			var aliases: Array = []
			for pattern: Dictionary in category.get("alias_patterns", []):
				if str(pattern.get("pack_id", "")) == str(pack["id"]):
					aliases.append(pattern)
			if group_list.is_empty() and aliases.is_empty():
				continue
			var pack_spec: Dictionary = category.duplicate()
			pack_spec["groups"] = group_list
			var authored: TileSet = _make_adve(pack_spec, base)
			var palette: TileSet = _copy_external(merged)
			palette.resource_name = str(pack["label"]) + " / " + str(category["key"])
			var needed: Dictionary = {}
			for index: int in range(authored.get_source_count()):
				needed[authored.get_source_id(index)] = true
			for pattern: Dictionary in aliases:
				for cell: Dictionary in pattern["cells"]:
					needed[int(cell["source_id"])] = true
			# Keep matching terrain schemas when existing tiles are reused as dependencies.
			for index: int in range(palette.get_source_count() - 1, -1, -1):
				if not needed.has(palette.get_source_id(index)):
					palette.remove_source(palette.get_source_id(index))
			for index: int in range(palette.get_patterns_count() - 1, -1, -1):
				palette.remove_pattern(index)
			for index: int in range(authored.get_patterns_count()):
				palette.add_pattern(authored.get_pattern(index).duplicate(true) as TileMapPattern)
			_add_alias_patterns(palette, aliases)
			_validate_adve_library(palette, str(pack["id"]) + "/" + str(category["key"]))
			var folder: String = NEW_STANDALONE + "/" + str(pack["id"])
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
			var pack_path: String = folder + "/" + str(category["key"]) + ".tres"
			if _save_reload(palette, pack_path) != null:
				standalone.append({"pack": pack["id"], "category": category["key"], "path": pack_path})
	for path: String in _original_hashes:
		if FileAccess.get_sha256(path) != str(_original_hashes[path]):
			_errors.append("Existing palette file was modified: " + path)
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "scene": ACTIVE_SCENE,
		"scene_sha256": FileAccess.get_sha256(ACTIVE_SCENE), "outputs": outputs, "standalone": standalone,
		"original_resource_hashes": _original_hashes, "stats": manifest["stats"], "errors": _errors}
	var file: FileAccess = FileAccess.open(NEW_REPORT, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	scene.free()
	for message: String in _errors:
		push_error(message)
	print("New materials: %s (%d categories, %d standalone palettes, %d errors)" % [report["status"], outputs.size(), standalone.size(), _errors.size()])
	quit(0 if _errors.is_empty() else 1)


func _find_layer(scene: Node, prefix: String) -> TileMapLayer:
	for child: Node in scene.get_children():
		if child is TileMapLayer and str(child.name).begins_with(prefix):
			return child as TileMapLayer
	return null


func _add_alias_patterns(palette: TileSet, patterns: Array) -> void:
	for spec: Dictionary in patterns:
		var pattern: TileMapPattern = TileMapPattern.new()
		pattern.resource_name = str(spec["name"])
		for cell: Dictionary in spec["cells"]:
			pattern.set_cell(_adve_vec(cell["position"]), int(cell["source_id"]), _adve_vec(cell["coords"]), int(cell.get("alternative", 0)))
		palette.add_pattern(pattern)
