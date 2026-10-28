extends Node
## Audio for the selective 2D test; no menu or 3D singleton dependency.

var music_player: AudioStreamPlayer
var jump_player: AudioStreamPlayer
var jump_play_count: int = 0
var music_start_count: int = 0
var music_enabled: bool = true:
	set(value):
		music_enabled = value
		if is_instance_valid(music_player):
			music_player.stream_paused = not value
var sound_enabled: bool = true:
	set(value):
		sound_enabled = value
		if not value and is_instance_valid(jump_player):
			jump_player.stop()


func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.name = "MusicPlayer"
	var music := load("res://assets/audio/music/world_theme.ogg") as AudioStreamOggVorbis
	music.loop = true
	music_player.stream = music
	music_player.volume_db = -14.0
	add_child(music_player)
	jump_player = AudioStreamPlayer.new()
	jump_player.name = "JumpPlayer"
	jump_player.stream = load("res://assets/audio/sfx/slime_jump.wav")
	jump_player.volume_db = -5.0
	jump_player.max_polyphony = 2
	add_child(jump_player)


func play_music() -> void:
	if not music_player.playing:
		music_player.play()
		music_start_count += 1
	music_player.stream_paused = not music_enabled


func play_jump() -> void:
	if sound_enabled:
		jump_play_count += 1
		jump_player.play()


func _exit_tree() -> void:
	# Release Ogg playback before the scene and audio mixer shut down.
	for audio_player: AudioStreamPlayer in [music_player, jump_player]:
		if is_instance_valid(audio_player):
			audio_player.stop()
			audio_player.stream = null
