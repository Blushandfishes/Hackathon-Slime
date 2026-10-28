@tool
extends "res://scripts/animal_well_whitebox.gd"
## Playable layer over the untouched, editable whitebox map.

signal player_died()

enum Intro { WALK, WALL, RETURN, READY, UNFOLD, PLAY, DEAD, ASCEND }
const RENDER_SIZE := Vector2i(1280, 720)
const PRESENTATION_SCALE := 4.0
const START_ROOM := Vector2i(5, 1)
const START_FEET := Vector2(1764, 272)
const START_ORIGIN := Vector2(1600, 176)
const FONT = preload("res://assets/fonts/NotoSansSC-VF.ttf")
const REVEAL_SHADER = preload("res://scripts/gameplay/dimension_reveal.gdshader")
const LINE_EFFECTS = preload("res://scripts/gameplay/line_effects.gd")
const ABILITY_MENU = preload("res://scenes/ui/ability_selector.tscn")
const WATER_CONTACT = preload("res://scripts/gameplay/water_contact.gd")

var phase: Intro = Intro.WALK
var phase_time := 0.0
var player: CharacterBody2D
var ability_menu: CanvasLayer
var tnt_ability: Node2D
var _hint: Label
var _reveal: ColorRect
var _reveal_material: ShaderMaterial
var _line: Node2D
var _transition: Tween
var _checkpoint := START_FEET
var _clock := 0.0
var _arrival := 0.0
var _hint_time := 0.0
var _open := 0.0
var _pulse := 0.0
var _view_zoom := 1.0
var _previous_feet := START_FEET
var _water_contact: RefCounted


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	_window.content_scale_size = RENDER_SIZE
	_window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	_update_view()
	# Check water after player movement, including the full TNT sweep this tick.
	process_physics_priority = 100
	player = $NormalSlime
	tnt_ability = $TNTAbility
	$Room013.setup(self)
	$Room013.activated.connect(func() -> void: _set_hint("拉杆已启动，水下的平台正在升起", 3.0))
	$Room017.setup(self)
	tnt_ability.terrain_blast.connect($Room017.explode)
	$Room001.setup(self)
	tnt_ability.terrain_blast.connect($Room001.explode)
	_water_contact = WATER_CONTACT.new()
	_water_contact.setup(self)
	_create_play_ui()
	$DimensionGate.setup(self)
	tnt_ability.inventory_changed.connect(_on_inventory_changed)
	tnt_ability.placement_failed.connect(func(message: String) -> void: _set_hint(message, 2.5))
	$Room019/TNTChest.position = $Room019/ChestSpawn.position
	$Room019/TNTChest.collected.connect(_on_tnt_collected)
	# Replace only the decorative chest in the runtime copy; keep source map intact.
	get_node("70_Interactables_交互标记").erase_cell(Vector2i(95, 60))
	start_room_14()


func _update_view() -> void:
	super._update_view()
	if not Engine.is_editor_hint() and is_instance_valid(_camera):
		_camera.zoom *= PRESENTATION_SCALE


func _create_play_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "DimensionPresentation"
	canvas.layer = 10
	add_child(canvas)
	_reveal = ColorRect.new()
	_reveal.name = "PaperReveal"
	_reveal.size = Vector2(RENDER_SIZE)
	_reveal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reveal_material = ShaderMaterial.new()
	_reveal_material.shader = REVEAL_SHADER
	_reveal.material = _reveal_material
	canvas.add_child(_reveal)
	_line = Node2D.new()
	_line.name = "SliceAndRipples"
	_line.set_script(LINE_EFFECTS)
	_line.scale = Vector2.ONE * PRESENTATION_SCALE
	canvas.add_child(_line)
	_hint = Label.new()
	_hint.name = "Instructions"
	_hint.position = Vector2(12, 142) * PRESENTATION_SCALE
	_hint.size = Vector2(296, 34) * PRESENTATION_SCALE
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint_font := FontVariation.new()
	hint_font.base_font = FONT
	hint_font.variation_opentype = {2003265652: 600.0}
	_hint.add_theme_font_override("font", hint_font)
	_hint.add_theme_font_size_override("font_size", 40)
	_hint.add_theme_color_override("font_color", Color("d7ebf2"))
	_hint.add_theme_color_override("font_shadow_color", Color("060b15"))
	_hint.add_theme_constant_override("shadow_offset_x", 3)
	_hint.add_theme_constant_override("shadow_offset_y", 3)
	canvas.add_child(_hint)
	ability_menu = ABILITY_MENU.instantiate()
	add_child(ability_menu)
	ability_menu.opened_changed.connect(_on_ability_menu_changed)
	ability_menu.ability_selected.connect(func(ability: StringName) -> void: tnt_ability.select(ability))


