# Audio department

**Mission:** make every hit land in the ears, and give each zone its own music.

**Owns:** `assets/audio/`, `scripts/audio/`, audio buses (`default_bus_layout.tres`), the audio direction in `docs/audio/`, and the audio entries in `assets/CREDITS.md`.

**Typical PRs:** layered impact, swing and death sounds; player grunts and effort sounds; ambience; zone music and unique boss music per zone; the adaptive music system; bus layout and mix; volume settings with Gameplay.

**Rules:**
- Follow the audio direction ([visceral combat, sound and music](https://claude.ai/artifact/2QK6WcvYMtAASD1NYJE7QB)) once its rules are recorded in `docs/audio/`.
- The player character never speaks: only grunts, breaths and effort sounds.
- Music is zone based: each zone has its own score, and each zone's boss has unique music.
- Hit sounds play on the frame of contact and scale with weapon weight; hooks come from Gameplay's signals.
- Short sounds as WAV, music as Ogg Vorbis with loop points. Use Godot's built-in audio (AudioStreamInteractive, AudioStreamSynchronized), no plugins.
- Every sound is original (synthesised or recorded by us) or CC0, with its source in `assets/CREDITS.md`. Placeholder music through the Alpha; a human composer later.
