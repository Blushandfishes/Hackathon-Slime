extends Control
## Play the authored whitebox as a world; the editor's preview scene stays intact.

const MAP_SCENE = preload("res://scenes/levels/whitebox_test1.tscn")
const PLAYER_SCENE = preload("res://scenes/player/normal_slime.tscn")
const EFFECTS = preload("res://scripts/game/dimension_effects.gd")
const ABILITY_MENU = preload("res://scripts/game/ability_menu.gd")
const UNFOLD_SHADER = preload("res://shaders/dimension_unfold.gdshader")
const ROOM_SIZE := Vector2(320, 176)
const VIEW_SIZE := Vector2(320, 180)
const RENDER_SCALE := 2
const MAP_ROOMS := Vector2i(8, 3)
const LINE_SPEED := 95.0
const INTRO_ZOOM := 1.65
const PULLBACK_TIME := 0.78
const UNFOLD_TIME := 1.65
const WALL_DIALOG_TIME := 2.8
const RIFT_DISTANCE := 5.5

enum Phase { LINE, UNFOLD, WORLD }

@export_range(1, 24) var start_room: int = 14
@export var spawn_position := Vector2(1764, 272)

var phase: Phase = Phase.LINE
var current_room := Vector2i(5, 1)
var opening := 0.0
var zoom_amount := INTRO_ZOOM
var line_x := 0.0
var line_left := 0.0
var line_wall := 0.0
var rift_visible := false
var rift_age := 0.0
var wall_age := -1.0
var arrival_age := -1.0
var reveal_strength := 0.0
var phase_time := 0.0
var clock_time := 0.0
var hint_time := 0.0
var hinge_uv := Vector2(0.5125, 0.5194)
var _reveal_at_turn := 0.0
var _arrived := false

var world: Node2D
var player: CharacterBody2D
var camera: Camera2D
var map_viewport: SubViewport
var map_display: TextureRect
var effects: Node2D
var ability_menu: Control
var hint: Label
var water_layer: TileMapLayer
var climb_layer: TileMapLayer
var hazard_layer: TileMapLayer


func _ready() -> void:
	_build_world()
	_build_presentation()
	resized.connect(_resize_presentation)
	restart()


func _build_world() -> void:
	map_viewport = SubViewport.new()
	map_viewport.name = "MapViewport"
	# Keep the same world view, but retain every source sprite texel. Rendering
	# the 0.5-scale slime at 320x180 could skip an eye on sampling boundaries.
	map_viewport.size = Vector2i(VIEW_SIZE) * RENDER_SCALE
	map_viewport.disable_3d = true
	map_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	map_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(map_viewport)
	world = MAP_SCENE.instantiate()
	# Its script only controls room-preview navigation/HUD. Use the actual tiles
	# and physics unchanged, with a separate gameplay camera and controller.
	world.set_script(null)
	world.name = "World"
	var guides := world.get_node("90_LayoutGuides_房间标尺")
	guides.set_script(null)
	guides.hide()
	map_viewport.add_child(world)
	camera = world.get_node("Camera2D")
	camera.zoom = Vector2.ONE * RENDER_SCALE
	camera.position_smoothing_enabled = false
	camera.make_current()
	water_layer = world.get_node("50_Liquids_液体")
	climb_layer = world.get_node("40_Climb_梯子藤蔓")
	hazard_layer = world.get_node("60_Hazards_危险物")
	player = PLAYER_SCENE.instantiate()
	player.name = "Slime"
	world.add_child(player)


func _build_presentation() -> void:
	map_display = TextureRect.new()
	map_display.name = "RoomView"
	map_display.texture = map_viewport.get_texture()
	map_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_display.stretch_mode = TextureRect.STRETCH_SCALE
	map_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var unfold_material := ShaderMaterial.new()
	unfold_material.shader = UNFOLD_SHADER
	map_display.material = unfold_material
	add_child(map_display)
	map_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	effects = EFFECTS.new()
	effects.name = "DimensionEffects"
	add_child(effects)
	hint = Label.new()
	hint.name = "Hint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color("d9f1ff"))
	hint.add_theme_color_override("font_shadow_color", Color("070b10"))
	hint.add_theme_constant_override("shadow_offset_x", 1)
	hint.add_theme_constant_override("shadow_offset_y", 2)
	add_child(hint)
	ability_menu = ABILITY_MENU.new()
	ability_menu.name = "Abilities"
	add_child(ability_menu)
	ability_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ability_menu.closed.connect(_on_menu_closed)
	_resize_presentation()


