extends Node2D
## One fragile wooden plug, above the permanent wooden landing in room 017.
## The original map stays editable; only this runtime plug is removed.

signal opened()

const CRATE_KEY := "分类/20_Solid_实体地形/forest/props/crate.png"
@export var blockage_cells := Rect2i(11, 53, 5, 2)
@export var expected_asset_key: String = CRATE_KEY
@export var debris_light := Color("d9a56a")
@export var debris_dark := Color("825335")

var destroyed := false
var _solid: TileMapLayer
var _cells: Array[Vector2i] = []
var _bounds: Array[Rect2] = []
var _configured := false
var _paused := false
var _dust_age := 0.0
var _dust: Array[Dictionary] = []


func _ready() -> void:
	# Sub-plugs created by Room001 receive their map explicitly in setup().
	if not Engine.is_editor_hint() and get_parent().has_node("20_Solid_实体地形"):
		call_deferred("setup", get_parent())


func setup(world: Node2D) -> void:
	if _configured:
		return
	_solid = world.get_node("20_Solid_实体地形") as TileMapLayer
	for y in range(blockage_cells.position.y, blockage_cells.end.y):
		for x in range(blockage_cells.position.x, blockage_cells.end.x):
			var cell := Vector2i(x, y)
			var data := _solid.get_cell_tile_data(cell)
			if data == null or data.get_custom_data("asset_key") != expected_asset_key:
				continue
			_cells.append(cell)
			var center := _solid.to_global(_solid.map_to_local(cell))
			var size := Vector2(_solid.tile_set.tile_size) * _solid.global_scale.abs()
			_bounds.append(Rect2(center - size * 0.5, size))
	_configured = true
	set_process(false)


func explode(origin: Vector2, radius: float) -> void:
	if not _configured or destroyed or radius <= 0.0:
		return
	# The two rows form one plug. Breaking its exposed surface collapses both
	# rows, so a normal 32-pixel TNT blast can open the full upward passage.
	for bounds in _bounds:
		var nearest := origin.clamp(bounds.position, bounds.end)
		if origin.distance_squared_to(nearest) > radius * radius:
			continue
		var ray := PhysicsRayQueryParameters2D.create(origin, bounds.get_center(), 1)
		var hit := get_world_2d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			if hit.collider != _solid:
				continue
			# Physics bodies may cover a whole tile quadrant; resolve the actual
			# surface tile just inside the hit rather than the body's quadrant ID.
			var inside: Vector2 = hit.position - hit.normal * 0.1
			var hit_cell := _solid.local_to_map(_solid.to_local(inside))
			if not _cells.has(hit_cell):
				continue
		_break_open()
		return


func _break_open() -> void:
	destroyed = true
	for index in _cells.size():
		var cell := _cells[index]
		_solid.erase_cell(cell)
		var center := to_local(_bounds[index].get_center())
		for bit in 2:
			_dust.append({
				"position": center + Vector2(bit * 3.0 - 1.5, 0),
				"velocity": Vector2((index % 5 - 2) * 12.0 + bit * 8.0 - 4.0, -32.0 - (index % 3) * 8.0),
				"color": debris_light if bit == 0 else debris_dark,
			})
	# Flush collision removal before the same explosion starts the player's blast.
	_solid.update_internals()
	set_process(true)
	queue_redraw()
	opened.emit()


func set_paused(paused: bool) -> void:
	_paused = paused


func _process(delta: float) -> void:
	if _paused:
		return
	_dust_age += delta
	for bit in _dust:
		bit.velocity.y += 140.0 * delta
		bit.position += bit.velocity * delta
	if _dust_age >= 0.65:
		_dust.clear()
		set_process(false)
	queue_redraw()


func _draw() -> void:
	for bit in _dust:
		var color: Color = bit.color
		color.a = maxf(1.0 - _dust_age / 0.65, 0.0)
		draw_rect(Rect2(Vector2(bit.position).round(), Vector2(2, 1)), color)
