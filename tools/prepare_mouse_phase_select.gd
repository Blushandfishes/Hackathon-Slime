extends "res://tools/build_material_details.gd"
## Both mouse brushes expose every original flip frame as a starting phase.

const OUTPUT := "res://assets/tiles/tilesets/library_all/mouse_phase_select/40_animals_动物.tres"
const REPORT := "res://docs/mouse_phase_select_plan.json"
const MOUSE_IDS: Array[int] = [6200, 6201]
const LABELS: Array[String] = ["正面0度", "头顶90度", "倒置180度", "腹底270度"]


func _run() -> void:
	var scene_hash := FileAccess.get_sha256(ACTIVE_SCENE)
	var scene := (load(ACTIVE_SCENE) as PackedScene).instantiate()
	var original: TileSet = (scene.get_node("40_animals_动物") as TileMapLayer).tile_set
	var source_path := original.resource_path
	var source_hash := FileAccess.get_sha256(source_path)
	if source_path == OUTPUT:
		_errors.append("The phase-selection palette is already assigned; refusing to overwrite it.")
	for id: int in MOUSE_IDS:
		if not original.has_source(id) or not original.get_source(id) is TileSetAtlasSource:
			_errors.append("Missing mouse source %d" % id)
	if not _errors.is_empty():
		_finish_phase(scene, scene_hash, source_path, source_hash, null, {})
		return
	var palette := _copy_external(original)
	palette.resource_name = "动物 / 鼠鼠翻转起始帧1—4与Snake初态"
	var choices: Array[Dictionary] = []
	for id: int in MOUSE_IDS:
		var atlas := palette.get_source(id) as TileSetAtlasSource
		atlas.resource_name = "鼠鼠 / 上下翻转动画 / 选择起始帧1—4" if id == 6200 else "鼠鼠 / 上下翻转动画 / 已摆放来源·起始帧1—4"
		# Existing source6201 was a single-frame compatibility brush. Make all
		# four image regions real tiles instead of leaving three grey regions.
		for i: int in range(atlas.get_tiles_count()):
			var coords := atlas.get_tile_id(i)
			atlas.set_tile_animation_frames_count(coords, 1)
			atlas.set_tile_animation_columns(coords, 1)
		for index: int in range(4):
			var coords := Vector2i(index, 0)
			if not atlas.has_tile(coords):
				atlas.create_tile(coords)
			atlas.set_tile_animation_frames_count(coords, 1)
			atlas.set_tile_animation_columns(coords, 1)
			var data := atlas.get_tile_data(coords, 0)
			data.set_custom_data("asset_key", "mouse/round_flip/frame_%d" % index)
			data.set_custom_data("display_name", _label(id, index))
			data.set_custom_data("category", "40_animals_动物")
			data.set_custom_data("behavior", "mouse_initial_pose")
			data.set_custom_data("pack", "mouse")
			choices.append({"source_id": id, "atlas": [index, 0], "initial_frame": index})
	var frame_patterns: Dictionary = {}
	for i: int in range(palette.get_patterns_count()):
		var pattern := palette.get_pattern(i)
		if pattern.get_used_cells().size() != 1:
			continue
		var cell: Vector2i = pattern.get_used_cells()[0]
		var id := pattern.get_cell_source_id(cell)
		if id not in MOUSE_IDS:
			continue
		var index := pattern.get_cell_atlas_coords(cell).x
		pattern.resource_name = _label(id, index)
		frame_patterns["%d/%d" % [id, index]] = i
	for id: int in MOUSE_IDS:
		for index: int in range(4):
			var key := "%d/%d" % [id, index]
			if frame_patterns.has(key):
				continue
			var pattern := TileMapPattern.new()
			pattern.resource_name = _label(id, index)
			pattern.set_cell(Vector2i.ZERO, id, Vector2i(index, 0), 0)
			frame_patterns[key] = palette.add_pattern(pattern)
	var old_other := _without_mouse(original)
	var new_other := _without_mouse(palette)
	_compare_sources(new_other, old_other, 0, 0, "Unrelated animals and Snake")
	_compare_patterns(new_other, old_other, 0, 0, "Unrelated animal patterns")
	for i: int in range(old_other.get_patterns_count()):
		if old_other.get_pattern(i).resource_name != new_other.get_pattern(i).resource_name:
			_errors.append("Non-mouse pattern name changed")
	var saved: TileSet = null
	if _errors.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT.get_base_dir()))
		saved = _save_reload(palette, OUTPUT)
		if saved != null:
			_compare_sources(saved, palette, 0, 0, "Phase source save/reload")
			_compare_patterns(saved, palette, 0, 0, "Phase pattern save/reload")
			_validate_frame_pixels(saved, original)
	var details := {"initial_frame_choices": choices, "frame_pattern_indexes": frame_patterns, "initial_frames_per_source": 4, "sources_with_all_four_initial_frames": MOUSE_IDS, "non_mouse_sources_preserved": old_other.get_source_count(), "non_mouse_patterns_preserved": old_other.get_patterns_count(), "non_mouse_verified_unchanged": _errors.is_empty(), "result_source_count": palette.get_source_count(), "result_pattern_count": palette.get_patterns_count()}
	_finish_phase(scene, scene_hash, source_path, source_hash, saved, details)


