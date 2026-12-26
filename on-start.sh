#!/usr/bin/env bash
# Runs on EVERY container start in the devcontainer flow, including a plain
# `docker start` or a restart of the Docker daemon, where nothing else of ours
# runs: the devcontainer CLI replaces the image ENTRYPOINT, and it runs
# postStartCommand only from `devcontainer up`.
#
# Wired in as `entrypoint` in the image's devcontainer.metadata label, so the
# CLI calls it from PID 1 before its sleep loop. It must therefore return at
# once and never fail.

# Fix the docker-outside-of-docker feature before its own entrypoint, which the
# CLI runs after this one, starts the Docker socket proxy. The Docker CLI closes
# its sending side right after a request, and socat then drops the connection
# after 0.5 s without output: `docker exec` loses the output and reports success.
# Remove once the pinned feature has https://github.com/devcontainers/features/pull/1762
docker_init=/usr/local/share/docker-init.sh
if grep -q 'socat UNIX-LISTEN' "$docker_init" 2>/dev/null; then
  sudo -n sed -i 's/socat UNIX-LISTEN/socat -t 31536000 UNIX-LISTEN/' "$docker_init" \
    || echo "[on-start] could not patch $docker_init" >&2
fi

# Launch the optional per-container hook in the background. .orca/lib.sh installs
# one to start the Orca server again.
hook="$HOME/.config/sandbox/on-start.sh"
if [ -x "$hook" ]; then
  setsid bash -lc 'exec "$0"' "$hook" </dev/null >/tmp/sandbox-on-start.log 2>&1 &
fi
exit 0
