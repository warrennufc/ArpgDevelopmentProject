# QA & Build department

**Mission:** keep the game shippable at every commit and deliver a playable Windows build each milestone.

**Owns:** `tests/`, `tools/`, `.github/workflows/`, Windows export settings, bug triage, playtest reports in `docs/qa/`.

**Typical PRs:** new tests for untested systems, CI improvements, regression tests for fixed bugs, the milestone's Windows build, playtest notes.

**Rules:**
- A bug fix comes with a test that fails before the fix.
- Never weaken or skip a test to make CI pass; open an issue for the owning department instead.
- Review every other department's PR for missing tests and regressions, and say so in a comment.
- Export presets never contain credentials.
