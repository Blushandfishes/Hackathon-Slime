@tool
extends Label

const CHINESE_FONT = preload("res://chapters/world3d/scripts/chinese_font.gd")

func _ready() -> void:
    add_theme_font_override("font", CHINESE_FONT.get_font())
