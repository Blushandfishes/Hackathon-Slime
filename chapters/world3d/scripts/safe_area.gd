extends Area3D

func _on_body_entered(body: Node3D) -> void :
	if body.name == "player":
		body.safe_spot = body.position + Vector3(0, 0.5, 0)
		print(body.safe_spot)
		queue_free()
