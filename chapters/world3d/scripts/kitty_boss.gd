extends Sprite3D

@onready var PLAYER: CharacterBody3D = Glb.find_player(self)
@onready var IDK_UI: Control = PLAYER.UI.get_node("t1/t2")
@onready var B_UI: Control = IDK_UI.get_node("t3/battle_ui")
@onready var CAM_ROOT: Node3D = PLAYER.CAM_ROOT
@onready var CAM: Camera3D = CAM_ROOT.get_node("cam-root-2/Camera3D")
@onready var CR_mat: ShaderMaterial = CAM.get_node("HUE_SHIFT/ColorRect").material
@onready var my_mat: ShaderMaterial = material_override

var hp: int = 100
var times_hit: int = 0
var iframes: bool = false

func _ready() -> void :
	Glb.play_bgm("Your Grave.mp3")
	IDK_UI.get_parent().material = IDK_UI.get_parent().material.duplicate()
	PLAYER.UI.get_node("hp_bg").visible = true
	PLAYER.hp = 3

	await get_tree().create_timer(1, false).timeout
	create_tween().tween_property(self, "position:y", -0.767, 2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)
	B_UI.visible = true
	await get_tree().create_timer(0.1, false).timeout
	B_UI.visible = false
	await get_tree().create_timer(0.1, false).timeout
	B_UI.visible = true
	await get_tree().create_timer(0.1, false).timeout
	B_UI.visible = false
	await get_tree().create_timer(0.1, false).timeout
	B_UI.visible = true
	await get_tree().create_timer(0.3, false).timeout
	PLAYER.UI.display_text_fast("[color='#ff8b7c']刺猬：[/color]来吧！")
	await get_tree().create_timer(2, false).timeout
	PLAYER.UI.display_text("")


func _process(delta: float) -> void :
	my_mat.set_shader_parameter("hue_shift", - CR_mat.get_shader_parameter("hue_shift"))
	rotation_degrees.y -= delta * 300

