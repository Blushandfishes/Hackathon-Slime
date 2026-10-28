extends "res://tools/build_material_details.gd"
## Add a scene tile so every painted bubble owns its own timer and animation.

const SOURCE_ID: int = 6000
const MANIFEST_PATH: String = "res://data/blue_water_bubble_manifest.json"
const FRAMES_PATH: String = "res://assets/platforms/bubbles/blue_water01/blue_water01_frames.tres"
const PLATFORM_PATH: String = "res://scenes/platforms/blue_water_bubble.tscn"
const OUTPUT_PATH: String = "res://assets/tiles/tilesets/library_all/bubbles/30_OneWay_单向平台.tres"
const SOURCE_NAME: String = "Graksyn / 04-Blue_Water01 / 泡泡平台（踩踏2秒爆裂）"
var _bubble_id: int = SOURCE_ID
var _bubble_manifest: String = MANIFEST_PATH
var _bubble_frames: String = FRAMES_PATH
var _bubble_scene: String = PLATFORM_PATH
var _bubble_output: String = OUTPUT_PATH
var _bubble_name: String = SOURCE_NAME
var _bubble_report: String = "res://docs/blue_water_bubble_build.json"
var _bubble_standalone: String = "res://assets/tiles/tilesets/bubbles/30_OneWay_单向平台.tres"


func _run() -> void:
	if "--slowdevelopment" in OS.get_cmdline_user_args():
		_bubble_id = 6001
		_bubble_manifest = "res://data/slowdevelopment_bubble_manifest.json"
		_bubble_frames = "res://assets/platforms/bubbles/slowdevelopment/slowdevelopment_frames.tres"
		_bubble_scene = "res://scenes/platforms/slowdevelopment_bubble.tscn"
		_bubble_output = "res://assets/tiles/tilesets/library_all/bubbles_slowdevelopment/30_OneWay_单向平台.tres"
		_bubble_name = "SlowDevelopment / Bubble / 泡泡平台（8×8·踩踏2秒爆裂）"
		_bubble_report = "res://docs/slowdevelopment_bubble_build.json"
		_bubble_standalone = "res://assets/tiles/tilesets/bubbles/slowdevelopment/30_OneWay_单向平台.tres"
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_bubble_manifest))
	var sheet: Texture2D = load(str(manifest["texture"])) as Texture2D
	if sheet == null:
		push_error("Bubble sheet has not imported yet")
		quit(1)
		return
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation("default")
	for animation: Dictionary in manifest["animations"]:
		var name: StringName = StringName(str(animation["name"]))
		frames.add_animation(name)
		frames.set_animation_speed(name, float(animation["fps"]))
		frames.set_animation_loop(name, bool(animation["loop"]))
		for raw_index: Variant in animation["frames"]:
			var spec: Dictionary = manifest["frames"][int(raw_index)]
			var rect: Array = spec["region"]
			var texture: AtlasTexture = AtlasTexture.new()
			texture.atlas = load(str(spec.get("texture", manifest["texture"]))) as Texture2D
			texture.region = Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
			frames.add_frame(name, texture, float(spec["duration_seconds"]) * float(animation["fps"]))
	if ResourceSaver.save(frames, _bubble_frames) != OK:
		push_error("Cannot save bubble animation frames")
		quit(1)
		return
	var platform: PackedScene = load(_bubble_scene) as PackedScene
	var packed: PackedScene = load(ACTIVE_SCENE) as PackedScene
	if platform == null or packed == null:
		push_error("Cannot load bubble platform or whitebox")
		quit(1)
		return
	var scene: Node = packed.instantiate()
	var layer: TileMapLayer = scene.get_node("30_OneWay_单向平台") as TileMapLayer
	var original: TileSet = layer.tile_set
	var original_sha: String = FileAccess.get_sha256(original.resource_path)
	var merged: TileSet = _copy_external(original)
	if merged.has_source(_bubble_id):
		push_error("Bubble source already exists; refusing to overwrite it")
		scene.free()
		quit(1)
		return
	var collection: TileSetScenesCollectionSource = TileSetScenesCollectionSource.new()
	collection.resource_name = _bubble_name
	collection.create_scene_tile(platform, 0)
	collection.set_scene_tile_display_placeholder(0, false)
	merged.add_source(collection, _bubble_id)
	var pattern: TileMapPattern = TileMapPattern.new()
	pattern.resource_name = _bubble_name
	pattern.set_cell(Vector2i.ZERO, _bubble_id, Vector2i.ZERO, 0)
	merged.add_pattern(pattern)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_bubble_output.get_base_dir()))
	var saved: TileSet = _save_reload(merged, _bubble_output)
	if saved != null:
		_compare_sources(saved, original, 0, 0, "Existing one-way platforms")
		_compare_patterns(saved, original, 0, 0, "Existing platform patterns")
		var saved_collection: TileSetScenesCollectionSource = saved.get_source(_bubble_id) as TileSetScenesCollectionSource
		if saved_collection == null or saved_collection.get_scene_tile_scene(0).resource_path != _bubble_scene:
			_errors.append("Saved scene tile lost its platform scene")
	if original_sha != FileAccess.get_sha256(original.resource_path):
		_errors.append("Original platform library was changed")
	# Reusable pack containing only the interactive bubble.
	var standalone: TileSet = _make_adve({"key": "30_OneWay_单向平台", "behavior": "oneway", "groups": []}, original)
	standalone.resource_name = _bubble_name
	var standalone_collection: TileSetScenesCollectionSource = collection.duplicate(true) as TileSetScenesCollectionSource
	standalone_collection.set_scene_tile_scene(0, platform)
	standalone.add_source(standalone_collection, _bubble_id)
	standalone.add_pattern(pattern.duplicate(true) as TileMapPattern)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_bubble_standalone.get_base_dir()))
	_save_reload(standalone, _bubble_standalone)
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "source_id": _bubble_id, "scene_tile_id": 0, "library_path": _bubble_output, "platform_scene": _bubble_scene, "native_frame_size": manifest["native_frame_size"], "world_display_size": [8, 8], "spawn_frames": frames.get_frame_count("spawn") if frames.has_animation("spawn") else 0, "idle_frames": frames.get_frame_count("idle"), "pop_frames": frames.get_frame_count("pop"), "idle_fps": frames.get_animation_speed("idle"), "pop_fps": frames.get_animation_speed("pop"), "delay_seconds": 2.0, "original_sources_preserved": original.get_source_count(), "original_patterns_preserved": original.get_patterns_count(), "errors": _errors}
	var file: FileAccess = FileAccess.open(_bubble_report, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	for error: String in _errors:
		push_error(error)
	scene.free()
	print("Bubble import: %s / %s" % [_bubble_name, report["status"]])
	quit(0 if _errors.is_empty() else 1)
