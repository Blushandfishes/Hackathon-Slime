extends SceneTree
## Exercise both actual scene-tile sources in the active whitebox palette.

const MAIN_SCENE: String = "res://scenes/levels/main/main_levels.tscn"
const REPORT_PATH: String = "res://docs/bubble_grid_bounds_validation.json"
const SOURCE_IDS: Array[int] = [6000, 6001]
const CELLS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(2, 0)]
const EPSILON: float = 0.00001

var _errors: Array[String] = []
var _checks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_errors.append(message)
		push_error(message)


func _rect_data(rectangle: Rect2) -> Array:
	return [rectangle.position.x, rectangle.position.y, rectangle.size.x, rectangle.size.y]


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return outer.grow(EPSILON).encloses(inner)


func _sprite_rect(sprite: AnimatedSprite2D, texture: Texture2D) -> Rect2:
	var frame_size: Vector2 = texture.get_size()
	var top_left: Vector2 = sprite.offset
	if sprite.centered:
		top_left -= frame_size * 0.5
	return sprite.global_transform * Rect2(top_left, frame_size)


func _describe(bubble: StaticBody2D, cell: Vector2i, layer: TileMapLayer, source_id: int) -> Dictionary:
	var center: Vector2 = layer.to_global(layer.map_to_local(cell))
	var cell_rect: Rect2 = Rect2(center - Vector2(4, 4), Vector2(8, 8))
	var sprite: AnimatedSprite2D = bubble.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var collision: CollisionShape2D = bubble.get_node("CollisionShape2D") as CollisionShape2D
	var frames: SpriteFrames = sprite.sprite_frames
	var initial_scale: Vector2 = sprite.scale
	var frame_records: Array[Dictionary] = []
	var source: TileSetScenesCollectionSource = layer.tile_set.get_source(source_id) as TileSetScenesCollectionSource
	var scene: PackedScene = source.get_scene_tile_scene(0)
	_check(scene.get_state().get_base_scene_state() == null, "Source %d must use an independent scene" % source_id)
	_check(bubble.global_position.is_equal_approx(center), "Source %d scene instance must be centered in its map cell" % source_id)
	_check(frames != null, "Source %d must have SpriteFrames" % source_id)
	sprite.stop()
	for animation: StringName in frames.get_animation_names():
		_check(frames.get_frame_count(animation) > 0, "Source %d animation %s must contain frames" % [source_id, animation])
		sprite.animation = animation
		for frame_index: int in range(frames.get_frame_count(animation)):
			sprite.frame = frame_index
			var texture: Texture2D = frames.get_frame_texture(animation, frame_index)
			_check(texture != null, "Source %d animation %s frame %d must contain a texture" % [source_id, animation, frame_index])
			if texture == null:
				continue
			var frame_rect: Rect2 = _sprite_rect(sprite, texture)
			var inside: bool = _inside(frame_rect, cell_rect)
			_check(inside, "Source %d animation %s frame %d escapes its 8x8 cell: %s" % [source_id, animation, frame_index, frame_rect])
			_check(sprite.scale.is_equal_approx(initial_scale), "Source %d must keep one scale across animation frames" % source_id)
			frame_records.append({"animation": str(animation), "frame": frame_index, "texture_size": [texture.get_width(), texture.get_height()], "world_rect": _rect_data(frame_rect), "inside_cell": inside})
	var shape: RectangleShape2D = collision.shape as RectangleShape2D
	_check(shape != null, "Source %d platform must use the expected rectangular collision shape" % source_id)
	var collision_rect: Rect2 = Rect2()
	if shape != null:
		collision_rect = collision.global_transform * Rect2(-shape.size * 0.5, shape.size)
		_check(collision_rect.size.is_equal_approx(Vector2(4,1)), "Source %d platform must be narrowed to 4x1 world pixels" % source_id)
		_check(is_equal_approx(collision_rect.position.y,cell_rect.position.y-2.0),"Source %d platform top must sit two world pixels above the artwork cell" % source_id)
	_check(collision.one_way_collision, "Source %d collision must remain one-way" % source_id)
	_check(is_equal_approx(bubble.get("pop_delay"), 1.0), "Source %d must use the one-second countdown" % source_id)
	_check(is_equal_approx(bubble.get("respawn_delay"), 3.0), "Source %d must return after three hidden seconds" % source_id)
	var idle_texture: Texture2D = frames.get_frame_texture(&"idle", 0)
	var idle_art: Rect2 = _sprite_rect(sprite,idle_texture)
	_check(collision_rect.end.y <= idle_art.position.y-1.0+EPSILON,"Source %d collider must leave at least one clear world pixel above the artwork" % source_id)
	_check(frames.resource_path.begins_with("res://assets/platforms/bubbles/blue_water01/") or frames.resource_path.begins_with("res://assets/platforms/bubbles/slowdevelopment/"),"Source %d must retain the original artwork and animation frames" % source_id)
	var atlas: AtlasTexture = idle_texture as AtlasTexture
	return {"source_id": source_id, "cell": [cell.x, cell.y], "cell_rect": _rect_data(cell_rect), "scene": scene.resource_path, "instance_scene_path": bubble.scene_file_path, "independent_scene": scene.get_state().get_base_scene_state() == null, "sprite_frames": frames.resource_path, "sprite_frames_instance_id": frames.get_instance_id(), "idle_texture": atlas.atlas.resource_path if atlas != null else idle_texture.resource_path, "idle_pixel_hash": idle_texture.get_image().get_data().hex_encode().sha256_text(), "sprite_scale": [sprite.scale.x, sprite.scale.y], "collision_rect": _rect_data(collision_rect), "frames": frame_records}


