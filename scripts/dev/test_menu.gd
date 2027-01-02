class_name TestMenu
extends CanvasLayer
## Test menu for prototype builds, open in every scene: F1 picks the fighting ground
## or a zone to walk, F2 takes the painted picture off and on, F3 shows the frame rate,
## F4 lets it run free of the screen's own rate, F11 fills the screen. "Measure every
## zone" stands the hero at each zone's preview spots and writes the frame rates to a
## text file in the game's user folder.
## PLACEHOLDER: goes away when the game has a title screen and settings (#377).

const SANDBOX := "res://scenes/main/main.tscn"
const ZONES: Array[String] = [
	"act1/drowned_strand",
	"act1/ballywrack",
	"act1/wrack_mothers_lair",
	"act2/slieve_morne",
	"act2/dunkeel",
	"act2/barrowdeep",
	"act2/ember_mines",
	"act3/doirewood",
	"act3/thorn_abbey",
	"act3/kilfarrow",
	"act4/rathsolas",
	"act4/solasi_quarter",
	"act4/hospice_last_lantern",
	"act4/queens_rath",
]
const REPORT := "user://frame_rates.txt"
## Seconds each spot settles before its frames count, and seconds they count for: long
## enough that the slowest hundredth is several frames (7 at 144 a second), not one.
const SETTLE := 0.75
const COUNTED := 5.0
## What the numbers may not be taken for (spec 0003), in the file and on screen.
const CAVEAT := "Not a pass of spec 0003: that needs the 40-mob fight."
## Frames in the running readout: about two seconds of play.
const READOUT_FRAMES := 240

var _menu: PanelContainer
var _readout: Label
var _notice: Label
var _recent := FrameTimes.new()
var _last_usec := 0
## True from the start of a measuring run until it has wound down, so there is only one.
var _measuring := false
var _stop := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_readout = _corner_label(Control.PRESET_TOP_RIGHT)
	_readout.visible = false
	_notice = _corner_label(Control.PRESET_CENTER_BOTTOM)
	_build_menu()
	if OS.has_feature("template"):  # a build to play, not a film or a test run
		_notice.text = "F1: test menu, zones and frame rate   F2: old or new look"


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F1:
			if not _measuring:
				_show_menu(not _menu.visible)
		KEY_ESCAPE:
			_show_menu(false)
			_stop = true
		KEY_F2:
			PaintedPicture.on = not PaintedPicture.on
		KEY_F3:
			_readout.visible = not _readout.visible
		KEY_F4:
			_run_free(DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED)
		KEY_F11:
			_fill_screen(DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN)


func _process(_delta: float) -> void:
	# The clock, not delta: the engine evens delta out, which would hide a hitch.
	var now := Time.get_ticks_usec()
	if _last_usec > 0:
		_recent.add((now - _last_usec) / 1000.0)
	_last_usec = now
	if _measuring:
		return
	_recent.keep_last(READOUT_FRAMES)
	if _readout.visible:
		var free := DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED
		_readout.text = (
			"%.0f frames a second\nslowest 1%%: %.0f\nworst frame %.1f ms\n%s"
			% [
				_recent.average_fps(),
				_recent.low_fps(),
				_recent.worst_ms(),
				"no limit (F4)" if free else "held to the screen's rate (F4)"
			]
		)


static func zone_scene(zone: String) -> String:
	return "res://scenes/zones/%s.tscn" % zone


## "act1/drowned_strand" as "Act 1: Drowned Strand".
static func zone_title(zone: String) -> String:
	return "%s: %s" % [zone.get_slice("/", 0).capitalize(), zone.get_slice("/", 1).capitalize()]


## The spots [name, plan x, plan y] a zone is measured at.
static func zone_spots(zone: String) -> Array:
	var layout := "res://data/world/levels/%s.json" % zone
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(layout))
	if data.has("preview_shots"):
		return data["preview_shots"]
	var walk := ZoneWalk.new()
	var spots: Array = walk.shots
	walk.free()
	return spots


func open_sandbox() -> void:
	_show_menu(false)
	get_tree().change_scene_to_file(SANDBOX)


## Puts the hero at the start of a zone, with the test keys at hand.
func open_zone(zone: String) -> void:
	_show_menu(false)
	_notice.text = "Loading %s" % zone_title(zone)
	for i in range(3):  # let the notice reach the screen before loading holds it
		await get_tree().process_frame
	var walk := ZoneWalk.new()
	walk.zone_path = zone_scene(zone)
	walk.add_child(SandboxControls.new())
	var tree := get_tree()
	var old := tree.current_scene
	if old:
		tree.root.remove_child(old)
		old.free()
	tree.root.add_child(walk)
	tree.current_scene = walk
	walk.add_child(DebugHud.new())  # last: it looks for the hero as it starts
	_notice.text = ""
	_recent.clear()


