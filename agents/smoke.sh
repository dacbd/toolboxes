#!/usr/bin/env bash
set -euo pipefail

test "$(id -un)" = agent
test "$(id -u)" -ne 0
test "$HOME" = /home/agent
for dir in "$HOME" "$HOME/.codex" "$CARGO_HOME" "$RUSTUP_HOME"; do
    test -w "$dir"
done
for tool in age age-keygen opencode2 codex claude cf node npm npx corepack go rustc cargo rustfmt rust-analyzer buf git git-lfs gh kubectl curl jq rg fd python python3 uv uvx just fj tea rsync rclone sqlite3 bwrap cmake ninja patch tmux; do
    command -v "$tool" >/dev/null || { echo "missing $tool"; exit 1; }
done
opencode2 --version
opencode2 serve --help
codex --version
codex exec --help
codex remote-control --help
claude --version
cf --version
node --version
npm --version
go version
rustc --version
cargo --version
rustfmt --version
rust-analyzer --version
for component in clippy rustfmt rust-src rust-analyzer; do
    rustup component list --installed | grep -E "^${component}(-|$)"
done
uv --version
just --version
buf --version
git lfs version
fj version
tea --version
rclone version
rsync --version
test "$(sqlite3 :memory: 'select 1;')" = 1

scratch=$(mktemp -d "$HOME/smoke.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
cd "$scratch"

# Initialize the headless Codex transport without credentials or a model call.
timeout 30s python3 - <<'PY'
import json
import subprocess

with subprocess.Popen(
    ["codex", "app-server", "--listen", "stdio://"],
    stdin=subprocess.PIPE,
    stdout=subprocess.PIPE,
    text=True,
) as server:
    request = {
        "method": "initialize",
        "id": 0,
        "params": {"clientInfo": {"name": "toolboxes_smoke", "version": "1"}},
    }
    print(json.dumps(request), file=server.stdin, flush=True)
    response = json.loads(server.stdout.readline())
    assert response.get("id") == 0 and "result" in response, response
    print('{"method":"initialized","params":{}}', file=server.stdin, flush=True)
    server.stdin.close()
    assert server.wait(timeout=5) == 0
PY

# Verify encryption and decryption as the agent user.
age-keygen -o age-key.txt
age-keygen -y age-key.txt > age-recipient.txt
printf 'agent encryption smoke\n' > age-plain.txt
age -R age-recipient.txt -o age-encrypted.txt age-plain.txt
age -d -i age-key.txt -o age-decrypted.txt age-encrypted.txt
cmp age-plain.txt age-decrypted.txt

# Exercise package installation without depending on registry access.
mkdir node-package
echo '{"name":"agent-smoke","version":"1.0.0","bin":{"agent-smoke":"cli.js"}}' > node-package/package.json
printf '#!/usr/bin/env node\nconsole.log("ok");\n' > node-package/cli.js
chmod +x node-package/cli.js
npm install --global --offline --ignore-scripts --no-audit --no-fund ./node-package
test "$(agent-smoke)" = ok
npm uninstall --global --ignore-scripts --no-audit --no-fund agent-smoke

python -m venv python-env
python-env/bin/python -m pip --version
uv venv --offline --python /usr/bin/python3 uv-env
uv-env/bin/python -c 'import ssl, sqlite3'
read -r -a python_includes <<< "$(python3-config --includes)"
printf '#include <Python.h>\n' | cc -x c -fsyntax-only "${python_includes[@]}" -

printf 'package main\nfunc main() {}\n' > main.go
go build -o go-smoke main.go
./go-smoke
cargo new --quiet --vcs none rust-smoke
cargo fmt --all --manifest-path rust-smoke/Cargo.toml -- --check
cargo build --offline --manifest-path rust-smoke/Cargo.toml
cargo clippy --offline --manifest-path rust-smoke/Cargo.toml -- -D warnings
./rust-smoke/target/debug/rust-smoke
printf 'default:\n    @echo ok\n' > justfile
test "$(just)" = ok
