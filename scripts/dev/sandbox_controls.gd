class_name SandboxControls
extends Node
## Prototype keys for trying combat, until there is a class and settings screen
## (#21): 1, 2 and 3 pick the Warrior's, Ranger's and Mage's dodge, Tab swaps
## the control scheme, and 4, 5 and 6 put out one, three or seven chasers.

const DODGES: Array[DodgeData] = [
	preload("res://data/dodges/warrior_leap.tres"),
	preload("res://data/dodges/ranger_dash.tres"),
	preload("res://data/dodges/mage_blink.tres"),
]
const GROUP := &"sandbox_controls"
const PACKS: Array[int] = [1, 3, 7]
const HINT := "Test keys: Tab controls, 1 2 3 dodge, 4 5 6 one, three or seven chasers"


func _ready() -> void:
	add_to_group(GROUP)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if key == null or player == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_TAB:
		player.release_movement_input()
		player.control_scheme = (1 - player.control_scheme) as Player.ControlScheme
	elif key.keycode >= KEY_1 and key.keycode <= KEY_3:
		player.dodge_data = DODGES[key.keycode - KEY_1]
	elif key.keycode >= KEY_4 and key.keycode <= KEY_6:
		ChaserPack.put_out(player, PACKS[key.keycode - KEY_4])
