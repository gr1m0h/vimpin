#!/usr/bin/env bash
set -euo pipefail

if [[ ! "$RELEASE_TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  printf 'Unexpected release tag: %s\n' "$RELEASE_TAG" >&2
  exit 1
fi
tag_sha=$(gh api "repos/$GITHUB_REPOSITORY/git/ref/tags/$RELEASE_TAG" --jq .object.sha)
test "$tag_sha" = "$GITHUB_SHA"
draft=$(gh release view --repo "$GITHUB_REPOSITORY" --json isDraft --jq .isDraft -- "$RELEASE_TAG")
if [[ "$draft" == false ]]; then
  printf 'Release %s is already published.\n' "$RELEASE_TAG"
  exit 0
fi
test "$draft" = true

assets=(checksums.txt)
for os in darwin linux windows; do
  format=tar.gz
  if [[ "$os" == windows ]]; then
    format=zip
  fi
  for arch in amd64 arm64; do
    assets+=("vimpin_${RELEASE_TAG#v}_${os}_${arch}.$format")
  done
done
sha256sum --strict --check checksums.txt
for asset in "${assets[@]}" CHANGELOG.md; do
  gh attestation verify "$asset" --repo "$GITHUB_REPOSITORY" \
    --signer-workflow "$GITHUB_REPOSITORY/.github/workflows/release-artifacts.yml" \
    --source-digest "$GITHUB_SHA" --deny-self-hosted-runners
done
gh release upload --repo "$GITHUB_REPOSITORY" --clobber -- "$RELEASE_TAG" "${assets[@]}"
gh release edit --repo "$GITHUB_REPOSITORY" --draft=false --notes-file CHANGELOG.md -- "$RELEASE_TAG"
