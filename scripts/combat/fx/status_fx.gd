class_name StatusFx
extends Node3D
## The visible on-enemy state of a status effect, from the moment it is
## applied until it ends. One node per status per enemy; it frees itself.
##
## Physical: Stagger, Bleed. Fire: Ignite. Frost: Chill, Freeze, Shatter.
## Lightning: Shock, Stun, Overload. Chaos: Blind, Wither.
## Each preset is an apply burst, a lasting emitter, optional light, tint
## and animation speed, and apply/loop sounds.

const PRESETS := {
	&"stagger":
	{
		"color": Color(0.75, 0.68, 0.55),
		"apply": "dust_ring",
		"loop": "orbit",
		"speed": 1.0,
		"sound": &"stagger",
		"anim": &"hit_heavy",
	},
	&"bleed":
	{
		"color": Color(0.05, 0.06, 0.05),
		"apply": "spray",
		"loop": "drip",
		"speed": 1.0,
		"sound": &"bleed",
		"mixed": true,
	},
	&"ignite":
	{
		"color": Color(1.0, 0.45, 0.12),
		"apply": "flare",
		"loop": "flames",
		"light": 1.6,
		"speed": 1.0,
		"loop_sound": &"fire_loop",
	},
	&"chill":
	{
		"color": Color(0.55, 0.82, 1.0),
		"apply": "mist",
		"loop": "mist",
		"tint": Color(0.4, 0.7, 1.0, 0.18),
		"speed": 0.6,
		"sound": &"chill",
	},
	&"freeze":
	{
		"color": Color(0.75, 0.92, 1.0),
		"apply": "shards_down",
		"loop": "shards_down",
		"tint": Color(0.6, 0.85, 1.0, 0.55),
		"speed": 0.0,
		"sound": &"freeze",
	},
	&"shatter":
	{
		"color": Color(0.8, 0.95, 1.0),
		"apply": "explode",
		"light": 4.0,
		"hide_body": true,
		"speed": 0.0,
		"sound": &"shatter",
	},
	&"shock":
	{
		"color": Color(0.78, 0.7, 1.0),
		"apply": "sparks",
		"loop": "sparks",
		"light": 0.8,
		"flicker": true,
		"speed": 1.0,
		"sound": &"shock",
	},
	&"stun":
	{
		"color": Color(0.85, 0.8, 1.0),
		"apply": "sparks",
		"loop": "halo",
		"speed": 0.0,
		"sound": &"stun",
	},
	&"blind":
	{
		"color": Color(0.22, 0.1, 0.32),
		"apply": "smoke_head",
		"loop": "smoke_head",
		"speed": 1.0,
		"sound": &"blind",
		"mixed": true,
	},
	&"wither":
	{
		"color": Color(0.36, 0.16, 0.5),
		"apply": "motes",
		"loop": "sink",
		"tint": Color(0.25, 0.08, 0.35, 0.3),
		"speed": 0.85,
		"sound": &"wither",
	},
	&"overload":
	{
		"color": Color(0.9, 0.85, 1.0),
		"apply": "fire_ring",
		"loop": "sparks",
		"light": 5.0,
		"strobe": true,
		"speed": 1.0,
		"sound": &"overload",
	},
}

## One-shot bursts when a status is applied (FxFactory.particles options).
const BURSTS := {
	"dust_ring":
	{
		"amount": 24,
		"ring": 0.3,
		"spread": 70.0,
		"speed_min": 1.5,
		"speed_max": 3.0,
		"gravity": Vector3(0, -2, 0),
		"size": 0.35,
		"additive": false,
		"damping": 4.0,
		"lifetime": 0.7,
	},
	"spray": {"amount": 18, "size": 0.08, "speed_max": 3.0},
	"explode": {"amount": 60, "size": 0.16, "speed_min": 2.0, "speed_max": 7.0, "lifetime": 0.9},
	"sparks":
	{"amount": 20, "size": 0.06, "speed_min": 3.0, "speed_max": 6.0, "gravity": Vector3.ZERO},
	"fire_ring":
	{
		"amount": 50,
		"ring": 0.4,
		"spread": 90.0,
		"speed_min": 4.0,
		"speed_max": 7.0,
		"gravity": Vector3.ZERO,
		"damping": 6.0,
		"lifetime": 0.6,
	},
}

## Lasting emitters while a status is active.
const EMITTERS := {
	"flames":
	{
		"amount": 40,
		"box": Vector3(0.22, 0.55, 0.15),
		"gravity": Vector3(0, 2.5, 0),
		"size": 0.22,
		"lifetime": 0.5,
	},
	"drip":
	{"amount": 8, "box": Vector3(0.15, 0.3, 0.1), "gravity": Vector3(0, -9, 0), "size": 0.06},
	"mist":
	{
		"amount": 18,
		"box": Vector3(0.3, 0.7, 0.3),
		"gravity": Vector3(0, -0.3, 0),
		"size": 0.4,
		"lifetime": 1.2,
	},
	"shards_down":
	{"amount": 14, "box": Vector3(0.3, 0.8, 0.3), "gravity": Vector3(0, -2, 0), "size": 0.07},
	"orbit":
	{
		"amount": 10,
		"ring": 0.22,
		"gravity": Vector3.ZERO,
		"size": 0.09,
		"lifetime": 0.6,
		"spread": 10.0,
		"speed_max": 0.1,
	},
	"sparks":
	{
		"amount": 10,
		"box": Vector3(0.25, 0.6, 0.2),
		"gravity": Vector3.ZERO,
		"size": 0.05,
		"lifetime": 0.12,
		"speed_min": 2.0,
		"speed_max": 4.0,
	},
	"smoke_head":
	{"amount": 14, "box": Vector3(0.2, 0.15, 0.2), "gravity": Vector3(0, 0.2, 0), "size": 0.3},
	"sink":
	{
		"amount": 16,
		"box": Vector3(0.3, 0.6, 0.3),
		"gravity": Vector3(0, -0.8, 0),
		"size": 0.08,
		"lifetime": 1.0,
	},
}