func start_room_14() -> void:
	_cancel_transition()
	tnt_ability.clear_charges()
	ability_menu.set_open(false)
	preview_room = START_ROOM
	overview = false
	_update_view()
	_checkpoint = START_FEET
	player.set_dimension(1)
	player.respawn(Vector2(1632, START_FEET.y))
	player.modulate = Color.WHITE
	_previous_feet = player.global_position
	player.sprite.hide()
	player.one_dimensional_bounds = Vector2(1612, 1908)
	player.controls_enabled = true
	phase = Intro.WALK
	phase_time = 0.0
	_open = 0.0
	_pulse = 0.0
	_view_zoom = 1.0
	_arrival = 0.0
	_clock = 0.0
	_reveal.show()
	_line.show()
	_set_hint("按 D 向右移动，A 向左移动")
	_update_presentation()


func enter_test_room() -> void:
	_cancel_transition()
	tnt_ability.clear_charges()
	ability_menu.set_open(false)
	# Recreate only the test instance so popped bubbles are available again.
	var previous := $Room007
	var origin: Vector2 = previous.position
	remove_child(previous)
	previous.queue_free()
	var test_room := preload("res://scenes/tests/room_007_test.tscn").instantiate()
	test_room.name = "Room007"
	test_room.position = origin
	add_child(test_room)
	_water_contact.setup(self)
	_checkpoint = test_room.get_node("Spawn").global_position
	player.set_dimension(2)
	player.respawn(_checkpoint)
	player.modulate = Color.WHITE
	_previous_feet = player.global_position
	player.controls_enabled = true
	phase = Intro.PLAY
	preview_room = Vector2i(6, 0)
	_open = 1.0
	_reveal.hide()
	_line.hide()
	_set_hint("A/D 移动 · W 二段跳 · S 下穿 · 触水危险\nQ 能力 · F7 重置测试 · F8 返回开场", 8.0)


func enter_tnt_room() -> void:
	_cancel_transition()
	tnt_ability.clear_charges()
	ability_menu.set_open(false)
	_checkpoint = $Room019/Spawn.global_position
	player.set_dimension(2)
	player.respawn(_checkpoint)
	player.modulate = Color.WHITE
	_previous_feet = player.global_position
	player.controls_enabled = true
	phase = Intro.PLAY
	preview_room = Vector2i(2, 2)
	_open = 1.0
	_reveal.hide()
	_line.hide()
	_set_hint("向左触碰宝箱，获得 TNT\n左键放置 · 两秒后爆炸 · Q 切换能力" if not tnt_ability.unlocked else "左键放置 TNT · 两秒后爆炸\n靠近爆点借力跃起 · F9 返回房间入口", 8.0)


func _on_tnt_collected(_body: CharacterBody2D) -> void:
	tnt_ability.acquire_tnt()
	_set_hint("获得 TNT！左键放置，两秒后爆炸\n靠近借力飞行，沿爆点向外飞行十格", 6.0)


func enter_lift_room() -> void:
	_cancel_transition()
	tnt_ability.clear_charges()
	ability_menu.set_open(false)
	_checkpoint = $Room013/Spawn.global_position
	_return_to_spawn()
	_set_hint("触碰拉杆，让水下的平台浮起\n碰到水面会死亡，请从平台上通过", 6.0)


func _on_inventory_changed(unlocked: bool, selected: StringName) -> void:
	ability_menu.set_inventory(unlocked, selected)


