#!/usr/bin/env bash
set -euo pipefail

fail() {
  printf '%s\n' "$1" >&2
  exit 1
}

title_pattern='^(feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert)(\([a-zA-Z0-9_. /-]+\))?(!)?: [^[:space:]].*$'
branch_pattern='^(feat|fix|chore|docs|test|refactor)/([1-9][0-9]*)-[a-z0-9]+(-[a-z0-9]+)*$'

[[ $PR_TITLE =~ $title_pattern ]] || fail 'Use a Conventional Commit title such as feat(listings): add an amenity filter.'

if [[ $BASE_BRANCH == main ]]; then
  [[ $HEAD_BRANCH == dev && $SAME_REPOSITORY == true ]] || fail 'Promote into main from this repository’s dev branch.'
elif [[ $BASE_BRANCH == dev ]]; then
  # This draft predates the issue-number naming policy.
  if [[ $PR_NUMBER == 73 && $HEAD_BRANCH == feat/simulated-identity-review && $SAME_REPOSITORY == true ]]; then
    exit 0
  fi
  [[ $HEAD_BRANCH =~ $branch_pattern ]] || fail 'Use an issue-linked branch such as feat/76-discovery-filter.'
  branch_issue=${BASH_REMATCH[2]}
else
  fail 'Unsupported target branch.'
fi

issue_lines=()
while IFS= read -r line; do
  # GitHub may preserve carriage returns in form submissions.
  line=${line%$'\r'}
  if [[ $line =~ ^Tracking\ issue\ \#([1-9][0-9]*)[[:blank:]]*$ ]]; then
    issue_lines+=("${BASH_REMATCH[1]}")
  fi
done <<< "$PR_BODY"

[[ ${#issue_lines[@]} == 1 ]] || fail 'Include one exact Tracking issue #123 line in the PR description.'
if [[ $BASE_BRANCH == dev && ${issue_lines[0]} != "$branch_issue" ]]; then
  fail 'The tracking issue must match the issue number in the branch name.'
fi
