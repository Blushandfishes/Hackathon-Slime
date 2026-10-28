extends Node2D
## Room 001's anchored rift previews the exact world that becomes playable.

const WORLD_SCENE := "res://chapters/world3d/scenes/main.tscn"
const REVEAL = preload("res://scripts/gameplay/world3d_reveal.gdshader")
const CHEST_KEY := "分类/70_Interactables_交互标记/forest/pickups/chest.png"
const APPROACH_DISTANCE := 110.0
const ENTER_DISTANCE := 10.0

var proximity := 0.0
var openness := 0.0
var preview_ready := false
var opening := false
var _game: Node2D
var _clock := 0.0
var _pulse := 0.0
var _paused := false
var _requested := false
var _failed := false
var _entered := false
var _prompt := ""
var _canvas: CanvasLayer
var _filter: ColorRect
var _material: ShaderMaterial
var _viewport: SubViewport
var _stage: Node3D
var _orbit: Node3D
var _pitch: Node3D
var _yaw_target := 0.0
var _pitch_target := 0.0
var _tween: Tween


func setup(game: Node2D) -> void:
	_game = game
	z_index = 22
	# Locate the actual room 001 chest, including later edits to its position.
	var marks: TileMapLayer = game.get_node("70_Interactables_交互标记")
	for cell in marks.get_used_cells():
		var data := marks.get_cell_tile_data(cell)
		var point := marks.to_global(marks.map_to_local(cell))
		if data != null and Rect2(0, 0, 320, 176).has_point(point) and data.get_custom_data("asset_key") == CHEST_KEY:
			global_position = point
			marks.erase_cell(cell)
			break
	_canvas = CanvasLayer.new()
	_canvas.name = "World3DPreview"
	_canvas.layer = 9
	add_child(_canvas)
	# Capture the 2D room before composing it with the offscreen 3D world.
	var backbuffer := BackBufferCopy.new()
	backbuffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_canvas.add_child(backbuffer)
	_filter = ColorRect.new()
	_filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = REVEAL
	_filter.material = _material
	_canvas.add_child(_filter)
	_canvas.hide()


func _process(delta: float) -> void:
	if _game == null or _paused or _entered:
		return
	_clock += delta
	var in_room: bool = _game.preview_room == Vector2i.ZERO and _game.phase == _game.Intro.PLAY
	if not in_room and not opening:
		if not _prompt.is_empty() and _game._hint.text == _prompt:
			_game._set_hint("")
		_prompt = ""
		_canvas.hide()
		if is_instance_valid(_viewport):
			_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		queue_redraw()
		return
	if not _requested:
		_requested = true
		_failed = ResourceLoader.load_threaded_request(WORLD_SCENE) != OK
	if not preview_ready and not _failed:
		var status := ResourceLoader.load_threaded_get_status(WORLD_SCENE)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_create_preview(ResourceLoader.load_threaded_get(WORLD_SCENE) as PackedScene)
		elif status == ResourceLoader.THREAD_LOAD_FAILED:
			_failed = true
	var body_center: Vector2 = _game.player.global_position + Vector2(0, -3.75)
	proximity = clampf(1.0 - body_center.distance_to(global_position) / APPROACH_DISTANCE, 0.0, 1.0)
	_canvas.show()
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		# Preview the volume before completing the camera's turn during unfolding.
		var depth := lerpf(0.58 + proximity * 0.20, 1.0, openness)
		_orbit.rotation.y = _yaw_target * depth
		_pitch.rotation.x = _pitch_target * depth
		var visual: Node3D = _stage.get_node("player/SlimeVisual")
		if is_instance_valid(visual.volume):
			visual._process(delta)
	var screen_point := get_global_transform_with_canvas().origin
	_material.set_shader_parameter("anchor", screen_point / get_viewport_rect().size)
	_material.set_shader_parameter("proximity", proximity)
	_material.set_shader_parameter("openness", openness)
	_material.set_shader_parameter("time", _clock)
	_material.set_shader_parameter("pulse", _pulse)
	_material.set_shader_parameter("preview_ready", 1.0 if preview_ready else 0.0)
	if not opening:
		var message := "前方的蓝色波纹在呼唤你……\n走向曲翘点，看看平面的另一面"
		if _failed:
			message = "三维场景暂时无法打开，请重新运行游戏"
		elif can_enter():
			message = "点击 Z 转动视角，展开三维世界"
		elif proximity > 0.90 and not preview_ready:
			message = "另一面的世界正在显现……"
		elif proximity > 0.45:
			message = "空间正在弯曲……继续靠近那束光"
		if message != _prompt:
			_prompt = message
			_game._set_hint(message)
	queue_redraw()


