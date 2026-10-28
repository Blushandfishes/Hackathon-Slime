extends SceneTree
## Test the three selective room additions against the actual editable whitebox.

const MAP_PATH := "res://scenes/levels/main/main_levels.tscn"
var _checks := 0
var _errors: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(message)
		push_error(message)


func _frames(count: int) -> void:
	for index in count:
		await physics_frame
		await process_frame


func _snapshot(layer: TileMapLayer) -> Dictionary:
	var cells := {}
	for cell in layer.get_used_cells():
		cells[cell] = [layer.get_cell_source_id(cell), layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell)]
	return cells


func _ray(world: Node2D, start: Vector2, finish: Vector2, mask: int) -> Dictionary:
	return world.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(start, finish, mask))


func _run() -> void:
	var map_hash := FileAccess.get_sha256(MAP_PATH)
	var world: Node2D = load(MAP_PATH).instantiate()
	world.show_guides_in_game = false
	world.show_preview_hud = false
	var solid: TileMapLayer = world.get_node("20_Solid_实体地形")
	var one_way: TileMapLayer = world.get_node("30_OneWay_单向平台")
	var marks: TileMapLayer = world.get_node("70_Interactables_交互标记")
	var original_solids := _snapshot(solid)
	var original_one_way := _snapshot(one_way)
	var original_marks := _snapshot(marks)
	root.add_child(world)
	current_scene = world
	await _frames(4)
	var lift: Node2D = world.get_node("Room013")
	var wood: Node2D = world.get_node("Room017")
	var soil: Node2D = world.get_node("Room001")
	lift.setup(world)
	wood.setup(world)
	soil.setup(world)
	_check(lift.configuration_error.is_empty() and lift._configured, "Existing Room013 metal tiles and lever match before replacement")
	var expected_one_way := original_one_way.duplicate(true)
	for cell: Vector2i in lift.PLATFORM_CELLS:
		expected_one_way.erase(cell)
	var expected_marks := original_marks.duplicate(true)
	expected_marks.erase(lift.LEVER_CELL)
	_check(_snapshot(one_way) == expected_one_way, "Only the four original lift cells are replaced at runtime")
	_check(_snapshot(marks) == expected_marks, "Only the original lever marker is replaced; authored markers remain intact")
	_check(_snapshot(solid) == original_solids, "Automatic setup leaves every original solid tile untouched")
	_check(wood._cells.size() == 10 and not wood.destroyed, "Exactly the ten upper wooden cells form Room017's fragile plug")
	_check(soil.groups.size() == 29, "Room001 creates twenty-nine independent soil groups")
	var soil_total := 0
	var first_plug: Node2D
	for plug: Node2D in soil.groups:
		soil_total += plug._cells.size()
		if plug._cells.has(Vector2i(8, 13)):
			first_plug = plug
	_check(soil_total == 66 and first_plug != null, "All sixty-six matching soil cells are configured without changing stone")
	var initial_hit := _ray(world, Vector2(1496, 325), Vector2(1496, 339), 2)
	_check(not initial_hit.is_empty() and absf(initial_hit.position.y - 329.5) < 0.05, "Replacement platform begins at the exact original underwater collision height")
	var activations := [0]
	lift.activated.connect(func() -> void: activations[0] += 1)
	# A real physics body verifies the pressure trigger without depending on input UI.
	var contact := CharacterBody2D.new()
	contact.name = "LiftContactProbe"
	contact.collision_layer = 4
	contact.collision_mask = 3
	var contact_shape := CollisionShape2D.new()
	var contact_box := RectangleShape2D.new()
	contact_box.size = Vector2(7.5, 7.5)
	contact_shape.shape = contact_box
	contact.add_child(contact_shape)
	world.add_child(contact)
	contact.global_position = lift.get_node("Lever").global_position
	await _frames(6)
	_check(lift.triggered and activations[0] == 1, "Physical player-layer contact activates the original lever once")
	lift.set_paused(true)
	var paused_y: float = lift.platform.position.y
	var paused_progress: float = lift.raise_progress
	await _frames(30)
	_check(lift.platform.position.y == paused_y and lift.raise_progress == paused_progress, "Pausing freezes both lift motion and its countdown")
	lift.set_paused(false)
	await _frames(130)
	_check(lift.is_raised and is_equal_approx(lift.platform.global_position.y, 319.0), "The platform rises in two active seconds to one pixel above the water")
	var final_hit := _ray(world, Vector2(1496, 310), Vector2(1496, 337), 2)
	_check(not final_hit.is_empty() and absf(final_hit.position.y - 319.0) < 0.05, "Raised visible platform and one-way collision share the same height")
	_check(_ray(world, Vector2(1496, 322), Vector2(1496, 337), 2).is_empty(), "No submerged ghost platform remains after lifting")
	lift.activate()
	_check(activations[0] == 1, "The lever stays latched after the first activation")
	contact.queue_free()
	wood.explode(Vector2(112, 468.6667), 0)
	wood.explode(Vector2(112, 473), 32)
	_check(not wood.destroyed, "Zero-radius and distant blasts cannot remove the wood")
	var shield := StaticBody2D.new()
	var shield_collider := CollisionShape2D.new()
	var shield_box := RectangleShape2D.new()
	shield_box.size = Vector2(60, 4)
	shield_collider.shape = shield_box
	shield.add_child(shield_collider)
	world.add_child(shield)
	shield.position = Vector2(112, 450)
	await _frames(3)
	wood.explode(Vector2(112, 468.6667), 32)
	_check(not wood.destroyed, "An intervening solid barrier shields the wooden plug from TNT")
	shield.free()
	await _frames(2)
	wood.explode(Vector2(112, 468.6667), 32)
	_check(wood.destroyed and solid.get_used_cells().size() == original_solids.size() - 10, "An exposed TNT blast removes only the ten upper wooden cells")
	var permanent_floor := true
	for column in range(11, 25):
		permanent_floor = permanent_floor and solid.get_cell_source_id(Vector2i(column, 59)) != -1
	_check(permanent_floor, "All fourteen lower wooden landing tiles remain solid")
	_check(_ray(world, Vector2(112, 448), Vector2(112, 412), 1).is_empty(), "The opened two-row passage has no invisible collision")
	_check(not _ray(world, Vector2(112, 412), Vector2(112, 376), 1).is_empty(), "The permanent stone ceiling still blocks movement")
	soil.explode(Vector2(72, 124.6667), 0)
	soil.explode(Vector2(-100, -100), 32)
	_check(first_plug != null and not first_plug.destroyed, "Zero-radius and distant blasts leave the soil intact")
	soil.explode(Vector2(72, 124.6667), 32)
	_check(first_plug != null and first_plug.destroyed, "A nearby exposed soil plug collapses")
	_check(solid.get_cell_source_id(Vector2i(8, 13)) == -1 and solid.get_cell_source_id(Vector2i(9, 13)) == -1, "Both cells of the targeted soil opening disappear together")
	_check(_ray(world, Vector2(72, 126), Vector2(72, 100), 1).is_empty(), "Soil collision removal takes effect in the same blast frame")
	var removed_soil := 0
	var preserved := true
	for cell: Vector2i in original_solids:
		var current := solid.get_cell_source_id(cell)
		if current == -1:
			var is_wood: bool = Rect2i(11, 53, 5, 2).has_point(cell) and original_solids[cell][0] == 36 and original_solids[cell][1] == Vector2i(1, 0)
			var is_soil: bool = soil.ROOM_CELLS.has_point(cell) and original_solids[cell][0] == 45 and original_solids[cell][1] == Vector2i(6, 0)
			preserved = preserved and (is_wood or is_soil)
			removed_soil += int(is_soil)
		else:
			preserved = preserved and original_solids[cell] == [current, solid.get_cell_atlas_coords(cell), solid.get_cell_alternative_tile(cell)]
	_check(preserved, "Only exact wood and soil targets change; all ordinary solid tiles and other rooms stay intact")
	_check(removed_soil >= 2 and removed_soil < 66 and solid.get_cell_source_id(Vector2i(28, 3)) == 45, "A local blast preserves distant independent soil groups")
	soil.set_paused(true)
	var paused_age: float = first_plug._dust_age if first_plug != null else 0.0
	await _frames(10)
	_check(first_plug != null and first_plug._dust_age == paused_age, "Gameplay pause freezes soil debris")
	soil.set_paused(false)
	await _frames(45)
	_check(first_plug != null and first_plug._dust.is_empty(), "Temporary soil debris cleans itself up")
	_check(FileAccess.get_sha256(MAP_PATH) == map_hash, "All runtime mechanisms preserve the editable whitebox file byte for byte")
	var report := {"checks": _checks, "errors": _errors, "passed": _errors.is_empty(), "room001_soil_groups": soil.groups.size(), "room001_soil_cells": soil_total, "room017_wood_cells": wood._cells.size()}
	FileAccess.open("res://docs/ported_room_mechanisms_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t") + "\n")
	print(JSON.stringify(report))
	current_scene = null
	world.queue_free()
	await _frames(3)
	quit(0 if _errors.is_empty() else 1)