func _label(id: int, index: int) -> String:
	var prefix := "鼠鼠 / 上下翻转动画 / " if id == 6200 else "鼠鼠 / 上下翻转动画 / 已摆放来源 / "
	return prefix + "起始第%d帧 / %s" % [index + 1, LABELS[index]]


func _without_mouse(original: TileSet) -> TileSet:
	var copy := _copy_external(original)
	for id: int in MOUSE_IDS:
		if copy.has_source(id):
			copy.remove_source(id)
	for i: int in range(copy.get_patterns_count() - 1, -1, -1):
		var pattern := copy.get_pattern(i)
		var retained := TileMapPattern.new()
		retained.resource_name = pattern.resource_name
		for cell: Vector2i in pattern.get_used_cells():
			var id := pattern.get_cell_source_id(cell)
			if id not in MOUSE_IDS:
				retained.set_cell(cell, id, pattern.get_cell_atlas_coords(cell), pattern.get_cell_alternative_tile(cell))
		if retained.get_used_cells().size() != pattern.get_used_cells().size():
			copy.remove_pattern(i)
			if not retained.get_used_cells().is_empty():
				copy.add_pattern(retained, i)
	return copy


func _validate_frame_pixels(saved: TileSet, original: TileSet) -> void:
	var reference := original.get_source(6200) as TileSetAtlasSource
	for id: int in MOUSE_IDS:
		var atlas := saved.get_source(id) as TileSetAtlasSource
		if atlas.get_tiles_count() != 4 or atlas.texture_region_size != Vector2i(16, 16):
			_errors.append("Source %d must expose four independent 16px regions" % id)
		for index: int in range(4):
			var coords := Vector2i(index, 0)
			if not atlas.has_tile(coords) or atlas.get_tile_animation_frames_count(coords) != 1:
				_errors.append("Source %d frame %d cannot be selected independently" % [id, index])
				continue
			var region := atlas.get_tile_texture_region(coords)
			if region != Rect2i(index * 16, 0, 16, 16):
				_errors.append("Wrong region for source %d frame %d" % [id, index])
			if atlas.texture.get_image().get_region(region).get_data() != reference.texture.get_image().get_region(Rect2i(index * 16, 0, 16, 16)).get_data():
				_errors.append("Original flip-frame pixels changed")
			if str(atlas.get_tile_data(coords, 0).get_custom_data("asset_key")) != "mouse/round_flip/frame_%d" % index:
				_errors.append("Mouse phase metadata does not match the selected region")


func _finish_phase(scene: Node, scene_hash: String, source_path: String, source_hash: String, saved: TileSet, details: Dictionary) -> void:
	if FileAccess.get_sha256(ACTIVE_SCENE) != scene_hash:
		_errors.append("Main scene changed during palette preparation")
	if FileAccess.get_sha256(source_path) != source_hash:
		_errors.append("Original palette changed")
	var report := {"status": "passed" if _errors.is_empty() else "failed", "scene_sha256": scene_hash, "source_palette": source_path, "source_palette_sha256": source_hash, "resource_path": OUTPUT, "layer_name": "40_animals_动物", "main_scene_modified": false, "original_palette_modified": false, "saved_palette_loads": saved != null, "errors": _errors}
	report.merge(details)
	var file := FileAccess.open(REPORT, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	for error: String in _errors:
		push_error(error)
	scene.free()
	print("Mouse phase-selection palette: %s" % report["status"])
	quit(0 if _errors.is_empty() else 1)
