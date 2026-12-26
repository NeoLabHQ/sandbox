<p align="center">
  <img src="https://raw.githubusercontent.com/microsoft/fluentui-system-icons/78c9587b995299d5bfc007a0077773556ecb0994/assets/Cube/SVG/ic_fluent_cube_32_filled.svg" width="128px" alt="devcontainers organization logo" />
</p>

<div align="center">

<h1>Agent Sandbox</h1>

Development container for agents and people, that not allow agents to break your system.

[Quick Start](#quick-start) •
[Enviroment variables](#enviroment-variables) •
[Language Version Managment](#language-version-managment) •
[Using as a devcontainer](#using-as-a-devcontainer) •
[Using with Orca](#using-with-orca) •
[Tools included](#tools-included) •

</div>

Development sandbox image based on official Microsoft's [devcontainers:base](https://github.com/devcontainers/images/tree/main) image. Focused on security and zero-configuration setup. Supports majority of languages and agents out of the box.

## Features

- Supported languages: Python, Node.js, Bun, C++, Java, C#, F#, .NET Core, PHP, Go
- Supported agents: Claude Code, OpenCode, Gemini CLI, Codex
- Multi-arch: `linux/amd64` + `linux/arm64` (Apple Silicon native).
- Language servers (LSP) preinstalled: TypeScript, Python, Java, Go
- MCP servers preinstalled: Context7, codemap, [docker-mcp](https://docs.docker.com/ai/mcp-catalog-and-toolkit/)
- Shells preinstalled: bash, fish, zsh (and Oh My Zsh!)
- Version/Package managers preinstalled: nvm, pyenv, rbenv, sdkman, conda, brew
- Enviroment managers: [mise](https://mise.jdx.dev), nix, [devbox](https://github.com/jetify-com/devbox)
- [Modern Unix](https://github.com/ibraheemdev/modern-unix) CLI tools for agents: bat, eza, fd, ripgrep, sd, procs, hyperfine, xh
- Majority of defult tools and packages that need for regular development: git, gh, jq, dvc, make, just, etc.
- All images validated using [Trivy Vulnarability Scanner](https://github.com/aquasecurity/trivy) and [Hadolint](https://github.com/hadolint/hadolint)

The base OS is Debian 13 (trixie). The non-root user inside the container is `vscode` (UID/GID 1000).


---

## Image variants and tags

Six images are published to the GitHub Container Registry under `neolabhq/sandbox`:

| Tag | Contents | Use when |
|-----|----------|----------|
| `neolabhq/sandbox:base` | `devcontainers/base:trixie` + mise (Node/Python/Go) + nix + devbox + Homebrew + gh CLI + apt top-up list + dvc/yq + venom + modern CLI tools | You need a clean multi-language base without agents |
| `neolabhq/sandbox:agents` | `:base` + Claude Code + OpenCode + Gemini CLI + Codex + codemap + gopls + pyright + typescript-language-server + docker-mcp | You want agents and code-intelligence tools without Claude and MCP preconfiguration |
| `neolabhq/sandbox:latest` | `:agents` + pre-configured Claude Code settings + entrypoint autodetection | The default — everything wired up |
| `neolabhq/sandbox:devcontainer-dod` | `:latest` + Docker CLI, Buildx and Compose from the [docker-outside-of-docker](https://github.com/devcontainers/features/tree/main/src/docker-outside-of-docker) feature + its devcontainer settings | You use devcontainers or Orca and want agents to use the Docker daemon of your host |
| `neolabhq/sandbox:devops` | `:devcontainer-dod` + k3d, kubectl, Helm, promtool and LuaJIT (via Homebrew) | You work on Kubernetes manifests, Helm charts, Prometheus rules or Argo CD health checks |
| `neolabhq/sandbox:universal` | `:latest` + Java + Rust + Zig + .NET SDK (via mise) + PHP + Composer (via apt/installer) + jdtls (Java LSP) | Drop-in replacement for `devcontainers/universal` with the broader language stack |

All six variants are published for `linux/amd64` and `linux/arm64`.

---

## Quick start

### Ephemeral / single-shot / CI

No `~/.claude*` mounts. Claude Code reads the OAuth token from `CLAUDE_CODE_OAUTH_TOKEN`, skips the interactive onboarding flow, and all state is discarded when the container exits.

```bash
docker run -it --rm \
  -v "$PWD:/workspaces/$(basename "$PWD")" \
  -e CLAUDE_CODE_OAUTH_TOKEN \
  -e ANTHROPIC_API_KEY \
  -e CONTEXT7_API_KEY \
  -w "/workspaces/$(basename "$PWD")" \
  neolabhq/sandbox:latest \
  bash
```

Then launch your prefered agent

```bash
claude
```

Without `~/.claude*` mounts, every container starts cold: no command history, no plugin state, no previously registered MCPs. Claude Code authenticates via the token and runs without prompting for onboarding, but there is no continuity between runs. In exchange, you get a hermetic environment that cannot accidentally read or write your host's Claude configuration. This is the recommended pattern for CI and non-interactive contexts.

### Using devcontainer

Minimal configuration. Requires to use devcontainer cli or vscode built-in [devcontainer CLI](https://github.com/devcontainers/cli) integration. Devcontainer is pre-installed in VS Code/Claude/Antigravity/etc. 
The `docker-outside-of-docker` feature connects container agents to Docker on your host machine, allowing to start service or use testcontainers.

`.devcontainer/devcontainer.json`:

```jsonc
{
  "name": "Agent Sandbox",
  "image": "neolabhq/sandbox:devcontainer-dod",
  "remoteUser": "vscode",
  "containerEnv": {
    "CLAUDE_CODE_OAUTH_TOKEN": "${localEnv:CLAUDE_CODE_OAUTH_TOKEN}",
    "ANTHROPIC_API_KEY": "${localEnv:ANTHROPIC_API_KEY}",
    "CONTEXT7_API_KEY": "${localEnv:CONTEXT7_API_KEY}"
  }
}
```

**Warning.** `:devcontainer-dod` gives agents access to the Docker daemon of your host, which effectively means control of the host: they can start a container that mounts any host directory. If you don't need Docker inside the container, use `neolabhq/sandbox:latest` as the `image` and add `"updateRemoteUserUID": false`, to avoid unnecessary rebuilds.

Launch devcontainer

```bash
devcontainer up --workspace-folder .
```

Check started container name and attach console to it
```bash
# List containers
docker ps
# Attach console to it
docker exec -it -u "vscode" -w "/workspaces/$workspace_folder_name" "$container_id" bash
```

Then launch your prefered agent

```bash
claude
```


### Persistent Claude state

Mounts your host `~/.claude/` directory and `~/.claude.json` into the container so Claude Code's credentials, settings, command history, and MCP registrations survive across container restarts.

```bash
docker run -it --rm \
  -v "$PWD:/workspaces/$(basename "$PWD")" \
  -v "$HOME/.claude:/home/vscode/.claude" \
  -v "$HOME/.claude.json:/home/vscode/.claude.json" \
  -e CLAUDE_CODE_OAUTH_TOKEN \
  -e ANTHROPIC_API_KEY \
  -e CONTEXT7_API_KEY \
  -w "/workspaces/$(basename "$PWD")" \
  neolabhq/sandbox:latest \
  bash
```


**What each flag does:**

| Flag | Purpose |
|------|---------|
| `-v "$HOME/.claude:/home/vscode/.claude"` | Persists Claude credentials, settings, plugins, and session state |
| `-v "$HOME/.claude.json:/home/vscode/.claude.json"` | Persists onboarding state, MCP registrations, and project history — prevents re-onboarding on every start |
| `-e CLAUDE_CODE_OAUTH_TOKEN` | Passes your OAuth token from the host environment; Claude Code skips the interactive login flow when this is set |
| `-e ANTHROPIC_API_KEY` | Alternative auth path to the OAuth token |
| `-e CONTEXT7_API_KEY` | When set, the entrypoint automatically registers the Context7 MCP server at container start |

**MCP registration.** The container's entrypoint reads `CONTEXT7_API_KEY` at startup. When the variable is non-empty, it registers the Context7 MCP server automatically. No manual `postCreateCommand` is required when consuming the published image directly. Set `DOCKER_MCP_SERVER` to a server identifier (e.g. `catalog://mcp/docker-mcp-catalog/paper-search`) to additionally register the baked docker-mcp profile pointing to that server.

**Prerequisite for `~/.claude.json`.** If the file does not exist on the host yet, create it before running the container — Docker will create a directory at that path otherwise, which Claude Code will reject:

```bash
touch ~/.claude.json
```

**Trade-off.** Mounting `~/.claude*` binds the container to your host machine's Claude profile. That is ideal for interactive daily development but undesirable for CI runners or shared environments. For those use cases, see the ephemeral pattern below.

### Auto-update claude between containers

Claude Code updates itself into `~/.local/share/claude`, which lives in the container's writable layer. The update dies with the container, and the next container starts again on the version baked into the image. 

Use this command to mount the runtime and plugin directories as named volumes and the updated binary and the marketplace clones carry over to every later container on the machine.

```bash
docker run -it --rm \
  -v "$PWD:/workspaces/$(basename "$PWD")" \
  -v sandbox-claude-runtime:/home/vscode/.local/share/claude \
  -v sandbox-claude-plugins:/home/vscode/.claude/plugins \
  -e CLAUDE_CODE_OAUTH_TOKEN \
  -e ANTHROPIC_API_KEY \
  -e CONTEXT7_API_KEY \
  -w "/workspaces/$(basename "$PWD")" \
  neolabhq/sandbox:latest \
  bash
```


---

## Volume mapping for projects

Mount your project directory under `/workspaces/` (the container's working directory):

```bash
-v "$PWD:/workspaces/$(basename "$PWD")"
-w "/workspaces/$(basename "$PWD")"
```

### Claude state (both files are needed for persistent mode)

```bash
-v "$HOME/.claude:/home/vscode/.claude"
-v "$HOME/.claude.json:/home/vscode/.claude.json"
```

`~/.claude/` contains credentials (`.credentials.json`), settings, statusline config, and session state.

`~/.claude.json` stores the onboarding completion flag (`hasCompletedOnboarding`), MCP server registrations, and project history. Without this file, Claude Code treats every container start as a first run and re-prompts for onboarding. Mount an empty file to suppress re-onboarding even if you do not need the history:

```bash
touch ~/.claude.json   # run once on the host if the file does not exist yet
```

### SSH keys and Git config (optional)

```bash
-v "$HOME/.ssh:/home/vscode/.ssh:ro"
-v "$HOME/.gitconfig:/home/vscode/.gitconfig:ro"
```

The `:ro` flag prevents the container from modifying your host keys or config.

### Shared Claude install (optional)

Two named volumes hold the Claude Code runtime and the plugin marketplace clones. Mounting them shares one install across every sandbox container on the machine instead of re-downloading it into each container's writable layer:

```bash
-v sandbox-claude-runtime:/home/vscode/.local/share/claude
-v sandbox-claude-plugins:/home/vscode/.claude/plugins
```

Devcontainer equivalent:

```jsonc
"mounts": [
  "source=sandbox-claude-runtime,target=/home/vscode/.local/share/claude,type=volume",
  "source=sandbox-claude-plugins,target=/home/vscode/.claude/plugins,type=volume"
]
```

The details:

- The volumes hold the `~/.local/share/claude/versions/*` binaries and the `~/.claude/plugins/marketplaces/` clones. Credentials (`~/.claude/.credentials.json`), session state, and project history (`~/.claude.json`) live outside them, so mounting them in the ephemeral/CI pattern leaves the container hermetic with respect to the host Claude profile.
- Every sandbox container on the machine then resolves to the same Claude Code binary and marketplace clone. Update the marketplace once and the update applies everywhere.
- Combined with the persistent `-v "$HOME/.claude:/home/vscode/.claude"` bind mount, the `sandbox-claude-plugins` volume mounts inside it at `/home/vscode/.claude/plugins`. Docker resolves mounts by path depth, so both apply, but the volume shadows the host's `~/.claude/plugins/` directory — plugin state becomes machine-shared rather than host-profile-bound.
- Docker seeds a named volume from the image once, while the volume is still empty; it never re-seeds a populated one. To pick up plugins added to `configure-claude.sh` in a later image, remove the volume so it re-seeds: `docker volume rm sandbox-claude-plugins`.

### Shared Claude instructions and sessions (optional)

Bind-mount selected parts of the host's `~/.claude/` to share your personal instructions and session history with every devcontainer, without sharing credentials or settings. Not needed if you already mount the whole `~/.claude` directory.

```jsonc
// Runs on the host: bind mounts fail if the source is missing.
"initializeCommand": "mkdir -p ~/.claude/rules ~/.claude/skills ~/.claude/agents ~/.claude/commands ~/.claude/projects && touch ~/.claude/CLAUDE.md",
"mounts": [
  "source=${localEnv:HOME}/.claude/CLAUDE.md,target=/home/vscode/.claude/CLAUDE.md,type=bind",
  "source=${localEnv:HOME}/.claude/rules,target=/home/vscode/.claude/rules,type=bind",
  "source=${localEnv:HOME}/.claude/skills,target=/home/vscode/.claude/skills,type=bind",
  "source=${localEnv:HOME}/.claude/agents,target=/home/vscode/.claude/agents,type=bind",
  "source=${localEnv:HOME}/.claude/commands,target=/home/vscode/.claude/commands,type=bind",
  "source=${localEnv:HOME}/.claude/projects,target=/home/vscode/.claude/projects,type=bind"
]
```

- `CLAUDE.md`, `rules/`, `skills/`, `agents/` and `commands/` hold your personal instructions. The mounts are writable, so an agent in any container can change what Claude follows on your host. Append `,readonly` to a mount to prevent that.
- `projects/` holds session transcripts and auto-memory, so they survive container removal. Every container can read the transcripts of all your projects.
- Sessions are keyed by working directory path, so projects mounted at the same container path share one history.
- A worktree with a different folder name has a different path, even on the same branch, so `claude --resume` doesn't list its old sessions. Press `Ctrl+A` in the session list to show all projects, or run `claude --resume <session-id>` from any folder.

---

## Mounting multiple project directories (optional)

Mount each project under a sibling path inside `/workspaces/`:

```bash
docker run -it --rm \
  -v "$HOME/code/project-a:/workspaces/project-a" \
  -v "$HOME/code/project-b:/workspaces/project-b" \
  -v "$HOME/code/shared-lib:/workspaces/shared-lib" \
  -v "$HOME/.claude:/home/vscode/.claude" \
  -v "$HOME/.claude.json:/home/vscode/.claude.json" \
  -e CLAUDE_CODE_OAUTH_TOKEN \
  -e ANTHROPIC_API_KEY \
  -e CONTEXT7_API_KEY \
  -w "/workspaces" \
  neolabhq/sandbox:latest \
  bash
```

**How it works:**

- Each project is isolated in its own sub-directory. Agents and LSPs locate project roots by walking up to the nearest `.git`, `pyproject.toml`, `go.mod`, `package.json`, etc., so siblings do not bleed into each other.
- Cross-project work is enabled because all projects share one container `PATH`, one `gh` auth session, and one Claude session — useful for cross-repository refactors or when `shared-lib` is a dependency of multiple projects.
- For read-only dependencies, add `:ro` to that specific volume: `-v "$HOME/code/shared-lib:/workspaces/shared-lib:ro"`.

**Entrypoint autodetection across multiple projects.** The entrypoint walks up from the container's working directory (`$PWD`). When you `cd` into a project that contains a `devbox.json`, `mise.toml`, `.mise.toml`, or `.tool-versions`, the entrypoint will activate the matching project shell on the next container start (or on a `docker exec` invocation). See the [Language version manager stack](#language-version-manager-stack-mise--nix--devbox) section for details.

**Trade-off.** A single shared container is convenient but reduces isolation: a runaway process in one project can affect the others. For full isolation, run a separate container per project, each with its own `~/.claude*` mounts.

---

## Within Git Worktree (optional)

Running the sandbox from inside a [git worktree](https://git-scm.com/docs/git-worktree) needs two extra mounts. A worktree's `.git` is not a real repository directory — it is a one-line *gitfile* holding an absolute host path to `<main-repo>/.git/worktrees/<id>`. That path does not exist inside the container, so git fails with `fatal: not a git repository: (null)`. A worktree holds no objects or refs of its own — they all live in the main repository's `.git` (the "common dir").

```bash
docker run -it --rm \
  -v "$PWD:/workspaces/$(basename "$PWD")" \
  -v "$(git rev-parse --path-format=absolute --git-common-dir):/git/common" \
  -e GIT_DIR="/git/common/worktrees/$(basename "$(git rev-parse --git-dir)")" \
  -e GIT_WORK_TREE="/workspaces/$(basename "$PWD")" \
  -e CLAUDE_CODE_OAUTH_TOKEN \
  -e ANTHROPIC_API_KEY \
  -e CONTEXT7_API_KEY \
  -w "/workspaces/$(basename "$PWD")" \
  neolabhq/sandbox:latest \
  bash
```

**What each flag does:**

| Flag | Purpose |
|------|---------|
| `-v "$(git rev-parse --path-format=absolute --git-common-dir):/git/common"` | Mounts the main repository's `.git` (the common dir, where all objects and refs actually live) into the container. Mounting just this directory is sufficient: the worktree's own admin directory lives *inside* the common dir, at `worktrees/<id>`, and its link back to the common dir is the relative string `../..` — so the mount works at any container path, and no shared parent directory between the repo and the worktree is required. |
| `-e GIT_DIR="/git/common/worktrees/<id>"` | Points git at this worktree's admin directory inside the mounted common dir, so it resolves the correct `HEAD`, index, and refs for this worktree. `GIT_COMMON_DIR` alone does not work — git also needs to know which worktree's admin directory applies. |
| `-e GIT_WORK_TREE="/workspaces/..."` | Points git at the checked-out files, since `GIT_DIR` no longer sits next to them once redirected into `/git/common`. |

**Trade-off.** `GIT_DIR` is global to the container's environment, so do not mount unrelated repositories into the same container — git inside them would resolve to this worktree's admin directory instead of their own.

This `docker run` flow itself writes nothing into your working tree. If this repository is also set up with the [devcontainer pattern below](#with-git-worktree-support), which does create a `.sandbox-gitcommon` symlink in the workspace folder, add that entry to `.gitignore`:

```gitignore
.sandbox-gitcommon
```

---

## Enviroment variables

### Passing CLAUDE_CODE_OAUTH_TOKEN

The primary authentication mechanism. When set, Claude Code skips the OAuth browser flow and uses the token directly.

Obtain a token on any machine where you are already logged in to Claude Code:

```bash
claude setup-token
```

Copy the printed token and store it in your shell environment (for example in `~/.bashrc` or `~/.zshrc`, or in a secrets manager):

```bash
export CLAUDE_CODE_OAUTH_TOKEN="sk-ant-..."
```

Pass it to the container with `-e CLAUDE_CODE_OAUTH_TOKEN` (no value needed on the right-hand side — Docker reads it from your current environment). Never hard-code the token value in a `docker run` command that may appear in shell history or logs.

### ANTHROPIC_API_KEY (alternative)

If you prefer API-key-based auth over OAuth, set `ANTHROPIC_API_KEY` instead. Claude Code accepts either. Pass it the same way:

```bash
-e ANTHROPIC_API_KEY
```

### CONTEXT7_API_KEY

When set, the container's entrypoint (`/opt/devcontainer/entrypoint.sh`) automatically registers the Context7 MCP server at container start:

```
claude mcp add --scope user --transport http context7 \
  https://mcp.context7.com/mcp \
  --header "CONTEXT7_API_KEY: <your-key>"
```

Obtain a key at [context7.com](https://context7.com). Without this key the entrypoint logs `"No MCP env vars detected; skipping MCP registration."` and continues — the rest of the image works normally.

### DOCKER_MCP_SERVER

When set to a Docker MCP catalog server identifier, the container's entrypoint (`/opt/devcontainer/entrypoint.sh`) automatically activates the baked docker-mcp CLI plugin at container start by running, in order:

```
docker mcp feature enable profiles
docker mcp catalog pull mcp/docker-mcp-catalog
docker mcp profile create --name dev-tools \
  --server "$DOCKER_MCP_SERVER" \
  --connect claude-code
```

Pass it the same way as the other secrets:

```bash
-e DOCKER_MCP_SERVER=catalog://mcp/docker-mcp-catalog/paper-search
```

The plugin binary is already installed in the image (`~/.docker/cli-plugins/docker-mcp`); this variable both gates whether the setup runs at startup and provides the server identifier that the `profile create` step binds the `dev-tools` profile to. Each command is best-effort: failures are logged with the `[entrypoint]` prefix and do not abort container startup. When this variable is unset the entrypoint logs `"No MCP env vars detected; skipping MCP registration."` (when `CONTEXT7_API_KEY` is also unset) and continues — the rest of the image works normally.

---

## Language Version Managment

The image ships three version management tools with distinct, non-overlapping roles.

### Tool roles

| Tool | Role | PATH position |
|------|------|---------------|
| `mise` | Language runtimes (Node, Python, Go, Java, Ruby, Rust, Zig, .NET) | `/usr/local/share/mise/shims` — first in PATH |
| `nix` | Reproducible system CLIs and libraries (pinned via nixpkgs commit) | `/home/vscode/.nix-profile/bin` |
| `devbox` | Per-project nix wrapper — consumes the same `/nix/store`; each repo provides its own `devbox.json` | exposes the project's nix profile on PATH when activated |

**Why three tools?** `mise` is purpose-built to replace `nvm`/`pyenv`/`goenv`/`sdkman` with a single CLI and a single `mise.toml`. Shim resolution works in non-interactive Docker shells without `mise activate`. `nix` owns reproducible system CLIs where a `devbox.lock` (nixpkgs commit hash) provides bit-for-bit reproducibility. `devbox` is exposed for per-project use; no image-wide `devbox.json` is shipped.

**What is NOT installed:** `nvm`, `pyenv`, `sdkman`, `rvm`, `rbenv` — these would re-introduce the manager fragmentation that `mise` is meant to eliminate. Use `mise` for all language version pinning.

### Image-global language defaults

The image-level defaults (set via `mise use --global`) resolve at build time. Exact resolved versions are recorded in the CI build summary; they are not pinned in the Dockerfile. 

### Language runtime autodetection

The image runs the same setup logic (`/opt/devcontainer/setup.sh`) from three triggers so autodetection works regardless of how you start the container: `docker run`, `devcontainer flow`, `docker exec`.

`setup.sh` automatically detects the following and apply only once in container:

- **Project runtimes** based on the presence of `devbox.json` / `mise.toml` / `.mise.toml` / `.tool-versions`, found by walking up from the working directory. `devbox.json` is checked first (runs `devbox install`), then the mise files (runs `mise install`). If no file is present, the image-global runtime versions apply.
- **MCP servers** based on the presence of the `CONTEXT7_API_KEY` and `DOCKER_MCP_SERVER` environment variables (delegated to `claude/install-mcp.sh`).

**Limitation.** Only the `ENTRYPOINT` path wraps your command in `mise exec --` / `devbox shell --`, and that only applies to PID 1. An interactive `docker exec` shell does not inherit that wrapper — it relies on the `mise` shims being first on `PATH` (so `node`, `python3`, `go`, `java` resolve through the project-pinned versions that `setup.sh` already installed). For `devbox`-pinned system CLIs, run `devbox shell` in the project directory to enter the project's nix profile.

#### Example project files

Override language versions for a specific project by dropping a `mise.toml` at the project root:

```toml
# mise.toml at the project root
[tools]
node = "20.11.0"
python = "3.12"
go = "1.22"

[env]
NODE_OPTIONS = "--max-old-space-size=4096"
```

Override system-level CLIs for a specific project by dropping a `devbox.json` at the project root:

```json
{
  "packages": [
    "pre-commit@latest",
    "lefthook@latest",
    "tree-sitter@latest"
  ],
  "shell": {
    "init_hook": ["pre-commit install --install-hooks"]
  }
}
```

**(e) Role boundary.** `mise` owns language runtimes in the project file just as it does at the image level: Node, Python, Go, Java, Ruby, Deno, Bun, etc. `devbox` owns system CLIs and libraries a project pins via nixpkgs. They compose cleanly because devbox's nix profile entries land on PATH before the mise shims when `devbox shell` activates, but the mise shims still resolve language binaries because devbox does not install Node, Python, Go, or Java by default.

---

## Using as a devcontainer

This section describes how to consume the published image as a devcontainer base in your own project. It is not a description of changes to this repo's `.devcontainer/` directory (which is preserved for local development of the sandbox itself).

### Quick setup

The [Quick Start](#using-devcontainer-fastest) configuration plus the [shared Claude install](#shared-claude-install-optional) volumes. The image already contains the `docker-outside-of-docker` feature, so the config needs no `features`.

`.devcontainer/devcontainer.json`:

```jsonc
{
  "name": "Agent Sandbox",
  "image": "neolabhq/sandbox:devcontainer-dod",
  "mounts": [
    "source=sandbox-claude-runtime,target=/home/vscode/.local/share/claude,type=volume",
    "source=sandbox-claude-plugins,target=/home/vscode/.claude/plugins,type=volume"
  ],
  "remoteUser": "vscode",
  "containerEnv": {
    "CLAUDE_CODE_OAUTH_TOKEN": "${localEnv:CLAUDE_CODE_OAUTH_TOKEN}",
    "ANTHROPIC_API_KEY": "${localEnv:ANTHROPIC_API_KEY}",
    "CONTEXT7_API_KEY": "${localEnv:CONTEXT7_API_KEY}"
  }
}
```

### Setup with Docker MCP

For projects that want MCP servers proxied from the host's [Docker MCP Catalog](https://docs.docker.com/ai/mcp-catalog-and-toolkit/), extend the quick-setup example with an explicit MCP catalog mount and the `DOCKER_MCP_SERVER` variable:

`.devcontainer/devcontainer.json`:

```jsonc
{
  "name": "Agent Sandbox",
  "image": "neolabhq/sandbox:devcontainer-dod",
  "mounts": [
    "source=${localEnv:HOME}/.docker/mcp,target=/home/vscode/.docker/mcp,type=bind,consistency=cached",
    "source=sandbox-claude-runtime,target=/home/vscode/.local/share/claude,type=volume",
    "source=sandbox-claude-plugins,target=/home/vscode/.claude/plugins,type=volume"
  ],
  "remoteUser": "vscode",
  "containerEnv": {
    "CLAUDE_CODE_OAUTH_TOKEN": "${localEnv:CLAUDE_CODE_OAUTH_TOKEN}",
    "CONTEXT7_API_KEY": "${localEnv:CONTEXT7_API_KEY}",
    "DOCKER_MCP_SERVER": "catalog://mcp/docker-mcp-catalog/paper-search"
  }
}
```

### With Git Worktree support

`devcontainer.json` `mounts` entries can only substitute variables — they cannot read a file — so the main repository's absolute path cannot be written directly into the config. The workaround: `initializeCommand` runs on the **host** before the container is created and creates a symlink inside the workspace folder pointing at the common dir; Docker's daemon resolves a symlink used as a bind-mount source on the host.

`.devcontainer/devcontainer.json`:

```jsonc
{
  "name": "Agent Sandbox",
  "image": "neolabhq/sandbox:devcontainer-dod",
  // Runs on the HOST before the container is created. Points .sandbox-gitcommon
  // at the main repository's .git directory (or this repo's own, when not a worktree).
  "initializeCommand": "bash -c 'ln -sfn \"$(git rev-parse --path-format=absolute --git-common-dir)\" .sandbox-gitcommon'",
  "mounts": [
    "source=${localWorkspaceFolder}/.sandbox-gitcommon,target=/git/common,type=bind",
    "source=sandbox-claude-runtime,target=/home/vscode/.local/share/claude,type=volume",
    "source=sandbox-claude-plugins,target=/home/vscode/.claude/plugins,type=volume"
  ],
	// Runs inside the container. Writes GIT_DIR and GIT_WORK_TREE into ~/.zshenv,
  // which zsh reads on every invocation; does nothing in a regular repository.
  "postStartCommand": "bash -c 'if [ -f .git ]; then id=$(basename \"$(sed \"s|^gitdir: ||\" .git)\"); if [ -d \"/git/common/worktrees/$id\" ]; then touch ~/.zshenv; sed -i \"/# >>> sandbox-worktree >>>/,/# <<< sandbox-worktree <<</d\" ~/.zshenv; printf \"# >>> sandbox-worktree >>>\\nexport GIT_DIR=/git/common/worktrees/%s\\nexport GIT_WORK_TREE=%s\\n# <<< sandbox-worktree <<<\\n\" \"$id\" \"$PWD\" >> ~/.zshenv; fi; fi'",
  "remoteUser": "vscode",
  "containerEnv": {
    "CLAUDE_CODE_OAUTH_TOKEN": "${localEnv:CLAUDE_CODE_OAUTH_TOKEN}",
    "ANTHROPIC_API_KEY": "${localEnv:ANTHROPIC_API_KEY}",
    "CONTEXT7_API_KEY": "${localEnv:CONTEXT7_API_KEY}"
  }
}
```

- **`initializeCommand`** runs on the host, before the container is created, and (re)creates `.sandbox-gitcommon` as a symlink to the repository's common dir. This also runs when using VS Code's "Reopen in Container", so the flow works from the IDE, not just the CLI.
- **`mounts`** bind-mounts `.sandbox-gitcommon` — resolved through the symlink by the Docker daemon on the host — to `/git/common` inside the container.
- **`postStartCommand`** runs inside the container on every start. When the workspace's `.git` is a worktree gitfile, it exports `GIT_DIR` and `GIT_WORK_TREE` into `~/.bashrc` so interactive shells resolve git correctly; in a regular repository it does nothing.

Add the symlink to `.gitignore`. It is created inside the working tree, so `git status` shows it as untracked — and if it were committed, it would point at one developer's absolute local path and be broken for everyone else:

```gitignore
.sandbox-gitcommon
```

**Warning.** This configuration only works when the workspace folder **is** a git repository, and — for a worktree — when its main repository is also present on the host. `initializeCommand` runs `git rev-parse`, which fails in a folder that is not a git repository: no symlink is created, the `mounts` source is then missing, and because devcontainer `mounts` entries are emitted as `--mount type=bind`, Docker **hard-errors and the container will not start** — unlike plain `docker run -v`, which silently creates a root-owned empty directory on the host when the source is missing. In a regular, non-worktree repository this is harmless: the symlink points at that repository's own `.git`, and `postStartCommand` does nothing.


### Customizable devcontainer setup

Use this setup when you need other [devcontainer features](https://containers.dev/features) or different feature options. This example adds Docker access to `:latest` through the `docker-outside-of-docker` feature:

`.devcontainer/devcontainer.json`:

```jsonc
{
  "name": "Agent Sandbox",
  "image": "neolabhq/sandbox:latest",
	"features": {
	  "ghcr.io/devcontainers/features/docker-outside-of-docker:1": {
		"moby": false
	  }
	},
  "remoteUser": "vscode",
  "containerEnv": {
    "CLAUDE_CODE_OAUTH_TOKEN": "${localEnv:CLAUDE_CODE_OAUTH_TOKEN}",
    "ANTHROPIC_API_KEY": "${localEnv:ANTHROPIC_API_KEY}",
    "CONTEXT7_API_KEY": "${localEnv:CONTEXT7_API_KEY}"
  }
}
```

**Trade-off.** With `features` in the config, on top of any image, the devcontainer CLI builds a separate `vsc-<project>-<hash>` image for each project. The first start takes longer, and every project adds its own layers on disk.

**Warning.** The CLI writes the resolved `containerEnv` values, including your tokens, into the images it builds. Never push `vsc-*` images to a registry.

### Good to know about `:devcontainer-dod`

**Plain `docker run`.** The Docker socket mount is stored in an image label that only devcontainer tools read. `docker run` ignores the label, so a container started that way gets no Docker socket.

**Linux hosts with a UID other than 1000.** The image turns off the CLI's user ID update, because that update builds an image per project. The container user `vscode` has UID 1000, so if `id -u` prints something else, you can get permission errors in the mounted project. In that case add `"updateRemoteUserUID": true` to your `devcontainer.json`. This brings back one build per project, and each build stores another copy of the home directory.

**Updating.** `devcontainer up` doesn't check for a newer image. Pull it, then recreate the container:

```bash
docker pull neolabhq/sandbox:devcontainer-dod
devcontainer up --workspace-folder . --remove-existing-container
```

**Removing old per-project images.** Images built before you switched stay on disk. List them, then remove the ones you no longer need:

```bash
docker image ls --filter 'reference=vsc-*'
docker image rm <image>
```

Docker refuses to remove an image that a container still uses, even a stopped one. Remove that container first.

## Using with Orca

You can run this sandbox image as a per-workspace devcontainer in [Orca](https://github.com/stablyai/orca). Each Orca workspace (git worktree) created with the devcontainer recipe gets its own container.

- **Agent isolation:** every workspace you create gets its own worktree and container.
- **Terminal tabs and agents:** every tab, agent, and chat you open in that workspace runs inside the same container. Opening a tab starts another shell in it.
- **Delete the workspace:** the destroy script removes the container. Your repository and the worktrees folder stay on your machine.

**Prerequisites.** The `.orca/` scripts run on your host, not in the container. `docker`, the [`devcontainer` CLI](https://github.com/devcontainers/cli), and `node` must be on the `PATH` of the Orca app.

### Step 1: Add `.devcontainer/devcontainer.json`

`.devcontainer/devcontainer.json`:

```jsonc
{
  "name": "Agent Sandbox (Orca)",
  "image": "neolabhq/sandbox:devcontainer-dod",
  "remoteUser": "vscode",

  // The repo is mounted at the same absolute path as on the host, so git paths
  // match on both sides.
  "workspaceMount": "source=${localWorkspaceFolder},target=${localWorkspaceFolder},type=bind",
  "workspaceFolder": "${localWorkspaceFolder}",
  // Runs on the host: bind mounts fail if the source is missing.
  "initializeCommand": "mkdir -p ~/.claude/rules ~/.claude/skills ~/.claude/agents ~/.claude/commands ~/.claude/projects && touch ~/.claude/CLAUDE.md",
  "mounts": [
    "source=sandbox-claude-runtime,target=/home/vscode/.local/share/claude,type=volume",
    "source=sandbox-claude-plugins,target=/home/vscode/.claude/plugins,type=volume",
    "source=${localEnv:HOME}/.claude/CLAUDE.md,target=/home/vscode/.claude/CLAUDE.md,type=bind",
    "source=${localEnv:HOME}/.claude/rules,target=/home/vscode/.claude/rules,type=bind",
    "source=${localEnv:HOME}/.claude/skills,target=/home/vscode/.claude/skills,type=bind",
    "source=${localEnv:HOME}/.claude/agents,target=/home/vscode/.claude/agents,type=bind",
    "source=${localEnv:HOME}/.claude/commands,target=/home/vscode/.claude/commands,type=bind",
    "source=${localEnv:HOME}/.claude/projects,target=/home/vscode/.claude/projects,type=bind"
  ],

  // Mount the worktrees folder (outside the repo) at the same path, and publish
  // the Orca server port on the host's loopback interface only.
  // The defaults let the container start outside Orca, where ORCA_* are unset.
  // -v bind-mounts an absolute path, but treats the default name as a named
  // volume, so no host folder is needed.
  "runArgs": [
    "-v", "${localEnv:ORCA_WORKTREES_DIR:sandbox-orca-worktrees}:${localEnv:ORCA_WORKTREES_DIR:/tmp/orca-worktrees}",
    "-p", "127.0.0.1:${localEnv:ORCA_SERVE_PORT:0}:${localEnv:ORCA_SERVE_PORT:6768}"
  ],

  "containerEnv": {
    "ORCA_SERVE_PORT": "${localEnv:ORCA_SERVE_PORT}",
    "ORCA_REPO_ROOT": "${localWorkspaceFolder}",
    "ORCA_WORKTREES_DIR": "${localEnv:ORCA_WORKTREES_DIR}",
    "CLAUDE_CODE_OAUTH_TOKEN": "${localEnv:CLAUDE_CODE_OAUTH_TOKEN}",
    "ANTHROPIC_API_KEY": "${localEnv:ANTHROPIC_API_KEY}",
    "CONTEXT7_API_KEY": "${localEnv:CONTEXT7_API_KEY}"
  }
}
```

The `.orca/` scripts set `ORCA_SERVE_PORT` and `ORCA_WORKTREES_DIR` before they run `devcontainer up`. By default, worktrees go to `<repo>-worktrees`; set `ORCA_WORKTREES_DIR` to an absolute path outside the repo to change that.

### Step 2: Add `orca.yaml`

`orca.yaml` at the repository root:

```yaml
environmentRecipes:
  - id: devcontainer
    name: Dev container (local)
    create: ./.orca/devcontainer-create.sh
    suspend: ./.orca/devcontainer-suspend.sh
    resume: ./.orca/devcontainer-resume.sh
    destroy: ./.orca/devcontainer-destroy.sh
    timeoutSeconds:
      create: 1800 # first image pull + Orca server download
      resume: 300
      destroy: 120
```

**Warning.** Orca reads `environmentRecipes` from the primary branch's checkout. Until `orca.yaml` and `.orca/` are merged into your main/master (default) branch, the recipe does not appear in Orca.

### Step 3: Copy the `.orca/` folder

Copy the [.orca/](https://github.com/NeoLabHQ/sandbox/tree/master/.orca) folder from this repository into the root of the repository where you set up the sandbox, keeping the mode bits so the `devcontainer-*.sh` scripts stay executable.

### Step 4: Start the workspace in Orca

1. **Turn on Cloud VM.** Go to **Settings → Experimental** and enable **Cloud VM**. While it is off, Orca hides the recipe options under **Run on** in the create worktree dialog. This feature is experimental in Orca.
2. **Create a new workspace (worktree).** In the create dialog, choose the **Dev container (local)** recipe under **Run on**.

### After a computer or Docker restart

Start the workspace's container, for example from Docker Desktop. The Orca server inside it starts by itself within a few seconds, and Orca reconnects to it.


---

## Rollback tags

Every successful CI build also publishes a tag suffixed with the commit SHA alongside the moving one:

```
neolabhq/sandbox:base-<sha>
neolabhq/sandbox:agents-<sha>
neolabhq/sandbox:latest-<sha>
neolabhq/sandbox:devcontainer-dod-<sha>
neolabhq/sandbox:universal-<sha>
neolabhq/sandbox:devops-<sha>
```

A rebuild of the same commit (the weekly run or a re-run) replaces its `-<sha>` tag once it succeeds, so to undo such a rebuild use the tag of an earlier commit. If a moving tag regresses — whether from a change in this repo or an upstream Microsoft rebuild flowing through the floating `base:trixie` pin — restore service by re-tagging the last known-good SHA variant back to the moving tag:

```bash
docker buildx imagetools create \
  -t neolabhq/sandbox:latest \
  neolabhq/sandbox:latest-<previous-good-sha>
```

This operation is atomic at the registry level and requires no rebuild. The same pattern applies to `:base`, `:agents`, `:devcontainer-dod`, `:universal`, and `:devops`.

`:devcontainer-dod-candidate` and `:devops-candidate` are CI staging tags: they hold the latest build before its check, which may have failed. Do not use them.

For an upstream Microsoft regression (the floating `base:trixie` tag rebuilt with a bad layer), the `build-base` CI job records the resolved upstream digest as an OCI annotation on `:base`. Emergency-pin `Dockerfile.base` to `mcr.microsoft.com/devcontainers/base:trixie@sha256:<last-good>` recorded there, then revert to the floating tag once upstream stabilizes.

---

## Tools included

### Languages

Language runtimes are managed by [`mise`](https://mise.jdx.dev) — a single Rust-based meta version manager that replaces `nvm`, `pyenv`, `goenv`, and `sdkman` with one CLI and one `mise.toml`. The `mise` shims directory is prepended to `PATH` so `node`, `python3`, `go`, `java` and `dotnet` resolve through `mise` first in any shell (interactive, non-interactive, `docker exec`, CI) without requiring `mise activate`.

| Image | Language | Manager | Default selector |
|-------|----------|---------|-----------------|
| `:base` and above | Node.js | `mise` | `node@lts` — current Node LTS at build time |
| `:base` and above | Python | `mise` | `python@latest` — current stable Python 3 at build time |
| `:base` and above | Go | `mise` | `go@latest` — current stable Go at build time |
| `:universal` only | Java | `mise` | `java@temurin-25` — current Eclipse Temurin 25 at build time |
| `:universal` only | Ruby | `mise` | `ruby@latest` — current stable Ruby at build time |
| `:universal` only | Rust | `mise` | `rust@latest` — current stable Rust at build time |
| `:universal` only | Zig | `mise` | `zig@latest` — current stable Zig at build time |
| `:universal` only | PHP | apt | Current stable PHP from Debian trixie's archive |
| `:universal` only | .NET SDK | Microsoft apt repo | Current LTS .NET SDK; verify at build time |

The exact resolved versions depend on when the image was built. 

### DevOps tools

Installed with Homebrew in `:devops` only. The exact versions depend on when the image was built.

| Tool | Purpose | Verify |
|------|---------|--------|
| [`k3d`](https://k3d.io) | Local Kubernetes clusters (k3s) in Docker | `k3d version` |
| `kubectl` | Kubernetes CLI | `kubectl version --client` |
| `helm` | Kubernetes package manager | `helm version` |
| `promtool` | Checks and tests Prometheus configuration and rules; the Prometheus server is removed | `promtool --version` |
| `luajit` | Lua 5.1, the dialect of Argo CD's health checks | `luajit -v` |

#### Local clusters

To use `neolabhq/sandbox:devops`, set it as the `image` in any devcontainer configuration on this page that uses `:devcontainer-dod`. The warning about Docker access above applies to it too. As with `:devcontainer-dod`, a plain `docker run` gets no Docker socket, so k3d has no daemon to use there.

```bash
promtool check rules rules.yaml   # the Prometheus server itself is not included
k3d cluster create dev
kubectl get nodes
```

k3d creates the cluster as containers on your host's Docker daemon, next to the sandbox rather than inside it. The cluster therefore keeps running after the sandbox is removed, until you run `k3d cluster delete dev`.

**If `kubectl` cannot reach the cluster.** The API server address that k3d writes to the kubeconfig is a host address, which is not always reachable from inside the sandbox. It worked unchanged when tested on Docker Desktop; other Docker setups were not tested. To bypass the host, connect the sandbox to the cluster's network and use the load balancer's name:

```bash
docker network connect k3d-dev "$(hostname)"
kubectl config set-cluster k3d-dev --server=https://k3d-dev-serverlb:6443
```

Disconnect before deleting the cluster, so that its network can be removed:

```bash
docker network disconnect k3d-dev "$(hostname)"
k3d cluster delete dev
```

### Version managers

| Tool | Purpose | Verify |
|------|---------|--------|
| `mise` | Language runtime version manager | `mise --version && mise current` |
| `nix` | Reproducible system CLI package manager | `nix --version && nix-env --version` |
| `devbox` | Per-project nix wrapper | `devbox version` |
| Homebrew (Linuxbrew) | Cross-cutting CLI tooling | `brew --version` |

### AI coding agents

| Agent | Command | Installed via |
|-------|---------|---------------|
| Claude Code | `claude` | Official `claude.ai/install.sh` installer |
| OpenCode | `opencode` | Official `opencode.ai/install` installer |
| Gemini CLI | `gemini` | `npm install -g @google/gemini-cli` (requires Node LTS) |
| Codex (OpenAI) | `codex` | `npm install -g @openai/codex` |

`pi` and `oh-my-pi` are planned additions. Install commands are deferred until upstream project sources are verified; the spec's CI build summary records their status.

### MCP servers

| Server | Transport | Registration |
|--------|-----------|-------------|
| Context7 | HTTP (`https://mcp.context7.com/mcp`) | Registered at container start by the entrypoint when `CONTEXT7_API_KEY` is set |
| codemap | Stdio (binary at `/usr/local/bin/codemap`) | Baked into `:agents`; feeds project structure context to agents |
| docker-mcp | CLI plugin (`~/.docker/cli-plugins/docker-mcp`) | Baked into `:agents`; activated at container start by the entrypoint when `DOCKER_MCP_SERVER` is set to a server identifier (e.g. `catalog://mcp/docker-mcp-catalog/paper-search`) |

### Language servers (LSPs)

| LSP | Language | Command | Verify | Image |
|-----|----------|---------|--------|-------|
| gopls | Go | `gopls` | `gopls version` | `:agents` and above |
| pyright | Python | `pyright` | `pyright --version` | `:agents` and above |
| jdtls (Eclipse JDT) | Java | `jdtls` | `jdtls --help` | `:universal` only — co-located with the Temurin JVM it needs to launch |
| typescript-language-server | TypeScript / JavaScript | `typescript-language-server` | `typescript-language-server --version` | `:agents` and above |

### Modern Unix tools

The `:base` image (and every image built on it) includes the agent-friendly subset of the [Modern Unix](https://github.com/ibraheemdev/modern-unix) project, installed from Debian apt. Debian's `batcat` and `fdfind` are symlinked to `bat` and `fd`. Interactive, TUI-only and purely visual tools from that list are intentionally left out. The default SessionStart hook in `claude/configure-claude.sh` tells Claude Code to prefer these tools over the defaults when they fit better.

| Tool | Replaces | Why it is better |
|------|----------|------------------|
| [`ripgrep`](https://github.com/BurntSushi/ripgrep) (`rg`) | `grep` | Recursive by default, respects `.gitignore`, and is much faster on large trees. |
| [`fd`](https://github.com/sharkdp/fd) | `find` | Simple syntax, ignores `.gitignore`d and hidden files by default, and is faster. |
| [`bat`](https://github.com/sharkdp/bat) | `cat` | Syntax highlighting, line numbers, and `--line-range` for reading part of a file. |
| [`eza`](https://github.com/eza-community/eza) | `ls` | Git status column, tree view (`--tree`), and clearer metadata. |
| [`sd`](https://github.com/chmln/sd) | `sed` (find and replace) | Plain `sd 'find' 'replace' file` syntax instead of `sed s///`, with `-F` for literal (non-regex) strings. |
| [`procs`](https://github.com/dalance/procs) | `ps` | Readable columns, keyword search across processes, and `--json` output. |
| [`hyperfine`](https://github.com/sharkdp/hyperfine) | `time` | Repeated runs with statistics, warmup, and JSON/Markdown export. |
| [`xh`](https://github.com/ducaale/xh) | `curl` (HTTP API calls) | Concise request syntax, JSON by default, and formatted responses. |


### Other tools

| Tool | Purpose |
|------|---------|
| `gh` | GitHub CLI |
| `jq` | JSON processor |
| `dvc` | Data version control |
| `yq` | YAML / JSON processor |
| `venom` | Integration test runner ([ovh/venom](https://github.com/ovh/venom)); latest release at build time, in `/opt/venom` |
| `bun` | Alternative JS runtime and package manager |
| `just` (`rust-just`) | Task runner |
| `git` | Version control |
| `build-essential` | C/C++ compiler toolchain (`gcc`, `g++`, `make`) |