func _resize_presentation() -> void:
	if is_instance_valid(effects):
		effects.view_size = size
	if is_instance_valid(hint):
		hint.position = Vector2(8, size.y - 46)
		hint.size = Vector2(size.x - 16, 32)


func restart() -> void:
	if ability_menu.is_open:
		ability_menu.close_menu()
	current_room = Vector2i((start_room - 1) % MAP_ROOMS.x, (start_room - 1) / MAP_ROOMS.x)
	camera.position = Vector2(current_room) * ROOM_SIZE + ROOM_SIZE * 0.5
	camera.reset_smoothing()
	var room_top_left := camera.position - VIEW_SIZE * 0.5
	hinge_uv = (spawn_position - Vector2(0, 4.5) - room_top_left) / VIEW_SIZE
	phase = Phase.LINE
	opening = 0.0
	zoom_amount = INTRO_ZOOM
	line_x = spawn_position.x - 62.0
	line_left = spawn_position.x - 91.0
	# This is the boundary of the one-dimensional space. Once unfolded, the
	# authored room exit is traversable; no invisible wall is added to the map.
	line_wall = spawn_position.x + 76.0
	rift_visible = false
	rift_age = 0.0
	wall_age = -1.0
	arrival_age = -1.0
	phase_time = 0.0
	clock_time = 0.0
	hint_time = 0.0
	reveal_strength = 0.0
	_reveal_at_turn = 0.0
	_arrived = false
	player.controls_enabled = false
	player.respawn(Vector2(line_x, spawn_position.y))
	_update_presentation()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("select_ability") and not event.is_echo():
		if ability_menu.is_open:
			ability_menu.close_menu()
		else:
			ability_menu.open_menu()
			player.controls_enabled = false
		get_viewport().set_input_as_handled()
		return
	if ability_menu.is_open:
		return
	if event.is_action_pressed("turn_dimension") and not event.is_echo():
		if at_rift():
			begin_unfold()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("restart") and not event.is_echo():
		restart()
		get_viewport().set_input_as_handled()


func _on_menu_closed() -> void:
	player.controls_enabled = phase == Phase.WORLD


func at_rift() -> bool:
	return phase == Phase.LINE and rift_visible and wall_age >= WALL_DIALOG_TIME and absf(line_x - spawn_position.x) <= RIFT_DISTANCE


func begin_unfold() -> void:
	if not at_rift():
		return
	phase = Phase.UNFOLD
	phase_time = 0.0
	_reveal_at_turn = reveal_strength
	line_x = spawn_position.x
	player.respawn(spawn_position)


func _physics_process(delta: float) -> void:
	if ability_menu.is_open:
		return
	if phase == Phase.LINE:
		var direction := Input.get_axis("move_left", "move_right")
		if wall_age < 0.0 or wall_age > 0.18:
			var next_x := clampf(line_x + direction * LINE_SPEED * delta, line_left, line_wall)
			if not rift_visible and next_x >= line_wall:
				rift_visible = true
				wall_age = 0.0
				rift_age = 0.0
				next_x = line_wall - 2.0
			if rift_visible and not _arrived and absf(next_x - spawn_position.x) <= RIFT_DISTANCE:
				next_x = spawn_position.x
				_arrived = true
				arrival_age = 0.0
			line_x = next_x
		player.position = Vector2(line_x, spawn_position.y)
	elif phase == Phase.WORLD:
		var center := player.position - Vector2(0, 4)
		player.in_water = _has_cell(water_layer, center)
		player.on_climbable = _has_cell(climb_layer, center)
		if _has_cell(hazard_layer, center) or player.position.y > MAP_ROOMS.y * ROOM_SIZE.y + 24.0:
			player.respawn(spawn_position)
		player.position.x = clampf(player.position.x, 4, MAP_ROOMS.x * ROOM_SIZE.x - 4)
		_update_room()


