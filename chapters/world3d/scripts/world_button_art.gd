@tool
extends Node3D
## The source is a side view. Sample its opaque paint onto real faces instead
## of laying the entire side-view sprite horizontally on the floor.
const PAINT = preload("res://chapters/world3d/assets/world_pack/70/vol2/gadgets/button_up.png")
const SURFACE = preload("res://chapters/world3d/scripts/world_button_surface.gdshader")
const FLOOR_Y := -0.28125
const UP_Y := FLOOR_Y + 0.17
const DOWN_Y := FLOOR_Y + 0.075
var _cap: MeshInstance3D
var pressed := false

func _ready() -> void:
    for child in get_parent().get_children():
        if child is Sprite3D: child.hide()
    _part("BaseOutline", Vector3(1.8, .045, 1.8), FLOOR_Y + .0225,
        _paint(Vector4(19.0/64, 50.0/64, 25.0/64, 1.0/64)))
    _part("StoneBase", Vector3(1.72, .07, 1.72), FLOOR_Y + .062,
        _paint(Vector4(12.0/64, 54.0/64, 40.0/64, 6.0/64)))
    _part("Recess", Vector3(1.34, .025, 1.34), FLOOR_Y + .104,
        _paint(Vector4(19.0/64, 50.0/64, 25.0/64, 1.0/64)))
    _cap = _part("PressureCap", Vector3(1.22, .16, 1.22), UP_Y,
        _paint(Vector4(20.0/64, 39.0/64, 26.0/64, 8.0/64)))
    _part("CapHighlight", Vector3(1.05, .009, 1.05), .084,
        _paint(Vector4(20.0/64, 35.0/64, 26.0/64, 1.0/64)), _cap)

func _paint(rect: Vector4) -> ShaderMaterial:
    var material := ShaderMaterial.new()
    material.shader = SURFACE
    material.set_shader_parameter("paint_texture", PAINT)
    material.set_shader_parameter("paint_rect", rect)
    return material

func _part(label: String, size: Vector3, y: float, material: Material, parent: Node3D = null) -> MeshInstance3D:
    var part := MeshInstance3D.new()
    part.name = label
    part.position.y = y
    part.mesh = _beveled_box(size, material)
    (self if parent == null else parent).add_child(part)
    return part

func _beveled_box(size: Vector3, material: Material) -> ArrayMesh:
    var x := size.x * .5
    var z := size.z * .5
    var cut := minf(x, z) * .14
    var ring := PackedVector2Array([
        Vector2(-x+cut,-z), Vector2(x-cut,-z), Vector2(x,-z+cut), Vector2(x,z-cut),
        Vector2(x-cut,z), Vector2(-x+cut,z), Vector2(-x,z-cut), Vector2(-x,-z+cut)])
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    st.set_material(material)
    for i in range(8):
        var next := (i+1)%8
        var a := Vector3(ring[i].x, -size.y*.5, ring[i].y)
        var b := Vector3(ring[next].x, -size.y*.5, ring[next].y)
        var c := b + Vector3.UP*size.y
        var d := a + Vector3.UP*size.y
        var normal := (d-a).cross(b-a).normalized()
        _triangle(st, a, b, c, normal, Vector2(0,1), Vector2(1,1), Vector2(1,0))
        _triangle(st, a, c, d, normal, Vector2(0,1), Vector2(1,0), Vector2(0,0))
        var up_a := Vector3(ring[i].x, size.y*.5, ring[i].y)
        var up_b := Vector3(ring[next].x, size.y*.5, ring[next].y)
        _triangle(st, Vector3(0,size.y*.5,0), up_a, up_b, Vector3.UP,
            Vector2(.5,.5), ring[i]/Vector2(size.x,size.z)+Vector2(.5,.5), ring[next]/Vector2(size.x,size.z)+Vector2(.5,.5))
        _triangle(st, Vector3(0,-size.y*.5,0), b, a, Vector3.DOWN,
            Vector2(.5,.5), Vector2(1,1), Vector2(0,1))
    return st.commit()

func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
    for item in [[a,ua],[b,ub],[c,uc]]:
        st.set_normal(n)
        st.set_uv(item[1])
        st.add_vertex(item[0])

func press() -> void:
    if pressed: return
    pressed = true
    if is_instance_valid(_cap):
        create_tween().tween_property(_cap, "position:y", DOWN_Y, .13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
