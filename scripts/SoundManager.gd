# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name SoundManager
extends Node

## Proceduralny generator realistycznych dźwięków drewnianej planszówki i chrumknięcia świni (AudioStreamWAV).

const SAMPLE_RATE: int = 22050

var _players: Array[AudioStreamPlayer] = []
var _sfx_dice: AudioStream
var _sfx_place: AudioStream
var _sfx_hole: AudioStream
var _sfx_bust: AudioStream
var _sfx_pass: AudioStream
var _sfx_win: AudioStream


func _ready() -> void:
	for _i in range(4):
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		_players.append(p)

	# Jeśli wrzucisz prawdziwe pliki dźwiękowe (.mp3 / .ogg / .wav) do folderu assets/sfx/,
	# gra automatycznie użyje ich zamiast dźwięków syntetycznych!
	_sfx_dice = _load_custom_sfx("dice")
	_sfx_place = _load_custom_sfx("place")
	if _sfx_place == null:
		_sfx_place = _build_place_sfx()
	_sfx_hole = _load_custom_sfx("oink")
	if _sfx_hole == null:
		_sfx_hole = _sfx_place
	_sfx_bust = _load_custom_sfx("bust")
	if _sfx_bust == null:
		_sfx_bust = _build_bust_sfx()
	_sfx_pass = _load_custom_sfx("pass")
	if _sfx_pass == null:
		_sfx_pass = _build_pass_sfx()
	_sfx_win = _load_custom_sfx("win")
	if _sfx_win == null:
		_sfx_win = _build_win_sfx()


func _load_custom_sfx(base_name: String) -> AudioStream:
	for ext in ["wav", "ogg", "mp3"]:
		var path := "res://assets/sfx/%s.%s" % [base_name, ext]
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is AudioStream:
				return res
	return null


func _play(stream: AudioStream, volume_db: float = -4.0) -> void:
	if not GameState.sound_enabled or stream == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = stream
			p.volume_db = volume_db
			p.play()
			return
	_players[0].stream = stream
	_players[0].volume_db = volume_db
	_players[0].play()


func play_dice_roll() -> void:
	_play(_sfx_dice, -2.0)


func play_place() -> void:
	_play(_sfx_place, -4.0)


func play_hole() -> void:
	_play(_sfx_hole, -2.0)


func play_oink() -> void:
	play_hole()


func play_bust() -> void:
	_play(_sfx_bust, -4.0)


func play_pass() -> void:
	_play(_sfx_pass, -8.0)


func play_win() -> void:
	_play(_sfx_win, -4.0)


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	# Normalizacja z zapasem, żeby dźwięki były pełne, ale bez przesteru
	var peak := 0.001
	for s in samples:
		peak = maxf(peak, absf(s))
	var gain := minf(1.0, 0.92 / peak)

	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s := clampf(samples[i] * gain, -1.0, 1.0)
		var v := int(round(s * 32767.0))
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


## Realistyczne stukanie drewnianej kostki odbijającej się na drewnianej skrzynce
func _build_dice_roll_sfx() -> AudioStreamWAV:
	var dur := 0.92
	var total := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)

	var rng := RandomNumberGenerator.new()
	rng.seed = 7741

	# Nieregularne odbicia turlającej się kostki: [czas_s, głośność, rezonans_Hz]
	var bounces := [
		[0.02, 0.95, 310.0],
		[0.13, 0.85, 370.0],
		[0.25, 0.78, 285.0],
		[0.39, 0.72, 345.0],
		[0.52, 0.62, 295.0],
		[0.64, 0.50, 360.0],
		[0.74, 0.36, 325.0],
		[0.82, 0.22, 340.0],
	]

	for b in bounces:
		var start_i := int(float(b[0]) * SAMPLE_RATE)
		var amp: float = float(b[1])
		var body_f: float = float(b[2])
		var hit_len := int(0.065 * SAMPLE_RATE)

		var lp1 := 0.0
		var lp2 := 0.0
		for j in range(hit_len):
			var idx := start_i + j
			if idx >= total:
				break
			var t := float(j) / float(SAMPLE_RATE)
			# Krótki drewniany trzask uderzenia (przefiltrowany szum)
			var raw_n := rng.randf_range(-1.0, 1.0)
			lp1 = lerpf(lp1, raw_n, 0.38)
			lp2 = lerpf(lp2, raw_n, 0.09)
			var wood_crack := (lp1 - lp2) * exp(-t * 145.0) * 1.65

			# Rezonans drewnianej deski i kostki (2 mody drgań, bez płaskiego pisku)
			var box_thud := sin(TAU * body_f * t) * exp(-t * 62.0) * 0.55
			var wood_knock := sin(TAU * (body_f * 2.43) * t + 0.5) * exp(-t * 110.0) * 0.38

			buf[idx] += (wood_crack + box_thud + wood_knock) * amp

	return _make_wav(buf)


## Ciepły drewniany "stuk-plop" stawiania figurki świnki na desce
func _build_place_sfx() -> AudioStreamWAV:
	var dur := 0.14
	var total := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)

	var rng := RandomNumberGenerator.new()
	rng.seed = 331
	var lp := 0.0
	var phase := 0.0
	for i in range(total):
		var t := float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.25)
		var tap := lp * exp(-t * 160.0) * 0.85
		var freq := lerpf(240.0, 420.0, minf(1.0, t / 0.05))
		phase += TAU * freq / float(SAMPLE_RATE)
		var body := sin(phase) * exp(-t * 34.0) * 0.70
		buf[i] = tap + body

	return _make_wav(buf)


