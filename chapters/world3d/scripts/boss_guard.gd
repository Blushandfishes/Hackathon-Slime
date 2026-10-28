extends CollisionShape3D

@onready var P: CharacterBody3D = Glb.find_player(self)
@onready var ignore: int = get_meta("ignore_when")
var on: bool = true

func _process(_delta: float) -> void :
	if on and P.BUDGET == ignore:
		on = false
		set_deferred("disabled", true)
		return

	if !on and P.BUDGET != ignore:
		on = true
		set_deferred("disabled", false)
