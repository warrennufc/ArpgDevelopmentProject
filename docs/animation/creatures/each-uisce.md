# Each-uisce: motion sheet

Act 1, folklore, elite chaser. The water-horse, bridled with a ship's anchor chain. Scene: `scenes/world/mobs/each_uisce.tscn`. **The body is a PLACEHOLDER blockout; Art owns the final model.**

## Body plan

A gaunt horse, 1.65 m at the withers, head at 2.1 m. Fore leg: shoulder, elbow, knee, fetlock, hoof. Hind leg: hip, stifle, hock, fetlock, hoof. Knee folds forward, hock back, and they can bend no other way. The upper bone and the cannon turn together, copying the tendons that make a horse's stifle and hock fold as one. The shoulder blade and pelvis take a quarter of each foot's swing. Mane and tail are kelp. The chain hangs from the bit, swings free and ends in a broken anchor fluke.

## Gait

The gait follows speed over leg length, not a switch, with 10% slack so it doesn't flicker.

| Speed | Gait | Footfalls | Stride | Foot stands | Feet down | Trunk rise |
| --- | --- | --- | --- | --- | --- | --- |
| 1.6 m/s | Walk | Left hind, left fore, right hind, right fore | 1.6 m | 63% | 2 to 3 | 9 mm |
| 4.0 m/s | Trot | Diagonal pairs | 2.5 m | 45% | 0 to 2 | 74 mm |
| 6.0 m/s | Canter | On the right lead: left hind, pair, right fore. On the left lead: mirrored | 3.1 m | 36% | 1 to 3 | 88 mm |
| 7.5 m/s | Gallop | Hinds, then fores, then all four off the ground | 4.0 m | 28% | 0 to 2 | 91 mm |

What real horses do, and what we matched:

