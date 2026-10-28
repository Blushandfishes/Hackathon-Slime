@tool
extends Node3D
## The original 20x18 sprite silhouette extruded into a solid pixel-art character.
## Its front uses the original atlas, including the original two-pixel-wide eyes.

const PIXEL_SIZE: float = 0.038
const DEPTH: float = 0.34
const FLOOR_GAP: float = 0.025
const OUTLINE = [Vector2(3, 0), Vector2(17, 0), Vector2(17, 2), Vector2(19, 2),
	Vector2(19, 4), Vector2(20, 4), Vector2(20, 15), Vector2(19, 15),
	Vector2(19, 16), Vector2(17, 16), Vector2(17, 18), Vector2(3, 18),
	Vector2(3, 16), Vector2(1, 16), Vector2(1, 15), Vector2(0, 15),
	Vector2(0, 4), Vector2(1, 4), Vector2(1, 2), Vector2(3, 2)]

@onready var jelly: MeshInstance3D = $Jelly
@onready var jelly_material: ShaderMaterial = jelly.material_override


func _ready() -> void:
	_build_mesh()
	update_pose(0.0, false, false, false)


func _point(pixel: Vector2, z: float) -> Vector3:
	return Vector3((pixel.x - 10.0) * PIXEL_SIZE, (18.0 - pixel.y) * PIXEL_SIZE, z)


func _vertex(surface: SurfaceTool, point: Vector3, normal: Vector3, color: Color, uv: Vector2) -> void:
	surface.set_normal(normal)
	surface.set_color(color)
	surface.set_uv(uv)
	surface.add_vertex(point)


func _triangle(surface: SurfaceTool, points: Array[Vector3], normal: Vector3, color: Color, uvs: Array[Vector2]) -> void:
	# Godot's outward faces use clockwise winding.
	var order := [0, 1, 2]
	if (points[1] - points[0]).cross(points[2] - points[0]).dot(normal) > 0:
		order = [0, 2, 1]
	for index in order:
		_vertex(surface, points[index], normal, color, uvs[index])


func _build_mesh() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := PackedVector2Array(OUTLINE)
	var indices := Geometry2D.triangulate_polygon(outline)
	for side in [1.0, -1.0]:
		for index in range(0, indices.size(), 3):
			var points: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			for corner in range(3):
				var pixel: Vector2 = outline[indices[index + corner]]
				points.append(_point(pixel, side * DEPTH * 0.5))
				uvs.append(pixel / Vector2(20, 18))
			_triangle(surface, points, Vector3(0, 0, side), Color("77c9dd"), uvs)

	# Stepped top/side bands use only colors from the original eight-color palette.
	for edge in range(outline.size()):
		var a := _point(outline[edge], 0)
		var b := _point(outline[(edge + 1) % outline.size()], 0)
		var normal := Vector3(-(b.y - a.y), b.x - a.x, 0).normalized()
		for band in range(9):
			var front_z := DEPTH * (0.5 - float(band) / 9.0)
			var back_z := DEPTH * (0.5 - float(band + 1) / 9.0)
			var color := Color("53b7cf")
			if normal.y > 0.5:
				color = Color("c5f7fb") if band == 0 else Color("9ee9ef") if band < 3 else Color("7cd7e8")
			elif normal.x < -0.5:
				color = Color("77c9dd") if band > 1 else Color("9ee9ef")
			if band == 8 or normal.y < -0.5:
				color = Color("348cac")
			var p0 := Vector3(a.x, a.y, front_z)
			var p1 := Vector3(b.x, b.y, front_z)
			var p2 := Vector3(b.x, b.y, back_z)
			var p3 := Vector3(a.x, a.y, back_z)
			_triangle(surface, [p0, p1, p2], normal, color, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			_triangle(surface, [p0, p2, p3], normal, color, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	jelly.mesh = surface.commit()
	jelly.mesh.resource_name = "ExtrudedOriginalSlimePixels"


func update_pose(time: float, moving: bool, blink: bool, landing: bool, hue_shift: float = 0.0) -> void:
	var pulse := sin(time * (16.0 if moving else 2.2)) * (0.012 if moving else 0.003)
	var width := 1.0 + pulse
	var height := 1.0 - pulse
	if landing:
		width = 1.02
		height = 0.96
	jelly.position = Vector3(0, FLOOR_GAP, 0)
	jelly.scale = Vector3(width, height, width)
	jelly_material.set_shader_parameter("blink", 1.0 if blink else 0.0)
	jelly_material.set_shader_parameter("hue_shift", -hue_shift)


func get_body_vertices() -> PackedVector3Array:
	var vertices: PackedVector3Array = jelly.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var result := PackedVector3Array()
	for vertex in vertices:
		result.append(jelly.transform * vertex)
	return result
