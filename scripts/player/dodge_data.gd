class_name DodgeData
extends Resource
## Numbers for one class's dodge on Space (issue #17). When each moment falls
## comes from the clip itself (assets/animation/hero_dodges.clips.json), so the
## rule and the picture can't drift apart.

## Clip to play: leap, dash or blink.
@export var kind: StringName = &"leap"
@export var display_name := "Leap"
@export var distance: float = 5.0
## Seconds from the press until the next dodge.
@export var cooldown: float = 3.0
## Share of damage taken between take-off and landing (0.5 = half).
@export var airborne_damage: float = 1.0
## Enemies up to this body radius (metres) are passed; bigger ones stop the dodge.
## A dodge that teleports passes everything.
@export var pass_radius_max: float = 1.0
## A press this many seconds before the cooldown ends is kept and fires then.
@export var cooldown_buffer: float = 0.3
## How much one dodge tires the hero, 0..1 (PROPOSED). Only seen and heard in the
## breath, never a rule.
@export var exertion: float = 0.08
## Leap's landing pushes small enemies this close (metres, to their edge)...
@export var landing_radius: float = 0.0
## ...this far away, and breaks off their attack. Bruisers and elites stand firm.
@export var landing_push: float = 0.0
