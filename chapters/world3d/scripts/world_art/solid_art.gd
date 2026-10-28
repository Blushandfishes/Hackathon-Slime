@tool
extends Node3D
## Editable collision is the single source of truth for every solid visual surface.
const BUILDER = preload("res://chapters/world3d/scripts/world_art/mesh_builder.gd")
@export var collision_path: NodePath = NodePath("../CollisionShape3D")
@export_enum("Grass", "Ruins", "Pillar", "Wall", "Stair") var surface_style: String = "Grass"
var _signature: String = ""
var _opacity: float = 1.0

func _ready() -> void:
    rebuild()
    set_process(Engine.is_editor_hint())

func _process(_delta: float) -> void:
    if _signature != signature():
        rebuild()

func signature() -> String:
    var collider := get_node_or_null(collision_path) as CollisionShape3D
    if collider == null or collider.shape == null:
        return ""
    var geometry = collider.shape.size if collider.shape is BoxShape3D else collider.shape.points
    return str(collision_path, surface_style, collider.transform, geometry)

func rebuild() -> void:
    var collider := get_node_or_null(collision_path) as CollisionShape3D
    if collider == null or collider.shape == null:
        return
    # Preserve legacy node names for inherited level overrides, but never render the old skin.
    for sibling in get_parent().get_children():
        if sibling is Sprite3D:
            sibling.visible = false
    for child in get_children():
        remove_child(child)
        child.queue_free()
    var visual := MeshInstance3D.new()
    visual.name = "SolidSurface"
    if collider.shape is BoxShape3D:
        visual.mesh = BUILDER.box_from_shape(collider.shape, collider.transform, surface_style)
    elif collider.shape is ConvexPolygonShape3D:
        visual.mesh = BUILDER.convex_from_shape(collider.shape, collider.transform, surface_style)
    else:
        return
    add_child(visual)
    visual.transparency = 1.0 - _opacity
    if surface_style == "Stair":
        var ladder := MeshInstance3D.new()
        ladder.name = "ClimbMarker"
        ladder.mesh = BUILDER.ladder_mesh(collider.shape, collider.transform)
        ladder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(ladder)
    if collider.shape is BoxShape3D:
        _add_route_marks(collider)
        if surface_style == "Pillar":
            _add_banner(collider)
    _signature = signature()

func _add_route_marks(collider: CollisionShape3D) -> void:
    for old_face in get_parent().get_children():
        if not old_face is Sprite3D or old_face.texture == null:
            continue
        if not old_face.texture.resource_path.ends_with("fence_2_arrow.png"):
            continue
        var normal: Vector3 = old_face.transform.basis.z.normalized()
        var local_normal: Vector3 = collider.transform.basis.inverse() * normal
        var axis := local_normal.abs().max_axis_index()
        var half: Vector3 = collider.shape.size * 0.5
        var location: Vector3 = collider.transform.affine_inverse() * old_face.position
        location[axis] = signf(local_normal[axis]) * half[axis]
        var point: Vector3 = collider.transform * location + normal * 0.008
        var arrow := PackedVector2Array([
            Vector2(-0.12,-0.38),Vector2(0.12,-0.38),Vector2(0.12,0.10),
            Vector2(0.34,0.10),Vector2(0,0.44),Vector2(-0.34,0.10),Vector2(-0.12,0.10)])
        var indices := Geometry2D.triangulate_polygon(arrow)
        var st := SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        var mat := StandardMaterial3D.new()
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.albedo_color = Color("8fc5d2")
        mat.cull_mode = BaseMaterial3D.CULL_DISABLED
        st.set_material(mat)
        for index in indices:
            st.set_normal(normal)
            var p := arrow[index]
            st.add_vertex(point + old_face.transform.basis.x.normalized() * p.x + old_face.transform.basis.y.normalized() * p.y)
        var mark := MeshInstance3D.new()
        mark.name = "RouteArrow_" + str(old_face.name)
        mark.mesh = st.commit()
        mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(mark)

func _add_banner(collider: CollisionShape3D) -> void:
    var half: Vector3 = collider.shape.size * 0.5
    var flag := Sprite3D.new()
    flag.name = "RuinBanner"
    flag.texture = load("res://chapters/world3d/assets/world_pack/10/vol3/castle/banner_blue.png")
    flag.pixel_size = 1.2 / float(flag.texture.get_height())
    flag.transform = collider.transform
    flag.position = collider.transform * Vector3(0, half.y - 0.9, half.z + 0.008)
    flag.scale.x *= 0.8 / 1.2
    flag.shaded = true
    flag.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
    flag.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
    flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(flag)

func use_collision(path: NodePath) -> void:
    collision_path = path
    rebuild()

func set_opacity(value: float) -> void:
    _opacity = value
    for child in get_children():
        if child is GeometryInstance3D:
            child.transparency = 1.0 - value
    visible = value > 0.001

func fade_to(value: float) -> void:
    # Compatibility does not support GeometryInstance3D.transparency. A disabled
    # obstacle must not still look solid in the projected 2D view.
    set_opacity(1.0 if value >= 0.99 else 0.0)
