# Director animation review (M, 2026-12-20)

M: the animations must move "like a human would move" and look "like somebody is holding an axe properly", not like stick figures. So **every PR that adds or changes an animation** (locomotion, attacks, skills, dodges, weapon grips and carries, mob motion) needs a verdict from **both** directors before it reaches M. Both directors check every line below and say in their comment how they checked it.

**How to look:** open every linked clip or render at full size, then at the isometric game camera at game speed, then close up in slow motion. Step frame by frame through the wind-up, the contact frame and the end of the follow-through. Put it side by side with at least one real-world reference (video or photos of a real person doing the action with a real weapon of that weight) and with the approved mocap look (100STYLE retarget, approved by M 2026-12-19).

**What must be true:**

1. **Joints move like a human's.** Shoulders, elbows, wrists, spine, neck, hips, knees and ankles bend within natural ranges and work together: the motion starts in the legs and hips and flows up through the torso to the arms. No stiff, straight-limbed "stick figure" poses, no limb that moves on its own, no hyperextended or reversed joints.
2. **Hands sit on the weapon.** Fingers wrap the grip and the palm faces the haft. Wrists line up with the forearm and never bend at odd angles. No hand floating off the weapon, pointing out into space or cocked at an angle.
3. **Two-handed weapons use two hands, every frame.** Both hands are on the haft: the lead hand near the head, the rear hand near the end. The grip only changes where a real person would change it (for example, sliding the lead hand on a big swing). A two-handed weapon is never held in one hand, and the free hand is never left raised in front of the body.
4. **Weight shows in the body.** Heavier weapons load the shoulders, spine and hips: anticipation before the swing, the body counter-balancing during it and follow-through after it. Light weapons are quick but still start from the body.
5. **Weapon and body agree.** The weapon's path matches the arms. The blade doesn't pass through the body, the head or the other arm, and the weapon doesn't snap or pop between frames.
6. **It still plays well.** It still starts on the next frame with 0 ms hit-stop and no foot sliding, and the action reads clearly at the game camera.

**Who checks what:** the Game Director checks how it looks and feels (lines 1 to 6 by eye, against the references). The Technical Director checks the data behind it: bone rotations stay within joint limits, hand IK targets lock to the weapon's grip points, and the retarget keeps the hand-to-grip distance within 2 cm on every frame (measured to the weapon's surface). Where the tools can measure this, the Technical Director makes sure there is a test, and asks QA or Animation for one where there isn't.

Any line that fails means `changes needed`, with the frame numbers and a still of the problem. Weapon grip, carry and swing rework is done in its own thread ("Make every weapon carry and swing realistic"). The directors review that work; they don't redo it.
