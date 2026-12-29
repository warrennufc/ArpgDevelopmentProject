extends ZoneWalk
## Plays a zone scene on its own with the hero and the game camera, for walking
## a level and for in-game evidence captures (World & Levels tool, not shipped).
##
## Walk it:   godot --path . res://tools/world/levels/zone_preview.tscn
## Capture:   ZONE_SHOTS=1 godot --path . --fixed-fps 60 --write-movie out/f.png \
##                res://tools/world/levels/zone_preview.tscn
## Another zone: ZONE=res://scenes/zones/act4/rathsolas.tscn; its shots then come
## from the layout's "preview_shots" (data/world/levels/actN/<zone>.json).
## With ZONE_SHOTS set, the hero is moved to each shot in turn (plan x, y) and
## held there for HOLD seconds, so every shot ends on a settled frame; the frame
## numbers are printed. PLACEHOLDER mob stand-ins (dark capsules) fill each pack
## marker so a pack's footprint reads at the game camera until the real mobs exist.

## Seconds each capture shot is held (ZONE_HOLD overrides).
const HOLD := 1.0

var _t := 0.0
var _shot := -1
var _frame := 0
var _capture := OS.has_environment("ZONE_SHOTS")
var _hold := float(OS.get_environment("ZONE_HOLD")) if OS.has_environment("ZONE_HOLD") else HOLD


func _ready() -> void:
	if OS.has_environment("ZONE"):
		zone_path = OS.get_environment("ZONE")
		var layout := zone_path.replace("res://scenes/zones/", "res://data/world/levels/")
		layout = layout.replace(".tscn", ".json")
		if FileAccess.file_exists(layout):
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(layout))
			shots = data.get("preview_shots", shots)
	var only := OS.get_environment("ZONE_SHOTS")
	if only.length() > 1:
		# Names from the list, or any spot as name@x@y.
		var extra := []
		for want in only.split(","):
			if want.contains("@"):
				var bits := want.split("@")
				extra.append([bits[0], float(bits[1]), float(bits[2])])
		shots = shots.filter(func(s: Array) -> bool: return s[0] in only.split(","))
		shots.append_array(extra)
	if OS.has_environment("ZONE_SCALE"):  # draft captures: 3D at a share of full size
		get_viewport().scaling_3d_scale = float(OS.get_environment("ZONE_SCALE"))
	open_zone()


func _process(delta: float) -> void:
	if not _capture:
		return
	_frame += 1
	_t += delta
	var want := int(_t / _hold)
	if want != _shot:
		if _shot >= 0:
			# Movie frames count drawn frames; step back a few to stay before the cut.
			print("SHOT %s frame %d" % [shots[_shot][0], _frame - 3])
			# The load of the last full frame, shadow passes included.
			print(
				(
					"LOAD %s triangles %d draw calls %d"
					% [
						shots[_shot][0],
						Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
						Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
					]
				)
			)
		_shot = want
		if _shot >= shots.size():
			# The writer saves a frame after this one, so the last shot is on disk.
			get_tree().quit.call_deferred()
			set_process(false)
			return
		stand_at(shots[_shot])
