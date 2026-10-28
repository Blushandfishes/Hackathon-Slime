extends SceneTree
## Verify the existing ADVE scaffold tiles in the complete editable map.

const MAP_PATH := "res://scenes/levels/whitebox_test1.tscn"
const SCAFFOLD_SOURCE := 3016
const SCAFFOLD_TILES: Array[Vector2i] = [Vector2i(17, 2), Vector2i(18, 2), Vector2i(19, 2), Vector2i(20, 2), Vector2i(21, 2)]

var _checks := 0
var _errors: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(description)
		push_error(description)


func _frames(count: int) -> void:
	for index in count:
		await physics_frame
		await process_frame


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _run() -> void:
	var original_hash := FileAccess.get_sha256(MAP_PATH)
	var world: Node2D = load(MAP_PATH).instantiate()
	world.show_guides_in_game = false
	world.show_preview_hud = false
	root.add_child(world)
	current_scene = world
	var platforms := world.get_node("30_OneWay_单向平台") as TileMapLayer
	var source := platforms.tile_set.get_source(SCAFFOLD_SOURCE) as TileSetAtlasSource
	_check(platforms.tile_set.get_physics_layer_collision_layer(1) == 2, "Scaffolds use the drop-through collision layer")
	# Include the unpainted middle variant so future editor painting stays compatible.
	for atlas in SCAFFOLD_TILES:
		var tile := source.get_tile_data(atlas, 0)
		_check(tile.get_collision_polygons_count(0) == 0 and tile.get_collision_polygons_count(1) == 1 and tile.is_collision_polygon_one_way(1, 0), "Scaffold variant %s has only a one-way plank collider" % atlas)
	var cells: Array[Vector2i] = []
	for cell in platforms.get_used_cells():
		if platforms.get_cell_source_id(cell) == SCAFFOLD_SOURCE:
			cells.append(cell)
	_check(cells.size() == 19, "All nineteen placed scaffold tiles are included")
	var player = load("res://scenes/player/normal_slime.tscn").instantiate()
	world.add_child(player)
	await _frames(3)
	for cell in cells:
		var top := platforms.to_global(platforms.map_to_local(cell)) - Vector2(0, 4)
		player.controls_enabled = true
		player.respawn(top + Vector2(0, 12))
		player.velocity.y = -player.JUMP_SPEED
		var highest: float = player.global_position.y
		for frame in 65:
			await _frames(1)
			highest = minf(highest, player.global_position.y)
		_check(highest < top.y - 8, "Scaffold %s can be jumped through from below in the full map" % cell)
		_check(player.is_on_floor() and absf(player.global_position.y - top.y) < 0.05, "Scaffold %s supports the slime on its visible top" % cell)
		_key(KEY_S, true)
		await _frames(1)
		_key(KEY_S, false)
		await _frames(12)
		_check(player.global_position.y > top.y + 3, "Scaffold %s permits S drop-through" % cell)
		var query := PhysicsRayQueryParameters2D.create(top + Vector2(-3, 4), top + Vector2(3, 4), 2)
		_check(world.get_world_2d().direct_space_state.intersect_ray(query).is_empty(), "Scaffold %s has no blocking collider in its hanging supports" % cell)
		player.controls_enabled = false
		player.position = Vector2(-128, -128)
		var tnt = load("res://scenes/items/tnt_charge.tscn").instantiate()
		tnt.position = top + Vector2(0, 12)
		# TNT is exactly one tile wide: keep its safe margin off adjacent stone walls.
		var atlas := platforms.get_cell_atlas_coords(cell)
		if atlas.x == 17:
			tnt.position.x += 0.25
		elif atlas.x == 21:
			tnt.position.x -= 0.25
		tnt.velocity.y = -148
		tnt.fuse_seconds = 10
		world.add_child(tnt)
		var tnt_highest: float = tnt.position.y
		for frame in 65:
			await _frames(1)
			tnt_highest = minf(tnt_highest, tnt.position.y)
		_check(tnt_highest < top.y - 8, "Scaffold %s permits an upward-moving TNT to pass from below" % cell)
		_check(tnt.is_on_floor() and absf(tnt.position.y + tnt.PLACEMENT_HALF_EXTENTS.y - top.y) < 0.05, "Scaffold %s supports TNT falling from above" % cell)
		tnt.queue_free()
		await _frames(1)
	_check(FileAccess.get_sha256(MAP_PATH) == original_hash, "Scaffold verification leaves the editable map unchanged")
	print("Scaffold platform checks: %d, failures: %d, placed tiles: %d" % [_checks, _errors.size(), cells.size()])
	quit(0 if _errors.is_empty() else 1)
