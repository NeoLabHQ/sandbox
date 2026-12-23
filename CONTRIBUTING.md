# Development


## Building locally

The image chain is `Dockerfile.base` → `Dockerfile.agents` → `Dockerfile`. Each layer must be built before the next can reference it.

```bash
# 1. Build the base image
docker build -f Dockerfile.base -t neolabhq/sandbox:base .

# 2. Build the agents image (references :base by default via ARG)
docker build -f Dockerfile.agents -t neolabhq/sandbox:agents .

# 3. Build the final image (references :agents by default via ARG)
docker build -f Dockerfile -t neolabhq/sandbox:latest .
```

`neolabhq/sandbox:devcontainer-dod` is built on top of `:latest` from
`devcontainer-dod/devcontainer.json` with the
[devcontainer CLI](https://github.com/devcontainers/cli). Use the version pinned
as `DEVCONTAINER_CLI_VERSION` in `.github/workflows/publish.yaml`:

```bash
# 4. Build the devcontainer image (set FINAL_IMAGE to build from another image than :latest)
devcontainer build --workspace-folder . \
  --config devcontainer-dod/devcontainer.json \
  --frozen-lockfile \
  --image-name neolabhq/sandbox:devcontainer-dod

# Check that `devcontainer up` runs it without building a per-project image
./devcontainer-dod/check-image.sh neolabhq/sandbox:devcontainer-dod
```

The feature version is pinned in `devcontainer-dod/devcontainer-lock.json`. To
move to the newest release of that major version, run
`devcontainer upgrade --workspace-folder . --config devcontainer-dod/devcontainer.json`.

`neolabhq/sandbox:devops` is built on top of `:devcontainer-dod` (step 4):

```bash
# 5. Build the devops image
docker build -f Dockerfile.devops -t neolabhq/sandbox:devops .

# Check that it still behaves like :devcontainer-dod
./devcontainer-dod/check-image.sh neolabhq/sandbox:devops
```

To pass a custom base image (e.g., a locally-built variant):

```bash
docker build -f Dockerfile.agents \
  --build-arg BASE_IMAGE=neolabhq/sandbox:base \
  -t neolabhq/sandbox:agents .

docker build -f Dockerfile \
  --build-arg AGENTS_IMAGE=neolabhq/sandbox:agents \
  -t neolabhq/sandbox:latest .
```

The `:agents` layer installs the `docker-mcp` CLI plugin from the upstream
`docker/mcp-gateway` release tarball. By default it resolves the newest
published release at build time; pin or roll back with a build arg:

```bash
docker build -f Dockerfile.agents \
  --build-arg DOCKER_MCP_VERSION=v0.43.3 \
  -t neolabhq/sandbox:agents .
```

For multi-arch builds (requires `docker buildx`):

```bash
docker buildx build --platform linux/amd64,linux/arm64 \
  -f Dockerfile.base \
  -t neolabhq/sandbox:base \
  --push .
```

The CI workflow (`.github/workflows/docker-publish.yml`) runs vulnerability scanning with Trivy before pushing any image. When building locally, you can run a quick scan with:

```bash
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
  aquasec/trivy:latest image neolabhq/sandbox:latest
```
