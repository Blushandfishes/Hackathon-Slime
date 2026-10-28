extends CanvasLayer
## The host owns inventory and movement/animation pause state.

signal opened_changed(opened: bool)
signal ability_selected(ability: StringName)

const CHINESE_FONT = preload("res://assets/fonts/NotoSansSC-VF.ttf")
@export var enabled: bool = true
var _opened: bool = false
var _screen: Control
var _menu_font: FontVariation
var _empty: Label
var _tnt_button: Button
var _normal_button: Button
var _tnt_unlocked := false
var _selected_ability: StringName = &""
var _ui_scale := 1.0


func _ready() -> void:
	layer = 120
	_ui_scale = get_viewport().get_visible_rect().size.y / 180.0
	_menu_font = FontVariation.new()
	_menu_font.base_font = CHINESE_FONT
	_menu_font.variation_opentype = {2003265652: 600.0}
	_screen = Control.new()
	_screen.name = "AbilityScreen"
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_screen)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.045, 0.76)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(shade)
	var panel := PanelContainer.new()
	panel.name = "Abilities"
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -108 * _ui_scale
	panel.offset_right = 108 * _ui_scale
	panel.offset_top = -56 * _ui_scale
	panel.offset_bottom = 56 * _ui_scale
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101e2c")
	style.border_color = Color("577d96")
	style.set_border_width_all(maxi(1, roundi(_ui_scale * 0.5)))
	style.content_margin_left = 14 * _ui_scale
	style.content_margin_right = 14 * _ui_scale
	style.content_margin_top = 10 * _ui_scale
	style.content_margin_bottom = 10 * _ui_scale
	panel.add_theme_stylebox_override("panel", style)
	_screen.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", roundi(8 * _ui_scale))
	panel.add_child(column)
	column.add_child(_label("能力", 13, Color("d6efff")))
	_empty = _label("暂无能力", 10, Color("8ea9bc"))
	_empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(_empty)
	_tnt_button = _ability_button(column, &"tnt")
	_tnt_button.icon = preload("res://assets/tnt/tnt_icon.tres")
	_tnt_button.expand_icon = true
	_tnt_button.add_theme_constant_override("icon_max_width", roundi(10 * _ui_scale))
	_normal_button = _ability_button(column, &"")
	column.add_child(_label("Q / Esc 返回", 8, Color("a2bdce")))
	_refresh_inventory()
	_screen.hide()


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", _menu_font)
	label.add_theme_font_size_override("font_size", roundi(font_size * _ui_scale))
	label.add_theme_color_override("font_color", color)
	return label


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("select_ability") and (enabled or _opened):
		set_open(not _opened)
		get_viewport().set_input_as_handled()
	elif _opened and event.is_action_pressed("ui_cancel"):
		set_open(false)
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _opened


func set_open(opened: bool) -> void:
	if _opened == opened:
		return
	_opened = opened
	_screen.visible = opened
	opened_changed.emit(opened)
	if opened and _tnt_unlocked:
		_tnt_button.grab_focus()


func set_inventory(tnt_unlocked: bool, selected_ability: StringName) -> void:
	_tnt_unlocked = tnt_unlocked
	_selected_ability = selected_ability
	if is_node_ready():
		_refresh_inventory()


func _ability_button(column: VBoxContainer, ability: StringName) -> Button:
	var button := Button.new()
	button.add_theme_font_override("font", _menu_font)
	button.add_theme_font_size_override("font_size", roundi(10 * _ui_scale))
	button.custom_minimum_size.y = 20 * _ui_scale
	button.pressed.connect(func() -> void:
		_selected_ability = ability
		_refresh_inventory()
		ability_selected.emit(ability)
		set_open(false)
	)
	column.add_child(button)
	return button


func _refresh_inventory() -> void:
	_empty.visible = not _tnt_unlocked
	_tnt_button.visible = _tnt_unlocked
	_normal_button.visible = _tnt_unlocked
	_tnt_button.text = ("已选 · " if _selected_ability == &"tnt" else "") + "TNT · 左键放置"
	_normal_button.text = ("已选 · " if _selected_ability == &"" else "") + "普通形态"
