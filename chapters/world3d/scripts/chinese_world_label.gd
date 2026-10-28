@tool
extends Label3D

const CHINESE_FONT = preload("res://chapters/world3d/scripts/chinese_font.gd")
@export var bubble_anchor: NodePath

func _ready() -> void:
    font = CHINESE_FONT.get_font()
    set_process(not bubble_anchor.is_empty())

func _process(_delta: float) -> void:
    var anchor := get_node_or_null(bubble_anchor) as AnimatedSprite3D
    if anchor:
        position = anchor.position
        text = "嘿嘿嘿！" if anchor.animation == &"evil" else "救命！"
