# syntax=docker/dockerfile:1.7

# ==================================================
# ETAPA 1: DEPENDENCIES
# ==================================================
# Fijada a versión exacta de parche para builds reproducibles (Hadolint DL3006/DL3007)
#    Si prefieres máxima reproducibilidad, usa el digest SHA:
#    FROM node:26.12.0-trixie-slim@sha256:<digest> AS dependencies
FROM node:26.12.0-trixie-slim AS dependencies

# SHELL definido también en esta etapa para consistencia y detección de fallos en pipes
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

WORKDIR /app

COPY package.json package-lock.json ./

RUN --mount=type=cache,target=/root/.npm \
    npm ci --omit=dev --no-audit --no-fund


# ==================================================
# ETAPA 2: PREPARE RUNTIME
# ==================================================
FROM node:26.12.0-trixie-slim AS runtime

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Preparar el sistema de archivos mínimo para Node.js
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates=20250419+deb13u1; \
    rm -rf /var/lib/apt/lists/*; \
    \
    ROOTFS=/rootfs; \
    mkdir -p "$ROOTFS/usr/local/bin" \
             "$ROOTFS/etc/ssl/certs" \
             "$ROOTFS/tmp"; \
    \
    cp /usr/local/bin/node "$ROOTFS/usr/local/bin/node"; \
    \
    ldd /usr/local/bin/node > /tmp/node-libs; \
    \
    awk '{ \
        if ($1 ~ /^\//) print $1; \
        if ($2 == "=>" && $3 ~ /^\//) print $3; \
    }' /tmp/node-libs \
    | sort -u \
    | while read -r lib; do \
        # Verificación de existencia antes de copiar (robustez ante enlaces rotos o rutas inválidas)
        if [ -f "$lib" ]; then \
            mkdir -p "$ROOTFS$(dirname "$lib")"; \
            cp -L "$lib" "$ROOTFS$lib"; \
        fi; \
    done; \
    \
    cp /etc/ssl/certs/ca-certificates.crt \
       "$ROOTFS/etc/ssl/certs/ca-certificates.crt"; \
    \
    chmod 1777 "$ROOTFS/tmp"


# ==================================================
# ETAPA 3: SCRATCH
# ==================================================
FROM scratch

ENV NODE_ENV=production \
    PORT=3006

WORKDIR /app

# Copiar Node.js y sus bibliotecas
COPY --from=runtime /rootfs/ /

# Copiar dependencias de producción
COPY --from=dependencies --chown=65532:65532 \
    /app/node_modules ./node_modules

# Copiar código fuente
COPY --chown=65532:65532 src/ ./src/

# Ejecutar como usuario no root
USER 65532:65532

EXPOSE 3006

ENTRYPOINT ["/usr/local/bin/node"]

CMD ["src/server.js"]