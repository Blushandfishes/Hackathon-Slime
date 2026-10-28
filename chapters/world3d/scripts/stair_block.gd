@tool
extends StaticBody3D

func activate_stair() -> void:
    $CollisionShape3D.set_deferred("disabled", true)
    $CollisionShape25D.set_deferred("disabled", false)
    $WorldArt.use_collision(NodePath("../CollisionShape25D"))

func deactivate_stair() -> void:
    $CollisionShape3D.set_deferred("disabled", false)
    $CollisionShape25D.set_deferred("disabled", true)
    $WorldArt.use_collision(NodePath("../CollisionShape3D"))
