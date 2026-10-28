extends SceneTree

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


func _run() -> void:
	var map_path := "res://scenes/levels/whitebox_test1.tscn"
	var map_hash := FileAccess.get_sha256(map_path)
	var world: Node2D = load(map_path).instantiate()
	world.show_guides_in_game = false
	world.show_preview_hud = false
	root.add_child(world)
	current_scene = world
	var solid := world.get_node("20_Solid_实体地形") as TileMapLayer
	var before: Dictionary = {}
	for cell in solid.get_used_cells():
		before[cell] = [solid.get_cell_source_id(cell), solid.get_cell_atlas_coords(cell), solid.get_cell_alternative_tile(cell)]
	var soil = load("res://scenes/levels/room_001_breakable.tscn").instantiate()
	world.add_child(soil)
	soil.setup(world)
	soil.setup(world)
	await _frames(3)
	_check(soil.groups.size() == 29, "Room 001 has exactly twenty-nine independent soil plugs, even after repeated setup")
	var total := 0
	var short_pairs := 0
	var tall_plugs := 0
	var first_plug: Node2D
	for plug in soil.groups:
		total += plug._cells.size()
		short_pairs += int(plug._cells.size() == 2)
		tall_plugs += int(plug._cells.size() == 4)
		if plug._cells.has(Vector2i(8, 13)):
			first_plug = plug
	_check(total == 66 and short_pairs == 25 and tall_plugs == 4, "All sixty-six soil cells belong to short two- or four-cell groups")
	_check(solid.get_used_cells().size() == before.size(), "Setup preserves all original tile art and collision")
	var player = load("res://scenes/player/normal_slime.tscn").instantiate()
	player.position = soil.get_node("Spawn").position
	world.add_child(player)
	await _frames(5)
	_check(player.is_on_floor() and absf(player.position.y - 128) < 0.05, "The soil test spawn stands safely on the existing dry floor")
	player.apply_blast(Vector2.UP, 80)
	await _frames(32)
	_check(player.position.y > 112, "The intact lower soil plug blocks upward movement")
	soil.explode(Vector2(72, 124.6667), 0)
	_check(not first_plug.destroyed, "A zero-radius blast cannot damage soil")
	soil.explode(Vector2(-100, -100), 32)
	_check(not first_plug.destroyed, "A distant explosion cannot damage soil")
	var shield := StaticBody2D.new()
	var shield_shape := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(40, 4)
	shield_shape.shape = shape
	shield.add_child(shield_shape)
	shield.position = Vector2(72, 118)
	world.add_child(shield)
	await _frames(3)
	soil.explode(Vector2(72, 124.6667), 32)
	_check(not first_plug.destroyed, "A solid barrier prevents an explosion from reaching soil behind it")
	shield.queue_free()
	await _frames(3)
	player.respawn(Vector2(72, 128))
	await _frames(3)
	soil.explode(Vector2(72, 124.6667), 32)
	_check(first_plug.destroyed, "A nearby exposed soil plug collapses")
	_check(solid.get_cell_source_id(Vector2i(8, 13)) == -1 and solid.get_cell_source_id(Vector2i(9, 13)) == -1, "Both cells of the lower opening disappear together")
	var ray := PhysicsRayQueryParameters2D.create(Vector2(72, 126), Vector2(72, 100), 1)
	_check(world.get_world_2d().direct_space_state.intersect_ray(ray).is_empty(), "The soil collision disappears in the same blast frame")
	player.apply_blast(Vector2.UP, 80)
	var highest: float = player.position.y
	for frame in 32:
		await _frames(1)
		highest = minf(highest, player.position.y)
	_check(highest < 104, "The real slime can travel through the cleared upward passage")
	var removed := 0
	var preserved := true
	for cell: Vector2i in before:
		if solid.get_cell_source_id(cell) == -1:
			removed += 1
			preserved = preserved and soil.ROOM_CELLS.has_point(cell) and before[cell][0] == 45 and before[cell][1] == Vector2i(6, 0)
		else:
			preserved = preserved and before[cell] == [solid.get_cell_source_id(cell), solid.get_cell_atlas_coords(cell), solid.get_cell_alternative_tile(cell)]
	_check(preserved, "Only matching soil in room 001 changes; all stone, crates and other rooms remain intact")
	_check(removed >= 2 and removed < 66, "A local explosion does not collapse every soil plug in the room")
	_check(solid.get_cell_source_id(Vector2i(28, 3)) == 45, "The distant upper soil plug remains intact")
	_check(solid.get_cell_source_id(Vector2i(7, 13)) != -1 and solid.get_cell_source_id(Vector2i(10, 13)) != -1, "The stone edges beside the opening remain solid")
	var count_after := solid.get_used_cells().size()
	first_plug.explode(Vector2(72, 124.6667), 32)
	_check(solid.get_used_cells().size() == count_after, "An already destroyed plug cannot remove extra tiles")
	soil.set_paused(true)
	var paused_age: float = first_plug._dust_age
	await _frames(10)
	_check(first_plug._dust_age == paused_age, "Soil debris pauses with gameplay")
	soil.set_paused(false)
	await _frames(45)
	_check(first_plug._dust.is_empty(), "Soil debris finishes and removes itself")
	var reloaded: Node2D = load(map_path).instantiate()
	var reloaded_solid := reloaded.get_node("20_Solid_实体地形") as TileMapLayer
	_check(reloaded_solid.get_cell_source_id(Vector2i(8, 13)) == 45, "A fresh game restores the original editable soil layout")
	reloaded.free()
	_check(FileAccess.get_sha256(map_path) == map_hash, "Runtime destruction never saves changes into the original map")
	print("ROOM001 BREAKABLE %d/%d" % [_checks - _errors.size(), _checks])
	quit(0 if _errors.is_empty() else 1)
