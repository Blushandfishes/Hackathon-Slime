extends Node2D
## Keep painted poses, then propagate each room-004 chain's existing wave.

signal status_changed()

const ROOM := Rect2i(120, 0, 40, 22)
const MOUSE_SOURCES: Array[int] = [6200, 6201]
const SHEET = preload("res://assets/animals/mouse/round_flip_16x16/palette_16.png")
const FRAME_COUNT := 4
const FPS := 4.0

@export_range(0.5, 8.0, 0.1) var motion_period := 2.0
@export_range(0.0, 32.0, 1.0) var motion_amplitude := 16.0
var groups: Array[Dictionary] = []
var mice: Array[Dictionary] = []
var elapsed := 0.0
var frozen := false
var auto_step := true
var mouse_count := 0
var setup_error := ""
var _animals: TileMapLayer
var _solid: TileMapLayer
var _by_cell: Dictionary = {}


func setup(world: Node) -> bool:
	_animals = world.get_node_or_null("40_animals_动物") as TileMapLayer
	_solid = world.get_node_or_null("20_Solid_实体地形") as TileMapLayer
	if _animals == null or _animals.tile_set == null:
		setup_error = "找不到动物图层。"
		return false
	for cell: Vector2i in _animals.get_used_cells():
		var source_id := _animals.get_cell_source_id(cell)
		if not ROOM.has_point(cell) or source_id not in MOUSE_SOURCES:
			continue
		var atlas := _animals.get_cell_atlas_coords(cell)
		var initial_frame := clampi(atlas.x, 0, FRAME_COUNT - 1)
		var alternative := _animals.get_cell_alternative_tile(cell)
		var sprite := Sprite2D.new()
		sprite.name = "Mouse_%d_%d" % [cell.x, cell.y]
		var texture := AtlasTexture.new()
		texture.atlas = SHEET
		texture.region = Rect2(initial_frame * 16, 0, 16, 16)
		sprite.texture = texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var basis_x := Vector2.RIGHT
		var basis_y := Vector2.DOWN
		if alternative & TileSetAtlasSource.TRANSFORM_TRANSPOSE:
			basis_x = Vector2.DOWN
			basis_y = Vector2.RIGHT
		if alternative & TileSetAtlasSource.TRANSFORM_FLIP_H:
			basis_x.x = -basis_x.x
			basis_y.x = -basis_y.x
		if alternative & TileSetAtlasSource.TRANSFORM_FLIP_V:
			basis_x.y = -basis_x.y
			basis_y.y = -basis_y.y
		var base_transform := _animals.transform * Transform2D(basis_x, basis_y, _animals.map_to_local(cell))
		sprite.transform = base_transform
		var entry := {"cell": cell, "source_id": source_id, "atlas": atlas, "alternative": alternative, "initial_frame": initial_frame, "sprite": sprite, "group_index": -1, "base_transform": base_transform, "frame": initial_frame}
		var minimum_y := cell.y
		var maximum_y := cell.y
		while _column_is_open(Vector2i(cell.x, minimum_y - 1)):
			minimum_y -= 1
		while _column_is_open(Vector2i(cell.x, maximum_y + 1)):
			maximum_y += 1
		entry["minimum_y"] = minimum_y
		entry["maximum_y"] = maximum_y
		mice.append(entry)
		_by_cell[cell] = entry
	mouse_count = mice.size()
	if mouse_count == 0:
		setup_error = "004房间还没有摆放鼠鼠。请选择初始帧后放到动物图层。"
		return false
	_make_groups()
	for cell: Vector2i in _by_cell:
		_animals.erase_cell(cell)
	reset_test()
	return true


func _column_is_open(cell: Vector2i) -> bool:
	if not ROOM.has_point(cell):
		return false
	if _solid == null or _solid.tile_set == null:
		return true
	var center := _animals.to_global(_animals.map_to_local(cell))
	var solid_cell := _solid.local_to_map(_solid.to_local(center))
	return _solid.get_cell_source_id(solid_cell) == -1


func _make_groups() -> void:
	var remaining := _by_cell.duplicate()
	var ordered: Array = remaining.keys()
	ordered.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y if a.y != b.y else a.x < b.x)
	for first: Vector2i in ordered:
		if not remaining.has(first):
			continue
		var cells: Array[Vector2i] = []
		var queue: Array[Vector2i] = [first]
		remaining.erase(first)
		var cursor := 0
		while cursor < queue.size():
			var cell := queue[cursor]
			cursor += 1
			cells.append(cell)
			for dx: int in [-1, 1]:
				for dy: int in [-1, 0, 1]:
					var neighbor := cell + Vector2i(dx, dy)
					if remaining.has(neighbor):
						remaining.erase(neighbor)
						queue.append(neighbor)
		cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x if a.x != b.x else a.y < b.y)
		var node := Node2D.new()
		node.name = "MouseChain_%02d" % (groups.size() + 1)
		node.z_index = _animals.z_index
		node.modulate = _animals.modulate * _animals.self_modulate
		node.visible = _animals.visible
		add_child(node)
		var group: Dictionary = {"cells": cells, "node": node, "sprites": [], "initial_frames": [], "up_amplitude": motion_amplitude, "down_amplitude": motion_amplitude, "motion_mode": "bob"}
		_infer_wave(group)
		for cell: Vector2i in cells:
			var entry: Dictionary = _by_cell[cell]
			entry["group_index"] = groups.size()
			node.add_child(entry["sprite"])
			group["sprites"].append(entry["sprite"])
			group["initial_frames"].append(entry["initial_frame"])
		groups.append(group)


