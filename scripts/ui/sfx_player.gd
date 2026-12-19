class_name SfxPlayer
extends Node
## Effets sonores uniquement (aucune musique).
## Les sons sont dans res://sfx/<nom>.wav. Remplace-les par les tiens en gardant les noms;
## un fichier absent est simplement ignoré.

const VOICES := 8

var _players: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(sound: String, volume_db: float = 0.0, pitch_jitter: float = 0.08) -> void:
	if not _cache.has(sound):
		var path := "res://sfx/%s.wav" % sound
		_cache[sound] = load(path) if ResourceLoader.exists(path) else null
	var stream: AudioStream = _cache[sound]
	if stream == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = stream
			p.volume_db = volume_db
			p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
			p.play()
			return
