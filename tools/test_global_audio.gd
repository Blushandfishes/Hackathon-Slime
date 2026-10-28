extends SceneTree
## Verify continuity and real jump triggers without changing the movement rules.

var errors: Array[String] = []
var checks := 0
var glb: Node
var music: AudioStreamPlayer
var jump: AudioStreamPlayer

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func tap(code: Key) -> void:
	key(code, true)
	await frames(1)
	key(code, false)
	await frames(1)

func run() -> void:
	glb = root.get_node("Glb")
	music = glb.get_node("music")
	jump = glb.get_node("sfx_jump")
	var menu: Control = load("res://scenes/ui/start_screen.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await frames(3)
	check(music.playing and music.stream == glb.WORLD_THEME, "Supplied BGM starts in the menu")
	check(music.stream.loop, "Global BGM repeats automatically")
	check(music.stream.get_length() > 30.0, "Complete supplied music was imported")
	var playback := music.get_stream_playback()
	await tap(KEY_M)
	check(not glb.MUSIC and music.volume_db <= -80.0 and music.playing, "M mutes in the menu while preserving playback")
	await tap(KEY_M)
	check(glb.MUSIC and music.volume_db == glb.MUSIC_VOLUME_DB, "M restores the same music level")
	root.remove_child(menu)
	menu.free()
	var arena := Node2D.new()
	root.add_child(arena)
	current_scene = arena
	var floor := StaticBody2D.new()
	floor.position = Vector2(0, 204)
	var collision := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(800, 8)
	collision.shape = box
	floor.add_child(collision)
	arena.add_child(floor)
	var player: CharacterBody2D = load("res://scenes/player/normal_slime.tscn").instantiate()
	arena.add_child(player)
	player.respawn(Vector2(0, 200))
	await frames(3)
	check(music.get_stream_playback() == playback, "Menu removal does not restart music")
	player.set_dimension(1)
	jump.stop()
	await tap(KEY_W)
	check(not jump.playing, "A 1D jump key does not play a false jump sound")
	player.set_dimension(2)
	player.respawn(Vector2(0, 200))
	await frames(3)
	glb.preview_mode = true
	await tap(KEY_W)
	check(player.velocity.y < -130 and jump.playing and jump.stream == glb.SLIME_JUMP, "Grounded 2D jump plays the supplied effect even with a 3D preview")
	jump.stop()
	await frames(12)
	await tap(KEY_SPACE)
	check(player.velocity.y < -130 and jump.playing, "Second jump also plays the supplied effect")
	jump.stop()
	await frames(4)
	await tap(KEY_SPACE)
	check(not jump.playing, "Rejected third jump is silent")
	glb.play_sfx("jump.wav")
	check(not jump.playing, "Hidden 3D preview cannot emit jump sounds")
	await tap(KEY_N)
	check(not glb.SFX, "N toggles effects while the 2D scene has a preview")
	player.respawn(Vector2(0, 200))
	await frames(3)
	await tap(KEY_SPACE)
	check(player.velocity.y < -130 and not jump.playing, "Muted jumps still move without sounding")
	await tap(KEY_N)
	check(glb.SFX, "N restores effects")
	for track in ["Fear The Fang.mp3", "Encounter.mp3", "Your Grave.mp3"]:
		glb.play_bgm(track)
		glb.stop_bgm()
	check(music.playing and music.stream == glb.WORLD_THEME and music.get_stream_playback() == playback, "Legacy chapter and boss cues cannot replace or restart music")
	root.remove_child(arena)
	arena.free()
	var chapter: Node3D = load("res://chapters/world3d/scenes/main.tscn").instantiate()
	root.add_child(chapter)
	current_scene = chapter
	await frames(8)
	glb.preview_mode = false
	var hero: CharacterBody3D = chapter.get_node("player")
	hero.BUDGET = 1
	hero.CAN_MOVE = true
	hero.coyote_time = 0.0
	jump.stop()
	await tap(KEY_SPACE)
	check(hero.velocity.y > 0 and jump.playing and jump.stream == glb.SLIME_JUMP, "Imported chapter's actual jump uses the same new effect")
	check(music.get_stream_playback() == playback, "Entering the 3D chapter retains the live music player")
	await tap(KEY_M)
	root.remove_child(chapter)
	chapter.free()
	glb.preview_mode = true
	var boss: Node3D = load("res://chapters/world3d/scenes/boss.tscn").instantiate()
	root.add_child(boss)
	current_scene = boss
	await frames(3)
	check(not glb.MUSIC and music.volume_db <= -80, "Boss startup respects the player's music mute setting")
	check(music.stream == glb.WORLD_THEME and music.get_stream_playback() == playback, "Boss keeps the same uninterrupted soundtrack")
	root.remove_child(boss)
	boss.free()
	glb.preview_mode = false
	var report := {"checks": checks, "errors": errors, "passed": errors.is_empty(), "bgm_seconds": music.stream.get_length(), "jump_seconds": glb.SLIME_JUMP.get_length()}
	FileAccess.open("res://docs/global_audio_validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	quit(0 if errors.is_empty() else 1)
