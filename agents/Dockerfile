# syntax=docker/dockerfile:1

FROM node:26.15.1-trixie-slim AS node-toolchain
FROM golang:1.27.5-trixie AS go-toolchain
FROM rust:1.100.1-slim-trixie AS rust-toolchain
RUN rustup component add clippy rustfmt rust-src rust-analyzer

FROM debian:trixie-slim AS uv-toolchain
ARG UV_VERSION=0.14.0
ARG TARGETARCH
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl tar \
    && rm -rf /var/lib/apt/lists/*
RUN set -eux; \
    case "${TARGETARCH}" in \
        amd64) uv_arch=x86_64; uv_sha256=5ef099434875a9c9178db4c6d058b829f9b0619aaf9258ee38dec848acc216b9 ;; \
        arm64) uv_arch=aarch64; uv_sha256=8c02faed8eca1fba99194a9ee56c4795ff78d894bb28559cc2898257d7a88fef ;; \
        *) echo "unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    uv_archive="uv-${uv_arch}-unknown-linux-gnu.tar.gz"; \
    curl -fsSL "https://releases.astral.sh/github/uv/releases/download/${UV_VERSION}/${uv_archive}" -o "/tmp/${uv_archive}"; \
    echo "${uv_sha256}  /tmp/${uv_archive}" | sha256sum -c -; \
    mkdir -p /out; \
    tar -xzf "/tmp/${uv_archive}" -C /tmp; \
    install -m 755 "/tmp/uv-${uv_arch}-unknown-linux-gnu/uv" /out/uv; \
    install -m 755 "/tmp/uv-${uv_arch}-unknown-linux-gnu/uvx" /out/uvx; \
    rm -rf "/tmp/${uv_archive}" "/tmp/uv-${uv_arch}-unknown-linux-gnu"

FROM debug-base AS just-tool
ARG JUST_VERSION=1.60.0
ARG TARGETARCH
RUN set -eux; \
    case "${TARGETARCH}" in \
        amd64) just_arch=x86_64; just_sha256=c8f0c3c43a4ad4061857a491dce23427f2828f24cff2ebb6dd8d8024ba79a131 ;; \
        arm64) just_arch=aarch64; just_sha256=0f87f3faa0b6de4316e75e599543d9011476299702015191ad085870466125ca ;; \
        *) echo "unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    just_archive="just-${JUST_VERSION}-${just_arch}-unknown-linux-musl.tar.gz"; \
    curl -fsSL "https://github.com/casey/just/releases/download/${JUST_VERSION}/${just_archive}" -o /tmp/just.tar.gz; \
    echo "${just_sha256}  /tmp/just.tar.gz" | sha256sum -c -; \
    tar -xzf /tmp/just.tar.gz -C /usr/local/bin just; \
    rm /tmp/just.tar.gz

# Use the debug base, which already provides curl and CA certificates.
FROM debug-base AS buf-tool
ARG BUF_VERSION=1.76.0
ARG TARGETARCH
RUN set -eux; \
    case "${TARGETARCH}" in \
        amd64) buf_arch=x86_64 ;; \
        arm64) buf_arch=aarch64 ;; \
        *) echo "unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    curl -fsSL "https://github.com/bufbuild/buf/releases/download/v${BUF_VERSION}/buf-Linux-${buf_arch}" -o /usr/local/bin/buf; \
    chmod 755 /usr/local/bin/buf

FROM debug-base AS fj-tool
ARG FJ_VERSION=0.7.0
ARG TARGETARCH
RUN set -eux; \
    case "${TARGETARCH}" in \
        amd64) fj_arch=x86_64 ;; \
        arm64) fj_arch=aarch64 ;; \
        *) echo "unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    curl -fsSL --retry 3 --retry-all-errors --connect-timeout 15 --max-time 120 \
        "https://codeberg.org/forgejo-contrib/forgejo-cli/releases/download/v${FJ_VERSION}/forgejo-cli-${fj_arch}-linux.tar.gz" -o /tmp/fj.tar.gz; \
    tar -xzf /tmp/fj.tar.gz -C /usr/local/bin; \
    chmod 755 /usr/local/bin/fj; \
    rm -f /tmp/fj.tar.gz

FROM debug-base AS tea-tool
ARG TEA_VERSION=0.16.0
ARG TARGETARCH
RUN set -eux; \
    case "${TARGETARCH}" in \
        amd64) tea_sha256=9c142c8a0b31485eea2387031c1c404f12b7141075eb4ffbd7ced49441590636 ;; \
        arm64) tea_sha256=0e14a036322eeb1fc55e266acafeb8490e523ed99f9232034ae74861e2339879 ;; \
        *) echo "unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    curl -fsSL "https://gitea.com/gitea/tea/releases/download/v${TEA_VERSION}/tea-${TEA_VERSION}-linux-${TARGETARCH}" -o /usr/local/bin/tea; \
    echo "${tea_sha256}  /usr/local/bin/tea" | sha256sum -c -; \
    chmod 755 /usr/local/bin/tea

# Supplied by the debug target in docker-bake.hcl.
FROM debug-base

ARG AGENT_UID=1000
ARG AGENT_GID=1000
ARG NPM_VERSION=12.2.3
ARG COREPACK_VERSION=0.37.0
ARG OPENCODE_VERSION=2.6.7
ARG CODEX_VERSION=0.180.0
ARG CLAUDE_CODE_VERSION=2.1.357
ARG CF_VERSION=1.4.0

RUN groupadd --gid "${AGENT_GID}" agent \
    && useradd --uid "${AGENT_UID}" --gid "${AGENT_GID}" --create-home --shell /bin/bash agent

LABEL org.opencontainers.image.title="agents" \
      org.opencontainers.image.description="Debian-based remote agent development container" \
      org.opencontainers.image.source="https://github.com/dacbd/toolboxes"

ENV DEBIAN_FRONTEND=noninteractive \
    NODE_ENV=development \
    RUSTUP_HOME=/usr/local/rustup \
    CARGO_HOME=/usr/local/cargo \
    HOME=/home/agent \
    NPM_CONFIG_PREFIX=/home/agent/.local \
    PATH=/home/agent/.local/bin:/usr/local/go/bin:/usr/local/cargo/bin:$PATH

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

COPY --from=node-toolchain /usr/local/bin/node /usr/local/bin/node
COPY --from=node-toolchain /usr/local/include/node /usr/local/include/node
COPY --from=node-toolchain /usr/local/lib/node_modules /usr/local/lib/node_modules
COPY --from=go-toolchain /usr/local/go /usr/local/go
COPY --from=rust-toolchain --chown=agent:agent /usr/local/cargo /usr/local/cargo
COPY --from=rust-toolchain --chown=agent:agent /usr/local/rustup /usr/local/rustup
COPY --from=uv-toolchain /out/uv /out/uvx /usr/local/bin/
COPY --from=just-tool /usr/local/bin/just /usr/local/bin/just
COPY --from=buf-tool /usr/local/bin/buf /usr/local/bin/buf
COPY --from=fj-tool /usr/local/bin/fj /usr/local/bin/fj
COPY --from=tea-tool /usr/local/bin/tea /usr/local/bin/tea

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        age \
        bubblewrap \
        build-essential \
        cmake \
        libatomic1 \
        libssl-dev \
        libstdc++6 \
        ninja-build \
        patch \
        pkg-config \
        python3-dev \
        python3-venv \
        tmux \
    && ln -sf /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -sf /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx \
    && npm install -g --prefix /usr/local "npm@${NPM_VERSION}" "corepack@${COREPACK_VERSION}" \
    && npm install -g --prefix /usr/local \
        --allow-scripts=@opencode/cli,@anthropic-ai/claude-code \
        "@opencode/cli@${OPENCODE_VERSION}" "@openai/codex@${CODEX_VERSION}" "@anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}" "cf@${CF_VERSION}" \
    && corepack enable \
    && npm cache clean --force \
    && rm -rf /var/lib/apt/lists/*

RUN ln -sf /usr/local/go/bin/go /usr/local/bin/go \
    && ln -sf /usr/local/go/bin/gofmt /usr/local/bin/gofmt \
    && for tool in cargo cargo-clippy cargo-fmt clippy-driver rust-analyzer rustc rustdoc rustfmt rustup; do \
        ln -sf "/usr/local/cargo/bin/${tool}" "/usr/local/bin/${tool}"; \
    done

RUN mkdir -p /home/agent/.local/bin /home/agent/.cache /home/agent/.codex \
    && chown -R agent:agent /home/agent

COPY --chmod=755 entrypoint.sh /usr/local/bin/entrypoint.sh

USER agent
WORKDIR /home/agent

EXPOSE 4096

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["opencode2"]
