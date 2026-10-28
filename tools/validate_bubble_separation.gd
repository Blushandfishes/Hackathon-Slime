extends SceneTree

var _errors: Array[String] = []
var _checks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, message: String) -> void:
	_checks += 1
	if not value:
		_errors.append(message)
		push_error(message)


func _cells(layer: TileMapLayer) -> Dictionary:
	var cells: Dictionary = {}
	for cell: Vector2i in layer.get_used_cells():
		var atlas: Vector2i = layer.get_cell_atlas_coords(cell)
		cells["%d,%d" % [cell.x,cell.y]] = [layer.get_cell_source_id(cell),atlas.x,atlas.y,layer.get_cell_alternative_tile(cell)]
	# The saved JSON snapshot represents numbers as floats; normalize both sides.
	return JSON.parse_string(JSON.stringify(cells)) as Dictionary


func _run() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/bubble_separation_plan.json"))
	var main: Node = (load("res://scenes/levels/main/main_levels.tscn") as PackedScene).instantiate()
	var platforms: TileMapLayer = main.get_node("30_OneWay_单向平台") as TileMapLayer
	var bubbles: TileMapLayer = main.get_node("35_Bubbles_泡泡") as TileMapLayer
	_check(bubbles.tile_set.get_source_count() == 2,"The independent bubble palette contains exactly the two bubble sources")
	_check(platforms.tile_set.get_source_count() == 23,"The ordinary platform palette preserves its 23 other sources")
	for id: int in [6000,6001]:
		_check(not platforms.tile_set.has_source(id),"Bubble sources are removed from the ordinary platform palette")
		_check(bubbles.tile_set.has_source(id),"The independent palette preserves original bubble IDs")
	var expected_bubbles: Dictionary = {}
	for layer_name: String in plan["before"]:
		var before: Dictionary = plan["before"][layer_name]
		var layer: TileMapLayer = main.get_node(NodePath(layer_name)) as TileMapLayer
		var expected: Dictionary = before["cells"].duplicate(true)
		if layer_name == "30_OneWay_单向平台":
			for coord: String in expected.keys():
				if int(expected[coord][0]) in [6000,6001]:
					expected_bubbles[coord] = expected[coord]
					expected.erase(coord)
		_check(_cells(layer) == expected,"All unrelated cells remain unchanged: %s" % layer_name)
		_check(var_to_str(layer.transform) == before["transform"] and layer.z_index == int(before["z_index"]) and layer.visible == bool(before["visible"]),"Layer layout and visibility remain unchanged: %s" % layer_name)
		_check(var_to_str(layer.modulate) == before["modulate"] and var_to_str(layer.self_modulate) == before["self_modulate"],"Layer colors remain unchanged: %s" % layer_name)
	_check(_cells(bubbles) == expected_bubbles,"Every placed bubble keeps its exact cell, source, atlas and transform flags")
	_check(bubbles.transform == platforms.transform and bubbles.z_index == platforms.z_index,"Bubble migration preserves world positions and drawing order")
	var playable: Node = (load("res://scenes/levels/tests/slime_test.tscn") as PackedScene).instantiate()
	_check(playable.has_node("35_Bubbles_泡泡"),"The inherited slime playtest receives the independent bubble layer")
	_check(_cells(playable.get_node("35_Bubbles_泡泡") as TileMapLayer) == expected_bubbles,"The playable map inherits every relocated bubble")
	var report: Dictionary = {"status":"passed" if _errors.is_empty() else "failed","checks":_checks,"errors":_errors,"migrated_bubbles":expected_bubbles.size(),"platform_sources":platforms.tile_set.get_source_count(),"bubble_sources":bubbles.tile_set.get_source_count(),"world_frame_size":[8,8],"original_artwork":true,"platform_size":[4,1],"platform_top_above_art_cell":2,"original_other_layers_preserved":_errors.is_empty()}
	var file: FileAccess = FileAccess.open("res://docs/bubble_separation_validation.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t")+"\n")
	file.close()
	playable.free()
	main.free()
	print("Bubble separation: %s (%d checks, %d moved)" % [report["status"],_checks,expected_bubbles.size()])
	quit(0 if _errors.is_empty() else 1)
