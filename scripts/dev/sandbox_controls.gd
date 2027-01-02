class_name SandboxControls
extends Node
## Prototype keys for trying combat, until there is a class and settings screen
## (#21): 1, 2 and 3 pick the Warrior's, Ranger's and Mage's dodge, F5 swaps
## the control scheme, 4, 5 and 6 put out one, three or seven chasers, 7 plays
## everything in slow motion and 8 brings the camera close, until pressed again.
## PLACEHOLDER (#249): 9 changes the hero between man and woman, until the title screen asks.

const DODGES: Array[DodgeData] = [
	preload("res://data/dodges/warrior_leap.tres"),
	preload("res://data/dodges/ranger_dash.tres"),
	preload("res://data/dodges/mage_blink.tres"),
]
## How fast slow motion runs: a quarter, to see each part of a swing.
const SLOW := 0.25
## Height of the close view in metres. For looking only: the game has no zoom (spec 0001).
const CLOSE := 6.0
const GROUP := &"sandbox_controls"
const PACKS: Array[int] = [1, 3, 7]
const HINT := "Test keys: F5 controls, 1 2 3 dodge, 4 5 6 chasers, 7 slow, 8 close, 9 man or woman"

## The camera's own height of view while it is close, else 0.
var _far := 0.0


func _ready() -> void:
	add_to_group(GROUP)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if key == null or player == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F5:
		player.release_movement_input()
		player.control_scheme = (1 - player.control_scheme) as Player.ControlScheme
	elif key.keycode >= KEY_1 and key.keycode <= KEY_3:
		player.dodge_data = DODGES[key.keycode - KEY_1]
	elif key.keycode >= KEY_4 and key.keycode <= KEY_6:
		ChaserPack.put_out(player, PACKS[key.keycode - KEY_4])
	elif key.keycode == KEY_7:
		Engine.time_scale = SLOW if Engine.time_scale > SLOW else 1.0
	elif key.keycode == KEY_8:
		_look_close(get_viewport().get_camera_3d())
	elif key.keycode == KEY_9:
		swap_body(HeroSheet.of(HeroSheet.class_of(player.dodge_data)))


## Every class's sample hero changes too, or the dodge keys would change the body back.
static func swap_body(played: HeroSheet) -> void:
	var other := HeroKind.MALE if played.body == HeroKind.FEMALE else HeroKind.FEMALE
	for hero in HeroSheet.CLASSES:
		HeroSheet.of(hero).body = other


func _look_close(camera: Camera3D) -> void:
	if camera == null:
		return
	if _far > 0.0:
		camera.size = _far
		_far = 0.0
	else:
		_far = camera.size
		camera.size = CLOSE
