# shellcheck shell=bash
# Shared helpers for the Orca "devcontainer" per-workspace recipe.
# Runs on the HOST (your desktop). Needs: docker, the devcontainer CLI, node.
# stdout is reserved for the final recipe JSON; everything else goes to stderr.

set -euo pipefail

CONFIG_REL=".devcontainer/orca/devcontainer.json"
ID_LABEL="orca.vm.instance"
REMOTE_USER="vscode"
ORCA_SERVER_DIR="/home/${REMOTE_USER}/.local/orca-server"
RECIPE_FILE="/tmp/orca-recipe.json"
SERVE_LOG="/tmp/orca-serve.log"
SERVE_PID="/tmp/orca-serve.pid"

log() { printf '[orca-devcontainer] %s\n' "$*" >&2; }

json_get() { # json_get '<json>' 'a.b.c'
  node -e 'let v=JSON.parse(process.argv[1]);for(const k of process.argv[2].split("."))v=v?.[k];process.stdout.write(v==null?"":String(v))' "$1" "$2"
}

free_port() {
  node -e 'const s=require("net").createServer();s.listen(0,"127.0.0.1",()=>{process.stdout.write(String(s.address().port));s.close()})'
}

dexec() { # dexec <cid> <bash script>
  docker exec -u "$REMOTE_USER" "$1" bash -lc "$2"
}

# Start (or reuse) this workspace's dev container. Prints the container id.
dc_up() {
  local repo="$1" id="$2" out cid
  out="$(devcontainer up \
    --workspace-folder "$repo" \
    --config "$repo/$CONFIG_REL" \
    --id-label "$ID_LABEL=$id")"
  cid="$(json_get "$(printf '%s\n' "$out" | tail -n1)" containerId)"
  [ -n "$cid" ] || { log "devcontainer up returned no containerId: $out"; return 1; }
  printf '%s' "$cid"
}

find_container() { # by instance label, including stopped ones
  docker ps -aq --filter "label=$ID_LABEL=$1" | head -n1
}

# Install the server-only Orca build (orcad, no GTK/Xvfb) once per container.
ensure_orca_server() {
  dexec "$1" "
    set -euo pipefail
    [ -x '$ORCA_SERVER_DIR/bin/orca-ide' ] && exit 0
    arch=\$(uname -m | sed 's/x86_64/x64/; s/aarch64/arm64/')
    base=https://github.com/stablyai/orca/releases/latest/download
    tmp=\$(mktemp -d); cd \"\$tmp\"
    curl -fsSLO \"\$base/orca-server-linux-\$arch.tar.gz\" -O \"\$base/orca-server-sha256sums.txt\"
    sha256sum --check --ignore-missing orca-server-sha256sums.txt >&2
    mkdir -p '$ORCA_SERVER_DIR'
    tar -xzf \"orca-server-linux-\$arch.tar.gz\" -C '$ORCA_SERVER_DIR' --strip-components=1
    rm -rf \"\$tmp\"
  " >&2
}

# Orca's default workspace folder on a server is under ~/orca/workspaces, which
# would live only inside the container. Point it at the worktrees folder, which
# sits next to the repo (not inside it) and is bind-mounted at the same path as
# on the host. Worktrees survive the container, don't show up in the main
# checkout, and open fine from the host (git records the real path).
link_workspace_dir() {
  local cid="$1" wt_dir="$2"
  dexec "$cid" "
    set -euo pipefail
    mkdir -p ~/orca
    if [ ! -L ~/orca/workspaces ]; then
      rmdir ~/orca/workspaces 2>/dev/null || true
      ln -sfn '$wt_dir' ~/orca/workspaces
    fi
  " >&2
}

# Start `orca-ide serve` in the container and print the recipe JSON.
start_orca_serve() {
  local cid="$1" repo="$2" port="$3" json="" _
  dexec "$cid" "[ -f '$SERVE_PID' ] && kill \$(cat '$SERVE_PID') 2>/dev/null; sleep 1; rm -f '$RECIPE_FILE' '$SERVE_PID'; true"
  docker exec -d -u "$REMOTE_USER" "$cid" bash -lc "
    cd '$repo'
    echo \$\$ >'$SERVE_PID'
    exec '$ORCA_SERVER_DIR/bin/orca-ide' serve \
      --port '$port' \
      --project-root '$repo' \
      --pairing-address 127.0.0.1 \
      --recipe-json >'$RECIPE_FILE' 2>'$SERVE_LOG'"
  for _ in $(seq 1 120); do
    json="$(dexec "$cid" "cat '$RECIPE_FILE' 2>/dev/null" || true)"
    if [ -n "$json" ] && node -e 'JSON.parse(process.argv[1])' "$json" 2>/dev/null; then
      node -e '
        const r=JSON.parse(process.argv[1]);
        r.userData={provider:"devcontainer",resourceId:process.argv[2],port:Number(process.argv[3])};
        process.stdout.write(JSON.stringify(r)+"\n")' "$json" "$cid" "$port"
      return 0
    fi
    if ! dexec "$cid" "kill -0 \$(cat '$SERVE_PID' 2>/dev/null || echo 0) 2>/dev/null"; then
      log "orca serve exited early; log follows:"
      dexec "$cid" "cat '$SERVE_LOG'" >&2 || true
      return 1
    fi
    sleep 1
  done
  log "timed out waiting for orca serve; log follows:"
  dexec "$cid" "cat '$SERVE_LOG'" >&2 || true
  return 1
}

payload_resource_id() { json_get "$1" recipeResult.userData.resourceId; }
