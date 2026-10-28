@tool
extends Node3D

const CHINESE_FONT = preload("res://chapters/world3d/scripts/chinese_font.gd")
@export_multiline var hint_text := "前方无路\n请返回"

func _process(_delta: float) -> void:
    var art := get_parent().get_node_or_null("WorldArt") as Node3D
    var collider := get_parent().get_node_or_null("CollisionShape3D") as CollisionShape3D
    if art == null or collider == null or not collider.shape is BoxShape3D: return
    var hint := art.get_node_or_null("ChineseReturnHint") as Label3D
    if hint == null:
        hint = Label3D.new()
        hint.name = "ChineseReturnHint"
        hint.font = CHINESE_FONT.get_font()
        hint.font_size = 48
        hint.pixel_size = .01
        hint.outline_size = 8
        hint.modulate = Color("fff0bb")
        hint.outline_modulate = Color("25352b")
        hint.no_depth_test = false
        hint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        art.add_child(hint)
    hint.text = hint_text
    hint.transform = collider.transform * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, collider.shape.size.y * .5 + .012, 0))
