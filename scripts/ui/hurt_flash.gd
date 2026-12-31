class_name HurtFlash
extends CanvasLayer
## Lights the edges of the screen when a blow gets through to the hero, and says how
## bad it was (spec 0008, rule 7). The middle of the screen stays clear.
##
## A large red area that lights up more than three times in a second is a seizure
## risk, so small hits skip a turn and a big one that finds no room waits for it.
## Blows only report themselves; each tick is judged once, when all its blows are in.

## The edge jumped up, to this strength.
signal pulsed(strength: float)

const RED := Color(0.62, 0.05, 0.03)
## Seconds the limits count in.
const WINDOW := 1.0
## Less than a tick: sums of ticks are never quite round.
const HAIR := 0.0001

var _rules := HitTable.block(&"hero_hits")
var _rect := ColorRect.new()
var _now := 0.0
## When the last pulses began, oldest first.
var _starts: Array[float] = []
## Row of the lit pulse, and the seconds it has been drawn.
var _lit: Dictionary = {}
var _drawn := 0.0
var _lit_is_big := false
## Worst row this tick, and a big one still waiting for room.
var _new: Dictionary = {}
var _waiting: Dictionary = {}


func _init() -> void:
	process_physics_priority = HitFeedback.LATE
	# Under the life bar and every other readout, which stay readable.
	layer = 0
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform vec4 tint = vec4(0.0);
void fragment() {
	vec2 off = abs(UV - 0.5) * 2.0;
	float edge = smoothstep(0.7, 1.05, length(off * off));
	COLOR = vec4(tint.rgb, edge * tint.a);
}"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	_rect.material = paint
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.hide()
	add_child(_rect)


## A blow of this row of the table's "hero_hits" got through.
func hit(row: Dictionary) -> void:
	if row["edge"] > _new.get("edge", 0.0):
		_new = row


## How strongly the edge shows now.
func strength() -> float:
	if _lit.is_empty():
		return 0.0
	return _lit["edge"] * maxf(1.0 - _drawn / _lit["edge_seconds"], 0.0)


func _physics_process(delta: float) -> void:
	_now += delta
	var row := _new
	_new = {}
	while not _starts.is_empty() and _now - _starts[0] >= WINDOW - HAIR:
		_starts.pop_front()
	var since := _now - _starts[-1] if not _starts.is_empty() else INF
	var is_small: bool = not row.is_empty() and row["edge"] <= _rules["small"]["edge"]
	if not row.is_empty() and not is_small:
		# A big pulse that is still lit answers this one too.
		_waiting = {} if _lit_is_big and since < _lit["edge_seconds"] - HAIR else row
	if not _waiting.is_empty():
		if _starts.size() < _rules["edge_pulses_per_second_max"]:
			_light(_waiting, true)
			_waiting = {}
	elif is_small and since >= _rules["edge_gap_seconds"] - HAIR:
		if _starts.size() < _rules["edge_pulses_per_second_small"]:
			_light(row, false)


func _light(row: Dictionary, big: bool) -> void:
	_starts.append(_now)
	_lit = row
	_lit_is_big = big
	_drawn = 0.0
	pulsed.emit(row["edge"])


## The first frame drawn after a blow shows the pulse in full.
func _process(delta: float) -> void:
	_rect.visible = strength() > 0.0
	if _rect.visible:
		var tint := Color(_lit["edge_color"]) if _lit.has("edge_color") else RED
		tint.a = strength()
		(_rect.material as ShaderMaterial).set_shader_parameter(&"tint", tint)
	_drawn += delta
