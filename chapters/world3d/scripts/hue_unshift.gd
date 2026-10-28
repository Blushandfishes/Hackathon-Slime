extends Sprite3D

@onready var CAM_ROOT: Node3D = Glb.find_player(self).CAM_ROOT
@onready var CR_mat: ShaderMaterial = CAM_ROOT.get_node("cam-root-2/Camera3D/HUE_SHIFT/ColorRect").material
@onready var my_mat: ShaderMaterial = material_override

func _process(_delta: float) -> void :
	my_mat.set_shader_parameter("hue_shift", - CR_mat.get_shader_parameter("hue_shift"))
