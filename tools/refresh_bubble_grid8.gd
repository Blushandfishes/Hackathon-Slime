extends "res://tools/build_material_details.gd"
## Refresh the active palette without remapping any painted tile IDs.

const OUTPUT: String = "res://assets/tiles/tilesets/library_all/bubbles_grid8/30_OneWay_单向平台.tres"


func _run() -> void:
	var scene: Node = (load(ACTIVE_SCENE) as PackedScene).instantiate()
	var original: TileSet = (scene.get_node("30_OneWay_单向平台") as TileMapLayer).tile_set
	var refreshed: TileSet = _copy_external(original)
	var names: Dictionary = {
		6000: "Graksyn / 04-Blue_Water01 / 蓝色泡泡（8×8格内·踩踏2秒爆裂）",
		6001: "SlowDevelopment / Bubble / 灰白泡泡（8×8格内·踩踏2秒爆裂）",
	}
	var paths: Dictionary = {
		6000: "res://scenes/platforms/blue_water_bubble.tscn",
		6001: "res://scenes/platforms/slowdevelopment_bubble.tscn",
	}
	for id: int in names:
		var source: TileSetScenesCollectionSource = refreshed.get_source(id) as TileSetScenesCollectionSource
		var packed: PackedScene = load(paths[id]) as PackedScene
		if source == null or packed == null or packed.get_state().get_base_scene_state() != null:
			_errors.append("Bubble scene must be explicit and independent: %d" % id)
			continue
		source.resource_name = names[id]
		source.set_scene_tile_scene(0, packed)
		source.set_scene_tile_display_placeholder(0, false)
		for index: int in range(refreshed.get_patterns_count()):
			var pattern: TileMapPattern = refreshed.get_pattern(index)
			if pattern.get_used_cells().size() == 1 and pattern.get_cell_source_id(pattern.get_used_cells()[0]) == id:
				pattern.resource_name = names[id]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT.get_base_dir()))
	var saved: TileSet = _save_reload(refreshed, OUTPUT)
	if saved != null:
		_compare_sources(saved, original, 0, 0, "All existing platform sources")
		_compare_patterns(saved, original, 0, 0, "All existing platform patterns")
	var counts: Dictionary = {}
	var layer: TileMapLayer = scene.get_node("30_OneWay_单向平台") as TileMapLayer
	for cell: Vector2i in layer.get_used_cells():
		var source_id: int = layer.get_cell_source_id(cell)
		counts[str(source_id)] = int(counts.get(str(source_id), 0)) + 1
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "previous_palette": original.resource_path, "new_palette": OUTPUT, "source_count": original.get_source_count(), "pattern_count": original.get_patterns_count(), "placed_source_counts": counts, "errors": _errors}
	var file: FileAccess = FileAccess.open("res://docs/bubble_grid8_refresh.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	scene.free()
	for error: String in _errors:
		push_error(error)
	print("Bubble palette refresh: ", report["status"])
	quit(0 if _errors.is_empty() else 1)
