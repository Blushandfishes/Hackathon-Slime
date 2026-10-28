@tool
extends RefCounted
## Terrain faces are generated from the exact physics vertices, never from sprite bounds.

const SURFACE = preload("res://chapters/world3d/scripts/world_art/terrain_surface.gdshader")
const ROOT = "res://chapters/world3d/assets/world_pack/"
static var _materials: Dictionary = {}

static func material_for(style: String, face: String) -> Material:
    var key := style + "/" + face
    if _materials.has(key):
        return _materials[key]
    var texture_path := ROOT + "20/vol2/terrain/ruins_center.png"
    var moss := false
    if style == "Grass":
        texture_path = ROOT + "20/forest/terrain/grass_top.png"
        if face == "top":
            texture_path = ROOT + "20/forest/terrain/grass_fill_a.png"
            moss = true
        elif face == "bottom":
            texture_path = ROOT + "20/forest/terrain/grass_fill_a.png"
    elif face == "top" and style in ["Pillar", "Wall", "Stair"]:
        texture_path = ROOT + "20/forest/terrain/grass_fill_a.png"
        moss = true
    var mat := ShaderMaterial.new()
    mat.shader = SURFACE
    mat.set_shader_parameter("surface_texture", load(texture_path))
    mat.set_shader_parameter("moss_top", moss)
    if style in ["Pillar", "Wall", "Stair"] and face == "side":
        mat.set_shader_parameter("top_edge_texture", load(ROOT + "20/vol2/terrain/ruins_top.png"))
        mat.set_shader_parameter("moss_edge", true)
    elif style == "Grass" and face == "side":
        mat.set_shader_parameter("surface_texture", load(ROOT + "20/forest/terrain/grass_fill_a.png"))
        mat.set_shader_parameter("top_edge_texture", load(ROOT + "20/forest/terrain/grass_top.png"))
        mat.set_shader_parameter("moss_edge", true)
    _materials[key] = mat
    return mat

static func box_from_shape(shape: BoxShape3D, local_transform: Transform3D, style: String) -> ArrayMesh:
    var s := shape.size * 0.5
    var p := PackedVector3Array([
        Vector3(-s.x,-s.y,-s.z), Vector3(s.x,-s.y,-s.z),
        Vector3(s.x,s.y,-s.z), Vector3(-s.x,s.y,-s.z),
        Vector3(-s.x,-s.y,s.z), Vector3(s.x,-s.y,s.z),
        Vector3(s.x,s.y,s.z), Vector3(-s.x,s.y,s.z)])
    return mesh_from_faces(p, [[4,5,6,7],[1,0,3,2],[5,1,2,6],[0,4,7,3],[7,6,2,3],[0,1,5,4]], local_transform, style)

static func convex_from_shape(shape: ConvexPolygonShape3D, local_transform: Transform3D, style: String) -> ArrayMesh:
    var p := shape.points
    var faces: Array = []
    var seen: Dictionary = {}
    var center := Vector3.ZERO
    for point in p:
        center += point
    center /= float(p.size())
    # Small convex fixtures (the 8-point climbing wedge): merge coplanar triangles.
    for a in range(p.size()):
        for b in range(a + 1, p.size()):
            for c in range(b + 1, p.size()):
                var normal := (p[b] - p[a]).cross(p[c] - p[a]).normalized()
                if normal.length_squared() < 0.5:
                    continue
                if normal.dot(p[a] - center) < 0.0:
                    normal = -normal
                var indices: Array[int] = []
                var is_hull := true
                for i in range(p.size()):
                    var distance := normal.dot(p[i] - p[a])
                    if distance > 0.0001:
                        is_hull = false
                        break
                    if absf(distance) < 0.0001:
                        indices.append(i)
                if not is_hull:
                    continue
                var key := str(indices)
                if seen.has(key):
                    continue
                seen[key] = true
                var centroid := Vector3.ZERO
                for i in indices:
                    centroid += p[i]
                centroid /= float(indices.size())
                var axis := (p[indices[0]] - centroid).normalized()
                var second := normal.cross(axis)
                indices.sort_custom(func(i: int, j: int) -> bool:
                    var pi := p[i] - centroid
                    var pj := p[j] - centroid
                    return atan2(pi.dot(second), pi.dot(axis)) < atan2(pj.dot(second), pj.dot(axis)))
                faces.append(indices)
    return mesh_from_faces(p, faces, local_transform, style)

static func mesh_from_faces(points: PackedVector3Array, faces: Array, local_transform: Transform3D, style: String) -> ArrayMesh:
    var mesh := ArrayMesh.new()
    var center := Vector3.ZERO
    for point in points:
        center += local_transform * point
    center /= float(points.size())
    for ids in faces:
        var vertices: Array[Vector3] = []
        for i in ids:
            vertices.append(local_transform * points[i])
        var normal := (vertices[1] - vertices[0]).cross(vertices[2] - vertices[0]).normalized()
        if normal.dot(vertices[0] - center) < 0:
            vertices.reverse()
            normal = -normal
        var face := "top" if normal.y > 0.9 else ("bottom" if normal.y < -0.9 else "side")
        var st := SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        st.set_material(material_for(style, face))
        for i in range(1, vertices.size() - 1):
            # Godot front faces use clockwise winding, opposite the mathematical normal.
            for v in [vertices[0], vertices[i + 1], vertices[i]]:
                st.set_normal(normal)
                st.set_uv(face_uv(v, normal, vertices))
                st.add_vertex(v)
        st.commit(mesh)
    return mesh

static func face_uv(v: Vector3, n: Vector3, vertices: Array[Vector3]) -> Vector2:
    var top := -INF
    for point in vertices:
        top = maxf(top, point.y)
    if absf(n.y) > 0.9:
        return Vector2(v.x / 3.0, v.z / 3.0)
    if absf(n.z) >= absf(n.x):
        return Vector2(v.x / 3.0, (top - v.y) / 3.0)
    return Vector2(v.z / 3.0, (top - v.y) / 3.0)

static func ladder_mesh(shape: Shape3D, local_transform: Transform3D) -> ArrayMesh:
    var points: PackedVector3Array
    if shape is BoxShape3D:
        var half: Vector3 = shape.size * 0.5
        points = PackedVector3Array([Vector3(-half.x, -half.y, half.z),Vector3(half.x, -half.y, half.z),Vector3(half.x,half.y,half.z),Vector3(-half.x,half.y,half.z)])
    elif shape is ConvexPolygonShape3D:
        # The original climb fixture's exposed front is its sloped face.
        var p: PackedVector3Array = shape.points
        points = PackedVector3Array([p[5],p[1],p[2],p[6]])
    else:
        return ArrayMesh.new()
    for i in range(points.size()):
        points[i] = local_transform * points[i]
    var n := (points[1]-points[0]).cross(points[2]-points[0]).normalized()
    var center := (points[0]+points[1]+points[2]+points[3])/4.0
    for i in range(points.size()):
        points[i].x = lerpf(center.x, points[i].x, 0.7)
        points[i] += n * 0.006
    var mat := StandardMaterial3D.new()
    mat.albedo_texture = load(ROOT + "40/forest/props/ladder.png")
    mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    mat.alpha_scissor_threshold = 0.4
    mat.roughness = 1.0
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    var uv := [Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    st.set_material(mat)
    for i in [0,2,1,0,3,2]:
        st.set_normal(n)
        st.set_uv(uv[i])
        st.add_vertex(points[i])
    return st.commit()
