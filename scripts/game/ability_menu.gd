extends Control
## Empty ability inventory. Selection only moves focus; it never equips a power.

signal closed

var is_open: bool = false
var abilities: Array = []
var selected_ability: Variant = null
var selected_slot: int = 0

var _panel: PanelContainer
var _slots: Array[Button] = []
var _empty_style: StyleBoxFlat
var _selected_style: StyleBoxFlat


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_empty_style = _box(Color("132631"), Color("355263"), 1, 7)
	_selected_style = _box(Color("1c3b4b"), Color("83d9ec"), 2, 7)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.04, 0.82)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	var panel_style := _box(Color("101c29"), Color("547b91"), 1, 12)
	panel_style.content_margin_left = 22
	panel_style.content_margin_right = 22
	panel_style.content_margin_top = 18
	panel_style.content_margin_bottom = 18
	_panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_panel.add_child(column)
	column.add_child(_label("能力", 24, Color("e5f5fa")))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	for index in range(8):
		var slot := Button.new()
		slot.name = "EmptySlot%d" % (index + 1)
		slot.focus_mode = Control.FOCUS_NONE
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(0, 48)
		slot.pressed.connect(_select.bind(index))
		grid.add_child(slot)
		_slots.append(slot)
	column.add_child(_label("暂无能力", 16, Color("adbfcb")))
	column.add_child(_label("WASD 选择    Q / Esc 返回", 14, Color("86a4b8")))
	resized.connect(_relayout)
	_relayout()
	_select(0)
	hide()


func open_menu() -> void:
	is_open = true
	selected_ability = null
	show()
	grab_focus()


func close_menu() -> void:
	if not is_open:
		return
	is_open = false
	selected_ability = null
	hide()
	release_focus()
	closed.emit()


func _gui_input(event: InputEvent) -> void:
	if not is_open or not event is InputEventKey or not event.pressed:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	var column := selected_slot % 4
	var row := selected_slot / 4
	match key:
		KEY_A, KEY_LEFT: column = posmod(column - 1, 4)
		KEY_D, KEY_RIGHT: column = posmod(column + 1, 4)
		KEY_W, KEY_UP: row = posmod(row - 1, 2)
		KEY_S, KEY_DOWN: row = posmod(row + 1, 2)
		KEY_ESCAPE:
			close_menu()
			accept_event()
			return
		_:
			return
	_select(row * 4 + column)
	accept_event()


func _select(index: int) -> void:
	selected_slot = clampi(index, 0, 7)
	selected_ability = null
	for slot_index in range(_slots.size()):
		var style := _selected_style if slot_index == selected_slot else _empty_style
		for state in ["normal", "hover", "pressed", "focus"]:
			_slots[slot_index].add_theme_stylebox_override(state, style)
	if is_open:
		grab_focus()


func _relayout() -> void:
	if is_instance_valid(_panel):
		_panel.custom_minimum_size.x = clampf(size.x - 40.0, 260.0, 500.0)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _box(fill: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	return style
