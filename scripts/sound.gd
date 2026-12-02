extends Node

var music: AudioStreamPlayer
var voices: Array[AudioStreamPlayer] = []
var clips: Dictionary = {}
var current_track: String = ""
var music_enabled: bool = true
var effects_enabled: bool = true

func _ready() -> void:
	music = AudioStreamPlayer.new()
	music.volume_db = -7.0
	add_child(music)
	music.finished.connect(_restart_music)
	for i in range(8):
		var voice = AudioStreamPlayer.new()
		voice.volume_db = -11.0
		voices.append(voice)
		add_child(voice)
	for key in ["attack","hit","coin","gem","heal","click","death","boss","nova","frost","aegis","storm","win","lose"]:
		clips[key] = load("res://assets/audio/%s.wav" % key)
	for key in ["lobby","combat"]:
		clips[key] = load("res://assets/audio/%s.ogg" % key)

func play_music(track: String) -> void:
	if track==current_track and music.playing:
		return
	current_track = track
	music.stop()
	music.stream = clips.get(track)
	if music_enabled and music.stream!=null:
		music.play()

func _restart_music() -> void:
	if music_enabled and music.stream!=null:
		music.play()

func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	if music_enabled and music.stream!=null:
		music.play()
	else:
		music.stop()

func play_fx(key: String) -> void:
	if not effects_enabled or not clips.has(key):
		return
	for voice in voices:
		if not voice.playing:
			voice.stream = clips[key]
			voice.play()
			return


func shutdown() -> void:
	if is_instance_valid(music):
		if music.finished.is_connected(_restart_music):
			music.finished.disconnect(_restart_music)
		music.stop()
		music.stream = null
	for voice in voices:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream = null
	voices.clear()
	clips.clear()
	current_track = ""

func _exit_tree() -> void:
	shutdown()
