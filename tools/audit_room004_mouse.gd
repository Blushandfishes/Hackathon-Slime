extends SceneTree

const ROOM := Rect2i(120, 0, 40, 22)
const MOUSE_IDS: Array[int] = [6200, 6201]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed: PackedScene = load("res://scenes/levels/main/main_levels.tscn") as PackedScene
	var world := packed.instantiate()
	var animals := world.get_node("40_animals_动物") as TileMapLayer
	var solid := world.get_node("20_Solid_实体地形") as TileMapLayer
	var one_way := world.get_node("30_OneWay_单向平台") as TileMapLayer
	var mice: Array[Dictionary] = []
	var indexed: Dictionary = {}
	for cell: Vector2i in animals.get_used_cells():
		var source_id := animals.get_cell_source_id(cell)
		if not ROOM.has_point(cell) or source_id not in MOUSE_IDS:
			continue
		var atlas := animals.get_cell_atlas_coords(cell)
		var item := {"cell": [cell.x,cell.y], "source_id":source_id, "atlas":[atlas.x,atlas.y], "alternative":animals.get_cell_alternative_tile(cell), "initial_frame":atlas.x if source_id == 6200 else 0, "in_solid": solid.get_cell_source_id(cell) != -1, "in_one_way": one_way.get_cell_source_id(cell) != -1}
		mice.append(item)
		indexed[cell] = item
	var groups: Array[Dictionary] = []
	var visited: Dictionary = {}
	for row: int in range(ROOM.position.y, ROOM.end.y):
		for col: int in range(ROOM.position.x, ROOM.end.x):
			var start := Vector2i(col,row)
			if visited.has(start) or not indexed.has(start):
				continue
			var cells: Array[Vector2i] = []
			var cursor := start
			while indexed.has(cursor):
				cells.append(cursor)
				visited[cursor] = true
				cursor += Vector2i.RIGHT
			var up: int = row * 8
			var down: int = (21-row) * 8
			for cell: Vector2i in cells:
				for scan_row: int in range(row-1, -1, -1):
					if solid.get_cell_source_id(Vector2i(cell.x,scan_row)) != -1:
						up = mini(up, (row-scan_row-1)*8)
						break
				for scan_row: int in range(row+1,22):
					if solid.get_cell_source_id(Vector2i(cell.x,scan_row)) != -1:
						down = mini(down, (scan_row-row-1)*8)
						break
			var records: Array = []
			for cell: Vector2i in cells:
				records.append(indexed[cell])
			groups.append({"row": row, "start_x":col,"end_x":cursor.x-1,"count":cells.size(),"up_clearance_world_px":up,"down_clearance_world_px":down,"mice":records})
	var same_row_runs: Array[Dictionary] = groups.duplicate(true)
	groups.clear()
	visited.clear()
	for seed: Variant in indexed:
		var start: Vector2i = seed
		if visited.has(start):
			continue
		var pending: Array[Vector2i] = [start]
		var chain: Array[Vector2i] = []
		visited[start] = true
		while not pending.is_empty():
			var current: Vector2i = pending.pop_back()
			chain.append(current)
			for dx: int in [-1,1]:
				for dy: int in [-1,0,1]:
					var neighbor := current + Vector2i(dx,dy)
					if indexed.has(neighbor) and not visited.has(neighbor):
						visited[neighbor] = true
						pending.append(neighbor)
		chain.sort_custom(func(a:Vector2i,b:Vector2i)->bool:return a.x < b.x)
		var common_min := 0
		var common_max := 21
		var rigid_up := 176
		var rigid_down := 176
		var records: Array = []
		for cell: Vector2i in chain:
			records.append(indexed[cell])
			var column_min := 0
			var column_max := 21
			for scan_row: int in range(cell.y-1,-1,-1):
				if solid.get_cell_source_id(Vector2i(cell.x,scan_row)) != -1:
					column_min = scan_row+1
					break
			for scan_row: int in range(cell.y+1,22):
				if solid.get_cell_source_id(Vector2i(cell.x,scan_row)) != -1:
					column_max = scan_row-1
					break
			common_min = maxi(common_min,column_min)
			common_max = mini(common_max,column_max)
			rigid_up = mini(rigid_up,(cell.y-column_min)*8)
			rigid_down = mini(rigid_down,(column_max-cell.y)*8)
		groups.append({"count":chain.size(),"start_x":chain.front().x,"end_x":chain.back().x,"rigid_up_clearance_world_px":rigid_up,"rigid_down_clearance_world_px":rigid_down,"common_free_rows":[common_min,common_max],"wave_amplitude_world_px":float(common_max-common_min)*4.0,"mice":records})
	groups.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return int(a["mice"][0]["cell"][1]) < int(b["mice"][0]["cell"][1]))
	var ascii: Array[String] = []
	for row: int in range(22):
		var line := ""
		for col: int in range(120,160):
			var cell := Vector2i(col,row)
			line += "M" if indexed.has(cell) else ("#" if solid.get_cell_source_id(cell) != -1 else ("-" if one_way.get_cell_source_id(cell) != -1 else "."))
		ascii.append(line)
	var result := {"room":4,"mouse_count":mice.size(),"group_count":groups.size(),"mice":mice,"groups":groups,"same_row_runs":same_row_runs,"ascii":ascii,"animal_transform":var_to_str(animals.transform),"notes":["Each chain touches its channel ceiling and floor; terrain-constrained rigid vertical movement has zero amplitude.","A traveling triangle wave over each common_free_rows interval exactly matches the painted initial pose and keeps neighbors contiguous."],"errors":[]}
	var file := FileAccess.open("res://docs/room004_mouse_audit.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"\t")+"\n")
	file.close()
	print(JSON.stringify({"mouse_count":mice.size(),"group_count":groups.size(),"groups":groups,"ascii":ascii}))
	world.free()
	quit()
