@tool
extends StaticBody3D

const SOLID_ART = preload("res://chapters/world3d/scripts/world_art/solid_art.gd")
var _world_art: Node3D

func _ready() -> void:
    _world_art = get_node_or_null("WorldArt")
    if _world_art == null:
        _world_art = Node3D.new()
        _world_art.name = "WorldArt"
        _world_art.set_script(SOLID_ART)
        _world_art.surface_style = "Wall"
        add_child(_world_art)

func background_deactivate() -> void:
    for child in get_children():
        if child is CollisionShape3D:
            child.set_deferred("disabled", true)
    var player := get_tree().current_scene.get_node_or_null("player") if get_tree().current_scene != null else null
    var opacity := 0.0
    if player != null and global_position.z < player.global_position.z:
        opacity = 0.22
    _world_art.fade_to(opacity)

func background_activate() -> void:
    for child in get_children():
        if child is CollisionShape3D:
            child.set_deferred("disabled", false)
    _world_art.fade_to(1.0)
