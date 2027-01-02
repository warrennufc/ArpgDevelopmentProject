# Knees, ankles and elbows

No clip may ship with a knee bent backward, an ankle folded flat or an elbow bent the wrong way (#130).

```
python tools/animation/limb_checks.py assets/animation/*.glb   # plain Python + numpy, about 7 seconds
```

It reads every frame of every clip at 60 frames a second. CI runs the same through `tools/animation/tests/test_limb_checks.py`. The limits are in `tools/animation/joint_limits.json`, the one definition of each measure is in `tools/animation/joint_metrics.py`. Wrists, grips and collarbones are `clip_checks.py`'s.

## What zero means

- **Knee and elbow bend:** zero is a straight limb, its three joints on one line, so the numbers compare with the published ones. It is not our rest pose: at rest the knees are bent 6 degrees (shieldmaiden 7) and the elbows 46 (39). Backward is negative.
- **Sideways bend of a knee or elbow:** zero is the plane the joint folds in. The rest pose shows that plane: a knee folds away from where the foot points, an elbow the way it is bent there. The upper bone carries the plane, so a thigh or upper arm that is rolled wrong shows here.
- **Ankle:** zero is the rest pose, which stands flat on the floor with the shins within 3 degrees of upright. That is the neutral ankle of the published numbers. Flexion is the same number as `ankle_fold` in `check_locomotion.py`, and a test holds the two together.
- **Forearm roll:** the roll of the `LowerArm` bone from rest.

## The limits

| Joint | Limit (degrees) | Published | Margin |
| --- | --- | --- | --- |
| Knee, backward | 0 | Adults reach 1.0 to 1.6 past straight [1] | 1 to 2 stricter than a body. Same rule as `leg_problems`: the knee stays in front of the line from hip to ankle |
| Knee, folded | 150 | 138 to 142 by itself [1]; 150 to 160 kneeling with the body's weight on it [2]; 90 on average in running, 105 in sprinting, up to 130 in a trained sprinter [3] | 20 above any sprint, at the low end of what weight can do |
| Knee, sideways | 15 either way | 2.3 (SD 2.3) at most in a drop landing, by X-ray [4]; 9 (men) to 13 (women) of play, both ways together, in an unloaded knee [5] | 7 beyond half of that play, for a thigh's roll that a retarget gets slightly wrong |
| Ankle, toward the shin | 39; 44 in a death | 13 with the foot free [1]; 50.8 (SD 5.2) standing in a deep lunge, 38.9 (SD 3.5) in stiff ankles [6] | 12 inside the lunge, 7 in a death. Unchanged from `dodge_math.py`, which now reads it from the file |
| Ankle, toes pointed | 60 | 55 (men) to 62 (women) [1] | None: the middle of the two, rounded up |
| Ankle, sole in | 35 | 20.5 (SD 6.3) men, 25.5 (SD 6.2) women [7]; a sprain was filmed at 48 [8] | 1.5 SD above the women's mean, 13 below the sprain |
| Ankle, sole out | 25 | 13.6 (SD 4.7) men, 16.6 (SD 4.6) women [7]; a sprain reached 50 [9] | 1.8 SD above the women's mean |
| Elbow, backward | 5 | 0.8 (men) to 4.7 (women) past straight [1]; 2 in another study [10] | None: the women's mean, rounded up |
| Elbow, folded | 150 | 145 (men) to 150 (women) [1]; 146 [10] | None: the women's mean |
| Elbow, sideways | 20 either way | An elbow has no such movement, but the forearm stands off the upper arm by 13 (SD 3.0, 3.5 to 19.5) when straight and lines up as it folds [11] | The whole of that angle |
| Forearm roll | 90 either way | 77 to 82 palm down, 85 to 91 palm up [1]; 80 and 87 [10] | None: also the roll Art's skin is made for, `TWIST_BUDGET` in `tools/art/deform_math.py`, which reads it here |

The sources rarely measure a landing at a full sprint, and give means of ordinary adults. So a limit is a line between what we ship and what we look at again, not a medical one.

1. [CDC, Normal Joint Range of Motion Study](https://archive.cdc.gov/www_cdc_gov/ncbddd/jointrom/index.html), ages 20 to 44
2. [Knee kinematics in vivo of kneeling in deep flexion](https://pubmed.ncbi.nlm.nih.gov/9731402/), Biomed Sci Instrum 1997
3. [The biomechanics of running](https://www.niccostiff.co.uk/wp-content/uploads/2020/02/Biomechanics-of-running-gait.pdf), Gait and Posture 7, 1998
4. [Myers and others, Tibiofemoral kinematics during soft and stiff drop landings](https://pmc.ncbi.nlm.nih.gov/articles/PMC4167636)
5. [Shultz and Schmitz, Knee laxity and drop landings](https://pmc.ncbi.nlm.nih.gov/articles/PMC2894638)
6. [Squatting with limited weight-bearing-lunge dorsiflexion](https://pmc.ncbi.nlm.nih.gov/articles/PMC4264643)
7. [Schwarz and others, Arthrometric measurement of ankle-complex motion](https://pmc.ncbi.nlm.nih.gov/articles/PMC3070499), 2011
8. [Biomechanics of supination ankle sprain, a case in the laboratory](https://repository.lboro.ac.uk/articles/Biomechanics_of_supination_ankle_sprain_a_case_report_of_an_accidental_injury_event_in_the_laboratory/9617504/files/17265185.pdf)
9. [Wade and others, Kinematic analysis of a televised medial ankle sprain](https://pmc.ncbi.nlm.nih.gov/articles/PMC6023110), 2018
10. [Zwerus and others, Normative values for the elbow range of motion](https://pmc.ncbi.nlm.nih.gov/articles/PMC6555111)
11. [Chapleau and others, Validity of goniometric elbow measurements](https://pmc.ncbi.nlm.nih.gov/articles/PMC3183177), 2011

## What is read how

- A clip that moves only some bones is checked for the joints it moves: the axe carries for their arms.
- A clip that is a change to a pose (`flinch_*`, `breath`) is laid over the first frame of that body's `idle_sway`. What a blend in the game makes of two good clips is not checked here.
- With the toes pointed hard, a foot that turns about the shin also rolls its sole, and the side tilt counts that.
- Hips and shoulders have no limits here. How far a foot turns in or out on its shin is not checked either.

## Today's misses

118 rows of `known_failures.json`, each with its worst value, side and frame. A row may not get worse, and has to go once its clip passes. Nobody's knee bends backward and nothing folds too far. Judged on the skinned bodies, still frames, not in the game:

| What | Where | Worst | Seen |
| --- | --- | --- | --- |
| Ankle folded flat | the Sluagh's back foot in `sluagh_idle` (every frame) and both feet in `sluagh_strike` | 59 | Yes: a flat foot under a shin that lies low |
| Elbow bent the wrong way | right arm in `death_back`, both heroes, as he lies | 29 past straight | Yes, close up: the forearm lies palm up behind him |
| Knee bent sideways, more than 30 | the right leg in every stagger, in `death_back`, `death_front` and `death_left`, and in `axe_cut`; the left in `leap` and `walk_heavy` | 47 | Yes: the shin leaves the knee sideways. The leg's line is right; the thigh is not turned out with it |
| Foot rolled under the shin | `axe_cut` left; `death_left` right, `death_right` left | 38 | Hardly: about ten frames of a fall; in the blow the planted foot stays as the leg turns |
| Elbow bent sideways | `walk_heavy`, `run_heavy`, the 6 m/s runs, `dash`, `dash_back`, the axe carries and `axe_cut`; the left arm in `death_back` | 62 | Hardly: the arm's line is right, but the crook of the elbow faces the wrong way, because the upper arm is not rolled with it |
| Knee bent sideways, 20 to 30 | `leap`, `dash`, `blink_in` and their kin, `walk`, `idle_sway` right | 30 | Hardly, under trousers |
| Within 5 of a limit | 23 rows, marked "At the edge of the measure" | | No |

Most of it has one cause: the retarget and the leg solver aim a thigh or an upper arm, but do not roll it toward the way its joint bends. Rolling that bone, and turning the lower one back by as much, moves no hand or foot. The axe carries are approved holds, so a change to them needs a new look.
