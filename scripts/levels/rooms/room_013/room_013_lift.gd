extends Node2D
## The original lever lifts the original four metal tiles as one collision body.

signal activated()
signal surfaced()

const PLATFORM_CELLS: Array[Vector2i] = [Vector2i(185, 41), Vector2i(186, 41), Vector2i(187, 41), Vector2i(188, 41)]
const LEVER_CELL := Vector2i(195, 36)
const SUBMERGED_Y := 153.5
const SURFACED_Y := 143.0
const LEVER_ON = preload("res://assets/tiles/shadow_materials/runtime/lever_on.png")

@export_range(0.1, 10.0, 0.1) var rise_seconds := 2.0
var triggered := false
var is_raised := false
var raise_progress := 0.0
var configuration_error := ""
var _configured := false
var _paused := false

@onready var platform: AnimatableBody2D = $Platform


func _ready() -> void:
	$Lever.body_entered.connect(_on_lever_body_entered)
	if not Engine.is_editor_hint():
		call_deferred("setup", get_parent())


func setup(world: Node2D) -> void:
	if _configured:
		return
	var one_way := world.get_node("30_OneWay_单向平台") as TileMapLayer
	var marks := world.get_node("70_Interactables_交互标记") as TileMapLayer
	# Refuse to replace changed artwork with an unrelated platform or lever.
	var roles := ["metal_left", "metal_mid", "metal_right", "metal_right"]
	for index in PLATFORM_CELLS.size():
		var data := one_way.get_cell_tile_data(PLATFORM_CELLS[index])
		if data == null or not _matches_asset(data, roles[index]):
			_disable_unmatched("Room 013 platform no longer matches the four original metal tiles")
			return
	var lever_data := marks.get_cell_tile_data(LEVER_CELL)
	if lever_data == null or not _matches_asset(lever_data, "lever_off"):
		_disable_unmatched("Room 013 lever marker no longer matches the original lever")
		return
	# Replace only these runtime cells. The editable whitebox file is untouched.
	for index in PLATFORM_CELLS.size():
		var cell := PLATFORM_CELLS[index]
		var source_id := one_way.get_cell_source_id(cell)
		if source_id != -1:
			var source := one_way.tile_set.get_source(source_id) as TileSetAtlasSource
			if source != null:
				var texture := AtlasTexture.new()
				texture.atlas = source.texture
				texture.region = source.get_tile_texture_region(one_way.get_cell_atlas_coords(cell))
				platform.get_node("Tile%d" % index).texture = texture
			one_way.erase_cell(cell)
	marks.erase_cell(LEVER_CELL)
	one_way.update_internals()
	_configured = true


func _matches_asset(data: TileData, asset_name: String) -> bool:
	var key := str(data.get_custom_data("asset_key"))
	return key.ends_with("/" + asset_name) or key.ends_with("/" + asset_name + ".png")


func _disable_unmatched(message: String) -> void:
	configuration_error = message
	visible = false
	$Lever.set_deferred("monitoring", false)
	$Platform/Shape.set_deferred("disabled", true)
	push_warning(message)


func _on_lever_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D and body.get_collision_layer_value(3):
		activate()


func activate() -> void:
	if not _configured or triggered:
		return
	triggered = true
	$Lever/Visual.texture = LEVER_ON
	activated.emit()


func set_paused(paused: bool) -> void:
	_paused = paused
	if paused and is_instance_valid(platform):
		# Cancel a pending sync-to-physics transform, not just the next time step.
		platform.position = platform.position


func _physics_process(delta: float) -> void:
	if not _configured or not triggered or is_raised or _paused:
		return
	raise_progress = minf(raise_progress + delta / rise_seconds, 1.0)
	var eased := 1.0 - pow(1.0 - raise_progress, 3.0)
	platform.position.y = lerpf(SUBMERGED_Y, SURFACED_Y, eased)
	if raise_progress >= 1.0:
		is_raised = true
		surfaced.emit()
