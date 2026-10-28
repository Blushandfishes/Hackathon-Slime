@tool
extends Node3D
## Visible outer walls. Interior dimension puzzles continue using their original walls.
const WALL_SCRIPT = preload("res://chapters/world3d/scripts/block_fence.gd")
const FENCE_SHADER = preload("res://chapters/world3d/scripts/world_art/boundary_fence.gdshader")
const STONE = preload("res://chapters/world3d/assets/world_pack/20/vol2/terrain/ruins_center.png")

@export var x_limits := Vector2(-33.0, 96.0)
@export var z_limits := Vector2(-63.0, 21.0)
@export var floor_y := -1.5
## At least highest standable surface + 4.76 jump rise + 0.8 clearance - floor_y.
## The entire height is rendered, so the player never meets an invisible upper wall.
@export_range(1.0, 30.0, 0.1) var wall_height := 14.0
@export_range(0.2, 3.0, 0.1) var wall_thickness := 0.6
var _signature := ""

func _ready() -> void:
    rebuild()
    set_process(Engine.is_editor_hint())

func _process(_delta: float) -> void:
    if _signature != str(x_limits, z_limits, floor_y, wall_height, wall_thickness):
        rebuild()

func rebuild() -> void:
    for child in get_children():
        remove_child(child)
        child.queue_free()
    var width := x_limits.y - x_limits.x
    var depth := z_limits.y - z_limits.x
    var center_y := floor_y + wall_height * 0.5
    var center_x := (x_limits.x + x_limits.y) * 0.5
    var center_z := (z_limits.x + z_limits.y) * 0.5
    var half := wall_thickness * 0.5
    # Side walls always collide. Their Z length covers every playable one-dimensional slice.
    _wall("Left", Vector3(x_limits.x - half, center_y, center_z), Vector3(wall_thickness, wall_height, depth + 2.0 * wall_thickness), false)
    _wall("Right", Vector3(x_limits.y + half, center_y, center_z), Vector3(wall_thickness, wall_height, depth + 2.0 * wall_thickness), false)
    # The 2D player projects over 100 Z units. These end walls must disappear with the
    # original background group; otherwise their projection would block the whole room.
    _wall("Far", Vector3(center_x, center_y, z_limits.x - half), Vector3(width, wall_height, wall_thickness), true)
    _wall("Near", Vector3(center_x, center_y, z_limits.y + half), Vector3(width, wall_height, wall_thickness), true)
    _signature = str(x_limits, z_limits, floor_y, wall_height, wall_thickness)

func _wall(label: String, at: Vector3, size: Vector3, fades_in_2d: bool) -> void:
    var body := StaticBody3D.new()
    body.name = label
    body.position = at
    body.set_script(WALL_SCRIPT)
    body.add_to_group("level_boundary_wall")
    if fades_in_2d:
        body.add_to_group("2d_background")
    var collider := CollisionShape3D.new()
    collider.name = "CollisionShape3D"
    var shape := BoxShape3D.new()
    shape.size = size
    collider.shape = shape
    body.add_child(collider)
    add_child(body)
    var material := ShaderMaterial.new()
    material.shader = FENCE_SHADER
    material.set_shader_parameter("stone_texture", STONE)
    material.set_shader_parameter("base_y", floor_y)
    material.set_shader_parameter("top_y", floor_y + wall_height)
    material.set_shader_parameter("runs_along_z", size.z > size.x)
    var surface := body.get_node("WorldArt/SolidSurface") as MeshInstance3D
    surface.material_override = material
    # A dense transparent mesh fence must not cast the opaque box's full-height shadow.
    surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
