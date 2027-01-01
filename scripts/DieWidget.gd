# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name DieWidget
extends Control

## Kontrolka kostki 1-6 z płynną, zwalniającą sekwencją ścianek bez przeskoku na końcu.

var die_value: int = 0:
	set(v):
		die_value = v
		queue_redraw()

var is_rolling: bool = false

var _anim_active: bool = false
var _anim_time: float = 0.0
var _anim_duration: float = 1.25
var _target_value: int = 1
var _spin_dir: float = 1.0

# Zaplanowana zwalniająca lista zmian ścianek (ostatni krok to ZAWSZE docelowy wynik!)
var _flip_times: Array[float] = []
var _flip_faces: Array[int] = []
var _next_flip_idx: int = 0

var _angle: float = 0.0
var _hop_y: float = 0.0
var _hop_x: float = 0.0
var _scale_val: float = 1.0


func play_roll_to(final_value: int, duration: float = 1.25) -> void:
	_target_value = final_value
	_anim_duration = duration
	_anim_time = 0.0
	_anim_active = true
	is_rolling = true
	_spin_dir = 1.0 if randf() > 0.5 else -1.0

	# Zbuduj naturalnie zwalniający harmonogram zmian oczek kończący się DOKŁADNIE na final_value
	_flip_times = [0.05, 0.12, 0.21, 0.32, 0.45, 0.61, 0.79, 0.98]
	_flip_faces.clear()
	var prev_face := die_value
	for i in range(_flip_times.size()):
		if i == _flip_times.size() - 1:
			_flip_faces.append(_target_value)
		else:
			var f := randi_range(1, 6)
			# Przedostatnia ścianka nie może być taka sama jak poprzednia ani jak docelowa
			while f == prev_face or (i == _flip_times.size() - 2 and f == _target_value):
				f = (f % 6) + 1
			_flip_faces.append(f)
			prev_face = f

	_next_flip_idx = 0
	queue_redraw()


func _process(delta: float) -> void:
	if not _anim_active:
		return

	_anim_time += delta
	var t := clampf(_anim_time / _anim_duration, 0.0, 1.0)

	# Odtwarzaj zaplanowane zmiany ścianek w naturalnym, zwalniającym rytmie
	while _next_flip_idx < _flip_times.size() and _anim_time >= _flip_times[_next_flip_idx]:
		die_value = _flip_faces[_next_flip_idx]
		_next_flip_idx += 1
		if _next_flip_idx >= _flip_times.size():
			is_rolling = false

	# 3 coraz niższe podskoki zsynchronizowane z wyhamowaniem
	if t < 0.44:
		var p := t / 0.44
		_hop_y = -sin(p * PI) * 20.0
		_hop_x = sin(p * TAU) * 5.0
		_scale_val = 1.0 + sin(p * PI) * 0.16
	elif t < 0.74:
		var p := (t - 0.44) / 0.30
		_hop_y = -sin(p * PI) * 10.0
		_hop_x = sin(p * PI) * 3.0 * _spin_dir
		_scale_val = 1.0 + sin(p * PI) * 0.09
	elif t < 0.88:
		var p := (t - 0.74) / 0.14
		_hop_y = -sin(p * PI) * 3.0
		_hop_x = 0.0
		_scale_val = 1.0 + sin(p * PI) * 0.04
	else:
		_hop_y = 0.0
		_hop_x = 0.0
		_scale_val = 1.0

	# Płynny obrót kończący się idealnie na 0 przed ostatnim osadzeniem
	var rot_t := clampf(t / 0.86, 0.0, 1.0)
	var ease_out := 1.0 - pow(1.0 - rot_t, 3.0)
	_angle = _spin_dir * (TAU * 2.0) * ease_out

	if t >= 1.0:
		_anim_active = false
		is_rolling = false
		die_value = _target_value
		_angle = 0.0
		_hop_y = 0.0
		_hop_x = 0.0
		_scale_val = 1.0

	queue_redraw()


func _draw() -> void:
	var side: float = minf(size.x, size.y) - 18.0
	if side <= 8.0:
		return

	var base_center := size * 0.5 + Vector2(0.0, 2.0)

	var air_factor := clampf(-_hop_y / 20.0, 0.0, 1.0)
	var shadow_rx := side * lerpf(0.46, 0.28, air_factor)
	var shadow_ry := side * lerpf(0.18, 0.10, air_factor)
	var shadow_alpha := lerpf(0.28, 0.11, air_factor)
	PigDrawer.draw_oval(self, base_center + Vector2(_hop_x * 0.5, side * 0.44), shadow_rx, shadow_ry, Color(0.12, 0.05, 0.02, shadow_alpha))

	var draw_center := base_center + Vector2(_hop_x, _hop_y)
	draw_set_transform(draw_center, _angle, Vector2(_scale_val, _scale_val))
	PigDrawer.draw_die(self, Rect2(Vector2(-side * 0.5, -side * 0.5), Vector2(side, side)), die_value, is_rolling)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
