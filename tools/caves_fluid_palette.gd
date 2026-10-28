extends RefCounted
## Adds the original Caves lower-left fluid cuts to a background/decor palette.
## Does not save resources, change cells, or invent animation frames.

const FLUID_SOURCES: Array[int] = [4014, 4016]
const OMIT_WATER: Array[Vector2i] = [Vector2i(0, 7), Vector2i(6, 7), Vector2i(7, 7)]


static func add_to_palette(target: TileSet, liquid: TileSet, category: String = "") -> Dictionary:
	var report: Dictionary = {"added_sources": [], "added_tiles": 0, "added_patterns": 0, "errors": []}
	if target == null or liquid == null:
		report["errors"].append("A target palette and the existing liquid palette are required.")
		return report
	if category.is_empty():
		category = "00_Background_背景墙" if target.resource_name.contains("00_Background") else "10_BackDecor_后景装饰"
	var behavior: String = "background" if category.begins_with("00_") else "decoration"
	for source_id: int in FLUID_SOURCES:
		if target.has_source(source_id):
			report["errors"].append("Target already has source %d; left unchanged." % source_id)
		if not liquid.has_source(source_id) or not liquid.get_source(source_id) is TileSetAtlasSource:
			report["errors"].append("Liquid source %d is missing or is not an atlas." % source_id)
	for field: String in ["category", "behavior", "display_name"]:
		if target.get_custom_data_layer_by_name(field) < 0:
			report["errors"].append("Target custom-data field is missing: %s" % field)
	if not report["errors"].is_empty():
		return report
	for source_id: int in FLUID_SOURCES:
		var original: TileSetAtlasSource = liquid.get_source(source_id) as TileSetAtlasSource
		var atlas: TileSetAtlasSource = original.duplicate(true) as TileSetAtlasSource
		# Keep the existing external PNG rather than embedding a copied texture.
		atlas.texture = original.texture
		if source_id == 4014:
			for coords: Vector2i in OMIT_WATER:
				if atlas.has_tile(coords):
					atlas.remove_tile(coords)
		atlas.resource_name = "Caves of Gallet / 流水 / 水面·水花·直流·弯口（静态）" if source_id == 4014 else "Caves of Gallet / 岩浆 / 入口·直流·水花·底部（静态）"
		target.add_source(atlas, source_id)
		for index: int in range(atlas.get_tiles_count()):
			var coords: Vector2i = atlas.get_tile_id(index)
			for alternative_index: int in range(atlas.get_alternative_tiles_count(coords)):
				var alternative: int = atlas.get_alternative_tile_id(coords, alternative_index)
				var data: TileData = atlas.get_tile_data(coords, alternative)
				data.set_custom_data("category", category)
				data.set_custom_data("behavior", behavior)
				# Background/decor stamps must not create physical obstacles.
				for physics_layer: int in range(target.get_physics_layers_count()):
					data.set_collision_polygons_count(physics_layer, 0)
				var title: String = "流水" if source_id == 4014 else "岩浆"
				data.set_custom_data("display_name", "%s静态拼接段 [%d,%d]" % [title, coords.x, coords.y])
			report["added_tiles"] += 1
		report["added_sources"].append(source_id)

	var patterns: Array[Dictionary] = [
		{"name": "流水 / 完整切片总览", "source": 4014, "cells": _atlas_cells(target, 4014)},
		{"name": "流水 / 直瀑整段", "source": 4014, "cells": [Vector2i(1, 8), Vector2i(1, 9), Vector2i(1, 10), Vector2i(1, 11)]},
		{"name": "流水 / 水花整段", "source": 4014, "cells": [Vector2i(3, 9), Vector2i(3, 10), Vector2i(3, 11)]},
		{"name": "流水 / 水池边缘整段", "source": 4014, "cells": _rect_cells(Rect2i(0, 9, 3, 3))},
		{"name": "流水 / 弯口单段", "source": 4014, "cells": [Vector2i(0, 8)]},
		{"name": "流水 / 直流单段", "source": 4014, "cells": [Vector2i(1, 8)]},
		{"name": "流水 / 水面单段", "source": 4014, "cells": [Vector2i(1, 10)]},
		{"name": "岩浆 / 完整切片总览", "source": 4016, "cells": _atlas_cells(target, 4016)},
		{"name": "岩浆 / 垂直流整段", "source": 4016, "cells": _rect_cells(Rect2i(4, 7, 1, 5))},
		{"name": "岩浆 / 入口单段", "source": 4016, "cells": [Vector2i(3, 8)]},
		{"name": "岩浆 / 直流单段", "source": 4016, "cells": [Vector2i(4, 8)]},
		{"name": "岩浆 / 水花单段", "source": 4016, "cells": [Vector2i(4, 9)]},
	]
	for spec: Dictionary in patterns:
		var cells: Array = spec["cells"]
		var origin: Vector2i = cells[0]
		for coords: Vector2i in cells:
			origin = Vector2i(mini(origin.x, coords.x), mini(origin.y, coords.y))
		var pattern: TileMapPattern = TileMapPattern.new()
		pattern.resource_name = "Caves of Gallet / " + str(spec["name"])
		for coords: Vector2i in cells:
			pattern.set_cell(coords - origin, int(spec["source"]), coords, 0)
		target.add_pattern(pattern)
		report["added_patterns"] += 1
	report["category"] = category
	report["behavior"] = behavior
	report["static_art_only"] = true
	return report


static func _atlas_cells(tileset: TileSet, source_id: int) -> Array[Vector2i]:
	var atlas: TileSetAtlasSource = tileset.get_source(source_id) as TileSetAtlasSource
	var result: Array[Vector2i] = []
	for index: int in range(atlas.get_tiles_count()):
		result.append(atlas.get_tile_id(index))
	return result


static func _rect_cells(rect: Rect2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			result.append(Vector2i(x, y))
	return result
