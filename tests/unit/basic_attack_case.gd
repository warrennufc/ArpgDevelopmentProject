extends "res://tests/test_case.gd"
## Shared setup for the BasicAttack test files: loads AttackData, records
## signals as "name@frame" and steps the phase machine.

const DELTA := 1.0 / 60.0
const ATTACKS := {
	&"warrior_axe_basic": [0.40, 0.45, 18.0],
	&"ranger_bow_basic": [0.35, 0.30, 13.0],
	&"mage_staff_basic": [0.32, 0.38, 12.0],
}

var events: Array[String] = []
var frame := 0


func before_each() -> void:
	events.clear()
	frame = 0


func _load(id: StringName) -> AttackData:
	return load("res://data/skills/%s.tres" % id) as AttackData


func _attack(id: StringName) -> BasicAttack:
	var attack := BasicAttack.new(_load(id))
	attack.started.connect(func(_aim: Vector3) -> void: events.append("start@%d" % frame))
	attack.contact.connect(func(_aim: Vector3) -> void: events.append("contact@%d" % frame))
	attack.finished.connect(func() -> void: events.append("end@%d" % frame))
	return attack


func _run(attack: BasicAttack, frames: int, held := false, delta := DELTA) -> void:
	for i in frames:
		frame += 1
		attack.step(delta, held)


func _frame_of(prefix: String, nth := 0) -> int:
	var found := 0
	for event in events:
		if event.begins_with(prefix + "@"):
			if found == nth:
				return int(event.get_slice("@", 1))
			found += 1
	return -1


func _contact_delay(nth: int) -> int:
	return _frame_of("contact", nth) - _frame_of("start", nth)
