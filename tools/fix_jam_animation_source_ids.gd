extends SceneTree
## Repair generated source IDs in place, retaining user tiles and resource edits.

const SCENE_PATH: String = "res://scenes/levels/main/main_levels.tscn"
const RESOURCE_PATHS: Array[String] = [
	"res://assets/tiles/tilesets/jam_scene/50_Liquids_液体.tres",
	"res://assets/tiles/tilesets/jam_scene/70_Interactables_交互标记.tres"
]
var _errors: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Cannot load current scene")
		quit(1)
		return
	var scene: Node = packed.instantiate()
	var resources: Array[TileSet] = []
	var remaps: Dictionary = {}
	var renamed: Array[Dictionary] = []
	var pattern_cells: int = 0
	var migrated_cells: int = 0
	var layer_counts: Array[Dictionary] = []
	for path: String in RESOURCE_PATHS:
		var tileset: TileSet = load(path) as TileSet
		if tileset == null:
			_errors.append("Cannot load TileSet: %s" % path)
			continue
		resources.append(tileset)
		var remap: Dictionary = {}
		var old_ids: Array[int] = []
		for index: int in range(tileset.get_source_count()):
			var old_id: int = tileset.get_source_id(index)
			if old_id > 32767:
				old_ids.append(old_id)
		for old_id: int in old_ids:
			var new_id: int = old_id - 100000 + 1000
			if new_id < 1000 or new_id > 1009 or tileset.has_source(new_id):
				_errors.append("Unsafe source remap: %s -> %s in %s" % [old_id, new_id, path])
				continue
			var signed_id: int = ((old_id + 32768) % 65536) - 32768
			remap[old_id] = new_id
			remap[signed_id] = new_id
			remap[old_id & 65535] = new_id
			tileset.set_source_id(old_id, new_id)
			renamed.append({"tileset": path, "old_id": old_id, "stored_id": signed_id, "new_id": new_id})
		for index: int in range(tileset.get_patterns_count()):
			var pattern: TileMapPattern = tileset.get_pattern(index)
			for cell: Vector2i in pattern.get_used_cells():
				var old_id: int = pattern.get_cell_source_id(cell)
				if remap.has(old_id):
					pattern.set_cell(cell, int(remap[old_id]), pattern.get_cell_atlas_coords(cell), pattern.get_cell_alternative_tile(cell))
					pattern_cells += 1
				var source_id: int = pattern.get_cell_source_id(cell)
				if not tileset.has_source(source_id):
					_errors.append("Pattern has unresolved source: %s / %s" % [path, pattern.resource_name])
		remaps[path] = remap
	for child: Node in scene.get_children():
		if not child is TileMapLayer:
			continue
		var layer: TileMapLayer = child as TileMapLayer
		var cells: Array[Vector2i] = layer.get_used_cells()
		var remap: Dictionary = remaps.get(layer.tile_set.resource_path, {})
		for cell: Vector2i in cells:
			var old_id: int = layer.get_cell_source_id(cell)
			if remap.has(old_id):
				layer.set_cell(cell, int(remap[old_id]), layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell))
				migrated_cells += 1
			if layer.get_cell_tile_data(cell) == null:
				_errors.append("Scene cell is still invalid: %s %s" % [layer.name, cell])
		if layer.get_used_cells().size() != cells.size():
			_errors.append("Scene tile count changed: %s" % layer.name)
		layer_counts.append({"layer": str(layer.name), "before": cells.size(), "after": layer.get_used_cells().size()})
	if _errors.is_empty():
		for tileset: TileSet in resources:
			var save_error: Error = ResourceSaver.save(tileset, tileset.resource_path)
			if save_error != OK:
				_errors.append("Could not save TileSet: %s" % tileset.resource_path)
		if _errors.is_empty():
			var pack_error: Error = packed.pack(scene)
			if pack_error != OK or ResourceSaver.save(packed, SCENE_PATH) != OK:
				_errors.append("Could not save repaired scene")
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "source_id_remaps": renamed, "patterns_cells_repaired": pattern_cells, "scene_cells_repaired": migrated_cells, "layer_counts_preserved": layer_counts, "errors": _errors}
	var file: FileAccess = FileAccess.open("res://docs/jam_animation_repair.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t") + "\n")
		file.close()
	for message: String in _errors:
		push_error(message)
	scene.free()
	print("Animation source repair: %s (%d sources, %d pattern cells, %d scene cells)" % [report["status"], renamed.size(), pattern_cells, migrated_cells])
	quit(0 if _errors.is_empty() else 1)
