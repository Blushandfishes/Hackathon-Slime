@tool
extends Node2D
## Reusable whole-image mural; its size is expressed in world-grid cells.

@export_group("壁画")
@export var artwork: Texture2D:
	set(value):
		artwork = value
		_refresh_artwork()
@export var footprint_cells: Vector2i = Vector2i(6, 6):
	set(value):
		footprint_cells = Vector2i(maxi(value.x, 1), maxi(value.y, 1))
		_refresh_artwork()
@export_range(1, 64, 1, "or_greater") var world_tile_size_px: int = 8:
	set(value):
		world_tile_size_px = maxi(value, 1)
		_refresh_artwork()
@export var preserve_aspect: bool = true:
	set(value):
		preserve_aspect = value
		_refresh_artwork()
@export var show_editor_footprint: bool = false:
	set(value):
		show_editor_footprint = value
		queue_redraw()


func _ready() -> void:
	_refresh_artwork()


func get_footprint_size() -> Vector2:
	return Vector2(footprint_cells) * float(world_tile_size_px)


func _refresh_artwork() -> void:
	var sprite: Sprite2D = get_node_or_null("Artwork") as Sprite2D
	if sprite == null:
		return
	sprite.texture = artwork
	sprite.centered = false
	sprite.visible = artwork != null
	if artwork != null:
		var source_size: Vector2 = artwork.get_size()
		if source_size.x > 0 and source_size.y > 0:
			var target_size: Vector2 = get_footprint_size()
			var fitted_scale: Vector2 = target_size / source_size
			if preserve_aspect:
				fitted_scale = Vector2.ONE * minf(fitted_scale.x, fitted_scale.y)
			sprite.scale = fitted_scale
			sprite.position = (target_size - source_size * fitted_scale) * 0.5
	queue_redraw()
	if is_inside_tree() and Engine.is_editor_hint():
		update_configuration_warnings()


func _draw() -> void:
	if Engine.is_editor_hint() and show_editor_footprint:
		draw_rect(Rect2(Vector2.ZERO, get_footprint_size()), Color(0.92, 0.72, 0.28, 0.7), false, 0.5)


func _get_configuration_warnings() -> PackedStringArray:
	if artwork == null:
		return PackedStringArray(["请在 Artwork 中指定壁画图片。"])
	return PackedStringArray()
