extends "res://tools/build_material_details.gd"
## Import the supplied visual assets and modules, without adding creature behavior.

const SNAKE_ROOT: String = "res://assets/animals/Snake"
const SNAKE_LIBRARY: String = "res://assets/tiles/tilesets/library_all/Snake/70_Interactables_交互标记.tres"
const SNAKE_STANDALONE: String = "res://assets/tiles/tilesets/animals/Snake/70_Animals_Snake.tres"


func _run() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/snake_manifest.json"))
	if not parsed is Dictionary:
		push_error("Stone snake manifest is missing")
		quit(1)
		return
	var manifest: Dictionary = parsed
	var packed: PackedScene = load(ACTIVE_SCENE) as PackedScene
	if packed == null:
		push_error("Cannot load active scene; stone snake import skipped")
		quit(1)
		return
	var scene: Node = packed.instantiate()
	var layer: TileMapLayer = scene.get_node_or_null("70_Interactables_交互标记") as TileMapLayer
	if layer == null or layer.tile_set == null:
		push_error("Active creature palette is missing; stone snake import skipped")
		scene.free()
		quit(1)
		return
	var original: TileSet = layer.tile_set
	if original.has_source(6100) or original.has_source(6101):
		push_error("Active palette already contains stone snake source 6100 or 6101; import skipped to preserve current sources and patterns. Use the existing generated resources.")
		scene.free()
		quit(1)
		return
	var original_hash: String = FileAccess.get_sha256(original.resource_path)
	var animation_counts: Dictionary = {}
	for size: int in [16, 32]:
		for heads: bool in [false, true]:
			var frames: SpriteFrames = SpriteFrames.new()
			frames.remove_animation("default")
			for spec: Dictionary in manifest["animations"]:
				var name: String = str(spec["name"])
				if int(spec["tile_size"]) != size or name.begins_with("head_") != heads:
					continue
				frames.add_animation(name)
				var fps: float = float(spec["fps"])
				frames.set_animation_speed(name, fps)
				frames.set_animation_loop(name, bool(spec["loop"]))
				for frame: Dictionary in spec["frames"]:
					var texture: AtlasTexture = AtlasTexture.new()
					texture.atlas = load(str(frame["texture"])) as Texture2D
					var values: Array = frame["region"]
					texture.region = Rect2(float(values[0]), float(values[1]), float(values[2]), float(values[3]))
					if texture.atlas == null or not Rect2(Vector2.ZERO, texture.atlas.get_size()).encloses(texture.region):
						_errors.append("Invalid animation region: %s / %s" % [size, name])
					frames.add_frame(name, texture, float(frame["duration_seconds"]) * fps)
				animation_counts["%d/%s" % [size, name]] = frames.get_frame_count(name)
			var path: String = "%s/stone_snake_%sframes_%d.tres" % [SNAKE_ROOT, "head_" if heads else "", size]
			if ResourceSaver.save(frames, path) != OK:
				_errors.append("Cannot save animation resource: %s" % path)
			var reloaded: SpriteFrames = ResourceLoader.load(path, "SpriteFrames", ResourceLoader.CACHE_MODE_IGNORE) as SpriteFrames
			if reloaded == null or reloaded.get_animation_names() != frames.get_animation_names():
				_errors.append("Saved animation names changed: %s" % path)
			else:
				for name: StringName in frames.get_animation_names():
					if reloaded.get_frame_count(name) != frames.get_frame_count(name) or reloaded.get_animation_loop(name) != frames.get_animation_loop(name) or not is_equal_approx(reloaded.get_animation_speed(name), frames.get_animation_speed(name)):
						_errors.append("Saved animation timing changed: %s / %s" % [path, name])
	var category: Dictionary = {}
	for spec: Dictionary in manifest["categories"]:
		if str(spec["key"]) == "70_Interactables_交互标记":
			category = spec
	_pack_id = "stone_scale_snake"
	_pack_label = "Snake"
	var addition: TileSet = _make_adve(category, original)
	var merged: TileSet = _copy_external(original)
	var pattern_offset: int = merged.get_patterns_count()
	_merge_adve(merged, addition, "Snake")
	_validate_adve_library(merged, "Snake")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SNAKE_LIBRARY.get_base_dir()))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SNAKE_STANDALONE.get_base_dir()))
	var saved: TileSet = _save_reload(merged, SNAKE_LIBRARY)
	_save_reload(addition, SNAKE_STANDALONE)
	if saved != null:
		_compare_sources(saved, original, 0, 0, "Existing creatures and markers")
		_compare_patterns(saved, original, 0, 0, "Existing creature patterns")
		_compare_sources(saved, addition, 0, original.get_terrain_sets_count(), "Snake")
		_compare_patterns(saved, addition, pattern_offset, 0, "Snake")
	if original_hash != FileAccess.get_sha256(original.resource_path):
		_errors.append("Original marker palette file changed")
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "library": SNAKE_LIBRARY, "standalone": SNAKE_STANDALONE, "added_sources": addition.get_source_count(), "added_tiles": _tile_count(addition), "added_patterns": addition.get_patterns_count(), "existing_sources_preserved": original.get_source_count(), "animation_frame_counts": animation_counts, "errors": _errors}
	var file: FileAccess = FileAccess.open("res://docs/stone_snake_import_validation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	for message: String in _errors:
		push_error(message)
	scene.free()
	print("Stone snake import: %s (%d tiles, %d animation clips)" % [report["status"], _tile_count(addition), animation_counts.size()])
	quit(0 if _errors.is_empty() else 1)
