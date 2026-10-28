extends CanvasLayer

@onready var tut_text: RichTextLabel = $t1 / t2 / t3 / tutorial
const CHINESE_FONT = preload("res://chapters/world3d/scripts/chinese_font.gd")

func _ready() -> void:
	for label in [tut_text, $t1/t2/t3/battle_ui/tutorial]:
		for slot in ["normal_font", "bold_font", "italics_font", "bold_italics_font", "mono_font"]:
			label.add_theme_font_override(slot, CHINESE_FONT.get_font())

func display_text(string) -> void :
	if string != "":
		Glb.play_sfx("typing long.mp3")
	tut_text.visible_ratio = 0
	tut_text.text = string
	create_tween().tween_property(tut_text, "visible_ratio", 1, 0.75)

func display_text_fast(string) -> void :
	if string != "":
		Glb.play_sfx("typing short.mp3")
	tut_text.visible_ratio = 0
	tut_text.text = string
	create_tween().tween_property(tut_text, "visible_ratio", 1, 0.25)