func enter_breakable_room() -> void:
	_cancel_transition()
	tnt_ability.clear_charges()
	ability_menu.set_open(false)
	_checkpoint = $Room017/Spawn.global_position
	_return_to_spawn()
	_set_hint("靠近挡路木块放置 TNT，炸开向上的通道" if tnt_ability.unlocked else "挡路的木块可以炸开\n先去 019 房间的宝箱获得 TNT", 6.0)


func enter_soil_room() -> void:
	_cancel_transition()
	tnt_ability.clear_charges()
	ability_menu.set_open(false)
	_checkpoint = $Room001/Spawn.global_position
	_return_to_spawn()
	_set_hint("靠近浅褐色土块放置 TNT，炸开堵口" if tnt_ability.unlocked else "浅褐色土块可以炸开\n先去 019 房间的宝箱获得 TNT", 6.0)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(player) or ability_menu.is_open():
		return
	phase_time += delta
	_clock += delta
	_arrival = maxf(0.0, _arrival - delta * 3.5)
	if phase == Intro.WALK and player.position.x >= player.one_dimensional_bounds.y - 0.1:
		phase = Intro.WALL
		phase_time = 0.0
		_arrival = 1.0
		_set_hint("呀！好痛……\n看来这里有一堵我看不见的墙。")
	elif phase == Intro.WALL and phase_time > 2.4:
		phase = Intro.RETURN
		_set_hint("身后出现了光……按 A 走向曲翘点")
	if phase in [Intro.WALL, Intro.RETURN, Intro.READY]:
		var near_warp: bool = absf(player.position.x - START_FEET.x) < 7.0
		if near_warp and phase != Intro.READY:
			phase = Intro.READY
			_arrival = 1.0
			_set_hint("点击 Z 转动视角")
		elif not near_warp and phase == Intro.READY:
			phase = Intro.RETURN
			_set_hint("靠近蓝色曲翘点，看看线的另一面")
	if phase == Intro.PLAY:
		if _update_environment():
			return
		var extent := Vector2(ROOM_SIZE * map_rooms)
		player.position.x = clampf(player.position.x, 4.0, extent.x - 4.0)
		if player.position.y > extent.y + 16.0 or player.position.y < -40.0:
			_return_to_spawn()
		_previous_feet = player.global_position
		var room := Vector2i(floori(player.position.x / ROOM_SIZE.x), floori(player.position.y / ROOM_SIZE.y))
		if room != preview_room:
			preview_room = room
		if _hint_time > 0.0:
			_hint_time -= delta
			if _hint_time <= 0.0:
				_hint.text = ""
	_update_presentation()


func _update_presentation() -> void:
	if phase >= Intro.PLAY:
		return
	var warp := START_FEET - START_ORIGIN + Vector2(0, -2)
	var proximity := clampf(1.0 - absf(player.position.x - START_FEET.x) / 100.0, 0.0, 1.0)
	_reveal_material.set_shader_parameter("anchor", warp / Vector2(VIEW_SIZE))
	_reveal_material.set_shader_parameter("openness", _open)
	_reveal_material.set_shader_parameter("view_zoom", _view_zoom)
	_reveal_material.set_shader_parameter("proximity", proximity if phase >= Intro.WALL else 0.0)
	_reveal_material.set_shader_parameter("pulse", _pulse)
	_reveal_material.set_shader_parameter("effect_time", _clock)
	_reveal_material.set_shader_parameter("warp_active", 1.0 if phase >= Intro.WALL else 0.0)
	_line.player_point = Vector2(player.position.x - START_ORIGIN.x, warp.y)
	_line.warp_point = warp
	_line.warp_visible = phase >= Intro.WALL
	_line.openness = _open
	_line.arrival = _arrival
	_line.time = _clock
	_line.proximity = proximity if phase >= Intro.WALL else 0.0
	_line.queue_redraw()


