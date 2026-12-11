# ADR-002 · Integration and release branches

Status · Proposed in the governance PR.

Short-lived branches target `dev`. A release PR promotes the reviewed candidate to the existing default branch `main`. This keeps the established integration paths, preserves dependent branch ancestry where needed, and lets the team connect a release to an accepted commit.

The release manager verifies evidence before promotion. Existing history tags identify engineering checkpoints. A release tag and draft notes use the process in the [release policy](../../releases/README.md).
