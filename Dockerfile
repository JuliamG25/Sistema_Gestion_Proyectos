# Dockerfile para aplicación Astro con MongoDB
FROM node:20-alpine AS base

# Instalar dependencias solo cuando sea necesario
FROM base AS deps
WORKDIR /app

# Copiar archivos de dependencias
COPY package.json package-lock.json ./
RUN npm ci

# Construir la aplicación
FROM base AS builder
WORKDIR /app

# Copiar dependencias instaladas
COPY --from=deps /app/node_modules ./node_modules
COPY . .

# Construir la aplicación
ENV NODE_ENV=production
RUN npm run build
# Modificar el entry point para evitar que el adapter inicie su servidor automáticamente
RUN sed -i 's/serverEntrypointModule\[_start\](_manifest, _args);/\/\/ serverEntrypointModule[_start](_manifest, _args); \/\/ Deshabilitado para usar servidor personalizado/' dist/server/entry.mjs || echo "No se pudo modificar entry.mjs"

# Imagen de producción
FROM base AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV PORT=4321

# Crear usuario no root
RUN addgroup --system --gid 1001 nodejs
RUN adduser --system --uid 1001 astro

# Copiar archivos necesarios
COPY --from=builder --chown=astro:nodejs /app/dist ./dist
COPY --from=builder --chown=astro:nodejs /app/public ./public
COPY --from=builder --chown=astro:nodejs /app/package.json ./package.json
COPY --from=builder --chown=astro:nodejs /app/node_modules ./node_modules
# Copiar archivos fuente necesarios para el seed
COPY --from=builder --chown=astro:nodejs /app/src ./src
COPY --from=builder --chown=astro:nodejs /app/tsconfig.json ./tsconfig.json
# Copiar wrapper del servidor
COPY --from=builder --chown=astro:nodejs /app/src/server-wrapper.js ./dist/server-wrapper.js

# Instalar netcat para healthcheck y copiar script
USER root
RUN apk add --no-cache netcat-openbsd
COPY --from=builder --chown=astro:nodejs /app/docker-entrypoint.sh /app/docker-entrypoint.sh
RUN chmod +x /app/docker-entrypoint.sh
USER astro

# Exponer puerto
EXPOSE 4321

# Comando para iniciar la aplicación
# Ejecutar seed si está configurado (solo si la BD está vacía) y luego iniciar el servidor
CMD ["sh", "-c", "if [ \"$RUN_SEED\" = \"true\" ]; then echo '🌱 Verificando seed...' && npm run seed || echo '⚠️ Seed ya ejecutado o error'; fi && echo '🚀 Iniciando servidor...' && node dist/server-wrapper.js"]
