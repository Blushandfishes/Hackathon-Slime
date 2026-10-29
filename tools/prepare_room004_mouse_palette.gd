extends "res://tools/build_material_details.gd"
## Expose four deterministic mouse initial frames without editing map cells.

const OUTPUT := "res://assets/tiles/tilesets/library_all/room004_mouse/40_animals_动物.tres"
const REPORT := "res://docs/room004_mouse_palette_plan.json"
const MOUSE_SOURCES: Array[int] = [6200, 6201]
const LABELS: Array[String] = ["正面0度", "头顶90度", "倒置180度", "腹底270度"]


func _run() -> void:
	var scene_hash := FileAccess.get_sha256(ACTIVE_SCENE)
	var scene := (load(ACTIVE_SCENE) as PackedScene).instantiate()
	var layer := scene.get_node("40_animals_动物") as TileMapLayer
	var original: TileSet = layer.tile_set
	var source_path := original.resource_path
	var source_hash := FileAccess.get_sha256(source_path)
	if source_path == OUTPUT:
		_errors.append("The new mouse palette is already assigned; use the recorded original resource to rebuild.")
	for id: int in MOUSE_SOURCES:
		if not original.has_source(id) or not original.get_source(id) is TileSetAtlasSource:
			_errors.append("Original mouse atlas source is missing: %d" % id)
	if not _errors.is_empty():
		_finish_mouse(scene, scene_hash, source_path, source_hash, {}, null)
		return
	var palette := _copy_external(original)
	palette.resource_name = "动物 / Snake初态与鼠鼠四帧初态"
	var frames := palette.get_source(6200) as TileSetAtlasSource
	frames.resource_name = "鼠鼠 / 上下翻转动画 / 初始帧1—4（静态摆放）"
	var choices: Array[Dictionary] = []
	for index: int in range(4):
		var coords := Vector2i(index, 0)
		if not frames.has_tile(coords):
			_errors.append("Mouse initial frame is missing: %d" % index)
			continue
		frames.set_tile_animation_frames_count(coords, 1)
		frames.set_tile_animation_columns(coords, 1)
		var data := frames.get_tile_data(coords, 0)
		data.set_custom_data("asset_key", "mouse/round_flip/frame_%d" % index)
		data.set_custom_data("display_name", "鼠鼠 / 上下翻转 / 初始第%d帧 / %s" % [index + 1, LABELS[index]])
		data.set_custom_data("behavior", "mouse_initial_pose")
		choices.append({"source_id": 6200, "atlas": [index, 0], "initial_frame": index, "label": LABELS[index]})
	var compat := palette.get_source(6201) as TileSetAtlasSource
	compat.resource_name = "鼠鼠 / 旧动画兼容 / 初始第1帧（静态摆放）"
	compat.set_tile_animation_frames_count(Vector2i.ZERO, 1)
	compat.set_tile_animation_columns(Vector2i.ZERO, 1)
	compat.get_tile_data(Vector2i.ZERO, 0).set_custom_data("display_name", "鼠鼠 / 旧动画兼容 / 初始第1帧")
	compat.get_tile_data(Vector2i.ZERO, 0).set_custom_data("behavior", "mouse_initial_pose")
	var pattern_indexes: Array[int] = []
	for index: int in range(palette.get_patterns_count()):
		var pattern := palette.get_pattern(index)
		var mouse_only := not pattern.get_used_cells().is_empty()
		for cell: Vector2i in pattern.get_used_cells():
			if pattern.get_cell_source_id(cell) not in MOUSE_SOURCES:
				mouse_only = false
		if not mouse_only:
			continue
		if pattern.get_used_cells().size() != 1:
			_errors.append("A compound mouse pattern requires an explicit initial-frame choice")
			continue
		var cell: Vector2i = pattern.get_used_cells()[0]
		var id := pattern.get_cell_source_id(cell)
		if id == 6200:
			var frame := pattern.get_cell_atlas_coords(cell).x
			pattern.resource_name = "鼠鼠 / 上下翻转 / 初始第%d帧 / %s" % [frame + 1, LABELS[frame]]
			pattern_indexes.append(index)
		else:
			pattern.resource_name = "鼠鼠 / 旧动画兼容 / 初始第1帧"
	if pattern_indexes.size() != 4:
		_errors.append("Expected exactly four selectable initial-frame patterns")
	var before_other := _without_mouse(original)
	var after_other := _without_mouse(palette)
	_compare_sources(after_other, before_other, 0, 0, "Retained non-mouse sources")
	_compare_patterns(after_other, before_other, 0, 0, "Retained non-mouse patterns")
	for index: int in range(before_other.get_patterns_count()):
		if before_other.get_pattern(index).resource_name != after_other.get_pattern(index).resource_name:
			_errors.append("A non-mouse pattern name changed")
	var saved: TileSet = null
	if _errors.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT.get_base_dir()))
		saved = _save_reload(palette, OUTPUT)
		if saved != null:
			_compare_sources(saved, palette, 0, 0, "Mouse palette serialization")
			_compare_patterns(saved, palette, 0, 0, "Mouse patterns serialization")
			_validate_frames(saved, original)
	var details := {"initial_frame_choices": choices, "initial_frame_pattern_indexes": pattern_indexes, "compatibility_source_id": 6201, "compatibility_initial_frame": 0, "mouse_animation_fps_in_test": 4.0, "non_mouse_sources_preserved": before_other.get_source_count(), "non_mouse_patterns_preserved": before_other.get_patterns_count(), "result_source_count": palette.get_source_count(), "result_pattern_count": palette.get_patterns_count()}
	_finish_mouse(scene, scene_hash, source_path, source_hash, details, saved)


