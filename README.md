# toolboxes

Small container images for debugging and remote development.

- `debug`: Standalone Debian-based Kubernetes/debug pod image with network diagnostics, Argo CD, kubectl, Git/Git LFS, SSH, file/search/archive tools, Python, SQLite, rsync, and rclone. Defaults to a root Bash shell in `/work`.
- `agents`: Dev container built on the debug image for remote agent harnesses; includes OpenCode 2 (`opencode2`), Codex CLI (`codex`), Claude Code (`claude`), Cloudflare CLI (`cf`), common CLI tools, Node, Go, and Rust.
- `dsh`: DeepSeek Harness by DeepSeek AI built on the agents container, prebundled with the [dsh-superagent-research prototype](#dsh-superagent-research-prototype).

Agent build recipes use Docker Buildx Bake to build `debug/Dockerfile` from the
current checkout and use its result as the `debug-base` context for
`agents/Dockerfile`, for each requested architecture. No pre-published debug
image is required. Standalone debug build/push recipes remain available.
Compilers, development headers, Python venv support, language toolchains,
and agent harnesses are added only in the agents image.

The agents image runs as `agent` (UID/GID `1000`) with home and working
directory `/home/agent`. This directory and the Rust toolchain directories
are writable by this user. Global npm installs and uv tools go
under `~/.local`, whose `bin` directory is on `PATH`.

Python includes `uv`/`uvx`, virtual environment support, development headers,
and the `python` alias. The image pins uv and verifies the official release
archive checksum for each architecture. The agents image also includes the Buf CLI for building
and managing Protocol Buffer schemas. Forgejo/Gitea command-line clients `fj`
and `tea` are pinned to release builds (tea verified against its official
checksum) for each architecture. Extra tools include `just`, `git-lfs`, `rsync`,
`rclone`, and `sqlite3`; Git LFS is enabled system-wide. The agents image includes
`age` and `age-keygen` for file encryption and key generation.

For host bind mounts, match the host user's IDs at build time with
`docker buildx bake agents --set agents.args.AGENT_UID=...
--set agents.args.AGENT_GID=... --set agents.tags=agents:local --load` (from the repository root) and ensure the mounted
workspace is writable by those IDs. Mounting a directory replaces its image
ownership; the container does not automatically change host file ownership.
Rust caches and toolchains live at `/usr/local/cargo` and `/usr/local/rustup`.

The image pins OpenCode 2, the Codex CLI, Claude Code, and Cloudflare's `cf`
CLI to explicit npm package versions. Node.js runs on the Node 26 LTS line.
The entrypoint defaults to `opencode2`, which runs
`opencode2 serve --hostname 0.0.0.0 --port 4096`. Arguments after the selector
are forwarded to the server; other commands are executed directly.

```sh
docker run --rm -p 127.0.0.1:4096:4096 agents:local opencode2
docker run --rm -it agents:local bash
```

To invoke the CLI without the server shortcut, override the entrypoint, for example
`docker run --rm --entrypoint opencode2 agents:local --version`.

## Headless Codex

Run this on the Docker host with `CODEX_API_KEY` supplied by your job's secret
store and the current directory set to a writable Git checkout.

```sh
docker run --rm --init -e CODEX_API_KEY \
  --mount "type=bind,source=$PWD,target=/workspace" --workdir /workspace \
  agents:local codex --ask-for-approval never exec --sandbox workspace-write --json \
  'Run the tests and summarize any failures.'
```

Use `-v codex-state:/home/agent/.codex` to keep Codex state between runs. An
orchestrator can also attach a JSON-RPC client to the container's standard input
and output.

```sh
docker run --rm --init -i agents:local codex app-server --listen stdio://
```

See the official [non-interactive mode](https://developers.openai.com/codex/noninteractive)
and [app-server protocol](https://developers.openai.com/codex/app-server) guides.

For managed remote control, sign in with your ChatGPT account using device
authentication and use the same Codex state volume for the foreground process.

```sh
docker run --rm -it -v codex-state:/home/agent/.codex \
  agents:local codex login --device-auth
docker run --rm --init -v codex-state:/home/agent/.codex \
  --mount "type=bind,source=$PWD,target=/workspace" --workdir /workspace \
  agents:local codex remote-control --no-daemon
```

The image includes Bubblewrap for Codex's Linux sandbox, plus `tmux`, `patch`,
CMake, and Ninja for development tasks. The host runtime must allow the user
namespaces and mounts needed by Bubblewrap for sandboxed command execution.
Check this on the Docker host with `docker run --rm --init agents:local codex
sandbox -- /usr/bin/true`. If Bubblewrap reports that it cannot create a new
namespace, adjust the container runtime's security profile to permit nested
user namespaces before running coding tasks.

## Building and testing

```sh
just setup                  # install Trivy if missing
just debug build-local      # local host-architecture image
just debug build            # multi-arch OCI archive: dist/debug.tar
just agents build-local     # local host-architecture image
just agents smoke           # verify tools and non-root development workflows
just agents scan            # scan the local agents image with Trivy
just agents build           # multi-arch OCI archive: dist/agents.tar
just dsh build-local        # local host-architecture image
just dsh smoke              # verify dsh and the dsh-superagent bundle
just dsh build              # multi-arch OCI archive: dist/dsh.tar
```

The dsh image builds on the agents image using the same Buildx Bake targets in
`docker-bake.hcl`: `dsh` takes the `agents` bake target as its base context, and
`agents` takes `debug`, so no pre-published image is required.

## DeepSeek Harness (`dsh`)

The `dsh` image adds [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness)
(`dsh` from the `@deepseek-ai/dsh` npm package) and the
[dsh-superagent research prototype](https://github.com/deepseek-ai/dsh-superagent-prototype)
to the agents image. It is a research scratchpad for the harness,
not a production service; DeepSeek Harness is a developer preview that ships
breaking changes.

Everything runs as the `agent` user. The entrypoint starts the harness Web UI on
port 3080, binding the container's primary interface IP — DeepSeek Harness
rejects wildcard `0.0.0.0` binds for security, and that IP is what a host port
mapping reaches:

```sh
# Web UI at http://127.0.0.1:3080, model + workspace configured in-session.
docker run --rm -p 127.0.0.1:3080:3080 dsh:local web

# Any other command runs directly, e.g. an interactive shell.
docker run --rm -it dsh:local bash
```

State lives under `/home/agent/.dsh` (the `web` profile auto-initializes on
first use). Mount it as a volume to keep sessions across runs. The server signs
the session with a per-boot token: the entrypoint prints the tokenized URL
(`http://<container-ip>:3080/?token=...`) to the container log — open it mapped
to the host port. A model provider must be configured in **Settings → Models**
before sessions can run.

Contents beyond the agents base:

- `dsh` CLI (`@deepseek-ai/dsh@0.2.1-rc.3`) and `pnpm`, pinned to versions that
  satisfy the prototype's `engines`.
- `tmux`, required by the prototype's service scripts, comes from the agents
  base along with `git`, `gh`, `git-lfs`, `python3`, and Node.js.
- The dsh-superagent bundle built at
  [`/opt/dsh-superagent`](https://github.com/deepseek-ai/dsh-superagent-prototype/tree/8c32a9dc5d72c033816c6a8110b37f40cf94fba4),
  pinned to commit `8c32a9dc`.

### dsh-superagent research prototype

dsh-superagent is a research project, not an official DeepSeek product, and it
is a *proactive agent for one GitHub repository*: it listens to GitHub (and
optionally Feishu), turns requests from allowed accounts into work items, and
executes each in its own agent session/directory, delivering e.g. a pull request
back in the original conversation. It needs a model provider (same as `dsh
web`), a dedicated GitHub account for the agent, and an allowed-account list.
Read [`/opt/dsh-superagent/SETUP.md`](https://github.com/deepseek-ai/dsh-superagent-prototype/blob/main/SETUP.md)
and `docs/006-deployment.md` for the full flow.

To initialize the first time:

```sh
docker run --rm -it -v dsh-home:/home/agent dsh:local bash
# inside the container, as agent:
superagent-init          # create the `superagent` profile, link the bundle, apply config
dsh --profile superagent # start it; panel on http://127.0.0.1:3082
```

`superagent-init` copies `examples/profile.cordis.patch.yml` with the
`stateDir` placeholder filled in (`~/.dsh/state/superagent` by default; override
with `DSH_SUPERAGENT_STATE_DIR`). It refuses to run twice so it never replaces
an existing profile. After that, configure the GitHub Source (repository +
agent CLI), the allowed-list Policy, and the executor through the panel or its
Management API (`http://127.0.0.1:<port>/orchestrator/api/` with
`x-orchestrator-request: 1`), as documented in `docs/006-deployment.md`.

To try it from an allowed account: comment `@<agent login> <request>` on an
Issue; a Ticket appears on the overview within about a minute.

## Security scanning

Security scanning requires [Trivy](https://trivy.dev/docs/latest/getting-started/installation/)
on the host. `just setup` skips installation when Trivy is on `PATH`, otherwise
uses Homebrew on macOS. On Linux it uses APT (Debian/Ubuntu) or DNF/YUM
(RPM-based distributions) with Trivy’s official signed package repository,
using `sudo` unless already running as root. Unsupported package managers
produce an error with a link to manual installation instructions. Run `just agents build-local` before scanning the default
`agents:local` image, or supply a registry image explicitly:

```sh
just agents scan ghcr.io/dacbd/toolboxes/agents:latest
SCAN_SEVERITY=UNKNOWN,LOW,MEDIUM,HIGH,CRITICAL just agents scan
SCAN_TABLE_MODE=summary,detailed just agents scan # include individual findings
```

The scan checks OS/application vulnerabilities and embedded secrets, prints
a compact summary without progress bars or informational logs, and exits nonzero for findings at the selected severities
(`HIGH,CRITICAL` by default), including vulnerabilities without a fix.
Trivy needs registry/database access on the first scan. Scanning is an
optional manual recipe. CI builds and pushes the multi-platform debug, agents,
and dsh images and smoke-tests the agents image on amd64 and arm64.
