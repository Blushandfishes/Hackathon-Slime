extends RefCounted
## Check the volume that will exist after unfolding, including flattened fences.

static func can_expand(player: CharacterBody3D) -> bool:
	var collider: CollisionShape3D = player.get_node("CollisionShape3D")
	var volume: ConvexPolygonShape3D = collider.shape.duplicate()
	# Ignore ordinary floor contact and the physics engine's contact margin.
	var inset := volume.points
	for i in range(inset.size()):
		inset[i] = Vector3(move_toward(inset[i].x, 0.0, 0.01),
			move_toward(inset[i].y, 0.0, 0.01), move_toward(inset[i].z, 0.0, 0.01))
	volume.points = inset
	var target := collider.global_transform
	target.origin.y += 0.3
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = volume
	query.transform = target
	query.collision_mask = player.collision_mask
	query.exclude = [player.get_rid()]
	if not player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false
	# These solid walls are disabled in 2D but enabled again by background_activate.
	for body in player.get_tree().get_nodes_in_group("2d_background"):
		if not body is StaticBody3D or (body.collision_layer & player.collision_mask) == 0:
			continue
		for child in body.get_children():
			if child is CollisionShape3D and child.disabled and child.shape is BoxShape3D:
				# The bounding box is conservative only around the short bottom bevel.
				if _boxes_overlap(target, Vector3(0.88, 1.08, 0.88), child):
					return false
	return true

static func _boxes_overlap(target: Transform3D, size: Vector3, box: CollisionShape3D) -> bool:
	var basis_a := target.basis.orthonormalized()
	var basis_b := box.global_basis.orthonormalized()
	var half_a := size * target.basis.get_scale().abs() * 0.5
	var half_b: Vector3 = box.shape.size * box.global_basis.get_scale().abs() * 0.5
	var distance := box.global_position - target.origin
	var axes: Array[Vector3] = [basis_a.x, basis_a.y, basis_a.z, basis_b.x, basis_b.y, basis_b.z]
	for i in range(3):
		for j in range(3):
			axes.append(basis_a[i].cross(basis_b[j]))
	# Face normals and edge cross-products are the 15 separating axes of two OBBs.
	for axis in axes:
		if axis.length_squared() < 0.000001:
			continue
		var radius_a := 0.0
		var radius_b := 0.0
		for i in range(3):
			radius_a += half_a[i] * absf(axis.dot(basis_a[i]))
			radius_b += half_b[i] * absf(axis.dot(basis_b[i]))
		if absf(distance.dot(axis)) >= radius_a + radius_b:
			return false
	return true
