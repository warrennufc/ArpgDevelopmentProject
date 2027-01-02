class_name FirstDraw
extends CanvasLayer
## Draws everything a fight will need once while the scene loads, so that nothing
## hitches the first time it is seen (#422): every enemy of this scene, alive, struck
## and dying, every effect of the hero's blows and wounds, and worn armour.
##
## Put one in any scene that is played. It lays a dark cover over the first frames,
## sets a [FirstDrawStage] up behind it, and takes both away again. The list comes from
## the scene: its [MobSpawner]s, the rosters of its pack markers, and whatever hangs on
## the hero, seen or hidden. Nobody has to add a new creature here.
##
## Input goes on working under the cover. Without a screen it does nothing at all.

## Everything was drawn and the cover is off, or there is no screen to draw on.
signal finished

## Over the whole game, and under the test menu (100).
const OVER_ALL := 90
const COLOR := Color(0.035, 0.03, 0.03)
const PLAYER := &"player"
## Zones mark where packs stand with these, and name who is in them.
const PACKS := &"pack_spawn"
const ROSTER := &"roster"
## Where the scene of an enemy named in a roster is looked for.
const MOB_PATHS: Array[String] = [
	"res://scenes/world/mobs/%s_mob.tscn", "res://scenes/world/mobs/%s.tscn"
]

## Enemies that come from neither a spawner nor a pack marker.
@export var also: Array[PackedScene] = []
## Armour the hero has with him, as the glb [method WornGear.wear] takes.
@export var gear: Array[PackedScene] = []

## Milliseconds the cover was up, for the check in tools/perf.
var took_ms := 0.0

## Paints and scenes stay loaded as long as this node: the renderer throws away what it
## prepared for a paint once nobody holds it.
var _kept: Array[Resource] = []
var _cover: ColorRect
var _stage: FirstDrawStage
var _started := 0
var _frame := 0
## One piece of armour during play: no cover, and too small to see.
var _in_play := false


static func can_draw() -> bool:
	return DisplayServer.get_name() != "headless"


## Prepares one piece of armour during play, when it drops or the bag opens, so that
## putting it on doesn't hitch. Takes three frames and shows nothing.
static func warm_gear(piece: PackedScene, hero: Node3D) -> FirstDraw:
	var once := FirstDraw.new()
	once.gear = [piece]
	once._in_play = true
	hero.get_parent().add_child(once)
	return once


## The enemies that can appear in the scene [param tree] shows, each once.
static func mobs_in(tree: SceneTree) -> Array[PackedScene]:
	var scenes: Array[PackedScene] = []
	for spawner: MobSpawner in tree.get_nodes_in_group(MobSpawner.GROUP):
		if spawner.mob_scene != null and spawner.mob_scene not in scenes:
			scenes.append(spawner.mob_scene)
	for marker in tree.get_nodes_in_group(PACKS):
		for mob in mobs_named(marker.get_meta(ROSTER, "")):
			if mob not in scenes:
				scenes.append(mob)
	return scenes


## The scenes of a roster such as "ash_wretch+bean_si". One that has no scene yet, as
## most have not, is left out.
static func mobs_named(roster: String) -> Array[PackedScene]:
	var scenes: Array[PackedScene] = []
	for mob in roster.split("+", false):
		for path in MOB_PATHS:
			if ResourceLoader.exists(path % mob):
				# security-ok: gd-dynamic-load fixed res:// folders, names from our own zone scenes
				scenes.append(load(path % mob))
				break
	return scenes


func _ready() -> void:
	layer = OVER_ALL
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if can_draw():
		begin()
	else:
		_skip.call_deferred()


## Whoever frees it in the middle of its work gets rid of the stage and the cover too.
## The scene may be closing, when nothing can be taken out of it at once.
func _exit_tree() -> void:
	set_process(false)
	if is_instance_valid(_stage):
		_stage.queue_free()
	if is_instance_valid(_cover):
		_cover.queue_free()


## Lays the cover and draws everything once. Happens by itself where there is a screen.
func begin() -> void:
	_started = Time.get_ticks_usec()
	_frame = 0
	if not _in_play:
		_cover = ColorRect.new()
		_cover.color = COLOR
		_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_cover)
	set_process(true)


## Nothing to draw: says so once whoever made it had the time to listen.
func _skip() -> void:
	# A test may have begun it by hand meanwhile.
	if is_processing():
		return
	finished.emit()
	if _in_play:
		queue_free()


## By the first call the whole scene stands; each look is drawn before the next call.
func _process(_delta: float) -> void:
	match _frame:
		0:
			_set_stage()
		1:
			_stage.let_die()
		2:
			_clear()
	_frame += 1


func _set_stage() -> void:
	_stage = FirstDrawStage.new()
	get_parent().add_child(_stage)
	var hero := get_tree().get_first_node_in_group(PLAYER) as Node3D
	if hero != null:
		_stage.global_position = hero.global_position
	for piece in gear:
		_stage.add_gear(piece)
	if _in_play:
		_stage.scale = Vector3.ONE * FirstDrawStage.UNSEEN
		return
	_kept.append_array(mobs_in(get_tree()))
	for mob in also:
		if mob not in _kept:
			_kept.append(mob)
	for mob: PackedScene in _kept:
		_stage.add_mob(mob)
	if hero != null:
		_stage.add_effects(hero)
		_stage.add_covered_rags(hero)
	_stage.add_skill_effects()
	_stage.fight()
	for paint in FirstDrawStage.hidden_paints(get_parent()):
		var patch := ColorRect.new()
		patch.material = paint
		patch.size = Vector2.ONE * 8.0
		_cover.add_child(patch)
		patch.show_behind_parent = true


func _clear() -> void:
	set_process(false)
	_kept.append_array(_stage.paints())
	_stage.free()
	took_ms = (Time.get_ticks_usec() - _started) / 1000.0
	if _cover != null:
		_cover.free()
	finished.emit()
	if _in_play:
		queue_free()
