# Image for the headless agent lab: Claude Code only, run as the non-root user "node".
FROM node:24-bookworm-slim
ENV DISABLE_AUTOUPDATER=1
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git ripgrep \
 && rm -rf /var/lib/apt/lists/*
RUN npm install -g @anthropic-ai/claude-code@2.1.348
USER node
WORKDIR /work
