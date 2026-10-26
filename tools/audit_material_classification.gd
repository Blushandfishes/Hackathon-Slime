extends SceneTree
## Read-only audit of manifest coverage in the scene's active palettes.

const SCENE: String = "res://scenes/levels/whitebox_test1.tscn"
const REPORT: String = "res://docs/material_classification_audit.json"
const MANIFESTS: Array[String] = [
	"res://data/jam_scene_manifest.json",
	"res://data/adve_manifest.json",
	"res://data/cavesofgallet_manifest.json",
	"res://data/cavesofgallet_v2_manifest.json",
	"res://data/caves_vines_manifest.json",
	"res://data/adve_foreground_manifest.json",
	"res://data/confirmed_classification_manifest.json",
]
var _errors: Array[String] = []
var _sources_checked: int = 0
var _tiles_checked: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load(SCENE) as PackedScene
	if packed == null:
		push_error("Cannot load scene")
		quit(1)
		return
	var scene: Node = packed.instantiate()
	var palettes: Dictionary = {}
	var category_counts: Dictionary = {}
	for node: Node in scene.get_children():
		if node is TileMapLayer:
			var layer: TileMapLayer = node as TileMapLayer
			palettes[str(layer.name)] = layer.tile_set
	var reports: Array[Dictionary] = []
	for path: String in MANIFESTS:
		var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not manifest is Dictionary:
			_errors.append("Cannot parse manifest: %s" % path)
			continue
		var sources_before: int = _sources_checked
		var tiles_before: int = _tiles_checked
		for category: Dictionary in manifest["categories"]:
			var key: String = str(category["key"])
			var node_name: String = str(category.get("scene_node", key))
			if key.begins_with("10_"):
				node_name = "10_BackDecor_后景装饰"
			var tileset: TileSet = palettes.get(node_name) as TileSet
			if tileset == null:
				_errors.append("Missing palette: %s" % key)
				continue
			var groups: Array = category.get("groups", [])
			if manifest.has("sources"):
				groups = []
				for source: Dictionary in manifest["sources"]:
					if source["category"] == key:
						groups.append(source)
			for group: Dictionary in groups:
				var id: int = int(group["id"])
				if not tileset.has_source(id):
					_errors.append("Source missing: %s / %s / %d" % [path, key, id])
					continue
				var atlas: TileSetAtlasSource = tileset.get_source(id) as TileSetAtlasSource
				_sources_checked += 1
				if atlas == null or atlas.texture == null or atlas.texture.resource_path != str(group["texture"]):
					_errors.append("Texture mismatch: %s / %d" % [path, id])
					continue
				for tile: Dictionary in group.get("cells", group.get("tiles", [])):
					var values: Array = tile["coords"]
					var coords: Vector2i = Vector2i(int(values[0]), int(values[1]))
					if not atlas.has_tile(coords):
						_errors.append("Tile missing: %s / %d / %s" % [path, id, coords])
						continue
					var data: TileData = atlas.get_tile_data(coords, 0)
					_tiles_checked += 1
					category_counts[key] = int(category_counts.get(key, 0)) + 1
					var expected_behavior: String = str(tile.get("behavior", category["behavior"]))
					if str(data.get_custom_data("category")) != key or str(data.get_custom_data("behavior")) != expected_behavior:
						_errors.append("Category or behavior mismatch: %s / %d / %s" % [path, id, coords])
					if group.has("pack_id") and str(data.get_custom_data("pack")) != str(group["pack_id"]):
						_errors.append("Pack mismatch: %s / %d / %s" % [path, id, coords])
					if str(data.get_custom_data("display_name")).is_empty():
						_errors.append("Unnamed tile: %s / %d / %s" % [path, id, coords])
		reports.append({"manifest": path, "sources_checked": _sources_checked - sources_before, "tile_entries_checked": _tiles_checked - tiles_before})
	# The foreground and back decoration share one complete palette.
	var back: TileSet = palettes.get("10_BackDecor_后景装饰") as TileSet
	var front: TileSet = palettes.get("80_Foreground_前景装饰") as TileSet
	if back == null or front == null or back.resource_path != front.resource_path:
		_errors.append("Foreground does not share the full decoration palette")
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "scene": SCENE, "sources_checked": _sources_checked, "tile_entries_checked": _tiles_checked, "category_entry_counts": category_counts, "manifests": reports, "errors": _errors, "scope": "Technical coverage and category fields; semantic uncertainties are documented separately."}
	var file: FileAccess = FileAccess.open(REPORT, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	for error: String in _errors:
		push_error(error)
	scene.free()
	print("Classification coverage: %s (%d sources, %d tile entries, %d errors)" % [report["status"], _sources_checked, _tiles_checked, _errors.size()])
	quit(0 if _errors.is_empty() else 1)
