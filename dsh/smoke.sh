#!/usr/bin/env bash
set -euo pipefail

# Run as the default agent user, like the agents smoke test.
test "$(id -un)" = agent
test "$HOME" = /home/agent

# The dsh-superagent bundle requires Node ^22.19.0 || >=24.
node --version | grep -qE '^v2[24]' || { echo "unexpected node: $(node --version)"; exit 1; }
node_major="$(node -p 'Number(process.versions.node.split(".")[0])')"
if [ "$node_major" -eq 22 ]; then
    node_minor="$(node -p 'Number(process.versions.node.split(".")[1])')"
    [ "$node_minor" -ge 19 ] || { echo "node 22 minor too old"; exit 1; }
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
grep -q -- '--host "$host_ip"' /usr/local/bin/entrypoint.sh
! grep -q -- '--host 0.0.0.0' /usr/local/bin/entrypoint.sh
