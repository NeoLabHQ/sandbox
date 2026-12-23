---
title: Publish prebuilt devcontainer-dod image and switch devcontainer setups to it
---

## Initial User Prompt

Current sandbox setup is very file system consuming, when it loads it unpacks image to .docker/desktop/vms/0 and it uses around 10Gb per container
Proposed potential cause is fact that devcontainer up builds different image with different hash with same features and from same base image each time
One agent proposed this solution, run research agent to use docs to verify it:
Have every project use the exact same image (biggest win). The CLI builds a vsc-<project>-<hash> image for each project whenever the config has features, or when it changes the container user's ID to match yours. That user-ID change is on by default: on Linux, if containerUser or remoteUser is set, the user's UID/GID is updated to match your local user. Defaults to true. If that step changes file ownership in a big home folder, each project gets its own near-full copy.
Two ways to stop it:

Simplest: your image already has vscode as UID 1000. Add "updateRemoteUserUID": false and move what the features install into your Dockerfile. With no features and no user-ID change, devcontainer up should run neolabhq/sandbox as-is and build nothing per project.
Or prebuild once: run devcontainer build --image-name neolabhq/sandbox:orca with the features, and have every project's config use "image": "neolabhq/sandbox:orca" with no features. All projects then share one prebuilt image. The dev container docs recommend pre-building images with the tools you need rather than building one each time you open a project
- Does it helps? 
- if so, what changes should be done in docker image and devocintainer/orca instructions setup to make it work? If i get it correctly, we may need build and publish new sandbox:devcontainer-dod image with backed-in docker-outside-of-docker feature during ci

Follow-up, after comparing approaches:

Let's go with approach one. Docker access should go in a separate devcontainer-dod tag. + In README move the existing section for devcontainer down as customaizable devcontainer setup and in Quick Start describe how to use this devcontainer-dod, as the fastest option.
Also let's update the existing devcontainer.json and Orca setup if needed so it will use this new tag from the start.

### Requirements

#### Goal

`devcontainer up` runs `neolabhq/sandbox:devcontainer-dod` as-is and builds no `vsc-*` image, for any project that uses the recommended config.

#### Decisions made by the user

- Build the image in CI with `devcontainer build` and the official docker-outside-of-docker feature (approach one).
- Docker access goes in a separate `:devcontainer-dod` tag, not in `:latest`.
- Build only from `:latest`. No universal variant.
- Ship the image, configs and README in one PR. New devcontainers for this repo fail to start between the merge and the end of the CI publish; this is accepted.

#### Background from research

Read in devcontainers/cli v0.93.0 source:

- `devcontainer up` builds an image when the config has `features`, or when `updateRemoteUserUID` applies. The UID update is on by default on Linux, and builds a `-uid` image even when the UID already matches.
- With only `image`, no `features` and the UID update off, the original image is used without a build.
- `devcontainer build` stores feature and config metadata in the `devcontainer.metadata` label. For docker-outside-of-docker this includes the `docker.sock` bind mount, the `docker-init.sh` entrypoint and `securityOpt`, so consumers don't need a `features` block.
- `runArgs` and `workspaceMount` are not stored in the label.
- Resolved `containerEnv` values are written into the built image as `ENV`.

Measured on one Docker Desktop daemon with two projects on the same base: the per-project images shared all layers except the feature layer, so the second project's build added about 250MB, not 10GB. The user attributes the growth to the per-project builds. This task removes those builds; the effect on the reported 10GB is unproven and should be measured after rollout.

#### Image and CI

- Add a dedicated build config for the image, separate from this repo's own `.devcontainer/devcontainer.json`. It contains:
  - the docker-outside-of-docker feature with `moby: false`, pinned with a lockfile
  - `remoteUser: vscode`
  - `updateRemoteUserUID: false`
- The build config must not contain `containerEnv` secrets, host-specific mounts or project-specific settings.
- Add a job to `.github/workflows/publish.yaml` that runs after `build-final` and builds from the exact `:latest` digest that job produced.
- Publish `:devcontainer-dod` and the immutable `:devcontainer-dod-<sha>` for `linux/amd64` and `linux/arm64`.
- Follow the existing jobs: Trivy scan, SBOM and build summary. Pin the devcontainer CLI version.
- Preserve the existing `postStartCommand` (`/opt/devcontainer/setup.sh`) metadata from `:latest`.

#### CI check before publishing

Using an amd64 build of the image and a minimal config with only `image`, run `devcontainer up` and fail the job if:

- a `vsc-*` image was created
- `docker version` can't reach the daemon as `vscode` inside the container
- `setup.sh` did not run
- the image's `ENV` or history contains a credential variable (`CLAUDE_CODE_OAUTH_TOKEN`, `ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN`, `CONTEXT7_API_KEY`)

#### This repo's devcontainer and Orca

- `.devcontainer/devcontainer.json`: use `neolabhq/sandbox:devcontainer-dod` and remove `features`. Remove `devcontainer-lock.json` if nothing uses it any more.
- Keep the Orca mounts, `runArgs`, `workspaceMount` and `containerEnv` unchanged.
- Leave `.orca/` scripts and `orca.yaml` unchanged unless a concrete need is found.

#### README and CONTRIBUTING

- Quick Start: present `:devcontainer-dod` as the fastest option, with a minimal config that has no `features`.
- Move the existing `features`-based devcontainer section down as "Customizable devcontainer setup". Explain that adding `features` makes the CLI build an image per project.
- Switch the Docker MCP, git worktree and Orca examples to the new tag and remove their `features`.
- Add the tag to the image variants table and the rollback tags list, and correct the number of published images.
- State that `:devcontainer-dod` gives agents access to the host's Docker daemon, which effectively means control of the host.
- State that plain `docker run` ignores the label, so it gets no Docker socket.
- Explain that Linux users whose UID isn't 1000 can set `updateRemoteUserUID: true`, which brings back one build per project.
- Warn that `containerEnv` values are written into images built by the CLI, so `vsc-*` images must not be pushed.
- Document how to update (`docker pull`) and how to remove old, unused `vsc-*` images.
- CONTRIBUTING: add the local build command for the new image.

#### To verify during planning

- `updateRemoteUserUID: false` in the image label is honoured by `devcontainer up`. If not, add it to every documented config.
- How to pass the `:latest` digest into the build config.
- How to get the pushed digest, SBOM and provenance, since the CLI is not `docker/build-push-action`.
- Multi-arch build time under QEMU.

#### Out of scope

- A universal variant.
- Changing how `:base`, `:agents`, `:latest` or `:universal` are built.
- Sharing caches or toolchains between containers.

## Description

// Will be filled in future stages by business analyst
