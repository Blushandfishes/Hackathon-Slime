extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _describe(node: Node2D) -> Dictionary:
	var sprite: AnimatedSprite2D = node.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var texture: Texture2D = sprite.sprite_frames.get_frame_texture(&"idle", 0)
	var atlas: AtlasTexture = texture as AtlasTexture
	var img: Image = texture.get_image()
	var size: Vector2 = texture.get_size()
	var visual: Rect2 = sprite.global_transform * Rect2(-size * 0.5 + sprite.offset, size)
	return {"root_name":str(node.name), "scene":node.scene_file_path, "position":[node.position.x,node.position.y], "global_position":[node.global_position.x,node.global_position.y], "sprite_position":[sprite.position.x,sprite.position.y], "frames_path":sprite.sprite_frames.resource_path, "frames_instance_id":sprite.sprite_frames.get_instance_id(), "texture_atlas":atlas.atlas.resource_path if atlas != null else texture.resource_path, "texture_hash":img.get_data().hex_encode().sha256_text(), "frame_size":[size.x,size.y], "global_scale":[sprite.global_scale.x,sprite.global_scale.y], "visual_rect":[visual.position.x,visual.position.y,visual.size.x,visual.size.y]}

func _run() -> void:
	var layer: TileMapLayer = TileMapLayer.new()
	layer.name = "BubbleIdentityAudit"
	layer.scale = Vector2(0.5,0.5)
	layer.tile_set = load("res://tilesets/library_all/bubbles_slowdevelopment/30_OneWay_单向平台.tres") as TileSet
	layer.set_cell(Vector2i(0,0),6000,Vector2i.ZERO,0)
	layer.set_cell(Vector2i(2,0),6001,Vector2i.ZERO,0)
	root.add_child(layer)
	layer.update_internals()
	await process_frame
	await physics_frame
	await process_frame
	var records: Array[Dictionary] = []
	for node: Node in layer.get_children():
		if node is StaticBody2D:
			records.append(_describe(node as Node2D))
	var centers: Array[Dictionary] = []
	for cell: Vector2i in [Vector2i(0,0),Vector2i(2,0)]:
		var local_center: Vector2 = layer.map_to_local(cell)
		var center: Vector2 = layer.to_global(local_center)
		centers.append({"cell":[cell.x,cell.y],"map_to_local":[local_center.x,local_center.y],"world_center":[center.x,center.y],"world_cell_rect":[cell.x*8,cell.y*8,8,8]})
	var report: Dictionary = {"instances":records,"cells":centers,"shared_sprite_frames":records.size()==2 and records[0]["frames_instance_id"]==records[1]["frames_instance_id"],"same_pixel_hash":records.size()==2 and records[0]["texture_hash"]==records[1]["texture_hash"]}
	var file: FileAccess = FileAccess.open("res://docs/bubble_identity_diagnosis.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t")+"\n")
	file.close()
	print(JSON.stringify(report))
	layer.free()
	quit(0)