func unfold() -> void:
	if phase != Intro.READY:
		return
	phase = Intro.UNFOLD
	player.controls_enabled = false
	player.respawn(START_FEET)
	_previous_feet = player.global_position
	player.sprite.show()
	_set_hint("")
	_arrival = 1.0
	_pulse = 0.001
	_transition = create_tween()
	_transition.tween_property(self, "_view_zoom", 1.12, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_transition.parallel().tween_property(self, "_pulse", 0.3, 0.16)
	_transition.tween_property(self, "_view_zoom", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_transition.parallel().tween_property(self, "_pulse", 1.0, 0.6)
	_transition.tween_property(self, "_open", 1.0, 1.1).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_transition.tween_callback(_finish_unfold)


func _finish_unfold() -> void:
	phase = Intro.PLAY
	player.set_dimension(2)
	player.controls_enabled = true
	_reveal.hide()
	_line.hide()
	_set_hint("A/D 移动 · W / 空格 二段跳 · Q 能力\nF7 测试房间 · F9 前往 019 宝箱", 7.0)


func _update_environment() -> bool:
	if _water_contact.touches_water(_previous_feet, player.global_position):
		_die_in_water()
		return true
	var center := player.global_position + Vector2(0, -4)
	player.in_water = false
	player.on_climbable = _tile_at("40_Climb_梯子", center)
	for area: Node in get_tree().get_nodes_in_group("slime_climbable"):
		if area.overlaps_body(player):
			player.on_climbable = true
	if _tile_at("60_Hazards_危险物", center):
		_return_to_spawn()
		return true
	return false


func _die_in_water() -> void:
	if phase != Intro.PLAY:
		return
	phase = Intro.DEAD
	player.controls_enabled = false
	tnt_ability.clear_charges()
	_set_hint("碰到水了……回到出生点", 0.0)
	player_died.emit()
	_cancel_transition()
	_transition = create_tween()
	_transition.tween_property(player, "modulate", Color(0.35, 0.8, 1.0, 0.0), 0.18)
	_transition.tween_interval(0.14)
	_transition.tween_callback(_return_to_spawn)


func _return_to_spawn() -> void:
	player.set_dimension(2)
	player.respawn(_checkpoint)
	player.modulate = Color.WHITE
	_previous_feet = player.global_position
	phase = Intro.PLAY
	player.controls_enabled = not ability_menu.is_open()
	preview_room = Vector2i(floori(_checkpoint.x / ROOM_SIZE.x), floori(_checkpoint.y / ROOM_SIZE.y))
	_open = 1.0
	_reveal.hide()
	_line.hide()
	_set_hint("小心避开水面", 2.5)


func _tile_at(layer_name: String, point: Vector2) -> bool:
	var layer := get_node(layer_name) as TileMapLayer
	return layer.get_cell_source_id(layer.local_to_map(layer.to_local(point))) != -1


func _on_ability_menu_changed(opened: bool) -> void:
	player.controls_enabled = not opened and phase not in [Intro.UNFOLD, Intro.DEAD, Intro.ASCEND]
	tnt_ability.set_fuse_paused(opened)
	$Room013.set_paused(opened)
	$Room017.set_paused(opened)
	$Room001.set_paused(opened)
	$DimensionGate.set_paused(opened)
	if _transition != null and _transition.is_valid():
		if opened:
			_transition.pause()
		else:
			_transition.play()


func _cancel_transition() -> void:
	$DimensionGate.cancel_unfold()
	if _transition != null and _transition.is_valid():
		_transition.kill()
	_transition = null


func _set_hint(message: String, seconds: float = 0.0) -> void:
	_hint.text = message
	_hint_time = seconds


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or ability_menu == null or ability_menu.is_open():
		return
	if phase == Intro.ASCEND:
		return
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	match key:
		KEY_F7:
			enter_test_room()
		KEY_F8:
			start_room_14()
		KEY_F9:
			enter_tnt_room()
		KEY_F10:
			enter_lift_room()
		KEY_F11:
			enter_breakable_room()
		KEY_F12:
			enter_soil_room()
		_:
			if event.is_action_pressed("dimension_unfold"):
				if not $DimensionGate.begin_unfold():
					unfold()
			else:
				return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or ability_menu == null or ability_menu.is_open():
		return
	if phase == Intro.PLAY and event.is_action_pressed("use_item"):
		tnt_ability.try_place()
		get_viewport().set_input_as_handled()
