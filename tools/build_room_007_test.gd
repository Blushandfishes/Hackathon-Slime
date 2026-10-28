extends SceneTree
## Explicit editor asset builder. Does not modify the existing whitebox map.

const OUTPUT := "res://scenes/tests/room_007_test.tscn"
var room: Node2D

func _initialize() -> void:
	call_deferred("_build")

func _layer(node_name: String, resource_path: String, order: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = node_name
	layer.tile_set = load(resource_path)
	layer.scale = Vector2(0.5, 0.5)
	layer.z_index = order
	room.add_child(layer)
	layer.owner = room
	return layer

func _terrain(layer: TileMapLayer, from: Vector2i, size: Vector2i) -> void:
	for y in range(from.y, from.y + size.y):
		for x in range(from.x, from.x + size.x):
			var atlas := Vector2i(4 + posmod(x + y, 2), 0)
			if y == from.y:
				atlas = Vector2i(1, 1)
				if x == from.x:
					atlas = Vector2i(0, 1)
				elif x == from.x + size.x - 1:
					atlas = Vector2i(2, 1)
			layer.set_cell(Vector2i(x, y), 44, atlas)

func _platform(layer: TileMapLayer, x: int, y: int, width: int) -> void:
	for column in range(width):
		var atlas := Vector2i(7, 0)
		if column == 0:
			atlas = Vector2i(6, 0)
		elif column == width - 1:
			atlas = Vector2i(0, 1)
		layer.set_cell(Vector2i(x + column, y), 55, atlas)

func _area(node_name: String, group: String, center: Vector2, size: Vector2) -> void:
	var area := Area2D.new()
	area.name = node_name
	area.position = center
	area.collision_layer = 0
	area.collision_mask = 4
	area.add_to_group(group, true)
	room.add_child(area)
	area.owner = room
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	shape.shape = rectangle
	area.add_child(shape)
	shape.owner = room

func _build() -> void:
	room = Node2D.new()
	room.name = "Room007Test"
	room.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	room.set_meta("room_number", 7)
	room.set_meta("room_size", Vector2i(320, 176))
	root.add_child(room)
	var solid := _layer("Solid", "res://tilesets/library_all/classified/20_Solid_实体地形.tres", 0)
	var one_way := _layer("OneWay", "res://tilesets/library_all/bubbles_grid8/30_OneWay_单向平台.tres", 2)
	var ladder := _layer("Climb", "res://tilesets/library_all/vines_foreground/40_Climb_梯子.tres", -1)
	var water := _layer("Liquids", "res://tilesets/library_all/classified/50_Liquids_液体.tres", 4)
	var decor := _layer("Decor", "res://tilesets/library_all/classified/10_装饰_前后景共用.tres", -3)
	# Closed perimeter and a shallow, solid-bottomed pool. Every tile is editable.
	_terrain(solid, Vector2i(0, 0), Vector2i(40, 1))
	_terrain(solid, Vector2i(0, 1), Vector2i(1, 21))
	_terrain(solid, Vector2i(39, 1), Vector2i(1, 21))
	_terrain(solid, Vector2i(1, 19), Vector2i(33, 3))
	_terrain(solid, Vector2i(34, 21), Vector2i(4, 1))
	_terrain(solid, Vector2i(38, 19), Vector2i(1, 3))
	# 8 / 16 / 24 pixel rises: comfortably below the normal slime's jump apex.
	_terrain(solid, Vector2i(9, 18), Vector2i(3, 1))
	_terrain(solid, Vector2i(12, 17), Vector2i(3, 2))
	_terrain(solid, Vector2i(15, 16), Vector2i(3, 3))
	_platform(one_way, 20, 14, 4)
	_platform(one_way, 30, 14, 4)
	# Scene tiles keep the existing top-contact / two-second burst behavior.
	one_way.set_cell(Vector2i(25, 14), 6000, Vector2i.ZERO)
	one_way.set_cell(Vector2i(27, 14), 6001, Vector2i.ZERO)
	for y in range(14, 19):
		ladder.set_cell(Vector2i(32, y), 58, Vector2i.ZERO)
	for y in range(19, 21):
		for x in range(34, 38):
			water.set_cell(Vector2i(x, y), 61, Vector2i(1, 0 if y == 19 else 1))
	for cell in [Vector2i(5, 18), Vector2i(7, 18), Vector2i(19, 18), Vector2i(29, 18)]:
		decor.set_cell(cell, 21, Vector2i(5, 0))
	decor.set_cell(Vector2i(6, 18), 21, Vector2i(0, 0))
	decor.set_cell(Vector2i(18, 18), 21, Vector2i(1, 1))
	decor.set_cell(Vector2i(38, 18), 21, Vector2i(7, 0))
	# These groups are consumed by the gameplay environment sensor.
	_area("Water", "slime_water", Vector2(288, 160), Vector2(32, 16))
	_area("Ladder", "slime_climbable", Vector2(260, 132), Vector2(10, 48))
	var spawn := Marker2D.new()
	spawn.name = "Spawn"
	spawn.position = Vector2(28, 152)
	room.add_child(spawn)
	spawn.owner = room
	var packed := PackedScene.new()
	var error := packed.pack(room)
	if error == OK:
		error = ResourceSaver.save(packed, OUTPUT)
	print("ROOM_007_BUILD ", error_string(error))
	quit(0 if error == OK else 1)