func _run() -> void:
	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	var actual_layer: TileMapLayer = main.get_node("35_Bubbles_泡泡") as TileMapLayer
	var palette: TileSet = actual_layer.tile_set
	var palette_path: String = palette.resource_path
	_check(actual_layer.scale.is_equal_approx(Vector2(0.5, 0.5)), "Whitebox one-way layer must retain its half scale")
	_check(palette.tile_size == Vector2i(16, 16), "Active whitebox palette must retain its 16x16 cells")
	var layer: TileMapLayer = TileMapLayer.new()
	layer.name = "BubbleGridBoundsValidation"
	layer.scale = actual_layer.scale
	layer.tile_set = palette
	main.free()
	for index: int in range(SOURCE_IDS.size()):
		var source_id: int = SOURCE_IDS[index]
		_check(palette.has_source(source_id), "Active palette must contain source %d" % source_id)
		if not palette.has_source(source_id):
			continue
		var source: TileSetScenesCollectionSource = palette.get_source(source_id) as TileSetScenesCollectionSource
		_check(source != null, "Source %d must remain paintable as scene tiles" % source_id)
		if source != null:
			_check(source.has_scene_tile_id(0), "Source %d must retain scene tile ID zero" % source_id)
			layer.set_cell(CELLS[index], source_id, Vector2i.ZERO, 0)
	root.add_child(layer)
	layer.update_internals()
	await process_frame
	await physics_frame
	await process_frame
	var bubbles: Array[StaticBody2D] = []
	for child: Node in layer.get_children():
		if child is StaticBody2D:
			bubbles.append(child as StaticBody2D)
	_check(bubbles.size() == 2, "Both painted source tiles must instantiate a bubble")
	bubbles.sort_custom(func(a: StaticBody2D, b: StaticBody2D) -> bool: return a.position.x < b.position.x)
	var records: Array[Dictionary] = []
	if bubbles.size() == 2:
		for index: int in range(bubbles.size()):
			records.append(_describe(bubbles[index], CELLS[index], layer, SOURCE_IDS[index]))
		_check(records[0]["scene"] != records[1]["scene"], "The two sources must reference distinct scenes")
		_check(records[0]["sprite_frames"] != records[1]["sprite_frames"], "The two sources must reference distinct frame resources")
		_check(records[0]["sprite_frames_instance_id"] != records[1]["sprite_frames_instance_id"], "The two sources must not share the same SpriteFrames instance")
		_check(records[0]["idle_pixel_hash"] != records[1]["idle_pixel_hash"], "The two sources must display different pixels")
	var report: Dictionary = {"passed": _errors.is_empty(), "checks": _checks, "errors": _errors, "main_scene": MAIN_SCENE, "active_palette": palette_path, "world_cell_size": [8, 8], "bubbles": records}
	var file: FileAccess = FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t") + "\n")
		file.close()
	print("Bubble grid bounds: %s (%d checks, %d errors)" % ["PASS" if _errors.is_empty() else "FAIL", _checks, _errors.size()])
	layer.free()
	quit(0 if _errors.is_empty() else 1)
