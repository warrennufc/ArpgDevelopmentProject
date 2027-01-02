# The timing of a heavy blow

Why the two-handed axe falls at once and is then held. M asked on 1 January 2027 for the animation to go in the direction of Diablo 3. Status: DRAFT for M, like the swing itself.

## What was studied

- Wyatt Cheng, one of its designers, on [animation and how it feels to play](https://www.pcgames.de/Diablo-3-Spiel-21367/News/Animations-gameplay-feel-Wyatt-Cheng-1562506/): the slow wind-up was cut, because a blow has to answer the button.
- A [public video of the Barbarian's skills](https://www.youtube.com/watch?v=mRM2UJ0PYFE), stepped through frame by frame (30 a second) for a two-handed blow. Only times were read off. No pose was traced and no motion was taken: ours is keyed by hand in `tools/animation/key_axe.py`.

| Part of the blow | Studied | Ours before | Ours now |
| --- | --- | --- | --- |
| Into the wind-up pose | 1 to 2 frames | 0.20 s | 0.07 s |
| Wind-up held | 0.1 to 0.2 s | none | 0.07 s |
| Strike | at most 0.1 s | 0.20 s | 0.11 s |
| Low pose held after it | 0.4 to 0.5 s | about 0.1 s | 0.3 s |
| Whole blow | 0.93 s | 0.85 s | 0.85 s |

## The rules

1. **The wind-up is a pose, not a journey.** He is in it almost at once and the eye reads it while it is held.
2. **The strike takes a tenth of a second.** The trail shows it: it is at full size two or three frames in, and it covers what the blow hits.
3. **The weight is in what comes after.** He stays low over the blow before he rises. Moving or dodging still cuts that short, as spec 0002 says.
4. **Nobody gets stronger by it.** The axe's contact moved from 0.40 s to 0.25 s and its recovery from 0.45 s to 0.60 s, so a swing is still 0.85 s and damage per second is the same.

Bodies keep their realistic proportions (M, 19 December).
