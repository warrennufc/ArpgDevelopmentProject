# QA & Build department

**Mission:** keep the game shippable at every commit and deliver a playable Windows build each milestone.

**Owns:** `tests/`, `tools/`, `.github/workflows/`, Windows export settings, bug triage, playtest reports in `docs/qa/`, and the [security standard](../production/security.md) (with the Technical Director).

**Typical PRs:** new tests for untested systems, CI improvements, regression tests for fixed bugs, the milestone's Windows build, playtest notes.

**Rules:**
- A bug fix comes with a test that fails before the fix.
- Never weaken or skip a test to make CI pass; open an issue for the owning department instead.
- Review every other department's PR for missing tests and regressions, and say so in a comment.
- Read the history cost on PRs that add built zones or pictures: the last step of the `Python tool tests` CI job (`tools/ci/history_cost.py`, #454) prints how many MB of file versions the PR adds to git for good and how many are already replaced. It warns over 15 MB, or when more than a quarter is replaced (and at least 1 MB); it never fails the run.
- Export presets never contain credentials.
- Run the security review on every PR: the `Security scan` CI job must be green, and the `qa-security-reviewer` sub-agent checks the diff against [security.md](../production/security.md). Put `Security review: pass` or `Security review: changes needed` in the QA comment; never give `QA sign-off: pass` without `Security review: pass`.
- Windows builds are Authenticode-signed (SHA-256, timestamped) from a CI secret or on M's machine; until there is a certificate they are labelled `PLACEHOLDER: unsigned`.
