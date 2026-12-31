class_name BossPacing
extends Node

## Locked suppression feel for boss fights: slows only the boss's local
## state/attack clock (never Engine.time_scale), steps the visual placeholder
## poses at visual_fps_step while suppressed, and releases to smooth 60 fps
## during the surge beat.

@export var visual_fps_step := 4.0
@export var attack_tempo_scale := 0.5
@export var surge_enabled := true
@export var tremor_amplitude := 18.0
@export var tremor_frequency := 34.0

var _step_accum := 0.0
var _tremor_phase := 0.0

func reset() -> void:
	_step_accum = 0.0
	_tremor_phase = 0.0

## Local state/attack clock delta. Global Engine.time_scale is never touched.
func state_delta(delta: float, suppressed: bool, surging: bool) -> float:
	if not suppressed or surging:
		return delta
	return delta * maxf(attack_tempo_scale, 0.01)

## True when the placeholder pose may advance this frame (quantized when suppressed).
func consume_visual_tick(delta: float, suppressed: bool, surging: bool) -> bool:
	if not suppressed or surging:
		_step_accum = 0.0
		return true
	var step := 1.0 / maxf(visual_fps_step, 1.0)
	_step_accum += delta
	if _step_accum >= step:
		_step_accum = fmod(_step_accum, step)
		return true
	return false

## Subtle visual-only tremor while suppressed; zero during the smooth surge.
func tremor_offset(delta: float, suppressed: bool, surging: bool) -> Vector2:
	if not suppressed or surging or tremor_amplitude <= 0.0:
		_tremor_phase = 0.0
		return Vector2.ZERO
	_tremor_phase += delta * tremor_frequency
	return Vector2(sin(_tremor_phase * 1.7), cos(_tremor_phase * 2.3)) * (tremor_amplitude * 0.5)
