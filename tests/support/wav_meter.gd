class_name WavMeter
extends RefCounted
## Measures the sound files the audio tests check: format, peak, onset and
## loudness. Reads plain 44-byte-header 16-bit mono WAVs straight from disk.

const HEADER := 44


## Channels, rate, bits, length in seconds, peak (0 to 1) and onset: the time
## the signal first passes threshold of full scale. Empty when not a WAV.
static func read(path: String, threshold: float = 0.05) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() <= HEADER or bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return {}
	var rate := bytes.decode_u32(24)
	var peak := 0
	var onset := -1
	var limit := threshold * 32768.0
	for i in range(HEADER, bytes.size() - 1, 2):
		var level := absi(bytes.decode_s16(i))
		if level > peak:
			peak = level
			if onset < 0 and level > limit:
				onset = i
	return {
		"channels": bytes.decode_u16(22),
		"rate": rate,
		"bits": bytes.decode_u16(34),
		"length": (bytes.size() - HEADER) / 2.0 / rate,
		"peak": peak / 32768.0,
		"onset": (onset - HEADER) / 2.0 / rate if onset >= 0 else INF,
	}


## Seconds to the loudest 12 ms of a sound.
static func peak_time(path: String) -> float:
	var bytes := FileAccess.get_file_as_bytes(path)
	var rate := bytes.decode_u32(24)
	var window := int(0.012 * rate)
	var count := (bytes.size() - HEADER) / 2
	var energy := 0.0
	var best := 0.0
	var best_at := 0
	for i in count:
		var sample := bytes.decode_s16(HEADER + 2 * i) / 32768.0
		energy += sample * sample
		if i >= window:
			var old := bytes.decode_s16(HEADER + 2 * (i - window)) / 32768.0
			energy -= old * old
		if energy > best:
			best = energy
			best_at = i
	return (best_at - window / 2.0) / rate


## Loudest 100 ms window (25 ms hop) of K-weighted signal (ITU-R BS.1770
## filter; a 100 ms window because hearing integrates short sounds that fast).
## A sound shorter than a window is measured as if padded with silence.
static func momentary_lufs(path: String) -> float:
	var bytes := FileAccess.get_file_as_bytes(path)
	var rate := bytes.decode_u32(24)
	var count := (bytes.size() - HEADER) / 2
	var window := int(0.1 * rate)
	var hop := int(0.025 * rate)
	var total := maxi(count, window)
	var stages := _k_weight_stages(rate)
	var s := stages[0]
	var h := stages[1]
	# Plain locals instead of arrays: this loop runs for millions of samples.
	var s0 := s[0]
	var s1 := s[1]
	var s2 := s[2]
	var s3 := s[3]
	var s4 := s[4]
	var h3 := h[3]
	var h4 := h[4]
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var z1 := 0.0
	var z2 := 0.0
	# Energy before each sample, so a window is one subtraction.
	var energy := PackedFloat64Array()
	energy.resize(total + 1)
	var sum := 0.0
	for i in total:
		var x := bytes.decode_s16(HEADER + i * 2) / 32768.0 if i < count else 0.0
		var y := s0 * x + s1 * x1 + s2 * x2 - s3 * y1 - s4 * y2
		var z := y - 2.0 * y1 + y2 - h3 * z1 - h4 * z2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		z2 = z1
		z1 = z
		sum += z * z
		energy[i + 1] = sum
	var best := 0.0
	for start in range(0, total - window + 1, hop):
		best = maxf(best, (energy[start + window] - energy[start]) / window)
	return -0.691 + 10.0 * log(maxf(best, 1e-12)) / log(10.0)


## BS.1770 pre-filter (high shelf) and RLB high pass as [b0, b1, b2, a1, a2].
static func _k_weight_stages(rate: int) -> Array[PackedFloat64Array]:
	var k := tan(PI * 1681.974450955533 / rate)
	var vh := pow(10.0, 3.999843853973347 / 20.0)
	var vb := pow(vh, 0.4996667741545416)
	var q := 0.7071752369554196
	var a0 := 1.0 + k / q + k * k
	var shelf := PackedFloat64Array(
		[
			(vh + vb * k / q + k * k) / a0,
			2.0 * (k * k - vh) / a0,
			(vh - vb * k / q + k * k) / a0,
			2.0 * (k * k - 1.0) / a0,
			(1.0 - k / q + k * k) / a0,
		]
	)
	k = tan(PI * 38.13547087602444 / rate)
	q = 0.5003270373238773
	a0 = 1.0 + k / q + k * k
	var high_pass := PackedFloat64Array(
		[1.0, -2.0, 1.0, 2.0 * (k * k - 1.0) / a0, (1.0 - k / q + k * k) / a0]
	)
	return [shelf, high_pass]