func _without_mouse(original: TileSet) -> TileSet:
	var copy := _copy_external(original)
	for id: int in MOUSE_SOURCES:
		if copy.has_source(id):
			copy.remove_source(id)
	for index: int in range(copy.get_patterns_count() - 1, -1, -1):
		var original_pattern := copy.get_pattern(index)
		var remaining := TileMapPattern.new()
		remaining.resource_name = original_pattern.resource_name
		for cell: Vector2i in original_pattern.get_used_cells():
			var id := original_pattern.get_cell_source_id(cell)
			if id not in MOUSE_SOURCES:
				remaining.set_cell(cell, id, original_pattern.get_cell_atlas_coords(cell), original_pattern.get_cell_alternative_tile(cell))
		if remaining.get_used_cells().size() == original_pattern.get_used_cells().size():
			continue
		copy.remove_pattern(index)
		if not remaining.get_used_cells().is_empty():
			copy.add_pattern(remaining, index)
	return copy


func _validate_frames(saved: TileSet, original: TileSet) -> void:
	var before := original.get_source(6200) as TileSetAtlasSource
	var after := saved.get_source(6200) as TileSetAtlasSource
	if after.get_tiles_count() != 4 or after.texture_region_size != Vector2i(16, 16):
		_errors.append("Mouse initial-frame atlas geometry changed")
	for index: int in range(4):
		var coords := Vector2i(index, 0)
		if not after.has_tile(coords) or after.get_tile_animation_frames_count(coords) != 1:
			_errors.append("Mouse initial frame is not a deterministic static tile: %d" % index)
			continue
		var region := after.get_tile_texture_region(coords)
		if region != Rect2i(index * 16, 0, 16, 16):
			_errors.append("Mouse initial frame points at the wrong image region")
		var expected := before.texture.get_image().get_region(before.get_tile_texture_region(coords))
		var actual := after.texture.get_image().get_region(region)
		if expected.get_data() != actual.get_data():
			_errors.append("Mouse initial-frame pixels changed")
	var compat := saved.get_source(6201) as TileSetAtlasSource
	if compat.get_tile_animation_frames_count(Vector2i.ZERO) != 1 or compat.get_tile_texture_region(Vector2i.ZERO) != Rect2i(0, 0, 16, 16):
		_errors.append("Compatibility mouse tile no longer represents static frame one")


func _finish_mouse(scene: Node, scene_hash: String, source_path: String, source_hash: String, details: Dictionary, saved: TileSet) -> void:
	if FileAccess.get_sha256(ACTIVE_SCENE) != scene_hash:
		_errors.append("MainLevels changed while preparing the mouse palette")
	if FileAccess.get_sha256(source_path) != source_hash:
		_errors.append("Original animal palette changed")
	var report := {"status": "passed" if _errors.is_empty() else "failed", "scene_sha256": scene_hash, "source_palette": source_path, "source_palette_sha256": source_hash, "resource_path": OUTPUT, "layer_name": "40_animals_动物", "main_scene_modified": false, "original_palette_modified": false, "saved_palette_loads": saved != null, "errors": _errors}
	report.merge(details)
	var file := FileAccess.open(REPORT, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	for error: String in _errors:
		push_error(error)
	scene.free()
	print("Room 004 mouse initial-frame palette: %s" % report["status"])
	quit(0 if _errors.is_empty() else 1)
