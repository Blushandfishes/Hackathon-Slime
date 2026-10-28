@tool
extends "res://scripts/levels/main/main_levels.gd"
## Requested 2D mechanics over the current local map, without dimensional intros.

signal player_died()
signal player_respawned()

const START_FEET := Vector2(1764, 272)
const START_ROOM := Vector2i(5, 1)
const WATER_CONTACT = preload("res://scripts/gameplay/water_contact.gd")
const ABILITY_MENU = preload("res://scenes/ui/ability_selector.tscn")

var player: CharacterBody2D
var tnt_ability: Node2D
var ability_menu: CanvasLayer
var audio: Node
var _water_contact: RefCounted
var _previous_feet := START_FEET
var _checkpoint := START_FEET
var _respawning := false
var _respawn_tween: Tween
var _hint: Label
var _hint_time := 0.0


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	# Double rendering resolution keeps the room view and original sprite pixels.
	_window.content_scale_size = Vector2i(640, 360)
	_window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
	_update_view()
	process_physics_priority = 100
	_bind_test_inputs()
	player = $NormalSlime
	tnt_ability = $TNTAbility
	audio = $GameAudio
	player.jumped.connect(audio.play_jump)
	audio.play_music()
	_create_test_ui()
	for room_name: String in ["Room013", "Room017", "Room001"]:
		var mechanism := get_node(room_name)
		if mechanism.has_method("setup"):
			mechanism.setup(self)
		if mechanism.has_method("explode"):
			tnt_ability.terrain_blast.connect(mechanism.explode)
	$Room013.activated.connect(func() -> void: _set_hint("拉杆已启动，平台正在升起", 3.0))
	tnt_ability.inventory_changed.connect(ability_menu.set_inventory)
	tnt_ability.placement_failed.connect(func(message: String) -> void: _set_hint(message, 2.5))
	tnt_ability.acquire_tnt()
	_water_contact = WATER_CONTACT.new()
	_water_contact.setup(self)
	enter_room(14)
	_set_hint("A/D 移动 · W/空格 二段跳 · Q 能力 · 左键 TNT\nF10 拉杆 · F11 木块 · F12 土块 · R 回出生点", 8.0)


func _bind_test_inputs() -> void:
	if not InputMap.has_action("select_ability"):
		InputMap.add_action("select_ability")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_Q
		InputMap.action_add_event("select_ability", key)
	if not InputMap.has_action("use_item"):
		InputMap.add_action("use_item")
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("use_item", mouse)


func _update_view() -> void:
	super._update_view()
	if not Engine.is_editor_hint() and is_instance_valid(_camera):
		_camera.zoom = Vector2(2, 2)


func _create_test_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "TestInstructions"
	canvas.layer = 20
	add_child(canvas)
	_hint = Label.new()
	_hint.position = Vector2(12, 306)
	_hint.size = Vector2(616, 48)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", Color("d7ebf2"))
	_hint.add_theme_color_override("font_shadow_color", Color("060b15"))
	_hint.add_theme_constant_override("shadow_offset_x", 1)
	_hint.add_theme_constant_override("shadow_offset_y", 1)
	canvas.add_child(_hint)
	ability_menu = ABILITY_MENU.instantiate()
	add_child(ability_menu)
	ability_menu.opened_changed.connect(_on_ability_menu_changed)
	ability_menu.ability_selected.connect(tnt_ability.select)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(player) or _respawning or ability_menu.is_open():
		return
	if _water_contact.touches_water(_previous_feet, player.global_position):
		_begin_respawn("碰到水了，正在回到出生点")
		return
	player.in_water = false
	var center := player.global_position + Vector2(0, -4)
	player.on_climbable = _tile_at("32_Climb_梯子", center)
	for area: Node in get_tree().get_nodes_in_group("slime_climbable"):
		if is_ancestor_of(area) and area is Area2D and area.overlaps_body(player):
			player.on_climbable = true
	var extent := Vector2(ROOM_SIZE * map_rooms)
	if _tile_at("60_Hazards_危险物", center) or player.position.y > extent.y + 16 or player.position.y < -40:
		_begin_respawn("回到出生点")
		return
	player.position.x = clampf(player.position.x, 4, extent.x - 4)
	_previous_feet = player.global_position
	var room := Vector2i(floori(player.position.x / ROOM_SIZE.x), floori(player.position.y / ROOM_SIZE.y))
	if room != preview_room:
		preview_room = room
	if _hint_time > 0:
		_hint_time -= delta
		if _hint_time <= 0:
			_hint.text = ""


func _tile_at(layer_name: String, point: Vector2) -> bool:
	var layer := get_node(layer_name) as TileMapLayer
	return layer.get_cell_source_id(layer.local_to_map(layer.to_local(point))) != -1


func enter_room(number: int) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(player):
		return
	if _respawn_tween != null and _respawn_tween.is_valid():
		_respawn_tween.kill()
	_respawning = false
	ability_menu.enabled = true
	ability_menu.set_open(false)
	tnt_ability.clear_charges()
	match number:
		1, 13, 17:
			_checkpoint = get_node("Room%03d/Spawn" % number).global_position
		_:
			_checkpoint = START_FEET
	_respawn_player()
	_set_hint("房间 %03d · Q 选择 TNT · 左键放置 · M 音乐 · N 音效" % number, 5.0)


func restart_level() -> void:
	enter_room(14)


func _begin_respawn(message: String) -> void:
	if _respawning:
		return
	_respawning = true
	player.controls_enabled = false
	tnt_ability.clear_charges()
	player_died.emit()
	_set_hint(message)
	_respawn_tween = create_tween()
	_respawn_tween.tween_property(player, "modulate", Color(0.35, 0.8, 1.0, 0.0), 0.18)
	_respawn_tween.tween_interval(0.14)
	_respawn_tween.tween_callback(_respawn_player)


func _respawn_player() -> void:
	_respawning = false
	ability_menu.enabled = true
	player.respawn(_checkpoint)
	player.modulate = Color.WHITE
	player.controls_enabled = not ability_menu.is_open()
	_previous_feet = player.global_position
	preview_room = Vector2i(floori(_checkpoint.x / ROOM_SIZE.x), floori(_checkpoint.y / ROOM_SIZE.y))
	player_respawned.emit()


func _on_ability_menu_changed(opened: bool) -> void:
	player.controls_enabled = not opened and not _respawning
	tnt_ability.set_fuse_paused(opened)
	for room_name: String in ["Room013", "Room017", "Room001"]:
		get_node(room_name).set_paused(opened)
	if _respawn_tween != null and _respawn_tween.is_valid():
		if opened:
			_respawn_tween.pause()
		else:
			_respawn_tween.play()


func _set_hint(message: String, seconds: float = 0.0) -> void:
	if is_instance_valid(_hint):
		_hint.text = message
		_hint_time = seconds


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(player) or ability_menu.is_open():
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	match key:
		KEY_R, KEY_F8:
			restart_level()
		KEY_F10:
			enter_room(13)
		KEY_F11:
			enter_room(17)
		KEY_F12:
			enter_room(1)
		KEY_M:
			audio.music_enabled = not audio.music_enabled
		KEY_N:
			audio.sound_enabled = not audio.sound_enabled
		_:
			return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(player) or _respawning or ability_menu.is_open():
		return
	if event.is_action_pressed("use_item"):
		tnt_ability.try_place()
		get_viewport().set_input_as_handled()
