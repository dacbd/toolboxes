# syntax=docker/dockerfile:1

# Node 24 LTS build stage: deepseek-harness master and the dsh-superagent bundle
# build cleanly on modern Node. The final image keeps the agents base's Node 22,
# which still satisfies the bundle's engines.dsh/node range (^22.19.0 || >=24).
# The full node:24 image (buildpack-deps based) already ships git and
# ca-certificates, so no apt-get is needed in this stage (the Debian bookworm
# mirrors are unreliable through some proxies, and this stage does not need them).
FROM node:24 AS superagent-build

ARG SUPERAGENT_TAG=8c32a9dc5d72c033816c6a8110b37f40cf94fba4

RUN npm install -g pnpm@11.7.0

RUN git clone --quiet https://github.com/deepseek-ai/dsh-superagent-prototype.git /out/dsh-superagent \
    && cd /out/dsh-superagent \
    && git checkout --quiet "${SUPERAGENT_TAG}"

RUN cd /out/dsh-superagent \
    && pnpm install --frozen-lockfile \
    && pnpm build

# Final image: DeepSeek Harness on top of the agents container.
FROM agents

USER root

ARG DSH_VERSION=0.2.1-rc.3

LABEL org.opencontainers.image.title="dsh" \
      org.opencontainers.image.description="DeepSeek Harness image built on the agents container" \
      org.opencontainers.image.source="https://github.com/dacbd/toolboxes"

# tmux is required by the dsh-superagent service scripts. git, git-lfs, gh,
# python3 and Node 22 already ship in the agents base.
RUN apt-get update \
    && apt-get install -y --no-install-recommends tmux \
    && rm -rf /var/lib/apt/lists/*

# Install the DeepSeek Harness CLI and pnpm (dsh plugin management forwards to
# pnpm in the profile directory). --force overwrites the corepack shims the
# agents base leaves at /usr/local/bin/pnpm with the pinned real pnpm.
# --allow-scripts opts the shipped native deps (node-pty, koffi,
# dsh-subprocess-local spawn helper, protobufjs, @google/genai) out of npm's
# default script blocking; without their install scripts the native binaries
# would be missing at runtime.
RUN npm install -g --force \
      --allow-scripts=@deepseek-ai/dsh-subprocess-local,koffi,node-pty,@google/genai,protobufjs \
      --prefix /usr/local "pnpm@11.7.0" "@deepseek-ai/dsh@${DSH_VERSION}"

# The dsh-superagent research prototype: a proactive GitHub-repo coding agent
# packaged as a DSH bundle. Owned by the agent user so its service scripts can
# write .artifacts/ (logs, control files); runtime state stays under ~/.dsh.
COPY --chown=agent:agent --from=superagent-build /out/dsh-superagent /opt/dsh-superagent

COPY --chmod=755 entrypoint.sh superagent-init.sh /usr/local/bin/

EXPOSE 3080 3082

USER agent
WORKDIR /home/agent

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["web"]