- Walk order and the three-two-three support ([Horse gait](https://en.wikipedia.org/wiki/Horse_gait)).
- Horses walk at 1.4 to 1.8 m/s; ponies break into a trot near 2 m/s and into a gallop at 4 to 5 m/s; a collected trot keeps each foot down 35 to 42% of the stride and hind and fore are half a stride apart ([Clayton and Hobbs 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC6826507)). Ours changes at 2.6, 4.7 and 6.7 m/s.
- At the trot the centre of mass rises and falls 53 mm, 27% less than the trunk, so the trunk moves about 73 mm ([Buchner, Obermüller and Scheidl 2000, abstract](https://madbarn.com/research/body-centre-of-mass-movement-in-the-sound-horse)).

**The lead.** In a canter and a gallop one fore leg lands last and furthest ahead: the lead. A horse leads with the leg on the inside of a bend, or it is off balance ([Lead (leg)](https://en.wikipedia.org/wiki/Lead_(leg))). So does this one:

- Turning faster than 0.4 rad/s (`lead_turn_rate`) asks for the inside lead. On the straight it keeps the one it has, and it strikes off from the trot on the lead that suits the bend.
- It changes as a horse does, with a flying change: each leg goes over during its own next swing, the trailing hind first. That takes one stride, and every foot stands as long as in any other stride.
- It hunts at 5 m/s, which is a canter, so in the game the lead shows in every chase.

The head stays level while the trunk pitches, nods as each fore foot lands and stretches out with speed. In a gallop the loins fold and stretch.

## At rest and as it notices you

It is never frozen. All of this follows from its own clock (`gaze.time`), so every frame rate shows the same, and it fades out within about half a second when it walks, strikes, reels or dies.

| What | How much |
| --- | --- |
| Looks about, or at the hero | Up to 45° round and 22° up or down, shared over neck, neck top and head. At a run it keeps half of that, in a strike a quarter |
| Stands on one hind leg, then the other | Changes every 3.7 s. Croup swings about 8 cm from side to side, pelvis tips 11° and drops 3 cm to the idle leg, whose hoof tips 32° onto its toe where it stands |
| Breathes | 14 a minute: ribs 5.5% wider, neck up 1.5° |
| Tail swish, head dip, snort with a shake of the head | One of them every 2.9 s |
| Ears | Hang out to the sides and flick one at a time; forward when it has seen something; flat back in the strike |
| Chain, mane | Follow from the rest: the chain hangs from the bit, the mane locks lag behind the neck |

**Notice** (`each_uisce_notice.tres`, 0.7 s). It stands drowsing with a low neck, and throws its head up: highest at about 0.2 s, held until 0.34 s, gone by 0.7 s. Neck arched, chest lifted 3.5°, tail up, ears forward, jaw open. It stands 0.3 s before it sets off (`notice_time`), so the head is at its highest as the first hoof lifts. No hoof moves for it.

What real horses do, and what we matched:

- An alert horse stands rigid "with the neck elevated and the head oriented toward the object", ears forward and drawn together, nostrils sometimes flared ([Lewis et al. 2025, ethogram of the horse's face](https://peerj.com/articles/19309)). Matched: neck up, face held on the hero, ears pricked and brought together.
- A sound horse often rests a hind leg, "slightly flexed and the hoof not fully on the ground" ([The Horse](https://thehorse.com/111266/why-does-a-horse-rest-a-hind-leg/)). It can rest each leg in turn, and stifle and hock bend together ([Stay apparatus](https://en.wikipedia.org/wiki/Stay_apparatus)). Matched: the idle hoof on its toe, the hip sunk, the leg folded as one.
- Pain-free horses in a clinic shifted their weight a median 2 times an hour, from 1 to 86 ([Nowak et al. 2024](https://www.frontiersin.org/articles/10.3389/fpain.2024.1410302/full)). **Not matched on purpose:** it changes far more often, because a player sees it stand for seconds.
- A resting horse breathes 8 to 12 times a minute, counted at the ribs or nostrils ([University of Minnesota Extension](https://extension.umn.edu/horse-health/basic-horse-first-aid-and-preparing-emergencies)). Ours takes 14, a little quick, so that one breath shows.

## Attack: rear and strike

| Time | Pose |
| --- | --- |
| 0 to 0.12 s | Dips and gathers |
| 0.12 to 0.62 s | Rears to 45° on planted hind feet, forelegs folded |
| 0.62 to 0.86 s | Hangs at 50°, pawing, jaw open, head cocked |
| **1.00 s** | **Contact.** Both fore hooves land together, 1.0 m ahead of its middle, and stay there; the neck throws the chain forward |
| 1.0 to 1.25 s | The weight carries on: the chest sinks on over the fore legs, neck and chain whip down after it, the last to arrive |
| 1.25 to 1.55 s | It heaves itself back up, chest a little past standing, neck after it. From 1.2 s the hooves step home one after the other, the last by 2.2 s |
| to 2.0 s | The weight comes back onto the hindquarters, and it stands |

Its head goes from 2.1 m to about 3 m, the strongest change of outline this camera can show. Red ring 1.3 m in radius.

**The chain** is heavy. It is pulled down almost three times as hard as gravity, and braked to match, so it trails as far behind a run as before but hangs again about 0.3 s after the head comes up. A link turns 74° against the next at most, so it can't ball up, and it slides off the chest and the forelegs (`hanging_chain.gd`).

## Hits

An elite: it shows **nothing** for a hit below its threshold, light or heavy. When 25% of its maximum life has landed faster than its poise recovers (2% of maximum life a second), it **staggers**: head flung up, chest knocked back 24 cm, fore legs nearly folding, chain whipping. 1.15 s, and it breaks off an attack: cut off in mid-rear, it comes down in 0.36 s with the head already flung. Both numbers are PROPOSED by Design. They are shares of life because life and damage both grow with level: a fixed 60 damage would stagger it on every hit from level 23.

## Death

Folklore breaks into its element. Fore legs fold, it rolls onto its side and hits the ground at 0.88 s. At 1.15 s the hide turns to seawater from the inside, bursts, and leaves a pool, kelp and the iron chain. Still at 3.4 s. The water is a PLACEHOLDER effect for VFX to replace.

## Known gaps

- The channel charge and the chain hook that drags the hero are not made.
- The mane swings in five locks, not strand by strand, and can pass through the neck.
- The croup does not rise to buck the strike; the hind hooves stay planted through it.
- An attack asked for in the first 0.2 s of the notice turns the head round hard (435°/s in one frame at 60 Hz, 320 from rest). The mob never does this: it stands 0.3 s first.
