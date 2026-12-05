extends Node
## Juice — hitstop, screen shake, hit flash helpers (autoload).
## Hitstop uses Engine.time_scale; shake offsets the active Camera3D's h-offset/v-offset.

var _stop_until := 0.0
var _shake_amp := 0.0
var _shake_t := 0.0
var _cam: Camera3D = null
var disabled := false  # set true in headless tests to keep time real

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	# hitstop
	if _stop_until > 0.0 and now >= _stop_until:
		_stop_until = 0.0
		Engine.time_scale = 1.0
	# shake (uses real time, independent of time_scale)
	if _shake_t > 0.0:
		_shake_t -= delta
		_cam = get_viewport().get_camera_3d()
		if _cam:
			var a := _shake_amp * (_shake_t / 0.001 if _shake_t < 0.001 else _shake_amp)
			_cam.h_offset = randf_range(-_shake_amp, _shake_amp)
			_cam.v_offset = randf_range(-_shake_amp, _shake_amp)
		if _shake_t <= 0.0:
			_shake_amp = 0.0
			if _cam:
				_cam.h_offset = 0.0
				_cam.v_offset = 0.0

func hitstop(ms: float) -> void:
	if disabled: return
	Engine.time_scale = 0.0
	_stop_until = Time.get_ticks_msec() / 1000.0 + ms / 1000.0

func shake(amp: float, dur: float = 0.18) -> void:
	if disabled: return
	_shake_amp = max(_shake_amp, amp)
	_shake_t = max(_shake_t, dur)
