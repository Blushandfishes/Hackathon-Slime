extends Node2D
## The short soil plugs in room 001 break independently; stone remains solid.

const SOIL_KEY := "分类/20_Solid_实体地形/vol2/terrain/sky_left.png"
const ROOM_CELLS := Rect2i(0, 0, 40, 22)
const PLUG_SCRIPT = preload("res://scripts/levels/rooms/room_017/room_017_breakable.gd")

var groups: Array[Node2D] = []
var _configured := false


func _ready() -> void:
	if not Engine.is_editor_hint():
		call_deferred("setup", get_parent())


func setup(world: Node2D) -> void:
	if _configured:
		return
	var solid := world.get_node("20_Solid_实体地形") as TileMapLayer
	var remaining: Dictionary = {}
	for cell in solid.get_used_cells():
		if not ROOM_CELLS.has_point(cell):
			continue
		var data := solid.get_cell_tile_data(cell)
		if data != null and data.get_custom_data("asset_key") == SOIL_KEY:
			remaining[cell] = true
	# Four-neighbor groups are only short 2-cell or 4-cell plugs in this room.
	while not remaining.is_empty():
		var first: Vector2i = remaining.keys()[0]
		var pending: Array[Vector2i] = [first]
		var minimum := first
		var maximum := first
		remaining.erase(first)
		while not pending.is_empty():
			var cell: Vector2i = pending.pop_back()
			minimum = minimum.min(cell)
			maximum = maximum.max(cell)
			for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var neighbor: Vector2i = cell + offset
				if remaining.has(neighbor):
					remaining.erase(neighbor)
					pending.append(neighbor)
		var plug := PLUG_SCRIPT.new()
		plug.name = "SoilPlug%02d" % groups.size()
		plug.expected_asset_key = SOIL_KEY
		plug.blockage_cells = Rect2i(minimum, maximum - minimum + Vector2i.ONE)
		plug.debris_light = Color("e3d9bf")
		plug.debris_dark = Color("9c8c72")
		add_child(plug)
		plug.setup(world)
		groups.append(plug)
	_configured = true


func explode(origin: Vector2, radius: float) -> void:
	for plug in groups:
		plug.explode(origin, radius)


func set_paused(paused: bool) -> void:
	for plug in groups:
		plug.set_paused(paused)
