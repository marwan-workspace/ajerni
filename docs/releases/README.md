# Release management

The 9 December 2026 baseline includes 79 feature history tags and one audit tag. The latest historical feature is `history/v0.79.0`. No official bare SemVer tag or GitHub Release was found. The [version catalog](history.md) records feature titles, linked requirements and issues, commit targets and PR evidence. It is generated from the existing refs and does not assign versions to earlier work.

| Version | When to use it |
| --- | --- |
| `history/v0.N.0` | A newly verified development capability. Verify the current remote sequence and linked evidence before creating an annotated entry. |
| Official `v0.N.0` | An accepted pre-1.0 candidate from `main`. Choose the version from the scope already verified and the previous official version when one exists. |
| Official patch | A compatible fix to an official version with reviewed patch scope and verification. |
| `v1.0.0` or later major | A stable supported contract, then any intentionally breaking change to that contract. Pilot graduation requires its own scope and acceptance approval. |

## Release procedure

1. Confirm requirement scope, referenced PRs, migration and recovery steps, privacy decisions, and staged and device acceptance where applicable. Update the changelog.
2. Open a promotion PR from `dev` to `main`. Verify the final head, resolve all conversations and wait for all five required checks. The author may merge the PR.
3. Verify the exact accepted `main` SHA. Publish its annotated bare version tag only with the release approval. Confirm the remote target.
4. Launch **Draft Ajerni release** from `main` with the pre-existing tag. The workflow verifies the annotated Git ref, main ancestry and successful `main` push CI on that tagged commit. GitHub generates a draft changelog from PR labels and the release configuration. An authorized maintainer reviews the draft title, generated comparison range and notes before publishing. Include test evidence, migration scope, compatibility and rollout limits.
5. After checking GitHub tags and releases, update the [catalog evidence](catalog-evidence.json) and run `node tool/release-history.mjs`. Review the catalog and any requirement cross-links in the docs PR. Use `node tool/release-history.mjs --check` with the corresponding tags fetched to verify the snapshot.

[Roadmap](../../ROADMAP.md) · [Changelog](../../CHANGELOG.md) · [Generated release notes](https://docs.github.com/en/repositories/releasing-projects-on-github/automatically-generated-release-notes)
