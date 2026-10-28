extends "res://tools/build_material_details.gd"
## Produce a guarded scene-edit plan; keep every unrelated cell and resource.

const PLATFORM_OUT: String = "res://assets/tiles/tilesets/library_all/platforms_without_bubbles/30_OneWay_单向平台.tres"
const BUBBLE_OUT: String = "res://assets/tiles/tilesets/library_all/bubbles/35_Bubbles_泡泡.tres"
const IDS: Array[int] = [6000, 6001]


func _snapshot(scene: Node) -> Dictionary:
	var result: Dictionary = {}
	for node: Node in scene.get_children():
		if not node is TileMapLayer:
			continue
		var layer: TileMapLayer = node as TileMapLayer
		var cells: Dictionary = {}
		for cell: Vector2i in layer.get_used_cells():
			var atlas: Vector2i = layer.get_cell_atlas_coords(cell)
			cells["%d,%d" % [cell.x,cell.y]] = [layer.get_cell_source_id(cell),atlas.x,atlas.y,layer.get_cell_alternative_tile(cell)]
		result[str(layer.name)] = {"cells": cells, "transform": var_to_str(layer.transform), "z_index": layer.z_index, "visible": layer.visible, "modulate": var_to_str(layer.modulate), "self_modulate": var_to_str(layer.self_modulate)}
	return result


func _run() -> void:
	var scene: Node = (load(ACTIVE_SCENE) as PackedScene).instantiate()
	if scene.has_node("35_Bubbles_泡泡"):
		push_error("Bubble layer already exists; refusing a repeated migration")
		scene.free()
		quit(1)
		return
	var before: Dictionary = _snapshot(scene)
	var platform: TileMapLayer = scene.get_node("30_OneWay_单向平台") as TileMapLayer
	var original: TileSet = platform.tile_set
	var clean: TileSet = _copy_external(original)
	var bubbles: TileSet = TileSet.new()
	bubbles.tile_size = original.tile_size
	bubbles.resource_name = "泡泡 / 蓝色与灰白 / 1秒爆裂·消失3秒重生"
	for id: int in IDS:
		var source: TileSetScenesCollectionSource = original.get_source(id) as TileSetScenesCollectionSource
		if source == null:
			_errors.append("Expected bubble source is missing: %d" % id)
			continue
		var copied: TileSetScenesCollectionSource = source.duplicate(true) as TileSetScenesCollectionSource
		copied.set_scene_tile_scene(0, source.get_scene_tile_scene(0))
		copied.resource_name = "泡泡 / %s原图 / 顶面留空·1秒爆裂·消失3秒重生" % ("蓝色" if id == 6000 else "灰白")
		bubbles.add_source(copied,id)
		clean.remove_source(id)
	for index: int in range(clean.get_patterns_count()-1, -1, -1):
		var pattern: TileMapPattern = clean.get_pattern(index)
		var uses_bubbles: bool = false
		var uses_other: bool = false
		for cell: Vector2i in pattern.get_used_cells():
			if pattern.get_cell_source_id(cell) in IDS:
				uses_bubbles = true
			else:
				uses_other = true
		if uses_bubbles and uses_other:
			_errors.append("Mixed bubble/platform pattern needs manual separation")
		elif uses_bubbles:
			bubbles.add_pattern(pattern.duplicate(true) as TileMapPattern)
			clean.remove_pattern(index)
	for id: int in IDS:
		var pattern: TileMapPattern = TileMapPattern.new()
		pattern.set_cell(Vector2i.ZERO,id,Vector2i.ZERO,0)
		pattern.resource_name = "蓝色泡泡" if id == 6000 else "灰白泡泡"
		# Replace historical empty-name patterns with exactly one per bubble.
		if bubbles.get_patterns_count() < 2:
			bubbles.add_pattern(pattern)
	for path: String in [PLATFORM_OUT, BUBBLE_OUT]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	if not _errors.is_empty():
		for error: String in _errors:
			push_error(error)
		scene.free()
		quit(1)
		return
	var saved_clean: TileSet = _save_reload(clean, PLATFORM_OUT)
	var saved_bubbles: TileSet = _save_reload(bubbles, BUBBLE_OUT)
	_compare_sources(saved_clean, clean, 0, 0, "Unchanged ordinary platforms")
	_compare_patterns(saved_clean, clean, 0, 0, "Unchanged ordinary platform patterns")
	var bubble_layer: TileMapLayer = TileMapLayer.new()
	bubble_layer.tile_set = saved_bubbles
	var moved: Array[Dictionary] = []
	for cell: Vector2i in platform.get_used_cells():
		var id: int = platform.get_cell_source_id(cell)
		if id not in IDS:
			continue
		var atlas: Vector2i = platform.get_cell_atlas_coords(cell)
		var alternative: int = platform.get_cell_alternative_tile(cell)
		bubble_layer.set_cell(cell,id,atlas,alternative)
		platform.erase_cell(cell)
		moved.append({"cell":[cell.x,cell.y], "source":id, "atlas":[atlas.x,atlas.y], "alternative":alternative})
	var plan: Dictionary = {"scene_sha256":FileAccess.get_sha256(ACTIVE_SCENE), "previous_platform_palette":original.resource_path, "platform_palette":PLATFORM_OUT, "bubble_palette":BUBBLE_OUT, "platform_data":Marshalls.raw_to_base64(platform.get("tile_map_data")), "bubble_data":Marshalls.raw_to_base64(bubble_layer.get("tile_map_data")), "bubble_position":var_to_str(platform.position), "bubble_scale":var_to_str(platform.scale), "bubble_rotation":platform.rotation, "bubble_skew":platform.skew, "bubble_z_index":platform.z_index, "bubble_modulate":var_to_str(platform.modulate), "bubble_self_modulate":var_to_str(platform.self_modulate), "bubble_visible":platform.visible, "moved":moved, "before":before, "errors":_errors}
	var file: FileAccess = FileAccess.open("res://docs/bubble_separation_plan.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(plan,"\t")+"\n")
	file.close()
	bubble_layer.free()
	scene.free()
	print("Bubble separation prepared: %d placed bubbles; %d ordinary sources retained" % [moved.size(), saved_clean.get_source_count()])
	quit(0 if _errors.is_empty() else 1)
