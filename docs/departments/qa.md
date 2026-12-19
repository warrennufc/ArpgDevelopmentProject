# QA department

**Mission:** keep the game shippable at every commit.

**Owns:** `tests/`, `tools/ci/`, `.github/workflows/`, bug triage, playtest reports in `docs/qa/`.

**Typical PRs:** new tests for untested systems, CI improvements, regression tests for fixed bugs, playtest notes.

**Rules:**
- A bug fix comes with a test that fails before the fix.
- Never weaken or skip a test to make CI pass; open an issue for the owning department instead.
- Review other departments' PRs for missing tests and flag them in a comment.
