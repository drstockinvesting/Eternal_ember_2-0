extends Node
## Pooled one-shot sounds with per-name rate limiting (stops 12 simultaneous hits clipping) + music crossfades.

const VOICES := 20
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _streams := {}
var _last := {}
var _music: Array[AudioStreamPlayer] = []
var _music_idx := 0
var _track := ""
var _place: AudioStreamPlayer        # what a place sounds like (assets/audio/amb_*)
var _place_id := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.add_bus()
	AudioServer.set_bus_name(1, "Music")
	AudioServer.add_bus()
	AudioServer.set_bus_name(2, "Fx")
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Fx"
		add_child(p)
		_players.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.volume_db = -60.0
		add_child(m)
		_music.append(m)
	_place = AudioStreamPlayer.new()
	_place.bus = "Fx"
	add_child(_place)


func _stream(id: String) -> AudioStream:
	if not _streams.has(id):
		var path := "res://assets/audio/%s.wav" % id
		_streams[id] = load(path) if ResourceLoader.exists(path) else null
	return _streams[id]


func play(id: String, vol := 0.0, pitch_var := 0.08, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -1000)) < 35:
		return
	_last[id] = now
	var s := _stream(id)
	if s == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = s
	p.volume_db = vol
	p.pitch_scale = pitch * randf_range(1.0 - pitch_var, 1.0 + pitch_var)
	p.play()


func play_at(id: String, pos: Vector3, vol := 0.0, pitch_var := 0.08, pitch := 1.0) -> void:
	if is_instance_valid(Game.player):
		vol -= clampf((Game.player.global_position.distance_to(pos) - 5.0) * 0.9, 0.0, 30.0)
	if vol > -24.0:
		play(id, vol, pitch_var, pitch)


func variant(id: String, n: int, vol := 0.0) -> void:
	play("%s%d" % [id, randi_range(1, n)], vol)


func music(id: String) -> void:
	if id == _track:
		return
	_track = id
	var old := _music[_music_idx]
	_music_idx = 1 - _music_idx
	var cur := _music[_music_idx]
	var tw := create_tween().set_parallel()
	tw.tween_property(old, "volume_db", -60.0, 1.6)
	if id == "":
		return
	cur.stream = _stream(id)
	if cur.stream is AudioStreamWAV:
		cur.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		cur.stream.loop_end = int(cur.stream.get_length() * cur.stream.mix_rate)
	cur.volume_db = -40.0
	cur.play()
	tw.tween_property(cur, "volume_db", -8.0, 1.2)


## The background of a place, looped until the next. "" = none.
func ambience(id: String, vol := -14.0) -> void:
	if id == _place_id: return
	_place_id = id
	_place.stop()
	var s := _stream("amb_" + id) as AudioStreamWAV if id != "" else null
	if s == null: return
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	_place.stream = s
	_place.volume_db = -40.0
	_place.play()
	create_tween().tween_property(_place, "volume_db", vol, 1.5)


func set_volumes(music_v: float, fx_v: float) -> void:
	AudioServer.set_bus_volume_db(1, linear_to_db(maxf(music_v, 0.0001)))
	AudioServer.set_bus_volume_db(2, linear_to_db(maxf(fx_v, 0.0001)))
