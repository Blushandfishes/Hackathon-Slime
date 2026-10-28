extends Node3D

func _process(delta: float) -> void :
	rotation_degrees.z += delta * -25
