extends "res://tools/build_material_details.gd"
## Apply the user's ground/flying creature and background choices additively.


func _run() -> void:
	_details_root = "res://assets/tiles/tilesets/library_all/classified"
	_details_report = "res://docs/confirmed_classification_build.json"
	_detail_packs = [{"id": "confirmed_classification", "label": "已确认分类", "manifest": "res://data/confirmed_classification_manifest.json", "output": "res://assets/tiles/tilesets/classification_additions"}]
	super._run()


func _save_reload(tileset: TileSet, path: String) -> TileSet:
	if path.begins_with(_details_root + "/"):
		_label_compatibility_sources(tileset, path.get_file().get_basename())
	return super._save_reload(tileset, path)


func _label_compatibility_sources(tileset: TileSet, category: String) -> void:
	var names: Dictionary = {}
	if category == "10_装饰_前后景共用":
		names = {
			3040: "ADVE / 旧分类兼容 / 原火把植物与边角装饰",
			4019: "Caves of Gallet / 旧分类兼容 / 藤蔓（新版见攀爬类）",
			4020: "Caves of Gallet / 旧分类兼容 / 蓝色飞行生物（新版见生物来源）",
			4021: "Caves of Gallet / 旧分类兼容 / 橙色飞行生物（新版见生物来源）",
			4022: "Caves of Gallet / 旧分类兼容 / 原碎片与木构件",
		}
	elif category == "50_Liquids_液体":
		names = {
			4014: "Caves of Gallet / 静态水面与水流（含旧分类兼容的蓝方块和灯具）",
			4015: "Caves of Gallet / 旧分类兼容 / 绿色方块（新版见背景类）",
		}
	for raw_id: Variant in names:
		var id: int = int(raw_id)
		if tileset.has_source(id):
			tileset.get_source(id).resource_name = str(names[raw_id])
