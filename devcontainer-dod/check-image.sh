#!/usr/bin/env bash
# Checks that `devcontainer up` runs a locally available :devcontainer-dod image,
# or one built FROM it, as-is. CI runs it before moving the public tags;
# needs docker, jq and the devcontainer CLI.
#
# Usage: devcontainer-dod/check-image.sh <image>
set -euo pipefail

image="${1:?usage: check-image.sh <image>}"
CREDENTIAL_VARS=(CLAUDE_CODE_OAUTH_TOKEN ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN CONTEXT7_API_KEY)

log() { printf '[check-image] %s\n' "$*" >&2; }
fail() { log "FAIL: $*"; exit 1; }

list_project_images() {
  docker image ls --filter 'reference=vsc-*' --format '{{.Repository}}:{{.Tag}} {{.ID}}' | sort
}

workspace="$(mktemp -d)"
# mktemp creates the folder as 0700, and the host UID can differ from vscode's.
chmod 755 "$workspace"

cleanup() {
  docker ps -aq --filter "label=devcontainer.local_folder=$workspace" | xargs -r docker rm -f >/dev/null
  rm -rf "$workspace"
}
trap cleanup EXIT

# Report only the variable name: the ENV and history can contain its value.
image_env="$(docker image inspect --format '{{json .Config.Env}}' "$image")"
image_history="$(docker history --no-trunc --format '{{.CreatedBy}}' "$image")"
for name in "${CREDENTIAL_VARS[@]}"; do
  [[ "$image_env$image_history" != *"$name"* ]] || fail "$name is in the image ENV or history"
done
log "no credential variables in the image ENV or history"

mkdir "$workspace/.devcontainer"
jq -n --arg image "$image" '{image: $image}' >"$workspace/.devcontainer/devcontainer.json"

project_images_before="$(list_project_images)"
result="$(devcontainer up --workspace-folder "$workspace")" || fail "devcontainer up failed: $result"
container_id="$(jq -r .containerId <<<"$result")"
workspace_folder="$(jq -r .remoteWorkspaceFolder <<<"$result")"

project_images_after="$(list_project_images)"
[ "$project_images_after" = "$project_images_before" ] || fail "devcontainer up created a vsc-* image"
container_image="$(docker inspect --format '{{.Config.Image}}' "$container_id")"
[ "$container_image" = "$image" ] || fail "the container runs $container_image instead of $image"
log "devcontainer up ran the image as-is"

docker exec -u vscode "$container_id" docker version >&2 \
  || fail "vscode cannot reach the Docker daemon"
log "vscode reaches the Docker daemon"

# setup.sh writes one sentinel per working directory. Only postStartCommand runs
# it in the workspace folder; the interactive-shell hook, which the CLI triggers
# while probing the user's environment, runs it elsewhere.
sentinel="/tmp/.sandbox-setup.$(printf '%s' "$workspace_folder" | cksum | cut -d' ' -f1)"
docker exec -u vscode "$container_id" test -e "$sentinel" \
  || fail "setup.sh did not run in $workspace_folder"
log "setup.sh ran as postStartCommand"
