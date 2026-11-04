#!/bin/sh
# First-time setup for dsh-superagent inside this image. Follows the prototype's
# docs/006-deployment.md Install section. Run it once as the agent user; then
# still configure a model provider, the agent GitHub account, and the Policy
# through the panel/Management API. See /opt/dsh-superagent/SETUP.md and
# /opt/dsh-superagent/docs/006-deployment.md.
set -eu

checkout=/opt/dsh-superagent
state_dir="${DSH_SUPERAGENT_STATE_DIR:-$HOME/.dsh/state/superagent}"
profile_dir="$HOME/.dsh/profiles/superagent"

command -v dsh >/dev/null || { echo "dsh not found on PATH" >&2; exit 1; }
[ -f "$checkout/lib/index.js" ] || { echo "bundle not built at $checkout" >&2; exit 1; }

if [ -d "$profile_dir" ]; then
    echo "profile already exists at $profile_dir; refusing to replace it" >&2
    exit 1
fi

# Create the superagent profile from the DeepSeek Harness Web template.
dsh superagent --from-default-profile web --dump-config > /dev/null

# Install this checkout as the profile's bundle.
dsh plugin --profile superagent add "link:$checkout"

# Apply the machine configuration template with the state directory filled in.
mkdir -p "$(dirname "$state_dir")"
sed "s#<absolute path, for example /home/me/.dsh/state/superagent>#$state_dir#" \
    "$checkout/examples/profile.cordis.patch.yml" \
    > "$profile_dir/cordis.patch.yml"

echo "dsh-superagent initialized."
echo "Start it with: dsh --profile superagent"
echo "Then configure model, GitHub source, and policy in the panel/Management API."
echo "See /opt/dsh-superagent/SETUP.md and /opt/dsh-superagent/docs/006-deployment.md."
