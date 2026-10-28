extends Area3D

func _on_body_entered(body: Node3D) -> void :
	if body.name == "player":
		if body.BUDGET == 2:
			body.climbing = true

func _on_body_exited(body: Node3D) -> void :
	if body.name == "player":
		if body.BUDGET == 2:
			body.climbing = false
