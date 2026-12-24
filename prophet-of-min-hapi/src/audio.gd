# SPDX-License-Identifier: MIT
extends Node
## Music and a small pool of effect voices.

var music := AudioStreamPlayer.new()
var voices: Array = []
var next := 0
var current := ""
var music_volume := 7
var sfx_volume := 8
var _cache := {}


func _ready() -> void:
	add_child(music)
	for i in 10:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)


func play_music(name: String) -> void:
	if name == current:
		return
	current = name
	music.stop()
	var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % name)
	s.loop = name != "victory"
	music.stream = s
	_apply()
	if music_volume > 0:
		music.play()


func _apply() -> void:
	music.volume_db = linear_to_db(maxf(0.001, music_volume / 10.0 * 0.7))


func set_volumes(m: int, s: int) -> void:
	music_volume = m
	sfx_volume = s
	_apply()
	if m > 0 and current != "" and not music.playing:
		music.play()
	elif m == 0:
		music.stop()


func sfx(name: String) -> void:
	if sfx_volume <= 0:
		return
	if not _cache.has(name):
		_cache[name] = load("res://assets/audio/%s.wav" % name)
	var v: AudioStreamPlayer = voices[next]
	next = (next + 1) % voices.size()
	v.stream = _cache[name]
	v.volume_db = linear_to_db(sfx_volume / 10.0)
	v.play()
