extends RefCounted
## Add visual-only animal animation choices to the dedicated animal palette.

const CATEGORY: String = "40_animals_动物"
const MOUSE_ROOT: String = "res://assets/animals/mouse/round_flip_16x16"
const SCENE_ROOT: String = "res://scenes/animals/palette"
const MOUSE_STATIC_ID: int = 6200
const MOUSE_ANIMATED_ID: int = 6201
const SNAKE_SCENES_ID: int = 6300


static func add_to_palette(target: TileSet) -> Dictionary:
	var report: Dictionary = {"errors": [], "mouse_static_tiles": 0, "mouse_animation_frames": 0, "snake_clips": [], "source_ids": [MOUSE_STATIC_ID, MOUSE_ANIMATED_ID, SNAKE_SCENES_ID]}
	var errors: Array = report["errors"]
	if target == null:
		errors.append("Animal animation palette requires a TileSet")
		return report
	for source_id: int in report["source_ids"]:
		if target.has_source(source_id):
			errors.append("Animal animation source already exists: %d" % source_id)
	if not errors.is_empty():
		return report
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOUSE_ROOT + "/palette_manifest.json"))
	if not manifest is Dictionary or int(manifest.get("frame_count", 0)) != 4 or not manifest.get("gif_frames_pixel_identical_to_source_pngs", false):
		errors.append("Missing or invalid verified mouse animation manifest")
		return report
	var mouse_texture: Texture2D = load(str(manifest["atlas"])) as Texture2D
	if mouse_texture == null or mouse_texture.get_size() != Vector2(64, 16):
		errors.append("Mouse palette texture must be imported at 64x16")
		return report
	for frame: Dictionary in manifest["frames"]:
		if int(frame["duration_ms"]) != 250:
			errors.append("Mouse source timing changed; refusing a guessed frame rate")
			return report
	_ensure_custom_schema(target)
	var mouse_static: TileSetAtlasSource = TileSetAtlasSource.new()
	mouse_static.resource_name = "鼠鼠 / 翻转关键帧 / 四个静态姿态"
	mouse_static.texture = mouse_texture
	mouse_static.texture_region_size = Vector2i(16, 16)
	target.add_source(mouse_static, MOUSE_STATIC_ID)
	var labels: Array[String] = ["正面0度", "头顶90度", "倒置180度", "腹底270度"]
	for index: int in range(4):
		var coords: Vector2i = Vector2i(index, 0)
		mouse_static.create_tile(coords)
		_set_metadata(mouse_static.get_tile_data(coords, 0), "mouse/round_flip/frame_%d" % index, "鼠鼠 / " + labels[index], "animal_pose", "mouse")
		_add_pattern(target, "鼠鼠 / 静态 / " + labels[index], MOUSE_STATIC_ID, coords, 0)
	report["mouse_static_tiles"] = 4
	var mouse_animation: TileSetAtlasSource = TileSetAtlasSource.new()
	mouse_animation.resource_name = "鼠鼠 / 上下翻转动画 / 原GIF四帧·4FPS循环"
	mouse_animation.texture = mouse_texture
	mouse_animation.texture_region_size = Vector2i(16, 16)
	target.add_source(mouse_animation, MOUSE_ANIMATED_ID)
	mouse_animation.create_tile(Vector2i.ZERO)
	mouse_animation.set_tile_animation_columns(Vector2i.ZERO, 4)
	mouse_animation.set_tile_animation_frames_count(Vector2i.ZERO, 4)
	mouse_animation.set_tile_animation_speed(Vector2i.ZERO, 4.0)
	for index: int in range(4):
		mouse_animation.set_tile_animation_frame_duration(Vector2i.ZERO, index, 1.0)
	_set_metadata(mouse_animation.get_tile_data(Vector2i.ZERO, 0), "mouse/round_flip/animated", "鼠鼠 / 上下翻转动画", "animal_animation", "mouse")
	_add_pattern(target, "鼠鼠 / 上下翻转动画 / 4FPS循环", MOUSE_ANIMATED_ID, Vector2i.ZERO, 0)
	report["mouse_animation_frames"] = 4
	var mkdir_error: Error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCENE_ROOT))
	if mkdir_error != OK:
		errors.append("Cannot create animal animation scene directory: %s" % error_string(mkdir_error))
		return report
	var snake_source: TileSetScenesCollectionSource = TileSetScenesCollectionSource.new()
	snake_source.resource_name = "Snake / 动画与姿态 / 16和32像素原始资源·20段"
	target.add_source(snake_source, SNAKE_SCENES_ID)
	var scene_id: int = 0
	for size: int in [16, 32]:
		for heads: bool in [false, true]:
			var frames_path: String = "res://assets/animals/Snake/stone_snake_%sframes_%d.tres" % ["head_" if heads else "", size]
			var frames: SpriteFrames = load(frames_path) as SpriteFrames
			if frames == null:
				errors.append("Cannot load Snake animation resource: " + frames_path)
				continue
			for animation: StringName in frames.get_animation_names():
				var scene_path: String = "%s/Snake_%d_%s.tscn" % [SCENE_ROOT, size, animation]
				var node: Node2D = Node2D.new()
				node.name = "Snake_%d_%s" % [size, animation]
				node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				node.set_meta("category", CATEGORY)
				node.set_meta("animation", str(animation))
				node.set_meta("source_pixel_size", size)
				var sprite: AnimatedSprite2D = AnimatedSprite2D.new()
				sprite.name = "AnimatedSprite2D"
				sprite.sprite_frames = frames
				sprite.animation = animation
				sprite.autoplay = animation
				sprite.scale = Vector2.ONE * (16.0 / float(size))
				if not heads:
					sprite.centered = false
					sprite.position = Vector2(-8, -8)
				node.add_child(sprite)
				sprite.owner = node
				var packed: PackedScene = PackedScene.new()
				var pack_error: Error = packed.pack(node)
				node.free()
				if pack_error != OK or ResourceSaver.save(packed, scene_path) != OK:
					errors.append("Cannot save Snake palette scene: " + scene_path)
					continue
				var saved: PackedScene = ResourceLoader.load(scene_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
				if saved == null:
					errors.append("Cannot reload Snake palette scene: " + scene_path)
					continue
				snake_source.create_scene_tile(saved, scene_id)
				var label: String = "Snake / %d像素 / %s" % [size, _clip_label(str(animation))]
				_add_pattern(target, label, SNAKE_SCENES_ID, Vector2i.ZERO, scene_id)
				report["snake_clips"].append({"scene_id": scene_id, "scene": scene_path, "frames_resource": frames_path, "animation": str(animation), "frames": frames.get_frame_count(animation), "fps": frames.get_animation_speed(animation), "loop": frames.get_animation_loop(animation), "source_pixel_size": size, "sprite_scale": 16.0 / float(size), "label": label})
				scene_id += 1
	if scene_id != 20:
		errors.append("Expected 20 Snake animation clips, generated %d" % scene_id)
	return report


static func _ensure_custom_schema(target: TileSet) -> void:
	for field: String in ["asset_key", "display_name", "category", "behavior", "pack"]:
		var found: bool = false
		for index: int in range(target.get_custom_data_layers_count()):
			if target.get_custom_data_layer_name(index) == field:
				found = true
				break
		if not found:
			var index: int = target.get_custom_data_layers_count()
			target.add_custom_data_layer()
			target.set_custom_data_layer_name(index, field)
			target.set_custom_data_layer_type(index, TYPE_STRING)


static func _set_metadata(data: TileData, key: String, label: String, behavior: String, pack_name: String) -> void:
	data.set_custom_data("asset_key", key)
	data.set_custom_data("display_name", label)
	data.set_custom_data("category", CATEGORY)
	data.set_custom_data("behavior", behavior)
	data.set_custom_data("pack", pack_name)


static func _add_pattern(target: TileSet, label: String, source_id: int, coords: Vector2i, alternative: int) -> void:
	var pattern: TileMapPattern = TileMapPattern.new()
	pattern.resource_name = label
	pattern.set_cell(Vector2i.ZERO, source_id, coords, alternative)
	target.add_pattern(pattern)


static func _clip_label(animation: String) -> String:
	var labels: Dictionary = {"coiled_idle": "青眼盘绕", "coiled_red_idle": "红眼盘绕", "straight_idle": "青眼直线", "red_idle": "红眼直线", "uncoil": "展开动画", "eye_to_red": "青眼变红眼", "head_down_eye_to_red": "向下蛇头变红眼", "head_left_eye_to_red": "向左蛇头变红眼", "head_right_eye_to_red": "向右蛇头变红眼", "head_up_eye_to_red": "向上蛇头变红眼"}
	return str(labels.get(animation, animation)) + " / " + animation