var status: StringName
var actor: FxActor
var _loop: CPUParticles3D
var _light: OmniLight3D
var _loop_audio: AudioStreamPlayer3D
var _time := 0.0
var _duration := 0.0


static func has_preset(status_name: StringName) -> bool:
	return PRESETS.has(status_name)


## Shows status on actor for duration seconds. Returns null for unknown names.
static func apply(target: FxActor, status_name: StringName, duration: float) -> StatusFx:
	if not PRESETS.has(status_name):
		return null
	var fx := StatusFx.new()
	fx.status = status_name
	fx.actor = target
	fx._duration = duration
	target.add_child(fx)
	fx._start()
	return fx


func _start() -> void:
	var p: Dictionary = PRESETS[status]
	var color: Color = p["color"]
	var additive: bool = not p.get("mixed", false)
	_burst(String(p.get("apply", "")), color, additive)
	if p.has("loop"):
		_loop = _emitter(String(p["loop"]), color, additive)
	if p.has("light"):
		_light = FxFactory.light(self, actor.socket(&"chest"), color, p["light"], 4.0)
	if p.has("tint"):
		actor.tint(p["tint"])
	actor.set_speed(p.get("speed", 1.0))
	if p.get("hide_body", false):
		actor.model.visible = false
	if p.has("anim") and actor.has_animation(p["anim"]):
		actor.play(p["anim"])
	SfxBank.play_at(self, p.get("sound", &""), actor.socket(&"chest"))
	_sound_loop()


## Only a few bodies of a burning pack are heard at once (SfxBank.MAX_LOOPS). The
## others ask again every frame, so the fire goes on when one of those few is gone.
func _sound_loop() -> void:
	var sound: StringName = PRESETS[status].get("loop_sound", &"")
	if sound != &"" and _loop_audio == null:
		_loop_audio = SfxBank.play_at(self, sound, actor.socket(&"chest"), -8.0)


func _process(delta: float) -> void:
	_time += delta
	var p: Dictionary = PRESETS[status]
	if _light != null:
		_light.global_position = actor.socket(&"chest")
		if p.get("flicker", false):
			_light.light_energy = p["light"] * (0.3 + 0.7 * float(randf() > 0.6))
		elif p.get("strobe", false):
			_light.light_energy = (
				p["light"] * maxf(0.0, 1.0 - _time * 2.5) * float(int(_time * 30) % 2)
			)
		else:
			_light.light_energy = p["light"] * (0.85 + 0.15 * sin(_time * 23.0))
	if _loop != null:
		_loop.global_position = _loop_anchor(String(p["loop"]))
	if _time >= _duration:
		_end()
	else:
		_sound_loop()


func _end() -> void:
	var p: Dictionary = PRESETS[status]
	if p.has("tint"):
		actor.tint(Color(1, 1, 1, 0))
	if p.get("speed", 1.0) != 1.0:
		actor.set_speed(1.0)
	if p.get("hide_body", false):
		actor.model.visible = true
	if _loop_audio != null:
		_loop_audio.stop()
	queue_free()


func _loop_anchor(kind: String) -> Vector3:
	match kind:
		"halo", "smoke_head":
			return actor.socket(&"head") + Vector3(0, 0.25, 0)
		"orbit":
			return actor.socket(&"head") + Vector3(0, 0.2, 0)
		"drip", "sink":
			return actor.socket(&"chest") + Vector3(0, -0.2, 0)
	return actor.socket(&"chest")


func _burst(kind: String, color: Color, additive: bool) -> void:
	var chest: Vector3 = actor.socket(&"chest")
	var feet: Vector3 = actor.global_position
	var fire := HitFeel.damage_color(HitFeel.DamageType.FIRE)
	match kind:
		"dust_ring":
			FxFactory.particles(self, feet, color, BURSTS["dust_ring"])
		"spray":
			var o: Dictionary = BURSTS["spray"].duplicate()
			o["additive"] = additive
			FxFactory.particles(self, chest, color, o)
		"flare":
			FxFactory.flash_light(self, chest, color, 4.0, 0.3)
		"explode":
			FxFactory.particles(self, chest, color, BURSTS["explode"])
			FxFactory.flash_light(self, chest, color, 6.0, 0.4)
		"sparks":
			FxFactory.particles(self, chest, color, BURSTS["sparks"])
		"fire_ring":
			FxFactory.ring(self, feet, fire, 3.0, 0.4)
			FxFactory.particles(self, feet + Vector3(0, 0.3, 0), fire, BURSTS["fire_ring"])
		"shards_down", "mist", "motes", "smoke_head":
			_emitter(kind, color, additive).one_shot = true


func _emitter(kind: String, color: Color, additive: bool) -> CPUParticles3D:
	var o := {"one_shot": false, "additive": additive, "speed_min": 0.2, "speed_max": 0.6}
	var key: String = {"halo": "orbit", "motes": "sink"}.get(kind, kind)
	o.merge(EMITTERS.get(key, {}), true)
	return FxFactory.particles(self, _loop_anchor(kind), color, o)
