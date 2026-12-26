class_name DampedSpring
extends RefCounted
## A spring solved exactly over a time step, so 60 and 120 Hz give the same
## curve. Used for body lean, neck, tail and everything else that lags.

var value := Vector3.ZERO
var speed := Vector3.ZERO


## Moves toward target. frequency is in Hz; damping 1 never overshoots, below
## 1 it swings past and settles.
func step(target: Vector3, frequency: float, damping: float, delta: float) -> Vector3:
	var omega := TAU * frequency
	var offset := value - target
	var decay := exp(-damping * omega * delta)
	if damping < 0.999:
		var ring := omega * sqrt(1.0 - damping * damping)
		var c := cos(ring * delta)
		var s := sin(ring * delta) / ring
		var push := speed + offset * (damping * omega)
		value = target + (offset * c + push * s) * decay
		speed = (speed * c - (offset * (omega * omega) + speed * (damping * omega)) * s) * decay
	else:
		var push := speed + offset * omega
		value = target + (offset + push * delta) * decay
		speed = (speed - push * (omega * delta)) * decay
	return value


func reset(to := Vector3.ZERO) -> void:
	value = to
	speed = Vector3.ZERO
