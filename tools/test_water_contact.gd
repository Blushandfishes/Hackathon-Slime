extends SceneTree

const CONTACT = preload("res://scripts/gameplay/water_contact.gd")
var _checks := 0
var _errors: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_errors.append(description)
		push_error(description)


func _run() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var water := TileMapLayer.new()
	water.name = "50_Liquids_液体"
	water.scale = Vector2(0.5, 0.5)
	water.tile_set = load("res://tilesets/library_all/classified/50_Liquids_液体.tres")
	water.set_cell(Vector2i(4, 10), 61, Vector2i(1, 0))
	world.add_child(water)
	var contact = CONTACT.new()
	contact.setup(world)
	_check(not contact.touches_water(Vector2(36, 79), Vector2(36, 79)), "Feet one pixel above the surface stay dry on a raised platform")
	_check(contact.touches_water(Vector2(36, 80), Vector2(36, 80)), "Feet touching the water surface die before the center is submerged")
	_check(contact.touches_water(Vector2(28.25, 84), Vector2(28.25, 84)), "Body side touching the water detects contact")
	_check(not contact.touches_water(Vector2(28.2, 84), Vector2(28.2, 84)), "Dry shore outside the true body width remains safe")
	_check(contact.touches_water(Vector2(36, 60), Vector2(36, 110)), "A fast fall cannot tunnel through an eight-pixel water cell")
	_check(contact.touches_water(Vector2(0, 84), Vector2(80, 84)), "An eighty-pixel TNT sweep across water is detected")
	_check(not contact.touches_water(Vector2(0, 79), Vector2(80, 79)), "Travel just above the surface stays safe")
	_check(not contact.touches_water(Vector2(44, 84), Vector2(44, 84)), "The dry gap adjacent to a water cell is not treated as liquid")
	_check(not contact.touches_water(Vector2(0, 84), Vector2(36, 40)), "A diagonal path whose broad bounds overlap water can still miss it")
	water.position = Vector2(100, 200)
	_check(contact.touches_water(Vector2(136, 280), Vector2(136, 280)), "Tile-layer translation and half scale are honored")
	water.enabled = false
	_check(not contact.touches_water(Vector2(136, 280), Vector2(136, 280)), "Disabled liquid layers do not remain lethal")
	var area := _pool(world, Vector2(220, 120))
	_check(contact.touches_water(Vector2(220, 112), Vector2(220, 112)), "Explicit water-area surface detects foot contact")
	_check(not contact.touches_water(Vector2(220, 111), Vector2(220, 111)), "A platform one pixel above a water area stays dry")
	_check(contact.touches_water(Vector2(180, 116), Vector2(260, 116)), "Swept movement also detects water areas")
	world.remove_child(area)
	area.free()
	_check(not contact.touches_water(Vector2(220, 116), Vector2(220, 116)), "Deleted test-room water does not leave a stale lethal zone")
	_pool(world, Vector2(280, 120))
	_check(contact.touches_water(Vector2(280, 112), Vector2(280, 112)), "Recreated test-room water works without stale cached area references")
	world.free()
	_check(not contact.touches_water(Vector2.ZERO, Vector2.ONE), "Freed gameplay world is safely ignored")
	# Check actual room 013 surface, a future platform top, and the dry spawn.
	var map: Node2D = load("res://scenes/levels/whitebox_test1.tscn").instantiate()
	root.add_child(map)
	contact.setup(map)
	_check(contact.touches_water(Vector2(1492, 320), Vector2(1492, 320)), "Room 013 water surface lies at world y320")
	_check(not contact.touches_water(Vector2(1492, 319), Vector2(1492, 319)), "Room 013 raised platform top y319 is dry")
	_check(not contact.touches_water(Vector2(1764, 272), Vector2(1764, 272)), "The room 014 initial checkpoint is dry")
	map.queue_free()
	await process_frame
	var report := {"checks": _checks, "errors": _errors, "passed": _errors.is_empty()}
	FileAccess.open("res://docs/water_contact_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	quit(0 if _errors.is_empty() else 1)


func _pool(world: Node2D, point: Vector2) -> Area2D:
	var area := Area2D.new()
	area.position = point
	area.add_to_group("slime_water")
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(32, 16)
	shape.shape = rectangle
	area.add_child(shape)
	world.add_child(area)
	return area