func _has_cell(layer: TileMapLayer, point: Vector2) -> bool:
	return layer.get_cell_source_id(layer.local_to_map(layer.to_local(point))) != -1


func _update_room() -> void:
	var target := Vector2i(floori(player.position.x / ROOM_SIZE.x), floori((player.position.y - 4) / ROOM_SIZE.y))
	target.x = clampi(target.x, 0, MAP_ROOMS.x - 1)
	target.y = clampi(target.y, 0, MAP_ROOMS.y - 1)
	if target != current_room:
		current_room = target
		camera.position = Vector2(current_room) * ROOM_SIZE + ROOM_SIZE * 0.5


func _process(delta: float) -> void:
	if not ability_menu.is_open:
		clock_time += delta
		phase_time += delta
		if rift_visible:
			rift_age += delta
		if wall_age >= 0.0:
			wall_age += delta
		if arrival_age >= 0.0:
			arrival_age += delta
		if phase == Phase.LINE:
			var proximity := 1.0 - smoothstep(RIFT_DISTANCE, 67.0, absf(line_x - spawn_position.x))
			var target := proximity * smoothstep(0.0, 0.55, rift_age) if rift_visible else 0.0
			reveal_strength = lerpf(reveal_strength, target, 1.0 - exp(-5.0 * delta))
		elif phase == Phase.UNFOLD:
			var pullback := _ease_out(phase_time / PULLBACK_TIME)
			zoom_amount = lerpf(INTRO_ZOOM, 1.0, pullback)
			reveal_strength = _reveal_at_turn * (1.0 - smoothstep(0.0, PULLBACK_TIME, phase_time))
			opening = _ease_out((phase_time - PULLBACK_TIME) / UNFOLD_TIME)
			if phase_time >= PULLBACK_TIME + UNFOLD_TIME:
				phase = Phase.WORLD
				opening = 1.0
				zoom_amount = 1.0
				reveal_strength = 0.0
				player.controls_enabled = true
				hint_time = 6.0
		else:
			hint_time = maxf(0.0, hint_time - delta)
	_update_presentation()


func _ease_out(value: float) -> float:
	return 1.0 - pow(1.0 - clampf(value, 0.0, 1.0), 3.0)


func current_hint() -> String:
	if phase == Phase.LINE:
		if not rift_visible:
			return "A / D 移动，向右走走看"
		if wall_age < 1.0:
			return "呀！好痛"
		if wall_age < WALL_DIALOG_TIME:
			return "看来这里有一堵我看不见的墙"
		if at_rift():
			return "点击Z转动视角"
		return "走向身后发光的曲翘点"
	if phase == Phase.WORLD and hint_time > 0.0:
		return "A / D 移动   W 跳跃 / 上游   S 下行   Q 能力"
	return ""


func _update_presentation() -> void:
	var shader := map_display.material as ShaderMaterial
	shader.set_shader_parameter("opening", opening)
	shader.set_shader_parameter("zoom_amount", zoom_amount)
	shader.set_shader_parameter("reveal_strength", reveal_strength)
	shader.set_shader_parameter("clock_time", clock_time)
	shader.set_shader_parameter("pulse_time", phase_time if phase == Phase.UNFOLD else -1.0)
	shader.set_shader_parameter("hinge_uv", hinge_uv)
	effects.view_size = size
	effects.hinge_uv = hinge_uv
	var room_top_left := Vector2(current_room) * ROOM_SIZE + (ROOM_SIZE - VIEW_SIZE) * 0.5
	effects.player_u = (line_x - room_top_left.x) / VIEW_SIZE.x
	effects.opening = opening
	effects.zoom_amount = zoom_amount
	effects.rift_visible = rift_visible
	effects.rift_age = rift_age
	effects.reveal_strength = reveal_strength
	effects.pulse_time = phase_time if phase == Phase.UNFOLD else -1.0
	effects.wall_age = wall_age
	effects.arrival_age = arrival_age
	effects.clock_time = clock_time
	effects.queue_redraw()
	hint.text = current_hint()
	hint.visible = not ability_menu.is_open and not hint.text.is_empty()
