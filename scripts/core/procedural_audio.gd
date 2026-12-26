extends Node

var _players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	for index in range(8):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_players.append(player)


func _exit_tree() -> void:
	for player in _players:
		player.stop()
		player.stream = null
	_players.clear()


func play_tone(frequency: float, duration: float, volume_db: float = -10.0, wave: String = "sine") -> void:
	if _master_muted():
		return
	var player: AudioStreamPlayer = _get_free_player()
	if player == null:
		return
	player.volume_db = volume_db
	player.stream = _create_tone(frequency, duration, wave)
	player.play()


func play_dig() -> void:
	play_tone(randf_range(72.0, 96.0), 0.07, -8.0, "square")
	play_tone(randf_range(110.0, 145.0), 0.045, -14.0, "noise")


func play_dump() -> void:
	play_tone(82.0, 0.11, -7.0, "saw")
	play_tone(46.0, 0.16, -10.0, "square")


func play_combo() -> void:
	play_tone(587.33, 0.08, -12.0, "sine")
	_play_delayed_tone(783.99, 0.11, -11.0, "sine", 0.07)


func play_success() -> void:
	for index in range(3):
		var frequencies: Array[float] = [523.25, 659.25, 783.99]
		var frequency: float = frequencies[index]
		_play_delayed_tone(frequency, 0.18, -8.0, "sine", float(index) * 0.09)


func play_failure() -> void:
	play_tone(180.0, 0.18, -9.0, "saw")
	play_tone(120.0, 0.24, -11.0, "square")


func play_ui() -> void:
	play_tone(440.0, 0.045, -13.0, "sine")


func play_horn(horn_id: String) -> void:
	match horn_id:
		"party":
			play_tone(659.25, 0.22, -5.0, "square")
			_play_delayed_tone(783.99, 0.2, -6.0, "square", 0.12)
		"trucker":
			play_tone(220.0, 0.32, -4.0, "saw")
			play_tone(293.66, 0.28, -6.0, "saw")
		_:
			play_tone(440.0, 0.24, -5.0, "square")
			play_tone(349.23, 0.24, -7.0, "square")


func _play_delayed_tone(frequency: float, duration: float, volume_db: float, wave: String, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	play_tone(frequency, duration, volume_db, wave)


func _get_free_player() -> AudioStreamPlayer:
	for player in _players:
		if not player.playing:
			return player
	return null


func _master_muted() -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index("Master"))


func _create_tone(frequency: float, duration: float, wave: String) -> AudioStreamWAV:
	var mix_rate := 22050
	var sample_count := maxi(1, int(mix_rate * duration))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for index in range(sample_count):
		var time := float(index) / float(mix_rate)
		var phase := fmod(time * frequency, 1.0)
		var oscillator := sin(TAU * phase)
		match wave:
			"square":
				oscillator = 1.0 if phase < 0.5 else -1.0
			"saw":
				oscillator = phase * 2.0 - 1.0
			"noise":
				oscillator = randf_range(-1.0, 1.0)
		var envelope := 1.0
		var attack := mini(time / 0.008, 1.0)
		var release := mini((duration - time) / 0.025, 1.0)
		envelope = attack * release
		data.encode_s16(index * 2, int(clampf(oscillator * envelope * 0.55, -1.0, 1.0) * 32767.0))
	stream.data = data
	return stream