## Chrumknięcie świni ("chrum-chrum!") przy wpadnięciu do chlewika (6)
func _build_pig_oink_sfx() -> AudioStreamWAV:
	var dur := 0.46
	var total := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)

	var rng := RandomNumberGenerator.new()
	rng.seed = 5050

	# Dwa krótkie, charakterystyczne chrumknięcia: niższe "chrum" + wyższe wesołe "chrum!"
	var oinks := [
		{ "start": 0.01, "len": 0.18, "f0": 135.0, "f1": 215.0, "f2": 155.0, "amp": 0.90 },
		{ "start": 0.21, "len": 0.21, "f0": 155.0, "f1": 255.0, "f2": 175.0, "amp": 1.00 },
	]

	for o in oinks:
		var start_i := int(float(o["start"]) * SAMPLE_RATE)
		var o_len := int(float(o["len"]) * SAMPLE_RATE)
		var f0: float = float(o["f0"])
		var f1: float = float(o["f1"])
		var f2: float = float(o["f2"])
		var amp: float = float(o["amp"])

		var phase := 0.0
		var snort_lp := 0.0
		var out_lp := 0.0

		for j in range(o_len):
			var idx := start_i + j
			if idx >= total:
				break
			var t := float(j) / float(SAMPLE_RATE)
			var u := float(j) / float(o_len)

			# Charakterystyczny łuk wysokości głosu świni (w górę na wdechu, lekko w dół na końcu)
			var freq := lerpf(f0, f1, minf(1.0, u / 0.55)) if u < 0.55 else lerpf(f1, f2, (u - 0.55) / 0.45)
			# Gardłowe chrapliwe wibrowanie (~34 Hz — sekret prawdziwego "chrum"!)
			var flutter := 0.62 + 0.38 * sin(TAU * 34.0 * t)
			phase += TAU * freq / float(SAMPLE_RATE)

			# Bogaty nosowy głos (harmoniczne + formant nosowy)
			var glottal := (
				sin(phase) * 0.55
				+ sin(phase * 2.0) * 0.42
				+ sin(phase * 3.0) * 0.32
				+ sin(phase * 4.0) * 0.22
				+ sin(phase * 5.0) * 0.14
			)
			# Lekka saturacja dla nosowego brzmienia ryjka
			glottal = tanh(glottal * 1.45)

			# Delikatny świst/parsknięcie powietrza przez ryjek
			snort_lp = lerpf(snort_lp, rng.randf_range(-1.0, 1.0), 0.22)
			var snort := snort_lp * 0.35 * sin(u * PI)

			# Miękka obwiednia bez trzasków
			var env := sin(u * PI)
			env = pow(env, 0.72)

			var sample := (glottal * flutter + snort) * env * amp
			out_lp = lerpf(out_lp, sample, 0.42)
			buf[idx] += out_lp

	return _make_wav(buf)


## Komiczne niskie "oj-oj" przy wpadce na pełnym polu
func _build_bust_sfx() -> AudioStreamWAV:
	var dur := 0.48
	var total := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)

	var phase := 0.0
	for i in range(total):
		var t := float(i) / float(SAMPLE_RATE)
		var freq := 270.0 if t < 0.20 else lerpf(210.0, 145.0, (t - 0.20) / 0.28)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := exp(-t * 9.0) if t < 0.20 else exp(-(t - 0.20) * 6.5)
		var wave := sin(phase) * 0.65 + sin(phase * 2.0) * 0.25 + sin(phase * 3.0) * 0.10
		buf[i] = wave * env * 0.68

	return _make_wav(buf)


## Miękki drewniany klik przy Pas
func _build_pass_sfx() -> AudioStreamWAV:
	var dur := 0.09
	var total := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)

	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var lp := 0.0
	for i in range(total):
		var t := float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.22)
		buf[i] = (lp * 0.5 + sin(TAU * 390.0 * t) * 0.5) * exp(-t * 48.0)

	return _make_wav(buf)


## Radosna 4-nutowa fanfara przy wygranej
func _build_win_sfx() -> AudioStreamWAV:
	var dur := 0.85
	var total := int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)

	var notes := [
		[0.00, 523.25],
		[0.14, 659.25],
		[0.28, 783.99],
		[0.44, 1046.50],
	]
	for n in notes:
		var start_t: float = float(n[0])
		var freq: float = float(n[1])
		var start_i := int(start_t * SAMPLE_RATE)
		var note_len := int(0.38 * SAMPLE_RATE)
		for j in range(note_len):
			var idx := start_i + j
			if idx >= total:
				break
			var t := float(j) / float(SAMPLE_RATE)
			var env := sin(minf(1.0, t / 0.015) * PI * 0.5) * exp(-t * 7.5)
			buf[idx] += (sin(TAU * freq * t) * 0.7 + sin(TAU * freq * 2.0 * t) * 0.2) * env * 0.45

	return _make_wav(buf)
