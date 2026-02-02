# Manual de Despliegue — Gestión de Proyectos FESC

Guía para desplegar la aplicación **FESC Project Management** (Astro + MongoDB) en local, producción con Docker y GitLab CI/CD.

---

## 1. Requisitos previos

| Herramienta | Versión | Uso |
|-------------|---------|-----|
| **Docker** | 20.10+ | Contenedores |
| **Docker Compose** | 2.0+ | App + MongoDB |
| **Git** | 2.x | Repositorio |

Docker Desktop incluye Engine y Compose. En Linux: [Docker](https://docs.docker.com/engine/install/) + [Compose](https://docs.docker.com/compose/install/).

---

## 2. Despliegue local con Docker

```bash
git clone <url-repositorio>
cd Gestion_Proyectos-2
```

Opcional: `cp .env.example .env` y editar variables.

```bash
docker-compose up -d
docker-compose logs -f app
```

App en **http://localhost:4321**.

**Seed manual (opcional):**
```bash
docker-compose --profile seed-only run --rm seed
```

**Comandos útiles:**
```bash
docker-compose down              # Detener
docker-compose down -v           # Detener + borrar volúmenes
docker-compose build --no-cache  # Reconstruir
docker-compose exec app sh       # Shell en app
```

---

## 3. Variables de entorno

Crear `.env` en la raíz (junto a `docker-compose.yml`).

| Variable | Descripción | Default |
|----------|-------------|---------|
| `PORT` | Puerto app | `4321` |
| `MONGODB_URI` | MongoDB | `mongodb://mongodb:27017/fesc-proyectos` |
| `JWT_SECRET` | Clave JWT (**cambiar en prod**) | `your-super-secret-jwt-key...` |
| `JWT_EXPIRE` | Caducidad token | `7d` |
| `CORS_ORIGIN` | Origen CORS | `http://localhost:4321` |
| `APP_URL` | URL base | `http://localhost:4321` |
| `RUN_SEED` | Ejecutar seed al iniciar | `true` |
| `SMTP_*` | Correo (ver sección 6) | — |

En producción: `JWT_SECRET` seguro, `CORS_ORIGIN` y `APP_URL` con tu dominio.

---

## 4. Despliegue en producción (servidor)

1. Clonar en el servidor y crear `.env` de producción.
2. Ajustar como mínimo: `JWT_SECRET`, `CORS_ORIGIN`, `APP_URL`. Opcional: `RUN_SEED=false`, SMTP.
3. Levantar:
   ```bash
   docker-compose up -d
   ```

**Proxy inverso (Nginx):** Proxy pass a `http://127.0.0.1:4321`. HTTPS con Let's Encrypt u otro. Asegurar que `CORS_ORIGIN` y `APP_URL` usen la URL pública.

**Imagen desde GitLab Registry:** Definir `image: registry.gitlab.com/tu-grupo/Gestion_Proyectos-2:latest` para el servicio `app` (sin `build`) y hacer `docker-compose up -d`.

---

## 5. GitLab CI/CD

`.gitlab-ci.yml` hace **build** de la imagen y **push** al GitLab Container Registry en `main`, `master` y `develop`.

**Variables en GitLab:** Settings → CI/CD → Variables. Suele bastar con `CI_REGISTRY_USER` y `CI_REGISTRY_PASSWORD` (o las equivalentes de tu registro).

La etapa **deploy** está comentada. Puedes activarla y añadir SSH + `docker pull` + `docker-compose up -d` para despliegue automático.

---

## 6. Configuración de correo (SMTP)

Sin SMTP la app funciona pero no envía correos.

- **Gmail (dev):** Contraseña de aplicación, `SMTP_HOST=smtp.gmail.com`, `SMTP_PORT=587`.
- **Producción:** SendGrid (`smtp.sendgrid.net`), Mailgun (`smtp.mailgun.org`), Amazon SES, etc.

Comprobar en contenedor: `docker-compose exec app env | grep SMTP`. Tras cambiar `.env`: `docker-compose down && docker-compose up -d`.

---

## 7. Credenciales de prueba (tras seed)

| Rol | Email | Contraseña |
|-----|--------|------------|
| Admin | `carlos.rodriguez@fesc.edu.co` | `demo123` |
| Líder | `maria.garcia@fesc.edu.co` | `demo123` |
| Dev | `juan.perez@fesc.edu.co` | `demo123` |
| Dev | `ana.martinez@fesc.edu.co` | `demo123` |

No usar en producción; cambiar o eliminar usuarios de prueba.

---

## 8. Actualización sin perder datos

**⚠️ IMPORTANTE:** Al actualizar en producción, NO uses `docker-compose down -v` (elimina volúmenes).

### Actualizar solo la aplicación (recomendado):
```bash
docker-compose stop app
docker-compose up -d --build app
```

### Actualizar todo preservando datos:
```bash
# 1. Hacer backup (recomendado)
docker-compose exec mongodb mongodump --out=/tmp/backup
docker cp fesc-mongodb:/tmp/backup ./mongodb-backup-$(date +%Y%m%d)

# 2. Actualizar SIN eliminar volúmenes
docker-compose down  # NO usar -v
docker-compose up -d --build

# 3. Verificar datos
docker-compose exec mongodb mongosh fesc-proyectos --eval "db.users.countDocuments()"
```

Ver guía completa en `ACTUALIZACION-HOSTINGER.md`.

---

## 9. Solución de problemas

- **MongoDB no conecta:** `docker-compose logs mongodb`, `docker-compose restart mongodb`. Revisar `MONGODB_URI`.
- **App no arranca / 502:** `docker-compose logs -f app`. Verificar `HOST=0.0.0.0` y puerto en proxy.
- **Puerto 4321 ocupado:** En `docker-compose.yml`, `ports: "3000:4321"`.
- **Seed no corre:** `docker-compose --profile seed-only run --rm seed` y logs de `seed`.
- **Correos no se envían:** Verificar `SMTP_*` en contenedor y logs; usar contraseña de aplicación o SMTP profesional.
- **Datos perdidos tras actualizar:** Ver `ACTUALIZACION-HOSTINGER.md` para proceso seguro de actualización.
- **Reconstruir todo (CUIDADO):** `docker-compose down -v`, `docker-compose build --no-cache`, `docker-compose up -d` (⚠️ elimina datos).

---

## Resumen

| Entorno | Acción |
|---------|--------|
| Local | `docker-compose up -d` |
| Producción | `.env` con `JWT_SECRET`, `APP_URL`, `CORS_ORIGIN` → `docker-compose up -d` |
| GitLab CI | Push a `main`/`master`/`develop` → build y push de imagen |

Más detalles en `README-DOCKER.md`.
