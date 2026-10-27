extends SceneTree
func _initialize() -> void:
	var main: Node = (load("res://scenes/levels/whitebox_test1.tscn") as PackedScene).instantiate()
	var layer: TileMapLayer = main.get_node("30_OneWay_单向平台") as TileMapLayer
	var records: Array = []
	var counts: Dictionary = {}
	for cell: Vector2i in layer.get_used_cells():
		var id: int = layer.get_cell_source_id(cell)
		counts[str(id)] = int(counts.get(str(id), 0)) + 1
		if id >= 6000:
			records.append({"cell": [cell.x,cell.y], "source":id, "alt":layer.get_cell_alternative_tile(cell), "atlas":str(layer.get_cell_atlas_coords(cell))})
	var sources: Array = []
	for id: int in [6000,6001]:
		var collection: TileSetScenesCollectionSource = layer.tile_set.get_source(id) as TileSetScenesCollectionSource
		sources.append({"source": id, "scene": collection.get_scene_tile_scene(0).resource_path, "display_placeholder": collection.get_scene_tile_display_placeholder(0)})
	print(JSON.stringify({"counts":counts,"bubble_cells":records,"sources":sources}))
	main.free()
	quit()
