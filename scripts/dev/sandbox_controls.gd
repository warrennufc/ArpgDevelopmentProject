class_name SandboxControls
extends Node
## Prototype keys for trying combat, until there is a class and settings screen
## (#21): 1, 2 and 3 pick the Warrior's, Ranger's and Mage's dodge, Tab swaps
## the control scheme.

const DODGES: Array[DodgeData] = [
	preload("res://data/dodges/warrior_leap.tres"),
	preload("res://data/dodges/ranger_dash.tres"),
	preload("res://data/dodges/mage_blink.tres"),
]


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if key == null or player == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_TAB:
		player.release_movement_input()
		player.attack.target = null
		player.control_scheme = (1 - player.control_scheme) as Player.ControlScheme
	elif key.keycode >= KEY_1 and key.keycode <= KEY_3:
		player.dodge_data = DODGES[key.keycode - KEY_1]