func _create_preview(scene: PackedScene) -> void:
	_viewport = SubViewport.new()
	_viewport.name = "World3DViewport"
	_viewport.size = Vector2i(1152, 648)
	_viewport.own_world_3d = true
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_stage = scene.instantiate() as Node3D
	_stage.process_mode = Node.PROCESS_MODE_DISABLED
	Glb.preview_mode = true
	_viewport.add_child(_stage)
	PhysicsServer3D.space_set_active(_viewport.find_world_3d().space, false)
	var hero: CharacterBody3D = _stage.get_node("player")
	hero.CAN_MOVE = false
	hero.UI.hide()
	_orbit = _stage.get_node("cam-root-1")
	_pitch = _orbit.get_node("cam-root-2")
	_yaw_target = _orbit.rotation.y
	_pitch_target = _pitch.rotation.x
	_material.set_shader_parameter("next_world", _viewport.get_texture())
	preview_ready = true


func can_enter() -> bool:
	if _game == null or not preview_ready or opening or _entered or _paused:
		return false
	if _game.phase != _game.Intro.PLAY or _game.player.dimension != 2:
		return false
	var center: Vector2 = _game.player.global_position + Vector2(0, -3.75)
	if center.distance_to(global_position) > ENTER_DISTANCE:
		return false
	var ray := PhysicsRayQueryParameters2D.create(center, global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func begin_unfold() -> bool:
	if not can_enter():
		return false
	opening = true
	_game.phase = _game.Intro.ASCEND
	_game.player.controls_enabled = false
	_game.tnt_ability.clear_charges()
	_game._set_hint("")
	_pulse = 0.001
	_tween = create_tween()
	_tween.tween_property(self, "_pulse", 0.3, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "openness", 1.0, 1.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(self, "_pulse", 1.0, 1.35)
	_tween.tween_interval(0.10)
	_tween.tween_callback(_finish)
	return true


func _finish() -> void:
	_entered = true
	_orbit.rotation.y = _yaw_target
	_pitch.rotation.x = _pitch_target
	# The displayed preview itself is transferred; no reload or second window.
	DimensionalJourney.call_deferred("enter_world", _stage)


func set_paused(paused: bool) -> void:
	_paused = paused
	if _tween != null and _tween.is_valid():
		if paused:
			_tween.pause()
		else:
			_tween.play()
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED if paused else SubViewport.UPDATE_ALWAYS


func cancel_unfold() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	opening = false
	openness = 0.0
	_pulse = 0.0
	_prompt = ""
	if is_instance_valid(_canvas):
		_canvas.hide()


func _draw() -> void:
	if _game == null or _entered:
		return
	var alpha := 1.0 - openness
	var shake := sin(_clock * 70.0) * (1.0 - _pulse) * 0.7 if opening else 0.0
	var center := Vector2(shake, 0)
	for radius in [15.0, 10.0, 6.0]:
		draw_circle(center, radius, Color(0.10, 0.55, 1.0, alpha * 0.055), true, -1, true)
	for index in 4:
		var phase := fposmod(_clock * 0.42 + index * 0.25, 1.0)
		var radius := 3.0 + phase * (32.0 + proximity * 26.0)
		draw_arc(center, radius, 0, TAU, 128, Color(0.32, 0.82, 1.0, pow(1.0 - phase, 1.8) * alpha * 0.55), 0.55, true)
	draw_circle(center, 2.4, Color(0.25, 0.75, 1.0, alpha), true, -1, true)
	draw_circle(center, 0.9, Color(0.85, 0.98, 1.0, alpha), true, -1, true)