## Stands at every spot of [param zones] and writes the report; Escape stops it.
func measure(zones: Array[String] = ZONES) -> void:
	if _measuring:
		return
	_show_menu(false)
	_measuring = true
	_stop = false
	_fill_screen(true)
	_run_free(true)
	await get_tree().process_frame  # the window has its full size from the next frame
	var size := get_window().size
	var lines := PackedStringArray([_heading(size)])
	for zone in zones:
		await open_zone(zone)
		lines.append("\n" + zone_title(zone))
		for spot in zone_spots(zone):
			if _stop:
				break
			lines.append(await _measure_spot(zone, spot))
		if _stop:
			lines.append("STOPPED EARLY")
			break
		_write(lines)
	var path := _write(lines)
	_run_free(false)
	_fill_screen(false)
	_notice.text = ("Frame rates at %d x %d saved in %s\n%s" % [size.x, size.y, path, CAVEAT])
	_measuring = false


func _measure_spot(zone: String, spot: Array) -> String:
	_notice.text = "Measuring %s, %s. Escape stops." % [zone_title(zone), spot[0]]
	get_tree().current_scene.stand_at(spot)
	await _wait(SETTLE)
	_recent.clear()
	await _wait(COUNTED)
	if _stop:
		return "  %-24s stopped" % spot[0]
	return (
		"  %-24s average %4.0f  slowest 1%% %4.0f  worst %5.1f ms  hitches %d"
		% [spot[0], _recent.average_fps(), _recent.low_fps(), _recent.worst_ms(), _recent.hitches()]
	)


## Real seconds, cut short when the run is stopped.
func _wait(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until and not _stop:
		await get_tree().process_frame


func _heading(size: Vector2i) -> String:
	return (
		"\n"
		. join(
			[
				"EMBERFALL frame rates, %s" % Time.get_datetime_string_from_system(false, true),
				"%s, %s" % [RenderingServer.get_video_adapter_name(), OS.get_processor_name()],
				(
					"Measured at %d x %d. Spec 0003 sets the minimum PC's target at 1920 x 1080."
					% [size.x, size.y]
				),
				"The hero stands still and the zones hold stand-ins, not live enemies.",
				CAVEAT,
			]
		)
	)


## Writes under user:// only (docs/production/security.md) and gives the full path.
func _write(lines: PackedStringArray) -> String:
	var file := FileAccess.open(REPORT, FileAccess.WRITE)
	if file == null:
		push_error("could not write %s" % REPORT)
		return "nowhere: writing failed"
	file.store_string("\n".join(lines) + "\n")
	return ProjectSettings.globalize_path(REPORT)


func _run_free(free: bool) -> void:
	var mode := DisplayServer.VSYNC_DISABLED if free else DisplayServer.VSYNC_ENABLED
	DisplayServer.window_set_vsync_mode(mode)


func _fill_screen(full: bool) -> void:
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)


## The game stands still behind the menu, so a click on it is not also a swing.
func _show_menu(open: bool) -> void:
	_menu.visible = open
	get_tree().paused = open
	if open:
		_notice.text = ""


func _build_menu() -> void:
	_menu = PanelContainer.new()
	add_child(_menu)
	var list := VBoxContainer.new()
	_menu.add_child(list)
	_add_button(list, "Fighting ground (axe and dodges)", open_sandbox)
	for zone in ZONES:
		_add_button(list, zone_title(zone), open_zone.bind(zone))
	_add_button(list, "Measure every zone (about 25 minutes, Escape stops)", measure)
	var keys := Label.new()
	keys.text = "F1 menu   F2 old or new look   F3 frame rate   F4 frame rate limit   F11 full screen"
	list.add_child(keys)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.visible = false


func _add_button(list: Control, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	list.add_child(button)


func _corner_label(preset: Control.LayoutPreset) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(label)
	label.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 16)
	label.grow_horizontal = (
		Control.GROW_DIRECTION_BEGIN
		if preset == Control.PRESET_TOP_RIGHT
		else Control.GROW_DIRECTION_BOTH
	)
	label.grow_vertical = (
		Control.GROW_DIRECTION_END
		if preset == Control.PRESET_TOP_RIGHT
		else Control.GROW_DIRECTION_BEGIN
	)
	return label
