extends "res://tests/test_case.gd"
## Placement and settling of the shared VFX pieces (QA review on PR 32):
## particle bursts start where they are aimed, and a hit flash always settles
## back to the actor's status tint.

const WARRIOR := preload("res://assets/characters/warrior.glb")
const AIM := Vector3(5.0, 1.0, -3.0)

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	tree.root.add_child(_stage)


func after_each() -> void:
	_stage.queue_free()


func test_burst_does_not_emit_before_it_is_aimed() -> void:
	# CPUParticles3D emits on entering the tree; world-space particles emitted
	# then would spawn at the parent's origin, 5 m from the aim (QA probe).
	# Headless runs draw no particles, so check the emitter's state instead.
	_stage.position = Vector3(-2.0, 0.0, 1.0)
	var entered := []
	_stage.child_entered_tree.connect(
		func(node: Node) -> void:
			if node is CPUParticles3D:
				entered.append((node as CPUParticles3D).emitting)
	)
	var burst := FxFactory.particles(_stage, AIM, Color.WHITE)
	assert_eq(entered, [false], "the burst must not emit while it is still at the parent")
	assert_true(burst.emitting, "the burst emits once placed")
	assert_true(burst.global_position.is_equal_approx(AIM), "the burst stands at the aim point")
	assert_false(burst.local_coords, "bursts stay in world space after they leave the emitter")


func test_double_flash_settles_clear() -> void:
	var actor := _actor()
	actor.flash()
	actor.flash()
	await tree.create_timer(0.6).timeout
	assert_almost_eq(actor.overlay_color().a, 0.0, 0.001, "overlay after two flashes")


func test_flash_returns_to_status_tint() -> void:
	var actor := _actor()
	var frost := Color(0.55, 0.82, 1.0, 0.35)
	actor.tint(frost)
	actor.flash()
	actor.flash()
	await tree.create_timer(0.6).timeout
	assert_true(actor.overlay_color().is_equal_approx(frost), "overlay should be the frost tint")


func test_tint_during_flash_is_kept() -> void:
	var actor := _actor()
	actor.flash()
	var wither := Color(0.3, 0.2, 0.35, 0.4)
	actor.tint(wither)
	await tree.create_timer(0.6).timeout
	assert_true(actor.overlay_color().is_equal_approx(wither), "a tint set mid-flash wins")


func _actor() -> FxActor:
	var actor := FxActor.new()
	actor.model_scene = WARRIOR
	_stage.add_child(actor)
	return actor
