#!/usr/bin/env bash
set -euo pipefail

fail() {
  printf '%s\n' "$1" >&2
  exit 1
}

[[ $RELEASE_TAG =~ ^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || fail 'Use an official vMAJOR.MINOR.PATCH tag.'

tag_ref="refs/tags/$RELEASE_TAG"
[[ $(git cat-file -t "$tag_ref" 2>/dev/null) == tag ]] || fail 'The annotated tag must already exist.'
target=$(git rev-parse --verify "$tag_ref^{commit}")
git merge-base --is-ancestor "$target" refs/remotes/origin/main || fail 'The tag must be reachable from origin/main.'

successful_run=$(gh api --method GET "repos/$GH_REPO/actions/workflows/checks.yml/runs" \
  -f head_sha="$target" -f branch=main -f event=push -f status=success -F per_page=1 \
  --jq '.workflow_runs[0].id // empty')
[[ $successful_run =~ ^[0-9]+$ ]] || fail 'The exact tagged main commit requires a successful push CI run.'

gh release create "$RELEASE_TAG" --repo "$GH_REPO" --verify-tag --draft --generate-notes
