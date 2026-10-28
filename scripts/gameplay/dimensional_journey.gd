extends Node
## Keeps the first chapter's live progress while promoting its 3D preview.

signal entered_3d()

var saved_2d_scene: Node2D
var carried_tnt := false
var in_3d := false


func enter_world(level: Node3D) -> void:
	if in_3d or not is_instance_valid(level):
		return
	var tree := get_tree()
	var previous := tree.current_scene as Node2D
	if previous == null:
		return
	in_3d = true
	carried_tnt = previous.tnt_ability.unlocked
	level.get_parent().remove_child(level)
	tree.root.remove_child(previous)
	saved_2d_scene = previous
	# The imported chapter's 2D masks and HUD use this original 16:9 canvas.
	tree.root.content_scale_size = Vector2i(1152, 648)
	tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	tree.root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	tree.root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	Glb.preview_mode = false
	tree.root.add_child(level)
	tree.current_scene = level
	var player: CharacterBody3D = level.get_node("player")
	player.UI.visible = true
	player.UI.get_node("black_rect").modulate.a = 0.0
	player.CAN_MOVE = true
	player.velocity = Vector3.ZERO
	level.process_mode = Node.PROCESS_MODE_INHERIT
	Glb.play_bgm("Fear The Fang.mp3")
	player.UI.display_text("线的另一面，竟然还有这样的世界……\nWASD / 方向键移动，继续向前探索")
	entered_3d.emit()


func _exit_tree() -> void:
	if is_instance_valid(saved_2d_scene):
		saved_2d_scene.free()
