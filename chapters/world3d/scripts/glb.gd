extends Node

const WORLD_THEME = preload("res://assets/audio/world_theme.ogg")
const SLIME_JUMP = preload("res://assets/audio/slime_jump.wav")
const MUSIC_VOLUME_DB := -14.0

var FULLSCREEN: = false
var SHADOWS: = true
var SFX: = true
var MUSIC: = true
var preview_mode := false

func _ready() -> void:
	# This autoload survives menus, dimension previews and chapter changes.
	$music.stream = WORLD_THEME
	$music.stream.loop = true
	$music.volume_db = MUSIC_VOLUME_DB
	$music.play()
	# Chapter-specific movement leaves the 2D game's jump and UI bindings intact.
	var bindings := {
		"world3d_left": [KEY_A, KEY_LEFT],
		"world3d_right": [KEY_D, KEY_RIGHT],
		"world3d_up": [KEY_W, KEY_UP],
		"world3d_down": [KEY_S, KEY_DOWN],
		"slime_jump": [KEY_SPACE],
		"budget-down": [KEY_Z],
		"budget-up": [KEY_X],
		"toggle_shadows": [KEY_F6],
		"toggle_sfx": [KEY_N],
		"toggle_music": [KEY_M],
		"fullscreen": [KEY_F, KEY_F11],
	}
	for action: String in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key: Key in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)

func find_player(from: Node) -> CharacterBody3D:
	# Preview and promoted scenes can live under different viewports.
	var ancestor: Node = from
	while ancestor != null:
		var candidate := ancestor.get_node_or_null("player") as CharacterBody3D
		if candidate != null:
			return candidate
		ancestor = ancestor.get_parent()
	var scene := get_tree().current_scene
	return scene.get_node_or_null("player") as CharacterBody3D if scene != null else null

func _input(event: InputEvent) -> void :
	if event.is_echo():
		return
	if event.is_action_pressed("toggle_sfx"):
		SFX = !SFX
		if not SFX:
			for player in get_children():
				if player is AudioStreamPlayer and player != $music:
					player.stop()
	if event.is_action_pressed("toggle_music"):
		MUSIC = !MUSIC
		$music.volume_db = MUSIC_VOLUME_DB if MUSIC else -80
	var scene := get_tree().current_scene
	if preview_mode or scene == null or not scene.scene_file_path.begins_with("res://chapters/world3d/"):
		return
	if event.is_action_pressed("toggle_shadows"):
		SHADOWS = !SHADOWS
		var player := find_player(self)
		if player != null:
			player.toggle_shadows()

	if event.is_action_pressed("fullscreen"):
		if FULLSCREEN:
			FULLSCREEN = false
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			FULLSCREEN = true
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func play_bgm(_m_name: String = "") -> void :
	# Legacy chapter requests keep the same track and playback position.
	if not $music.playing:
		$music.play()

func stop_bgm() -> void :
	# The story's old stop cues no longer interrupt the continuous soundtrack.
	pass

func play_slime_jump() -> void:
	# A 3D preview can exist while the live 2D slime is still jumping.
	if SFX:
		$sfx_jump.stream = SLIME_JUMP
		$sfx_jump.play()

func play_sfx(m_name: String) -> void :
	if preview_mode:
		return
	if SFX:
		if m_name == "jump.wav":
			play_slime_jump()
			return
		if m_name.begins_with("typing"):
			$sfx_typing.pitch_scale = randf_range(0.9, 1.1)
			$sfx_typing.stream = load("res://chapters/world3d/sounds/" + m_name)
			$sfx_typing.play()
			return
		if m_name.begins_with("step"):
			$sfx_step.pitch_scale = randf_range(0.9, 1.1)
			$sfx_step.stream = load("res://chapters/world3d/sounds/" + m_name)
			$sfx_step.play()
			return
		if m_name.begins_with("kotto"):
			$sfx_kotto.pitch_scale = randf_range(0.9, 1.1)
			$sfx_kotto.stream = load("res://chapters/world3d/sounds/" + m_name)
			$sfx_kotto.play()
			return
		if m_name.begins_with("slice1"):
			$sfx_slice1.pitch_scale = randf_range(0.9, 1.1)
			$sfx_slice1.stream = preload("res://chapters/world3d/sounds/slice1.mp3")
			$sfx_slice1.play()
			return
		if m_name.begins_with("slice2"):
			$sfx_slice2.pitch_scale = randf_range(0.9, 1.1)
			$sfx_slice2.stream = preload("res://chapters/world3d/sounds/slice2.mp3")
			$sfx_slice2.play()
			return
		if m_name.begins_with("piu"):
			$sfx_piu.pitch_scale = randf_range(0.9, 1.1)
			$sfx_piu.stream = preload("res://chapters/world3d/sounds/piu.mp3")
			$sfx_piu.play()
			return


		$sfx.pitch_scale = randf_range(0.9, 1.1)
		$sfx.stream = load("res://chapters/world3d/sounds/" + m_name)
		$sfx.play()

func _on_music_finished() -> void :
	$music.play()
