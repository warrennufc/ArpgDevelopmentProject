# Character rig standard (base character v2)

Every item in Emberfall is made for one body: the base character in
`blender/export/emberfall_base_body.glb`. There is no character
customisation. These rules keep every item riggable to that body.

## The master

| Thing | Value |
| --- | --- |
| Units, axes | Metres. Blender: Z up, character faces -Y. glTF/Godot: Y up, faces +Z after export. |
| Height | 1.84 m, feet on 0, MakeHuman A-pose (arms about 45 degrees down), palms down |
| Mesh | `Body` 26.8k triangles (CC0 MakeHuman base, `blender/build_body_mh.py`), 1 material (`Skin`, 2048 painted albedo); `Body_EyeLeft`/`Body_EyeRight` bone-parented |
| Skeleton | `Skeleton`, 56 bones, Godot `SkeletonProfileHumanoid` names. `Root` sits at the origin and does not deform |
| Influences | Max 4 bones per vertex, normalised |

Bones: Root, Hips, Spine, Chest, UpperChest, Neck, Head, Jaw, LeftEye,
RightEye; per side Shoulder, UpperArm, LowerArm, Hand, ThumbMetacarpal,
ThumbProximal, ThumbDistal, Index/Middle/Ring/Little Proximal, Intermediate
and Distal, UpperLeg, LowerLeg, Foot, Toes.

## Generated items and mobs

Raw generated models (TRELLIS.2) go through `pipeline/import.sh`: gear is fitted to its slot
region and re-skinned from the body, humanoid mobs are auto-rigged onto this skeleton. See
`pipeline/README.md`.

## Slots and object names

Equipment slots follow the gear spec (M, 2026-12-19, PoE-style): **Head, Chest, Gloves, Boots,
Belt, Amulet, Ring 1, Ring 2, Main hand (or two-handed), Off hand.**

Each visible item is a set of mesh objects named `<Part>_<Name>`. The part prefix says where a mesh
sits on the body and how the pipeline fits it. Several parts can belong to one equipment slot:

| Equipment slot | Mesh part prefixes it may carry |
|---|---|
| Head | `Head_` (helm, hood, cowl, mail aventail/coif) |
| Chest | `Chest_` (body garment, skirts), plus `Shoulders_` (spaulders, mantles), `Legs_` (trews, hose, greaves) and `Back_` (capes, quivers worn as part of the set) |
| Gloves | `Hands_` |
| Boots | `Feet_` |
| Belt | `Belt_` (belt, buckle, pouches, sashes) |
| Main hand / Off hand | `MainHand_`, `OffHand_` (rigid, bone-parented) |
| Amulet, rings | no body mesh (icon and stats only; an amulet may add a small `Chest_` pendant later) |

There are no separate Shoulders, Legs or Back slots: the Chest item covers shoulders and legs.
Swapping the Chest item swaps all of its `Chest_`, `Shoulders_`, `Legs_` and `Back_` meshes together.
The legs of a bare body (no Chest item) are covered by a base undergarment, so skin never shows from
the waist down.

## Two kinds of item

1. **Worn (deforming): armour, cloth, gloves, boots.** Model in the rest pose
   over the body. Bind to the same `Skeleton` with an Armature modifier and
   copy weights from the body (Data Transfer, nearest face interpolated, all
   vertex groups by name), then limit to 4 and normalise. Easiest route: start
   from the body surface itself (`shell()` in `blender/build_gear.py` cuts a
   region, smooths it, pushes it out and thickens it, so the weights already
   match). Keep at least 5 mm clearance from the skin, more over joints.
2. **Rigid: weapons, shields, helmets that do not deform, trinkets.** Bone
   parent to one bone (Godot: `BoneAttachment3D`). Weapons go on `RightHand`
   (main hand) or `LeftHand` (off hand) with the grip at the palm centre and
   the haft along -Y in the rest pose. Shields go on `LeftLowerArm`.

## Cloth bones (hanging gear)

Every kit carries the same 32 cloth bones after the 56 humanoid bones (88 in
all; adding them at the end keeps animation tracks valid):

- `Skirt<Dir>1..3`: 8 chains round the hips (Front, FrontLeft, Left,
  BackLeft, Back, BackRight, Right, FrontRight), from `Hips` at 0.95 m down
  to 0.10 m. Skirts, tunic hems, robes, hanging sashes.
