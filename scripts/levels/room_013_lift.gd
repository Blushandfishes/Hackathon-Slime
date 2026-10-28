extends Node2D
## The original lever lifts the original four metal tiles as one collision body.

signal activated()
signal surfaced()

const PLATFORM_CELLS: Array[Vector2i] = [Vector2i(185, 41), Vector2i(186, 41), Vector2i(187, 41), Vector2i(188, 41)]
const LEVER_CELL := Vector2i(195, 36)
const SUBMERGED_Y := 153.5
const SURFACED_Y := 143.0
const LEVER_ON = preload("res://assets/tiles/vol2/native/gadgets/lever_on.png")

@export_range(0.1, 10.0, 0.1) var rise_seconds := 2.0
var triggered := false
var is_raised := false
var raise_progress := 0.0
var _configured := false
var _paused := false

@onready var platform: AnimatableBody2D = $Platform


func _ready() -> void:
	$Lever.body_entered.connect(_on_lever_body_entered)


func setup(world: Node2D) -> void:
	if _configured:
		return
	var one_way := world.get_node("30_OneWay_单向平台") as TileMapLayer
	var marks := world.get_node("70_Interactables_交互标记") as TileMapLayer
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


func _on_lever_body_entered(body: Node2D) -> void:
	if body.has_method("set_dimension") and body.dimension == 2:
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
