extends "res://tools/build_material_details.gd"
## Validate added art, reused references, collisions, and unchanged existing sources.


func _run() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/new_materials_manifest.json"))
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/new_materials_build.json"))
	var scene_hash: String = FileAccess.get_sha256(ACTIVE_SCENE)
	var scene: Node = (load(ACTIVE_SCENE) as PackedScene).instantiate()
	var counts: Dictionary = {"original_files": 0, "working_sheets": 0, "sources": 0, "new_tiles": 0, "standalone_palettes": 0}
	for pack: Dictionary in manifest["packs"]:
		for relative: String in pack["original_file_sha256"]:
			var path: String = str(pack["source_root"]) + "/" + relative
			_check_new(FileAccess.get_sha256(path) == str(pack["original_file_sha256"][relative]), "Original source hash: " + path)
			counts["original_files"] += 1
		for sheet: Dictionary in pack["sheets"]:
			_check_new(FileAccess.get_sha256(str(sheet["texture"])) == str(sheet["sha256"]), "Working texture hash: " + str(sheet["texture"]))
			counts["working_sheets"] += 1
	for category: Dictionary in manifest["categories"]:
		var layer: TileMapLayer = null
		for child: Node in scene.get_children():
			if child is TileMapLayer and str(child.name).begins_with(str(category["scene_prefix"])):
				layer = child as TileMapLayer
		_check_new(layer != null and layer.tile_set != null, "Active layer exists: " + str(category["key"]))
		if layer == null or layer.tile_set == null:
			continue
		var palette: TileSet = layer.tile_set
		_check_new(palette.resource_path == str(plan["outputs"][str(layer.name)]["path"]), "Prepared palette assigned: " + str(layer.name))
		var base_path: String = str(plan["outputs"][str(layer.name)]["original_path"])
		var base: TileSet = load(base_path) as TileSet
		_compare_sources(palette, base, 0, 0, str(layer.name) + " original sources")
		_compare_patterns(palette, base, 0, 0, str(layer.name) + " original patterns")
		_validate_adve_library(palette, str(layer.name))
		for group: Dictionary in category["groups"]:
			var id: int = int(group["id"])
			_check_new(id < 32768 and palette.has_source(id), "New source exists: " + str(group["name"]))
			if not palette.has_source(id):
				continue
			var atlas: TileSetAtlasSource = palette.get_source(id) as TileSetAtlasSource
			_check_new(atlas != null and atlas.texture.resource_path == str(group["texture"]), "New source texture: " + str(group["name"]))
			_check_new(atlas.texture_region_size == Vector2i(16, 16) and atlas.get_tiles_count() == group["cells"].size(), "New source slicing: " + str(group["name"]))
			counts["sources"] += 1
			for cell: Dictionary in group["cells"]:
				var coords: Vector2i = _adve_vec(cell["coords"])
				_check_new(atlas.has_tile(coords), "Prepared coordinate exists: " + str(coords))
				if not atlas.has_tile(coords):
					continue
				var data: TileData = atlas.get_tile_data(coords, 0)
				_check_new(str(data.get_custom_data("pack")) == str(group["pack_id"]), "Pack metadata retained")
				var behavior: String = str(category["behavior"])
				var physics: int = 0 if behavior == "solid" else (1 if behavior == "oneway" else (2 if behavior == "hazard" else -1))
				for index: int in range(palette.get_physics_layers_count()):
					_check_new(data.get_collision_polygons_count(index) == (1 if index == physics else 0), "Only intended collision layer is populated")
				if physics >= 0:
					_check_new(data.get_collision_polygon_points(physics, 0).size() >= 3, "Collision polygon is valid")
				if behavior == "oneway":
					_check_new(data.is_collision_polygon_one_way(1, 0), "Platform collision remains one-way")
				counts["new_tiles"] += 1
	for item: Dictionary in plan["standalone"]:
		var palette: TileSet = load(str(item["path"])) as TileSet
		_check_new(palette != null, "Standalone pack loads: " + str(item["path"]))
		if palette != null:
			_validate_adve_library(palette, str(item["path"]))
		counts["standalone_palettes"] += 1
	for path: String in plan["original_resource_hashes"]:
		_check_new(FileAccess.get_sha256(path) == str(plan["original_resource_hashes"][path]), "Existing palette file unchanged: " + path)
	scene.free()
	_check_new(FileAccess.get_sha256(ACTIVE_SCENE) == scene_hash, "Validation does not save the level")
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "counts": counts, "scene_written": false, "errors": _errors}
	var file: FileAccess = FileAccess.open("res://docs/new_materials_validation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	for message: String in _errors:
		push_error(message)
	print(JSON.stringify(report))
	quit(0 if _errors.is_empty() else 1)


func _check_new(condition: bool, message: String) -> void:
	if not condition:
		_errors.append(message)