- `Cape<Side>1..4`: 2 chains down the back from `UpperChest` (1.45 m to
  0.70 m). Mantles, cloaks, hood and cowl tails.

- `Hair1..4`: only on a hero with a long tail of hair (the shieldmaiden), from
  `Head` down the tail. The one exception to "every kit": hair belongs to the
  hero and not to a kit, and clips never key these bones.

Those heights are the male base's; on the female skeleton they come down with
her height (`blender/skeleton_size.py`).

`blender/cloth_bones.py` adds them and moves loose parts onto them: below the
belt onto the skirt chains (blended by angle round the body and height), back
panels below the shoulder blades onto the cape chains. 30% of the old leg
weight stays, so cloth still follows the legs if the simulation is off. In
Godot, `scripts/art/cloth_rig.gd` (`ClothRig`, a `SpringBoneSimulator3D`
added under the character's `Skeleton3D`) sets up every chain it finds with
gravity, stiffness and drag, plus capsule colliders on hips, spine, chest and
legs so cloth falls over the body instead of through it. A tail of hair has its
own values, and adds colliders on neck, back, shoulders and upper arms and a ball
round skull and jaw.

Heavy whole skirts (mail) are the exception: their middles hang on `SkirtFront1` and `SkirtBack1`, which `SkirtDrape`
(`scripts/art/skirt_drape.gd`) lays on the leading and the trailing leg. The piece asks for that itself, with the custom
property `heavy_skirt` on its mesh. Leave it off a jerkin or a robe, which should swing on the chains.

New items: weight anything that should swing to these chains; never add new
bones.

## Hiding the body under gear

Body parts fully covered by an item should be hidden to avoid skin poking
through in motion. Each worn item lists the body regions it covers (for
example `Chest_Hauberk`: torso, upper arms); the game hides matching body
masks. For the class kits, `blender/game_ready.py` already removes body faces
that worn gear covers in the rest pose (a ray test along the normal and four
tilted directions, then three rings of skin given back under hems and cuffs).
Gear the hero puts on and takes off brings its own picture of what it covers (`gear/covers.py`); the shader
presses that skin and cloth inwards while the piece is worn.

Hair is a separate mesh, so head gear can hide it. In a merged export it is one mesh, `Head_Hair`
(locks, strand cards and tie); in the unmerged export it is `Head_Hair`, `Head_HairCards` and
`Head_HairTie`. Whether each hood or helmet hides it is Design's call per item (PROPOSED in the gear
catalogue: all head gear does). `Head_HairBase`, the short scalp shell, always stays on, so an open
hood never shows a bald head. `merge_kit.py` keeps this split on every rebuild.

Never name a mesh after a bone (a mesh called `LeftEye` made Godot rename the
`LeftEye` bone to `LeftEye_2`). Body meshes use the `Body_` prefix.

## Budgets

Worn piece 500 to 3,000 triangles; dressed character about 30,000 including
the visible (masked) body; weapon 300 to 2,000. Slot budgets in
`blender/game_ready.py`: Head 2,600, Shoulders 2,400, Chest 7,000, Hands 1,600,
Belt 900, Legs 2,200, Feet 1,600, Back 2,600; open edges are protected so hems
stay clean. Textures 1024 per piece, 2048 for the body. Those are for the old class kits; a piece the hero
can put on follows the gear catalogue (`docs/design/gear/armour.md` section 10: Head 3,500).

## Joint twist budget (for clips)

The skeleton has no twist bones, so a bone's roll about its own long axis
shows up as a pinch at the joint above it. Retargeted clips should keep each
bone's roll from rest inside this budget (`tools/art/deform_math.TWIST_BUDGET`,
checked by `blender/deform_check.py`):

| Bone | Max roll | Why |
| --- | --- | --- |
| UpperArm | 90 deg | shoulder skin folds past this |
| LowerArm | 90 deg | forearm pronation; past this the elbow pinches to an X |
| Hand | 60 deg | the wrist barely rolls; put the roll in LowerArm |
| UpperLeg | 45 deg | hip and buttock tear |
| LowerLeg | 45 deg | the knee is a hinge, but a foot turned out at rest rolls the shin; the idles hold 42 deg with no knee collapse in the ring check, so that is a pose, not a pinch |

