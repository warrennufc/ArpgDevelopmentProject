class_name SkillFx
extends Resource
## How one attack, skill or dodge looks and sounds, phase by phase.
##
## A: the character's use animation (windup up to contact_time, then
##    recovery), with a cast glow, light and windup sound at cast_socket.
## B: the skill in motion: a melee swing trail or a travelling projectile
##    with its own light, trail and travel sound.
## C: the landing: flash, knockback, burst, splash ring, impact
##    light and layered sound, then a lingering status on the enemy.
## Lives in data/skills/. Timings must match the keyed animation
## (docs/art/blender/animate.py) and the combat doc.

enum Delivery { MELEE, PROJECTILE, DODGE }
enum Dodge { NONE, LEAP, DASH, BLINK }

@export var id: StringName
@export var display_name: String
@export var character: StringName
@export var animation: StringName
@export var delivery := Delivery.MELEE
@export var damage_type := HitFeel.DamageType.PHYSICAL
@export var weight := HitFeel.Weight.MEDIUM
@export var is_spell := false

@export_group("Timing")
## The basic attack's gameplay numbers (Spec 0002). When set, its windup and
## recovery are the timings here, so the look always lands on the gameplay
## contact tick; contact_time and total_time below are then ignored.
@export var attack_data: AttackData
## Windup: seconds from the start of the animation to the contact frame.
@export var contact_time := 0.4:
	get:
		return attack_data.windup if attack_data != null else contact_time
## Seconds from the start of the animation until it ends (recovery included).
@export var total_time := 0.8:
	get:
		return attack_data.total_time() if attack_data != null else total_time
## Seconds into the keyed animation where its contact pose sits, when that
## differs from contact_time; the clip is then played faster or slower so the
## pose lands on the contact frame. 0 = the clip is keyed to contact_time.
@export var clip_contact_time := 0.0

@export_group("A - Use")
## Where the cast glow sits: hand_l, hand_r or weapon_tip.
@export var cast_socket: StringName = &"weapon_tip"
@export var cast_glow := 0.0
@export var cast_light_energy := 0.0
@export var windup_sound: StringName
## Seconds after the start when the windup sound plays (swings peak on contact).
@export var windup_sound_at := 0.0
@export var release_sound: StringName
## Bow skills: seconds after the start when an arrow sits nocked on the string
## (shown between the draw hand and the bow until the release); 0 = none.
@export var nock_time := 0.0

@export_group("B - Motion")
## Seconds of weapon trail around the contact frame (melee).
@export var trail_time := 0.0
@export var projectile_speed := 0.0
## Projectile look: arrow, blast_arrow, bolt or fireball.
@export var projectile_kind: StringName
@export var projectile_light_energy := 0.0
@export var travel_sound: StringName

@export_group("C - Impact")
## Splash radius in metres; 0 means single target.
@export var splash_radius := 0.0
@export var impact_light_energy := 2.0
@export var impact_particles := 14
@export var impact_sound: StringName
## On-enemy state after the hit (see StatusFx).
@export var linger_status: StringName
@export var linger_time := 0.0
@export var leaves_decal := false
@export var display_damage := 10

@export_group("Dodge")
@export var dodge := Dodge.NONE
@export var dodge_distance := 0.0
## Seconds of movement inside the animation, starting at dodge_start.
@export var dodge_start := 0.0
@export var dodge_time := 0.0
@export var land_sound: StringName


## Animation speed that puts the clip's contact pose on the contact frame.
func play_speed() -> float:
	return clip_contact_time / contact_time if clip_contact_time > 0.0 else 1.0


## Speed of the rest of a clip this long, so that it ends with the recovery (spec 0004, 5a rule 5).
func recovery_speed(clip_length: float) -> float:
	if clip_contact_time <= 0.0:
		return 1.0
	return (clip_length - clip_contact_time) / (total_time - contact_time)


## Problems that would make this skill read badly or break the combat rules.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if contact_time <= 0.0 or contact_time >= total_time:
		problems.append("%s: contact must fall inside the animation" % id)
	if is_spell and (contact_time < 0.3 or contact_time > 0.6):
		problems.append("%s: casts take 0.3-0.6 s" % id)
	if delivery == Delivery.PROJECTILE and projectile_speed <= 0.0:
		problems.append("%s: projectile needs a speed" % id)
	if delivery == Delivery.DODGE and (dodge == Dodge.NONE or dodge_distance <= 0.0):
		problems.append("%s: dodge needs a type and a distance" % id)
	if delivery != Delivery.DODGE and impact_sound == &"":
		problems.append("%s: every hit needs an impact sound" % id)
	return problems


## Ordered phase events (seconds from the start) for the timeline and tests.
func phase_events(travel_seconds := 0.0) -> Array[Dictionary]:
	var events: Array[Dictionary] = [{"t": 0.0, "phase": &"windup"}]
	if delivery == Delivery.DODGE:
		events.append({"t": dodge_start, "phase": &"move"})
		events.append({"t": dodge_start + dodge_time, "phase": &"land"})
	else:
		events.append({"t": contact_time, "phase": &"release"})
		events.append({"t": contact_time + travel_seconds, "phase": &"impact"})
		if linger_time > 0.0:
			events.append(
				{"t": contact_time + travel_seconds + linger_time, "phase": &"linger_end"}
			)
	events.append({"t": maxf(total_time, events[-1]["t"]), "phase": &"end"})
	return events
