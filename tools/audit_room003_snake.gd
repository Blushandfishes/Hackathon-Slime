extends SceneTree

const ROOM := Rect2i(80, 0, 40, 22)
const DIRECTIONS := {"N": Vector2i.UP, "S": Vector2i.DOWN, "E": Vector2i.RIGHT, "W": Vector2i.LEFT}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene := (load("res://scenes/levels/main/main_levels.tscn") as PackedScene).instantiate()
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/animals/Snake/tiles_atlas_16.json"))
	var tile_names: Dictionary = {}
	for key: String in atlas["frames"]:
		var spec: Dictionary = atlas["frames"][key]
		tile_names[Vector2i(int(spec["x"]) / 16, int(spec["y"]) / 16)] = key
	var result: Dictionary = {"layers": {}, "ascii": [], "ordered_head_to_tail": [], "errors": []}
	var all_animals: Array = []
	for node: Node in scene.get_children():
		if not node is TileMapLayer:
			continue
		var layer := node as TileMapLayer
		var records: Array = []
		for cell: Vector2i in layer.get_used_cells():
			var source_id := layer.get_cell_source_id(cell)
			var coord := layer.get_cell_atlas_coords(cell)
			var alt := layer.get_cell_alternative_tile(cell)
			var item: Dictionary = {"cell": [cell.x, cell.y], "source": source_id, "atlas": [coord.x, coord.y], "alternative": alt}
			if layer.tile_set != null and layer.tile_set.has_source(source_id):
				var source := layer.tile_set.get_source(source_id)
				item["source_name"] = source.resource_name
				if source is TileSetAtlasSource:
					var data: TileData = source.get_tile_data(coord, alt & 4095)
					if data:
						var metadata: Dictionary = {}
						for i: int in layer.tile_set.get_custom_data_layers_count():
							metadata[layer.tile_set.get_custom_data_layer_name(i)] = data.get_custom_data_by_layer_id(i)
						item["metadata"] = metadata
						item["collision_polygon_count"] = data.get_collision_polygons_count(0) if layer.tile_set.get_physics_layers_count() > 0 else 0
			if source_id == 6100 and tile_names.has(coord):
				var name: String = tile_names[coord]
				item["tile_name"] = name
				var ports: Array = []
				for port: String in atlas["frames"][name]["ports"]:
					var vector: Vector2i = DIRECTIONS[port]
					if alt & 16384:
						vector = Vector2i(vector.y, vector.x)
					if alt & 4096:
						vector.x *= -1
					if alt & 8192:
						vector.y *= -1
					ports.append([vector.x, vector.y])
				item["ports"] = ports
			if str(layer.name) == "40_animals_动物":
				all_animals.append(item)
			if ROOM.has_point(cell):
				records.append(item)
		result["layers"][str(layer.name)] = records
	result["all_animals"] = all_animals
	var animals: Array = result["layers"]["40_animals_动物"]
	var solids: Array = result["layers"]["20_Solid_实体地形"]
	var markers: Array = result["layers"]["70_Interactables_交互标记"]
	var snake_map: Dictionary = {}
	var solid_map: Dictionary = {}
	var marker_map: Dictionary = {}
	var head := Vector2i(-1, -1)
	for item: Dictionary in animals:
		var cell := Vector2i(item["cell"][0], item["cell"][1])
		snake_map[cell] = item
		if str(item.get("tile_name", "")).begins_with("head_"):
			head = cell
	for item: Dictionary in solids:
		solid_map[Vector2i(item["cell"][0], item["cell"][1])] = item
	for item: Dictionary in markers:
		marker_map[Vector2i(item["cell"][0], item["cell"][1])] = item
	var current := head
	var previous := Vector2i(-1, -1)
	var visited: Array[Vector2i] = []
	while snake_map.has(current) and current not in visited:
		visited.append(current)
		result["ordered_head_to_tail"].append(snake_map[current])
		var next := Vector2i(-1, -1)
		for port: Array in snake_map[current].get("ports", []):
			var candidate := current + Vector2i(port[0], port[1])
			if candidate != previous and snake_map.has(candidate):
				next = candidate
		if next == Vector2i(-1, -1):
			break
		previous = current
		current = next
	if visited.size() != animals.size():
		result["errors"].append("Ports traversal visited %d / %d cells" % [visited.size(), animals.size()])
	var snake_in_solid := 0
	var marker_in_solid := 0
	for cell: Vector2i in snake_map:
		if solid_map.has(cell):
			snake_in_solid += 1
	for cell: Vector2i in marker_map:
		if solid_map.has(cell):
			marker_in_solid += 1
	result["snake_in_solid"] = snake_in_solid
	result["markers_in_solid"] = marker_in_solid
	for y: int in range(22):
		var row := ""
		for x: int in range(80, 120):
			var cell := Vector2i(x, y)
			var value := "#" if solid_map.has(cell) else "."
			if marker_map.has(cell):
				value = "$"
			if snake_map.has(cell):
				value = "H" if cell == head else "o"
			row += value
		result["ascii"].append(row)
	var file := FileAccess.open("res://docs/room003_snake_audit.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t") + "\n")
	file.close()
	print("Snake: %d cells, %d inside solid; markers: %d, %d inside solid; solid: %d" % [animals.size(), snake_in_solid, markers.size(), marker_in_solid, solids.size()])
	for row: String in result["ascii"]:
		print(row)
	for item: Dictionary in animals:
		print("SNAKE ", JSON.stringify(item))
	for item: Dictionary in markers:
		print("MARKER ", JSON.stringify(item))
	scene.free()
	quit()
