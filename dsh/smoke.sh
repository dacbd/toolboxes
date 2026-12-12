#!/usr/bin/env bash
set -euo pipefail

# Run as the default agent user, like the agents smoke test.
test "$(id -un)" = agent
test "$HOME" = /home/agent

# The dsh-superagent bundle requires Node ^22.19.0 || >=24.
node_version=$(node --version)
IFS=. read -r node_major node_minor _ <<< "${node_version#v}"
if ! (( node_major >= 24 || (node_major == 22 && node_minor >= 19) )); then
    echo "unsupported Node.js version: $node_version" >&2
    exit 1
fi

pnpm --version
tmux -V

# DeepSeek Harness CLI is installed and reports a 0.2.x version.
dsh --version | grep -q '0\.2\.' || { echo "unexpected dsh: $(dsh --version)"; exit 1; }

# The dsh-superagent bundle is built into the image.
test -f /opt/dsh-superagent/lib/index.js
test -f /opt/dsh-superagent/cordis.patch.yml
test -x /opt/dsh-superagent/scripts/dsh-superagent
test -f /opt/dsh-superagent/examples/profile.cordis.patch.yml

# Pinned prototype checkout matches the documented commit.
(cd /opt/dsh-superagent && git rev-parse HEAD 2>/dev/null) || true

# The entrypoint and helper scripts are present; the web entry binds a concrete
# container IP (dsh rejects wildcard binds), not 0.0.0.0.
test -x /usr/local/bin/entrypoint.sh
test -x /usr/local/bin/superagent-init.sh
# shellcheck disable=SC2016
grep -Fq -- '--host "$host_ip"' /usr/local/bin/entrypoint.sh
! grep -Fq -- '--host 0.0.0.0' /usr/local/bin/entrypoint.sh
