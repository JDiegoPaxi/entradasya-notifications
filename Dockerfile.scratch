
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

USER root

# Asegurar que existan los certificados CA
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*

RUN mkdir -p \
    /rootfs/usr/local/bin \
    /rootfs/etc/ssl/certs \
    /rootfs/tmp

# Copiar Node.js
RUN cp /usr/local/bin/node /rootfs/usr/local/bin/node

# Mostrar bibliotecas necesarias
RUN ldd /usr/local/bin/node

# Extraer y copiar bibliotecas compartidas
RUN ldd /usr/local/bin/node \
    | awk '$2 == "=>" && $3 ~ /^\// {print $3} $1 ~ /^\// {print $1}' \
    | sort -u \
    | while read -r lib; do \
        echo "Copiando biblioteca: $lib"; \
        mkdir -p "/rootfs$(dirname "$lib")"; \
        cp -L "$lib" "/rootfs$lib" || exit 1; \
    done

# Copiar certificados
RUN test -f /etc/ssl/certs/ca-certificates.crt \
    && cp /etc/ssl/certs/ca-certificates.crt \
       /rootfs/etc/ssl/certs/ca-certificates.crt

RUN chmod 1777 /rootfs/tmp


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
