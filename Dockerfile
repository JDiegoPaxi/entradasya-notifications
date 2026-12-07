
# syntax=docker/dockerfile:1.7

# ==================================================
# ETAPA 1: DEPENDENCIES
# ==================================================
FROM node:26-trixie-slim AS dependencies

WORKDIR /app

COPY package.json package-lock.json ./

RUN --mount=type=cache,target=/root/.npm \
    npm ci --omit=dev --no-audit --no-fund


# ==================================================
# ETAPA 2: PREPARE RUNTIME
# ==================================================
FROM node:26-trixie-slim AS runtime

# Bash permite utilizar pipefail
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN set -eux; \
    ROOTFS=/rootfs; \
    mkdir -p "$ROOTFS/usr/local/bin" \
             "$ROOTFS/etc/ssl/certs" \
             "$ROOTFS/tmp"; \
    cp /usr/local/bin/node "$ROOTFS/usr/local/bin/node"; \
    ldd /usr/local/bin/node > /tmp/node-libs; \
    cat /tmp/node-libs; \
    awk '{ \
        if ($1 ~ /^\//) print $1; \
        if ($2 == "=>" && $3 ~ /^\//) print $3; \
    }' /tmp/node-libs \
    | sort -u \
    | while read -r lib; do \
        echo "Copiando biblioteca: $lib"; \
        mkdir -p "$ROOTFS$(dirname "$lib")"; \
        cp -L "$lib" "$ROOTFS$lib"; \
    done; \
    test -f /etc/ssl/certs/ca-certificates.crt; \
    cp /etc/ssl/certs/ca-certificates.crt \
       "$ROOTFS/etc/ssl/certs/ca-certificates.crt"; \
    chmod 1777 "$ROOTFS/tmp"


# ==================================================
# ETAPA 3: SCRATCH
# ==================================================
FROM scratch

ENV NODE_ENV=production \
    PORT=3006

WORKDIR /app

COPY --from=runtime /rootfs/ /

COPY --from=dependencies --chown=65532:65532 \
    /app/node_modules ./node_modules

COPY --chown=65532:65532 src/ ./src/

USER 65532:65532

EXPOSE 3006

ENTRYPOINT ["/usr/local/bin/node"]

CMD ["src/server.js"]