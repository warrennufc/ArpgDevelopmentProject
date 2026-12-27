## Department

<!-- One of: Game Director, Technical Director, Producer, Design, Story, Gameplay, World & Levels, Art, Audio, QA & Build, Animation & Motion, Inspiration, Research -->

## What this changes

<!-- One or two sentences, in player terms where possible. -->

## Why

<!-- Link the issue, and Design's spec for gameplay changes. -->

## How to test

<!-- Steps M can follow in the editor, plus any automated tests added. -->

## Quality bar ([docs/production/quality-bar.md](../docs/production/quality-bar.md))

- References: <!-- two or more, and the qualities matched -->
- Self-review passes: <!-- number --> ; flaws found and fixed: <!-- list -->
- Before/after evidence: <!-- links to side-by-side clips, renders, test output or numbers -->
- Department bar: <!-- how each line of your department's bar was checked -->
- Placeholders: <!-- none, or PLACEHOLDER: what, tracked in issue # -->
- Security review: pending <!-- QA fills in: pass or changes needed (docs/production/security.md) -->
- QA sign-off: pending
- Director review: pending <!-- Game Director and/or Technical Director, see docs/production/directors.md -->

## Checklist

- [ ] `tools/ci/run_tests.sh` passes locally (or CI is green), including the security scan
- [ ] No secrets, binaries, runtime code loading, network code or `user://` resource loading ([security.md](../docs/production/security.md))
- [ ] New logic has a unit test in `tests/unit/`
- [ ] Stays inside my department's folders, or explains why not
- [ ] All content is original (no names, art, music, text or levels from existing games)
- [ ] Design doc or `docs/` updated if behaviour changed
- [ ] Meets every point of the quality bar; anything short of it is labelled PLACEHOLDER with an issue
