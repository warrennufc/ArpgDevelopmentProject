class_name ClimateProfile
extends Resource
## The hidden climate of a zone: how cold, damp and windy it is.
##
## Players never see these numbers. Character effects read them to decide what
## the body does in this air: visible breath in the cold now, wet hair and cloth
## in rain or frost on gear later (docs/design/climate-effects.md). Zones hold one
## through a [ClimateZone]. The zone's reactive weather (M's decision: weather is
## per zone, e.g. cold -> Frost) names itself in [member weather].

## Stable id used by saves, data tables and tests, e.g. &"cold_coast".
@export var id: StringName = &"temperate"
## Name for tools and the debug readout only. Never shown in the game HUD.
@export var display_name := "Temperate"
## Air temperature in degrees Celsius.
@export_range(-40.0, 50.0, 0.5) var temperature_c := 14.0
## Relative humidity, 0 (bone dry) to 1 (fog). Damp air shows breath at higher
## temperatures than dry air.
@export_range(0.0, 1.0, 0.01) var humidity := 0.6
## Steady wind in metres per second, world space. Carries breath and, later, cloth.
@export var wind := Vector3.ZERO
## The zone's reactive weather tag (&"none", &"frost", &"rain", &"fog", ...).
@export var weather: StringName = &"none"


## How strongly exhaled breath shows in this air, 0 (not at all) to 1 (thick).
## Real breath condenses below roughly 7 to 10 C, sooner in damp air: the
## threshold here is 4 C in dry air rising to 12 C in fog, and the cloud is at
## full strength 8 C below it.
func breath_visibility() -> float:
	return breath_visibility_for(temperature_c, humidity)


static func breath_visibility_for(temp_c: float, rel_humidity: float) -> float:
	var threshold := 4.0 + 8.0 * clampf(rel_humidity, 0.0, 1.0)
	return smoothstep(0.0, 1.0, clampf((threshold - temp_c) / 8.0, 0.0, 1.0))