`blender/half_joints.py` does this for every clip: roll past the budget is
shared with the bone above (Hand with LowerArm, LowerArm with UpperArm), with
the parent turning only about its own axis, so the hand and the weapon end up
exactly where the clip put them. The sharing eases in from 15 deg below the
budget, so nothing jumps when a roll crosses it (#168); a hard-bent joint can
stay a few degrees over (93 deg at the elbow in `bow_shot`). The roll is read along the clip, each frame
on the same side as the last (`half_joint_math.unwrap`), so a roll that passes
180 deg between two frames doesn't flip the upper arm round in one frame.
The LowerLeg angle budget sits close to the idles, so the knee is also guarded
by the ring-collapse check: a 90 deg bend with 40 deg of roll is flagged even
though the roll is under budget (`tools/art/tests/test_deform_math.py`).

## Half-joint helper bones (no pinching)

After the cloth bones come 12 helpers (100 bones in all). Six sit at the
shoulders (next section). The other six are `LeftElbowHalf`,
`LeftWristHalf`, `LeftKneeHalf` and the `Right` ones. Each sits on its joint,
is parented to the upper bone (UpperArm, LowerArm, UpperLeg) and always turns
half as far as the lower bone; every clip carries baked keys for them. Up to
85% of the skin weight right at the joint moves onto the helper, fading to 0
about 9 cm away, so the bend and roll are spread over the whole ring instead
of folding at one line.

- Run `blender/half_joints.py IN.glb OUT.glb` as the last step for the body,
  every worn item and every clips glb. It adds the helpers and weights if they
  are missing and always re-bakes the keys, so it is safe to run twice.
- Worn gear must carry the helper weights too, or a bracer, greave or sleeve
  will fold while the arm under it doesn't.
- In Godot, add `JointHelpers` (`scripts/art/joint_helpers.gd`) under the
  skeleton, after hits and hand IK and before `ClothRig`. It sets all 12 helpers
  from the final pose, so blends, flinches, IK and clips with no helper keys
  need nothing more. A body with the helper weights but without `JointHelpers`
  (or baked keys) tears at the shoulders.
- PLACEHOLDER (#101): still open are the back-of-knee fold, the `bow_release`
  forearm passing through the hair, and the shoulder gaps listed below.
- PLACEHOLDER (#109): the class gear kits don't carry the helpers or their
  weights yet. Until they do, a worn bracer, greave or sleeve can still fold.

## Shoulder helper bones

The arm swings up to 135 deg and rolls up to 165 deg against the collarbone in
our clips. Three helpers per side sit on the shoulder joint, are parented to
`Shoulder`, and split that turn into steps the skin can follow:

| Bone (`Left`, `Right`) | Turns with the upper arm | Skin it carries |
| --- | --- | --- |
| `ShoulderHalf` | half the swing, no roll | between chest and arm |
| `ArmUnrolled` | all the swing, no roll | top of the arm |
| `ArmHalfRolled` | all the swing, half the roll | middle of the arm |
| `UpperArm` | everything | elbow end |

- `half_joints.py` adds the bones and hands the chest and `UpperArm` weights on
  to them (maths and numbers in `tools/art/shoulder_math.py`), at most four
  weights a vertex. It evens the weights out within 16 cm of the joint, moves
  the inside of `Chest_` garments in by 6 mm there (not at hems), gives skin close under a
  garment the garment's weights, and tucks that skin in by 6 mm.
- Roll is measured from an arm hanging forward and a little out. The one
  direction where roll has no meaning is then up behind the back.
- The game and the art tools run the same maths, checked on the same cases:
  `tests/data/shoulder_helper_cases.json`.
- PLACEHOLDER (#101), new with the helpers: at the start of `sword_b_targe` and
  `sword_b_heavy_targe`, where the clip rolls the left arm about 165 deg, a patch
  of skin shows in the front of that armpit on the castaway (removed on the soldier by
  `drop_showing_skin.py`); tiny
  dark specks can show by the back of the collar when an arm is raised. The step in the castaway's
  left sleeve at idle is not on the soldier, whose shirt was draped anew.

## Checks before an item is done

- Pose test with `render.py --pose fist_test` and `--pose hero`: no skin
  through the item at elbows, knees, shoulders, fingers.
- `godot_check/check.gd` reports `missing=[]` for the 56 humanoid bones (the 32 cloth bones and 12 joint helpers show as extra).
- `blender/deform_check.py` on the all-clips glb shows no new red (skin
  through the item) in the worst-frames sheet.
- Exports to glb with the item skinned to the master skeleton (no new bones).
- Object names follow the slot prefix.