func attack_the_kitty() -> void :
	if iframes: return
	iframes = true
	PLAYER.iiframes = true
	shake_ui()
	hp -= 24
	times_hit += 1

	match times_hit:
		1:
			Glb.play_sfx("slice2.mp3")
			Glb.play_sfx("kotto_meow3.mp3")
			phase_1()
			create_tween().tween_property(self, "position", Vector3(-36, -0.767, -16.5), 1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		2:
			Glb.play_sfx("kotto_meow1.mp3")
			phase_2()
			create_tween().tween_property(self, "position", Vector3(-1.5, -0.767, -6.8), 1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		3:
			Glb.play_sfx("kotto_meow2.mp3")
			phase_3()
			create_tween().tween_property(self, "position", Vector3(-36, -0.767, -16.5), 1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		4:
			Glb.play_sfx("kotto_meow3.mp3")
			phase_4()
			create_tween().tween_property(self, "position", Vector3(-2, -0.767, -16.5), 1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		5:
			Glb.stop_bgm()
			Glb.play_sfx("kotto_meownoo.mp3")
			PLAYER.UI.get_node("red_rect").visible = true
			await get_tree().create_timer(0.3, false).timeout
			Glb.play_sfx("slice1.mp3")
			Glb.play_sfx("slice2.mp3")
			get_tree().call_deferred("change_scene_to_file", "res://chapters/world3d/scenes/end.tscn")

	IDK_UI.get_parent().material.set_shader_parameter("fps", 3 + (100 - hp) / 10.0)
	IDK_UI.get_parent().material.set_shader_parameter("strength", (100 - hp) / 200.0)
	create_tween().tween_property(B_UI.get_node("PB"), "value", hp, 1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	create_tween().tween_property(B_UI.get_node("PB2"), "value", hp, 1.5).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	await get_tree().create_timer(3, false).timeout
	PLAYER.iiframes = false
	iframes = false

func phase_1() -> void :
	while times_hit < 2:
		floor_sweep()
		await get_tree().create_timer(1.2, false).timeout

func phase_2() -> void :
	phase_2_text()
	get_parent().get_node("bad_anti_2d").visible = true
	get_parent().get_node("bad_anti_2d").position.x = 4
	create_tween().tween_property(get_parent().get_node("bad_anti_2d"), "position:x", -20, 9)

	while PLAYER.BUDGET < 2:
		await get_tree().create_timer(0.1, false).timeout
	await get_tree().create_timer(1, false).timeout

	while times_hit < 3:
		make_projectile()
		await get_tree().create_timer(0.1, false).timeout
		if times_hit == 2: make_projectile()
		await get_tree().create_timer(0.1, false).timeout
		if times_hit == 2: make_projectile()
		await get_tree().create_timer(1.3, false).timeout

func make_projectile() -> void :
	Glb.play_sfx("piu.mp3")
	var l: Area3D = get_parent().get_node("bad_projectile").duplicate()
	l.position = Vector3(clampf(PLAYER.position.x + randi_range(3, 8), -37, 0), -0.732, clampf(PLAYER.position.z + (randi_range(3, 8) * (-1 if randi() % 2 == 0 else 1)), -26.5, -4.5))
	l.rotation.y = - Vector2(l.position.x, l.position.z).angle_to_point(Vector2(PLAYER.position.x, PLAYER.position.z))
	l.scale = Vector3.ZERO
	l.visible = true
	add_sibling(l)
	create_tween().tween_property(l, "scale", Vector3.ONE, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	create_tween().tween_property(l.get_node("m"), "position:x", 50, 2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	create_tween().tween_property(l.get_node("c"), "position:x", 50, 2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	await get_tree().create_timer(2, false).timeout
	l.queue_free()

func phase_2_text() -> void :
	PLAYER.UI.display_text_fast("[color='#ff8b7c']刺猬：[/color]啊——！")
	await get_tree().create_timer(2, false).timeout
	get_parent().get_node("2d_block_area").set_deferred("monitorable", true)
	PLAYER.UI.display_text("[color='#ff8b7c']刺猬：[/color]这下看你还怎么用二维！")
	await get_tree().create_timer(3, false).timeout
	PLAYER.UI.display_text("")

func phase_3() -> void :
	phase_3_text()
	await get_tree().create_timer(1.5, false).timeout

	if PLAYER.BUDGET == 3:
		flatguard_wave()
		await get_tree().create_timer(1, false).timeout

	while times_hit < 4:
		f5guard_wave()
		await get_tree().create_timer(1, false).timeout
		if times_hit < 4:
			flatguard_wave()
			await get_tree().create_timer(1, false).timeout

func flatguard_wave() -> void :
	var p_pos: Vector3 = PLAYER.position
	p_pos.x = max(p_pos.x, -32)

	spawn_flatguard(p_pos.x - 5, p_pos.z)
	await get_tree().create_timer(0.05).timeout
	if p_pos.z - 1.75 > -26.5: spawn_flatguard(p_pos.x - 5, p_pos.z - 1.75)
	if p_pos.z + 1.75 < -4.5: spawn_flatguard(p_pos.x - 5, p_pos.z + 1.75)
	await get_tree().create_timer(0.05).timeout
	if p_pos.z - 3.5 > -26.5: spawn_flatguard(p_pos.x - 5, p_pos.z - 3.5)
	if p_pos.z + 3.5 < -4.5: spawn_flatguard(p_pos.x - 5, p_pos.z + 3.5)

func spawn_flatguard(x: float, z: float) -> void :
	var g: Area3D = get_parent().get_node("bad_flatguard").duplicate()
	g.position = Vector3(x, -3, z)
	add_sibling(g)

	create_tween().tween_property(g, "position:y", -0.322, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	create_tween().tween_property(g, "position:x", x + 50, 2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC).set_delay(0.25)
	await get_tree().create_timer(2.25, false).timeout
	g.queue_free()

func f5guard_wave() -> void :
	var p_pos: Vector3 = PLAYER.position
	p_pos.z = max(p_pos.z, -21)
	p_pos.x -= 5.5

	spawn_45guard(p_pos.x, p_pos.z - 5)
	await get_tree().create_timer(0.05).timeout
	if p_pos.x - 2 > -36: spawn_45guard(p_pos.x - 2, p_pos.z - 5)
	if p_pos.x + 2 < 0: spawn_45guard(p_pos.x + 2, p_pos.z - 5)
	await get_tree().create_timer(0.05).timeout
	if p_pos.x - 4 > -36: spawn_45guard(p_pos.x - 4, p_pos.z - 5)
	if p_pos.x + 4 < 0: spawn_45guard(p_pos.x + 4, p_pos.z - 5)
	await get_tree().create_timer(0.05).timeout
	if p_pos.x - 6 > -36: spawn_45guard(p_pos.x - 6, p_pos.z - 5)
	if p_pos.x + 6 < 0: spawn_45guard(p_pos.x + 6, p_pos.z - 5)

func spawn_45guard(x: float, z: float) -> void :
	var g: Area3D = get_parent().get_node("bad_45guard").duplicate()
	g.position = Vector3(x, -3, z)
	add_sibling(g)

	create_tween().tween_property(g, "position:y", -0.322, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	create_tween().tween_property(g, "position:z", z + 50, 2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC).set_delay(0.25)
	await get_tree().create_timer(2.25, false).timeout
	g.queue_free()

func phase_3_text() -> void :
	PLAYER.UI.display_text("[color='#ff8b7c']刺猬：[/color]守卫！给我上！")
	await get_tree().create_timer(2.5, false).timeout
	PLAYER.UI.display_text("")

func phase_4() -> void :
	get_parent().get_node("hazard").position.y = -1
	get_parent().get_node("hazard2").position.y = -1
	await get_tree().create_timer(1, false).timeout

	while times_hit < 5:
		make_projectile()
		await get_tree().create_timer(0.1, false).timeout
		if times_hit < 5: make_projectile()
		await get_tree().create_timer(0.1, false).timeout
		if times_hit < 5: make_projectile()
		await get_tree().create_timer(0.1, false).timeout
		if times_hit < 5: make_projectile()
		await get_tree().create_timer(0.9, false).timeout

func floor_sweep() -> void :
	var b: Area3D = get_parent().get_node("bad_2d").duplicate()
	b.position = get_parent().get_node("bad_2d").position
	add_sibling(b)

	if randi() % 3 == 0:
		b.position.y = 2

	create_tween().tween_property(b, "position:x", 2, 12)
	await get_tree().create_timer(12, false).timeout
	b.queue_free()

func _on_hitbox_body_entered(body: Node3D) -> void :
	if body is CharacterBody3D:
		attack_the_kitty()

func shake_ui() -> void :
	for x in range(20, 0, -5):
		IDK_UI.position = Vector2(randi_range( - x, x), randi_range( - x, x)) / 1.5
		CAM.position = Vector3(randi_range( - x, x), randi_range( - x, x), 1000) / 5
		await get_tree().create_timer(0.05, false).timeout
	IDK_UI.position = Vector2.ZERO
	CAM.position = Vector3(0, 0, 100)
