class_name AudioMix
extends RefCounted
## Helpers for Emberfall's bus layout (default_bus_layout.tres).
##
## Buses: Master (hard limiter), Music (ducked by Combat through a
## side-chained compressor), SFX (low-pass used for the low-life muffle),
## Combat and World (both send to SFX) and UI.
##
## PLACEHOLDER (#103): the bus volumes, the Music ducking compressor and
## the Master limiter settings are starting values, not a final mix. Audio
## owns them; the tracking issue sets the real values by ear against the
## animation clips.

const MASTER := &"Master"
const MUSIC := &"Music"
const SFX := &"SFX"
const COMBAT := &"Combat"
const WORLD := &"World"
const UI := &"UI"

## Index of the low-pass filter on the SFX bus.
const MUFFLE_EFFECT_INDEX := 0
## Cutoff with no muffle: the full audible range.
const OPEN_CUTOFF_HZ := 20000.0


## Low-pass cutoff for the given life ratio (0 to 1). Above threshold the
## filter is open; below it the cutoff falls linearly to min_hz at 0 life.
static func muffle_cutoff_hz(
	life_ratio: float, threshold: float = 0.3, min_hz: float = 900.0
) -> float:
	if threshold <= 0.0 or life_ratio >= threshold:
		return OPEN_CUTOFF_HZ
	var depth := 1.0 - clampf(life_ratio, 0.0, threshold) / threshold
	return lerpf(OPEN_CUTOFF_HZ, min_hz, depth)


## Applies the low-life muffle to the SFX bus. Returns the cutoff used.
static func apply_low_life_muffle(life_ratio: float) -> float:
	var cutoff := muffle_cutoff_hz(life_ratio)
	var bus := AudioServer.get_bus_index(SFX)
	if bus < 0 or AudioServer.get_bus_effect_count(bus) <= MUFFLE_EFFECT_INDEX:
		return cutoff
	var filter := AudioServer.get_bus_effect(bus, MUFFLE_EFFECT_INDEX) as AudioEffectLowPassFilter
	if filter == null:
		return cutoff
	filter.cutoff_hz = cutoff
	AudioServer.set_bus_effect_enabled(bus, MUFFLE_EFFECT_INDEX, cutoff < OPEN_CUTOFF_HZ)
	return cutoff


## Wraps variant streams in a randomizer with the house variation:
## pitch_spread 0.05 means up to 5% up or down, volume_spread_db in dB.
static func make_randomizer(
	variants: Array[AudioStream], pitch_spread: float = 0.05, volume_spread_db: float = 2.0
) -> AudioStreamRandomizer:
	var randomizer := AudioStreamRandomizer.new()
	randomizer.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	randomizer.random_pitch = 1.0 + maxf(pitch_spread, 0.0)
	randomizer.random_volume_offset_db = maxf(volume_spread_db, 0.0)
	for variant in variants:
		if variant != null:
			randomizer.add_stream(-1, variant)
	return randomizer
