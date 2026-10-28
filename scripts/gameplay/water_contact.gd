extends RefCounted
## Test the swept collision body, not the sprite or a submerged center point.
## Tile liquid cells and explicit slime_water areas both include their surface.

var _world: WeakRef
var _liquid_layers: Array[TileMapLayer] = []


func setup(world: Node) -> void:
	_world = weakref(world)
	_liquid_layers.clear()
	_collect_layers(world)


func _collect_layers(node: Node) -> void:
	if node is TileMapLayer and (String(node.name).begins_with("50_Liquids") or node.name == &"Liquids"):
		_liquid_layers.append(node as TileMapLayer)
	for child: Node in node.get_children():
		_collect_layers(child)


func touches_water(from_feet: Vector2, to_feet: Vector2, half_width: float = 3.75, height: float = 7.5) -> bool:
	var world: Node = _world.get_ref() if _world != null else null
	if world == null or not world.is_inside_tree():
		return false
	var minimum := from_feet.min(to_feet) - Vector2(half_width, height)
	var maximum := from_feet.max(to_feet) + Vector2(half_width, 0)
	var sweep := Rect2(minimum, maximum - minimum)
	for layer: TileMapLayer in _liquid_layers:
		if not is_instance_valid(layer) or not layer.is_inside_tree() or not layer.enabled or layer.tile_set == null:
			continue
		# Restrict reads to the cells crossed this frame, including exact cell edges.
		var local_sweep: Rect2 = layer.global_transform.affine_inverse() * sweep
		var first := layer.local_to_map(local_sweep.position) - Vector2i.ONE
		var last := layer.local_to_map(local_sweep.end) + Vector2i.ONE
		var cell_size := Vector2(layer.tile_set.tile_size)
		for y: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				var cell := Vector2i(x, y)
				if layer.get_cell_source_id(cell) == -1:
					continue
				var local_rect := Rect2(layer.map_to_local(cell) - cell_size * 0.5, cell_size)
				var water_rect: Rect2 = layer.global_transform * local_rect
				if _swept_body_intersects(from_feet, to_feet, water_rect, half_width, height):
					return true
	# The test room is replaced at runtime, so query its current areas instead of
	# retaining stale references to the previously instantiated water pool.
	for area: Node in world.get_tree().get_nodes_in_group("slime_water"):
		if not world.is_ancestor_of(area) or not area is Area2D:
			continue
		for child: Node in area.get_children():
			var shape := child as CollisionShape2D
			if shape == null or shape.disabled or shape.shape == null:
				continue
			var water_rect: Rect2 = shape.global_transform * shape.shape.get_rect()
			if _swept_body_intersects(from_feet, to_feet, water_rect, half_width, height):
				return true
	return false


func _swept_body_intersects(from_feet: Vector2, to_feet: Vector2, water: Rect2, half_width: float, height: float) -> bool:
	# Minkowski expansion turns the moving feet point into the actual rectangle:
	# its body extends upward from the foot anchor, hence the lower expansion.
	var lower := water.position - Vector2(half_width, 0)
	var upper := water.end + Vector2(half_width, height)
	var travel := to_feet - from_feet
	var enter := 0.0
	var leave := 1.0
	for axis: int in range(2):
		if absf(travel[axis]) < 0.000001:
			if from_feet[axis] < lower[axis] - 0.0001 or from_feet[axis] > upper[axis] + 0.0001:
				return false
			continue
		var near_time: float = (lower[axis] - from_feet[axis]) / travel[axis]
		var far_time: float = (upper[axis] - from_feet[axis]) / travel[axis]
		enter = maxf(enter, minf(near_time, far_time))
		leave = minf(leave, maxf(near_time, far_time))
		if enter > leave:
			return false
	return true
