#!/usr/bin/env bash
# Points every tag in $TAGS (one per line) at an already pushed image, without
# rebuilding it. CI runs it after the image has passed its check; needs docker
# buildx and a registry login.
#
# Usage: TAGS=<tags> .github/scripts/promote-image-tags.sh <image@digest>
set -euo pipefail

source_ref="${1:?usage: promote-image-tags.sh <image@digest>}"
tag_args=()
while IFS= read -r tag; do
  [[ -z "${tag//[[:space:]]/}" ]] || tag_args+=(--tag "$tag")
done <<<"${TAGS:-}"
(( ${#tag_args[@]} )) || { echo 'TAGS must list at least one tag' >&2; exit 1; }

docker buildx imagetools create "${tag_args[@]}" "$source_ref"
