# Guía de Actualización en Hostinger sin Perder Datos

## ⚠️ Problema Común

Cuando actualizas Docker en Hostinger usando comandos como `docker-compose down` y luego `docker-compose up -d`, el contenedor de MongoDB se recrea y puede perder los datos si no se preserva el volumen correctamente.

## ✅ Solución: Actualizar sin Perder Datos

### Método 1: Actualizar solo la aplicación (RECOMENDADO)

Si solo necesitas actualizar la aplicación (no MongoDB), usa este método:

```bash
# 1. Detener solo el contenedor de la app (NO MongoDB)
docker-compose stop app

# 2. Reconstruir y levantar solo la app
docker-compose up -d --build app

# 3. Ver logs para verificar que todo funciona
docker-compose logs -f app
```

**Ventaja:** MongoDB sigue corriendo y no pierde datos.

---

### Método 2: Actualizar todo preservando volúmenes

Si necesitas actualizar ambos servicios:

```bash
# 1. Verificar que el volumen existe
docker volume ls | grep mongodb_data

# 2. Hacer backup del volumen (OPCIONAL pero recomendado)
docker run --rm -v gestion_proyectos-2_mongodb_data:/data -v $(pwd):/backup alpine tar czf /backup/mongodb-backup-$(date +%Y%m%d).tar.gz /data

# 3. Actualizar SIN eliminar volúmenes (IMPORTANTE: NO usar -v)
docker-compose down

# 4. Reconstruir y levantar
docker-compose up -d --build

# 5. Verificar que MongoDB tiene los datos
docker-compose exec mongodb mongosh --eval "db.getCollectionNames()"
```

**⚠️ IMPORTANTE:** 
- **NUNCA** uses `docker-compose down -v` (el flag `-v` elimina los volúmenes)
- **NUNCA** uses `docker volume rm` antes de verificar que tienes un backup

---

### Método 3: Usar volumen nombrado explícito (MÁS SEGURO)

Modifica el `docker-compose.yml` para usar un nombre de volumen explícito:

```yaml
volumes:
  mongodb_data:
    name: fesc_mongodb_data  # Nombre explícito
    driver: local
```

Luego actualiza:

```bash
docker-compose down
docker-compose up -d --build
```

**Ventaja:** El volumen tiene un nombre fijo y es más fácil de gestionar.

---

## 🔍 Verificar que los Datos Persisten

Después de actualizar, verifica que los datos siguen ahí:

```bash
# Ver usuarios en la base de datos
docker-compose exec mongodb mongosh fesc-proyectos --eval "db.users.countDocuments()"

# Ver proyectos
docker-compose exec mongodb mongosh fesc-proyectos --eval "db.projects.countDocuments()"

# Ver tareas
docker-compose exec mongodb mongosh fesc-proyectos --eval "db.tasks.countDocuments()"
```

Si los conteos son 0, significa que se perdieron los datos.

---

## 💾 Backup Manual (Recomendado antes de actualizar)

```bash
# Crear backup del volumen
docker run --rm \
  -v gestion_proyectos-2_mongodb_data:/data \
  -v $(pwd):/backup \
  alpine tar czf /backup/mongodb-backup-$(date +%Y%m%d-%H%M%S).tar.gz -C /data .

# O usando mongodump (más confiable)
docker-compose exec mongodb mongodump --out=/tmp/backup
docker cp fesc-mongodb:/tmp/backup ./mongodb-backup-$(date +%Y%m%d)
```

---

## 🔄 Restaurar desde Backup

Si perdiste los datos, puedes restaurar:

```bash
# Método 1: Desde tar.gz
docker run --rm \
  -v gestion_proyectos-2_mongodb_data:/data \
  -v $(pwd):/backup \
  alpine tar xzf /backup/mongodb-backup-YYYYMMDD.tar.gz -C /data

# Método 2: Desde mongodump
docker cp ./mongodb-backup-YYYYMMDD fesc-mongodb:/tmp/restore
docker-compose exec mongodb mongorestore /tmp/restore
```

---

## 📋 Comandos Seguros para Hostinger

### Actualizar solo código (sin tocar MongoDB):
```bash
docker-compose stop app
docker-compose up -d --build app
```

### Reiniciar servicios (preserva datos):
```bash
docker-compose restart
```

### Ver estado de volúmenes:
```bash
docker volume ls
docker volume inspect gestion_proyectos-2_mongodb_data
```

### Ver logs de MongoDB:
```bash
docker-compose logs -f mongodb
```

---

## ⚠️ Comandos que DEBES EVITAR

❌ **NO uses estos comandos:**
```bash
docker-compose down -v          # Elimina volúmenes
docker volume rm mongodb_data   # Elimina el volumen
docker-compose down && docker-compose up -d --force-recreate  # Puede recrear volúmenes
```

---

## 🎯 Resumen: Proceso Seguro de Actualización

1. **Hacer backup** (opcional pero recomendado)
2. **Detener solo la app**: `docker-compose stop app`
3. **Reconstruir y levantar la app**: `docker-compose up -d --build app`
4. **Verificar logs**: `docker-compose logs -f app`
5. **Verificar datos**: `docker-compose exec mongodb mongosh fesc-proyectos --eval "db.users.countDocuments()"`

Si todo está bien, los datos deberían persistir. Si necesitas actualizar MongoDB también, usa el Método 2 con backup previo.
