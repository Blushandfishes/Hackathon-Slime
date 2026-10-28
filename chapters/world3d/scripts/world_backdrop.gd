@tool
extends Node3D

const TREE = preload("res://chapters/world3d/assets/world_pack/10/forest/trees/tree_oak.png")
const PINE = preload("res://chapters/world3d/assets/world_pack/10/forest/trees/tree_pine.png")
const CLOUD = preload("res://chapters/world3d/assets/world_pack/00/forest/clouds_sky/cloud_large.png")
var _built := false

func _ready() -> void:
    # Distant scenery is only visible in the side-on projection and has no physics.
    for child in get_children():
        if child is Sprite3D:
            child.hide()
    _build()

func _build() -> void:
    if _built: return
    _built = true
    for layer in range(2):
        var row := Node3D.new()
        row.name = "DistantForest%d" % layer
        add_child(row)
        row.position.z = -122.0 + layer * 1.0
        for i in range(53):
            var sprite := Sprite3D.new()
            sprite.texture = TREE if (i + layer) % 3 != 0 else PINE
            sprite.pixel_size = .052 if layer == 0 else .036
            sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
            sprite.modulate = Color("52666a") if layer == 0 else Color("7a8a7d")
            sprite.position = Vector3(-155 + i * 6.0, 3.2 if layer == 0 else 1.0, 0)
            sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            row.add_child(sprite)
        if layer == 0:
            for i in range(14):
                var cloud := Sprite3D.new()
                cloud.texture = CLOUD
                cloud.pixel_size = .06
                cloud.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
                cloud.modulate = Color(.44, .52, .55, .35)
                cloud.position = Vector3(-156 + i * 24.0, 10.5 + sin(i * 2.1) * 1.5, -.5)
                row.add_child(cloud)

func _process(_delta: float) -> void:
    if Engine.is_editor_hint(): return
    var player = get_parent().get_node_or_null("player")
    if player == null: return
    visible = player.BUDGET <= 1
    var camera_root = get_parent().get_node_or_null("cam-root-1")
    if camera_root:
        get_node("DistantForest0").position.x = camera_root.position.x * .16
        get_node("DistantForest1").position.x = camera_root.position.x * .08
