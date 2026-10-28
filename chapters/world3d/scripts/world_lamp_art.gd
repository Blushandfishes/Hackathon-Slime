@tool
extends Node3D

const LAMP = preload("res://chapters/world3d/assets/world_pack/10/vol2/cave/lantern.png")

func _ready() -> void:
    var material := StandardMaterial3D.new()
    material.albedo_texture = LAMP
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    for i in range(4):
        var face := MeshInstance3D.new()
        var quad := QuadMesh.new()
        quad.size = Vector2(.58, .76)
        quad.material = material
        face.mesh = quad
        face.rotation.y = i * PI / 2.0
        face.position = Vector3(sin(face.rotation.y) * .356, 1.96, cos(face.rotation.y) * .356)
        face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(face)

func _process(_delta: float) -> void:
    var solid = get_parent().get_node_or_null("WorldArt")
    if solid: visible = solid.visible
