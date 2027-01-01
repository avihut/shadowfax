#!/usr/bin/env bash
# The release page of a pushed tag X.Y.Z, made from docs/releases/X.Y.Z.md as the tag's commit has it. Run by
# .github/workflows/release.yml, which gives GH_TOKEN; the runner gives the two GITHUB_ names. It reads the repository
# it stands in, all of master with it. It makes the page and nothing else: never a tag. Whatever can't be read stops it.
set -euo pipefail

stop() {
  echo "::error::release: $1"
  exit 1
}

tag=${GITHUB_REF_NAME-}
repo=${GITHUB_REPOSITORY-}
# A stranger's text until it has this shape: not said back, and given to nothing.
[[ $tag =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || stop "the tag's name is not X.Y.Z, so it gets no page. Nothing to do."

sha=$(git rev-parse --verify --quiet "refs/tags/$tag^{commit}") ||
  stop "the commit of tag $tag can't be read. Start this job again."
git rev-parse --verify --quiet refs/remotes/origin/master >/dev/null ||
  stop "master can't be read, so nothing says whether $tag is on it. Start this job again."
git merge-base --is-ancestor "$sha" refs/remotes/origin/master ||
  stop "the commit of tag $tag is not on master. Tag a commit of master with a new version: a tag is never moved."

# ci-gate of this very commit, as master's own run had it: a pull request's run doesn't count.
# shortcut: a run that is still going is not waited for. The tag's pusher starts this job again once it is green.
runs="repos/$repo/actions/workflows/ci.yml/runs?branch=master&event=push&head_sha=$sha"
run=$(gh api "$runs" --jq '.workflow_runs[0].id // empty') ||
  stop "the runs of ci.yml can't be read. Start this job again."
[ -n "$run" ] || stop "ci.yml has no run on master for $sha. Once its run is green, start this job again. \
A commit that never gets a run of its own gets no page from here: make it by hand."
green='[.jobs[] | select(.name == "ci-gate") | .conclusion] | length > 0 and all(. == "success")'
gate=$(gh api "repos/$repo/actions/runs/$run/jobs?per_page=100" --jq "$green") ||
  stop "the jobs of master's run can't be read. Start this job again."
[ "$gate" = true ] ||
  stop "ci-gate is not green on master for $sha. Wait for that run, or run what is red in it again; then start this job again."

notes=$(git show "$sha:docs/releases/$tag.md") ||
  stop "the tag's commit has no docs/releases/$tag.md. Put the notes on master, and tag that commit with a new version."
[ -n "${notes//[[:space:]]/}" ] ||
  stop "docs/releases/$tag.md is empty. Write the notes on master, and tag that commit with a new version."
# A mark says that something still waits, and a page of nothing but marks would be blank.
[[ $notes != *'<!--'* ]] ||
  stop "docs/releases/$tag.md still holds <!--, so it is not finished. Make the page by hand, or finish the notes \
on master and tag that commit with a new version."

# Every page, drafts too: `gh release view` would say the same for "no such page" and "can't be read".
pages=$(gh api --paginate "repos/$repo/releases?per_page=100" --jq '.[].tag_name') ||
  stop "the release pages can't be read. Start this job again."
if grep -Fxq "$tag" <<<"$pages"; then
  stop "$tag has a release page already, which is left as it is. Change it by hand if it is wrong."
fi

# --verify-tag: gh would make a tag that isn't there.
gh release create "$tag" --repo "$repo" --verify-tag --title "$tag" --notes-file - <<<"$notes" ||
  stop "GitHub did not make the page of $tag. Look at what it said above, then start this job again. \
If it still refuses, the page can be made by hand."
