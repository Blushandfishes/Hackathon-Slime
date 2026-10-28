extends SceneTree
## Explicitly copy the reference layout into this project's existing 8 x 4 scene.

const SOURCE_SCENE: String = "D:/A_Level Greybox Test/scenes/levels/whitebox_test1.tscn"
const TARGET_SCENE: String = "res://scenes/levels/main/main_levels.tscn"
const REPORT_PATH: String = "res://docs/reference_layout_copy.json"
const OFFSET_CELLS: Vector2i = Vector2i(0, -198)
const MAP_CELLS: Rect2i = Rect2i(0, 0, 320, 88)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var source_hash: String = FileAccess.get_sha256(SOURCE_SCENE)
	var source_packed: PackedScene = load(SOURCE_SCENE) as PackedScene
	var target_packed: PackedScene = load(TARGET_SCENE) as PackedScene
	if source_packed == null or target_packed == null:
		push_error("Cannot load reference or destination scene")
		quit(1)
		return
	var source: Node2D = source_packed.instantiate() as Node2D
	var target: Node2D = target_packed.instantiate() as Node2D
	var layers: Array[Dictionary] = []
	var total_cells: int = 0
	var errors: Array[String] = []
	if target.get("map_rooms") != Vector2i(8, 4):
		errors.append("Destination must retain 8 x 4 rooms")
	for child: Node in source.get_children():
		if not child is TileMapLayer:
			continue
		var source_layer: TileMapLayer = child as TileMapLayer
		var target_layer: TileMapLayer = target.get_node_or_null(NodePath(str(child.name))) as TileMapLayer
		if target_layer == null:
			errors.append("Missing destination layer: %s" % child.name)
			continue
		target_layer.clear()
		var cells: Array[Vector2i] = source_layer.get_used_cells()
		for cell: Vector2i in cells:
			var destination: Vector2i = cell + OFFSET_CELLS
			if not MAP_CELLS.has_point(destination):
				errors.append("Cell outside destination map: %s %s" % [child.name, destination])
				continue
			target_layer.set_cell(destination, source_layer.get_cell_source_id(cell), source_layer.get_cell_atlas_coords(cell), source_layer.get_cell_alternative_tile(cell))
			if target_layer.get_cell_tile_data(destination) == null:
				errors.append("Tile resource missing: %s %s" % [child.name, cell])
			if target_layer.get_cell_source_id(destination) != source_layer.get_cell_source_id(cell) or target_layer.get_cell_atlas_coords(destination) != source_layer.get_cell_atlas_coords(cell) or target_layer.get_cell_alternative_tile(destination) != source_layer.get_cell_alternative_tile(cell):
				errors.append("Tile copy differs from source: %s %s" % [child.name, cell])
		if target_layer.get_used_cells().size() != cells.size():
			errors.append("Layer tile count differs from source: %s" % child.name)
		var bounds: Rect2i = target_layer.get_used_rect()
		layers.append({"name": str(child.name), "cells": cells.size(), "target_bounds_cells": [bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y]})
		total_cells += cells.size()
	if layers.size() != 9 or total_cells == 0:
		errors.append("Expected nine layers with existing reference content")
	if FileAccess.get_sha256(SOURCE_SCENE) != source_hash:
		errors.append("Source scene changed during copy")
	if errors.is_empty():
		var pack_result: Error = target_packed.pack(target)
		if pack_result != OK:
			errors.append("Could not pack destination scene: %s" % pack_result)
		else:
			var save_result: Error = ResourceSaver.save(target_packed, TARGET_SCENE)
			if save_result != OK:
				errors.append("Could not save destination scene: %s" % save_result)
	var report: Dictionary = {"status": "passed" if errors.is_empty() else "failed", "source_scene": SOURCE_SCENE, "source_sha256": source_hash, "target_scene": TARGET_SCENE, "room_grid": [8, 4], "offset_cells": [OFFSET_CELLS.x, OFFSET_CELLS.y], "offset_rooms": [0, -9], "offset_world_px": [0, -1584], "total_cells": total_cells, "layers": layers, "all_tiles_within_map": errors.is_empty(), "all_tile_ids_atlas_coordinates_and_alternatives_match": errors.is_empty(), "errors": errors}
	var report_file: FileAccess = FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if report_file != null:
		report_file.store_string(JSON.stringify(report, "\t") + "\n")
		report_file.close()
	for message: String in errors:
		push_error(message)
	source.free()
	target.free()
	print("Reference layout copy: %s (%d tiles, %d layers)" % [report["status"], total_cells, layers.size()])
	quit(0 if errors.is_empty() else 1)
