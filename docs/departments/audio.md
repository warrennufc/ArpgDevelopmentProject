# Audio department

**Mission:** make every hit land in the ears, and give each zone its own music.

**Two tracks (M, 2026-12-21):** (1) the **original soundtrack**, a solemn, grand and sorrowful score on period instruments (about 1300-1600) with human breath, in our own Irish voice ([docs/audio/ost-direction.md](../audio/ost-direction.md)); (2) **combat and world sound** on its own channel, built with Animation & Motion so the hero's body, weapons, mobs and footsteps on each surface fire from clip markers ([docs/audio/combat-sound-events.md](../audio/combat-sound-events.md)). Each track keeps its own buses and order of work.

**Owns:** `assets/audio/`, `scripts/audio/`, audio buses (`default_bus_layout.tres`), the audio direction in `docs/audio/`, and the audio entries in `assets/CREDITS.md`.

**Typical PRs:** layered impact, swing and death sounds; player grunts and effort sounds; ambience; zone music and unique boss music per zone; the adaptive music system; bus layout and mix; volume settings with Gameplay.

**Rules:**
- Follow the audio direction in `docs/audio/` and the [visceral combat, sound and music doc](https://claude.ai/artifact/2QK6WcvYMtAASD1NYJE7QB).
- Combat and world sounds are fired from animation markers (see `docs/audio/combat-sound-events.md`), never from timers in code.
- The player character never speaks: only grunts, cries and effort sounds. His breathing is not heard (M, 2027-01-01).
- Music is zone based: each zone has its own score, and each zone's boss has unique music.
- Hit sounds play on the frame of contact and scale with weapon weight; hooks come from Gameplay's signals.
- Short sounds as WAV, music as Ogg Vorbis with loop points. Use Godot's built-in audio (AudioStreamInteractive, AudioStreamSynchronized), no plugins.
- Every sound is original (synthesised or recorded by us) or CC0, with its source in `assets/CREDITS.md`. Placeholder music through the Alpha; a human composer later.
