extends SceneTree
## Run: Godot --headless --path <project> --script res://tools/validate_whitebox.gd

const SCENE_PATH: String = "res://scenes/levels/main/main_levels.tscn"
const REPORT_PATH: String = "res://docs/whitebox_validation.json"
const EXPECTED_ROOMS: Vector2i = Vector2i(8, 3)
const EXPECTED_ROOM_SIZE: Vector2i = Vector2i(320, 176)
const EXPECTED_EXTENT: Vector2 = Vector2(2560, 528)
const ACTIVE_TILESET_ROOT: String = "res://assets/tiles/tilesets/library_all/"
const NEW_TEXTURE_ROOT: String = "res://assets/tiles/jam_scene/atlases/"
const SHADOW_TEXTURE_ROOT: String = "res://assets/tiles/shadow_materials/"

var _checks: int = 0
var _failures: Array[String] = []
var _layers: Array[Dictionary] = []
var _textures: Dictionary = {}
var _atlas_sources: int = 0
var _scene: Node2D


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
		push_error(message)


func _key(code: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.pressed = true
	event.physical_keycode = code
	event.keycode = code
	_scene.call("_unhandled_key_input", event)


func _run() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	_check(packed != null, "Scene loads as PackedScene")
	if packed == null:
		_finish()
		return
	_scene = packed.instantiate() as Node2D
	_check(_scene != null, "Scene root is Node2D")
	if _scene == null:
		_finish()
		return
	root.add_child(_scene)
	current_scene = _scene
	await process_frame
	var root_script: Script = _scene.get_script() as Script
	_check(root_script != null and root_script.resource_path == "res://scripts/levels/main/main_levels.gd", "Original room-preview script is attached")
	_check(_scene.get("map_rooms") == EXPECTED_ROOMS, "Root has exactly 8 x 3 rooms")
	var guides: Node2D = _scene.get_node_or_null("90_LayoutGuides_房间标尺") as Node2D
	_check(guides != null, "Layout guides exist")
	var camera: Camera2D = _scene.get_node_or_null("Camera2D") as Camera2D
	_check(camera != null, "Preview camera exists")
	if guides == null or camera == null or root_script == null:
		_scene.queue_free()
		await process_frame
		_finish()
		return
	var guide_script: Script = guides.get_script() as Script
	_check(guide_script != null and guide_script.resource_path == "res://scripts/levels/main/layout_guides.gd", "Original ruler script is attached")
	_check(guides.get("map_rooms") == EXPECTED_ROOMS, "Guides have exactly 8 x 3 rooms")
	_check(guides.get("room_size") == EXPECTED_ROOM_SIZE, "Room dimensions are 320 x 176 pixels")
	_check(guides.get("tile_size") == 8, "Effective grid is 8 pixels")
	var map_rect: Rect2 = guides.call("get_map_rect")
	_check(map_rect == Rect2(Vector2.ZERO, EXPECTED_EXTENT), "Map extent is 2560 x 528 pixels")
	_check(str(guides.call("get_room_label", Vector2i(7, 2), false)) == "024", "Last room number is 024")
	var layer_count: int = 0
	for child: Node in _scene.get_children():
		if not child is TileMapLayer:
			continue
		layer_count += 1
		var layer: TileMapLayer = child as TileMapLayer
		_check(layer.scale == Vector2(0.5, 0.5), "%s uses half-scale tiles" % layer.name)
		var cells_valid: bool = true
		for cell: Vector2i in layer.get_used_cells():
			# Authored layers can be offset: test the cell in level coordinates.
			var level_position: Vector2 = _scene.to_local(layer.to_global(layer.map_to_local(cell)))
			if not Rect2(Vector2.ZERO, EXPECTED_EXTENT).has_point(level_position) or not _valid_layer_cell(layer, cell):
				cells_valid = false
		_check(cells_valid, "%s placed tiles fit the map and resolve to valid resources" % layer.name)
		var tiles: TileSet = layer.tile_set
		_check(tiles != null, "%s has a TileSet" % layer.name)
		if tiles == null:
			continue
		_check(tiles.resource_path.begins_with(ACTIVE_TILESET_ROOT), "%s uses the combined material palette" % layer.name)
		_check(tiles.tile_size == Vector2i(16, 16), "%s TileSet uses 16px tiles" % layer.name)
		_check(tiles.get_source_count() > 0, "%s has paintable atlas sources" % layer.name)
		for index: int in range(tiles.get_source_count()):
			var source_id: int = tiles.get_source_id(index)
			_check(source_id >= 0 and source_id <= 32767, "%s source ID survives TileMap storage" % layer.name)
			var source: TileSetSource = tiles.get_source(source_id)
			if source is TileSetScenesCollectionSource:
				var scenes: TileSetScenesCollectionSource = source as TileSetScenesCollectionSource
				_check(scenes.get_scene_tiles_count() > 0, "Interactive scene source is paintable")
				for scene_index: int in range(scenes.get_scene_tiles_count()):
					_check(scenes.get_scene_tile_scene(scenes.get_scene_tile_id(scene_index)) != null, "Interactive scene tile loads")
				continue
			if not source is TileSetAtlasSource:
				continue
			_atlas_sources += 1
			var atlas: TileSetAtlasSource = source as TileSetAtlasSource
			_check(atlas.texture_region_size == Vector2i(16, 16), "%s atlas %d is sliced into 16px regions" % [layer.name, index])
			var all_tiles_single_cell: bool = true
			for tile_index: int in range(atlas.get_tiles_count()):
				var tile_coords: Vector2i = atlas.get_tile_id(tile_index)
				if atlas.get_tile_size_in_atlas(tile_coords) != Vector2i.ONE:
					all_tiles_single_cell = false
			if atlas.resource_name.begins_with("低饱和素材 / ") or atlas.resource_name.begins_with("新素材 / ") or atlas.resource_name.begins_with("ADVE / ") or atlas.resource_name.begins_with("Caves of Gallet / ") or atlas.resource_name.begins_with("Snake / "):
				_check(all_tiles_single_cell, "%s new atlas %d uses independent single-cell tiles" % [layer.name, index])
			var texture: Texture2D = atlas.texture
			_check(texture != null, "%s atlas %d has a texture" % [layer.name, index])
			if texture == null:
				continue
			var texture_path_valid: bool = texture.resource_path.begins_with(NEW_TEXTURE_ROOT) or texture.resource_path.begins_with(SHADOW_TEXTURE_ROOT) or texture.resource_path.begins_with("res://assets/tiles/atlases/") or texture.resource_path.begins_with("res://assets/tiles/") or texture.resource_path.begins_with("res://assets/tiles/adve/") or texture.resource_path.begins_with("res://assets/tiles/cavesofgallet/") or texture.resource_path.begins_with("res://assets/animals/Snake/")
			_check(texture_path_valid, "%s atlas %d uses a known material texture" % [layer.name, index])
			if atlas.resource_name.begins_with("阴影素材 / "):
				_check(texture.resource_path.begins_with(SHADOW_TEXTURE_ROOT), "%s shadow atlas %d uses the imported shadow texture" % [layer.name, index])
			_check(texture.get_width() > 0 and texture.get_height() > 0, "%s texture dimensions are valid" % texture.resource_path)
			if not _textures.has(texture.resource_path):
				var reloaded: Texture2D = load(texture.resource_path) as Texture2D
				_check(reloaded != null, "Texture loads: %s" % texture.resource_path)
				_textures[texture.resource_path] = true
		_layers.append({"name": str(layer.name), "tileset": tiles.resource_path, "sources": tiles.get_source_count(), "used_cells": layer.get_used_cells().size()})
	_check(layer_count == 10, "Ten TileMapLayer nodes include the independent bubble layer")
	_check(_scene.get("preview_room") == Vector2i.ZERO, "Default preview room is the origin")
	_check(camera.position.is_equal_approx(Vector2(160, 88)), "Default camera centers room 001")
	_check(camera.zoom.is_equal_approx(Vector2.ONE), "Runtime room preview uses native 320 x 180 scale")
	_check(root.content_scale_size == Vector2i(320, 180), "Runtime internal viewport is 320 x 180")
	_key(KEY_RIGHT)
	_check(_scene.get("preview_room") == Vector2i(1, 0), "Right changes room column")
	_check(camera.position.is_equal_approx(Vector2(480, 88)), "Camera tracks room selection")
	_key(KEY_DOWN)
	_check(_scene.get("preview_room") == Vector2i(1, 1), "Down changes room row")
	_key(KEY_LEFT)
	_key(KEY_UP)
	_check(_scene.get("preview_room") == Vector2i.ZERO, "Left and Up return to origin")
	_key(KEY_LEFT)
	_check(_scene.get("preview_room") == Vector2i(7, 0), "Left wraps at map edge")
	_key(KEY_UP)
	_check(_scene.get("preview_room") == Vector2i(7, 2), "Up wraps at map edge")
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	_check(_scene.get("preview_room") == Vector2i.ZERO, "Right and Down wrap to origin")
	_key(KEY_M)
	_check(bool(_scene.get("overview")), "M enables overview")
	_check(camera.position.is_equal_approx(EXPECTED_EXTENT * 0.5), "Overview camera centers complete map")
	var expected_zoom: float = minf(320.0 / EXPECTED_EXTENT.x, 180.0 / EXPECTED_EXTENT.y)
	_check(camera.zoom.is_equal_approx(Vector2.ONE * expected_zoom), "Overview fits all 24 rooms")
	_key(KEY_M)
	_check(not bool(_scene.get("overview")), "M returns to room preview")
	_key(KEY_G)
	_check(not bool(_scene.get("show_guides_in_game")) and not bool(guides.get("show_in_game")), "G hides layout guides")
	_key(KEY_G)
	_check(bool(_scene.get("show_guides_in_game")) and bool(guides.get("show_in_game")), "G restores layout guides")
	var hud: Label = _scene.get_node_or_null("LayoutPreviewHUD/Controls") as Label
	_check(hud != null, "Preview HUD exists")
	_key(KEY_H)
	_check(not bool(_scene.get("show_preview_hud")) and (hud == null or not hud.visible), "H hides preview HUD")
	_key(KEY_H)
	_check(bool(_scene.get("show_preview_hud")) and hud != null and hud.visible, "H restores preview HUD")
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	_key(KEY_M)
	_key(KEY_HOME)
	_check(_scene.get("preview_room") == Vector2i.ZERO and not bool(_scene.get("overview")), "Home restores default room view")
	_check(camera.position.is_equal_approx(Vector2(160, 88)) and camera.zoom.is_equal_approx(Vector2.ONE), "Default camera restored after control tests")
	_scene.queue_free()
	await process_frame
	_finish()


func _valid_layer_cell(layer: TileMapLayer, cell: Vector2i) -> bool:
	if layer.get_cell_tile_data(cell) != null:
		return true
	var id: int = layer.get_cell_source_id(cell)
	if layer.tile_set == null or not layer.tile_set.has_source(id):
		return false
	var scenes: TileSetScenesCollectionSource = layer.tile_set.get_source(id) as TileSetScenesCollectionSource
	var scene_id: int = layer.get_cell_alternative_tile(cell)
	return scenes != null and scenes.has_scene_tile_id(scene_id) and scenes.get_scene_tile_scene(scene_id) != null


func _finish() -> void:
	var report: Dictionary = {
		"status": "passed" if _failures.is_empty() else "failed",
		"scene": SCENE_PATH,
		"checks": _checks,
		"failures": _failures,
		"room_grid": [8, 3],
		"room_count": 24,
		"room_size_px": [320, 176],
		"map_size_px": [2560, 528],
		"effective_tile_px": 8,
		"active_tileset_root": ACTIVE_TILESET_ROOT,
		"new_material_root": NEW_TEXTURE_ROOT,
		"shadow_material_root": SHADOW_TEXTURE_ROOT,
		"atlas_sources_checked": _atlas_sources,
		"unique_textures_checked": _textures.size(),
		"layers": _layers,
		"controls_checked": ["arrows", "edge_wrap", "M", "G", "H", "Home"]
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var file: FileAccess = FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write validation report: %s" % REPORT_PATH)
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print("Whitebox validation: %s (%d checks, %d textures, %d failures)" % [report["status"], _checks, _textures.size(), _failures.size()])
	quit(0 if _failures.is_empty() else 1)