func _infer_wave(group: Dictionary) -> void:
	var cells: Array[Vector2i] = group["cells"]
	var minimum_y := cells[0].y
	var maximum_y := cells[0].y
	var origin_x := cells[0].x
	var columns: Dictionary = {}
	for cell: Vector2i in cells:
		minimum_y = mini(minimum_y, cell.y)
		maximum_y = maxi(maximum_y, cell.y)
		columns[cell.x] = true
	var span := maximum_y - minimum_y
	if span > 0 and columns.size() == cells.size():
		for cell: Vector2i in cells:
			if cell.y == minimum_y:
				origin_x = cell.x
				break
		var exact_wave := true
		for cell: Vector2i in cells:
			var phase := posmod(cell.x - origin_x, span * 2)
			var predicted := minimum_y + mini(phase, span * 2 - phase)
			if predicted != cell.y:
				exact_wave = false
				break
		if exact_wave:
			group["motion_mode"] = "wave"
			group["wave_min_y"] = minimum_y
			group["wave_max_y"] = maximum_y
			group["origin_x"] = origin_x
			group["span_cells"] = span
			return
	# Unshaped horizontal chains still move as a joined strip, inside this room.
	var world_cell := Vector2(_animals.tile_set.tile_size) * _animals.scale.abs()
	group["up_amplitude"] = minf(motion_amplitude, (minimum_y - ROOM.position.y) * world_cell.y)
	group["down_amplitude"] = minf(motion_amplitude, (ROOM.end.y - 1 - maximum_y) * world_cell.y)
	for cell: Vector2i in cells:
		var entry: Dictionary = _by_cell[cell]
		group["up_amplitude"] = minf(float(group["up_amplitude"]), (cell.y - int(entry["minimum_y"])) * world_cell.y)
		group["down_amplitude"] = minf(float(group["down_amplitude"]), (int(entry["maximum_y"]) - cell.y) * world_cell.y)


func _physics_process(delta: float) -> void:
	if auto_step:
		advance(delta)


func advance(delta: float) -> void:
	if frozen or delta <= 0.0 or mice.is_empty():
		return
	elapsed += delta
	_apply_time()


func _apply_time() -> void:
	var frame_step := floori((elapsed + 0.00000001) * FPS)
	for group: Dictionary in groups:
		var node: Node2D = group["node"]
		if str(group["motion_mode"]) == "bob":
			var wave := -sin(TAU * elapsed / motion_period)
			var amplitude: float = group["up_amplitude"] if wave < 0.0 else group["down_amplitude"]
			node.position.y = roundf(wave * amplitude)
		else:
			node.position = Vector2.ZERO
	for entry: Dictionary in mice:
		var sprite: Sprite2D = entry["sprite"]
		var base_transform: Transform2D = entry["base_transform"]
		var group: Dictionary = groups[int(entry["group_index"])]
		if str(group["motion_mode"]) == "wave":
			var cell: Vector2i = entry["cell"]
			var span: float = float(group["span_cells"])
			var phase := fposmod(float(cell.x - int(group["origin_x"])) + elapsed * span * 2.0 / motion_period, span * 2.0)
			var target_y := float(group["wave_min_y"]) + minf(phase, span * 2.0 - phase)
			target_y = clampf(target_y, float(entry["minimum_y"]), float(entry["maximum_y"]))
			var local_offset := Vector2(0, (target_y - cell.y) * _animals.tile_set.tile_size.y)
			var world_offset := _animals.transform.basis_xform(local_offset)
			sprite.position = base_transform.origin + world_offset.round()
		else:
			sprite.transform = base_transform
		var frame_index := (int(entry["initial_frame"]) + frame_step) % FRAME_COUNT
		var texture := sprite.texture as AtlasTexture
		texture.region = Rect2(frame_index * 16, 0, 16, 16)
		entry["frame"] = frame_index


func freeze() -> void:
	if frozen:
		return
	frozen = true
	status_changed.emit()


func resume() -> void:
	if not frozen:
		return
	frozen = false
	status_changed.emit()


func toggle_pause() -> void:
	if frozen:
		resume()
	else:
		freeze()


func reset_test() -> void:
	elapsed = 0.0
	frozen = false
	_apply_time()
	status_changed.emit()


func handle_key(event: InputEventKey) -> bool:
	if not event.pressed or event.echo:
		return false
	var code := event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	match code:
		KEY_Q:
			toggle_pause()
		KEY_R:
			reset_test()
		_:
			return false
	return true
