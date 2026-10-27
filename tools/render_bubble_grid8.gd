extends SceneTree
## Render the actual palette's two bubble scene tiles beside 8x8 cell outlines.

class Board extends Node2D:
	func _draw() -> void:
		for cell: Vector2i in [Vector2i(2, 0), Vector2i(6, 0), Vector2i(2, 2), Vector2i(6, 2)]:
			draw_rect(Rect2(Vector2(cell) * 8, Vector2(8, 8)), Color(0.25, 0.8, 0.68), false, 0.125)


func _initialize() -> void:
	call_deferred("_run")


func _label(text: String, position: Vector2, size: int = 16) -> void:
	var label: Label = Label.new()
	label.text = text
	label.position = position
	label.add_theme_font_size_override("font_size", size)
	root.add_child(label)


func _run() -> void:
	root.size = Vector2i(640, 360)
	var main: Node = (load("res://scenes/levels/whitebox_test1.tscn") as PackedScene).instantiate()
	var palette: TileSet = (main.get_node("30_OneWay_单向平台") as TileMapLayer).tile_set
	main.free()
	var board: Board = Board.new()
	board.position = Vector2(0, 80)
	board.scale = Vector2(8, 8)
	board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(board)
	var layer: TileMapLayer = TileMapLayer.new()
	layer.scale = Vector2(0.5, 0.5)
	layer.tile_set = palette
	for row: int in [0, 2]:
		layer.set_cell(Vector2i(2, row), 6000, Vector2i.ZERO, 0)
		layer.set_cell(Vector2i(6, row), 6001, Vector2i.ZERO, 0)
	board.add_child(layer)
	layer.update_internals()
	await process_frame
	await physics_frame
	_label("Graksyn / BLUE", Vector2(115, 24))
	_label("SlowDevelopment / PEARL", Vector2(340, 24))
	_label("IDLE", Vector2(22, 98), 14)
	_label("POP", Vector2(22, 226), 14)
	_label("Green outline = one 8 x 8 map cell (shown at 8x zoom)", Vector2(63, 318), 16)
	for child: Node in layer.get_children():
		var sprite: AnimatedSprite2D = child.get_node("AnimatedSprite2D") as AnimatedSprite2D
		sprite.stop()
		if (child as Node2D).position.y > 16:
			sprite.animation = &"pop"
			sprite.frame = 2
		else:
			sprite.animation = &"idle"
			sprite.frame = 0
	# Allow the renderer to finish the deliberately frozen inspection frames.
	await process_frame
	await RenderingServer.frame_post_draw
	var capture: Image = root.get_texture().get_image()
	var result: Error = capture.save_png("res://docs/bubble_grid8_preview.png")
	print("Bubble preview render: ", error_string(result))
	quit(0 if result == OK else 1)
