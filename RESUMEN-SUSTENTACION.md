# Resumen del Proyecto – Sistema de Gestión de Proyectos FESC

**Documento para sustentación**

---

## 1. Descripción general

Sistema web de **gestión de proyectos** para la FESC (Fundación de Educación Superior de Comfanorte). Permite administrar proyectos, tareas (con Kanban y Backlog), reuniones, usuarios, notificaciones y calendario, con control de acceso por roles (**administrador**, **líder**, **desarrollador**).

---

## 2. Stack tecnológico

| Capa | Tecnología |
|------|------------|
| **Frontend** | Astro 4, React 19, Tailwind CSS, Radix UI, Zustand |
| **Backend** | Astro API Routes (Node.js), adaptador `@astrojs/node` |
| **Base de datos** | MongoDB 7 + Mongoose 8 |
| **Auth** | JWT (jsonwebtoken), bcryptjs, cookies HttpOnly |
| **Validación** | Zod, React Hook Form |
| **Despliegue** | Docker, Docker Compose |

---

## 3. Arquitectura

### 3.1 Modelo general

```
┌─────────────────────────────────────────────────────────────────┐
│                        CLIENTE (navegador)                       │
│  Astro (SSR) + React Islands + Tailwind + Zustand + API Client   │
└───────────────────────────────┬─────────────────────────────────┘
                                │ HTTP / REST (fetch + JWT)
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│                     SERVIDOR (Astro Node)                        │
│  Middleware (auth) → API Routes → Auth/Authorize → Mongoose      │
└───────────────────────────────┬─────────────────────────────────┘
                                │
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│                         MongoDB                                  │
│  Users, Projects, Tasks, Comments, Meetings, Notifications       │
└─────────────────────────────────────────────────────────────────┘
```

- **Monolito**: frontend y API en la misma app Astro (`output: 'server'`).
- **Islands**: Astro para páginas estáticas/SSR; React solo donde hace falta interactividad (formularios, Kanban, etc.) mediante `client:load`.
- **API REST**: endpoints bajo `/api/*` que consumen el cliente HTTP y el store.

### 3.2 Flujo de una petición

1. Usuario hace una acción en la UI (p. ej. Kanban, formularios).
2. Componente React usa **Zustand** (`useAppStore`) o **API client** (`apiClient`).
3. `apiClient` envía `fetch` a `/api/...` con `Authorization: Bearer <token>`.
4. **Middleware** de Astro protege rutas (ej. `/dashboard/usuarios` solo admin/líder).
5. Cada **API Route** llama a `connectDB()`, luego `authenticate(context)` y, si aplica, `authorize` / `isProjectMember` / `isProjectLeader`.
6. Se accede a MongoDB vía **Mongoose**, se serializa la respuesta y se devuelve JSON.

---

## 4. Base de datos (MongoDB + Mongoose)

### 4.1 Motor y conexión

- **MongoDB** como base de datos principal.
- **Mongoose** como ODM.
- Conexión centralizada en `src/lib/config/database.ts` (`connectDB()`), con manejo de reconexión y estados (`readyState`).
- URI por entorno: `MONGODB_URI` (por defecto `mongodb://localhost:27017/fesc-proyectos`).

### 4.2 Modelos y relaciones

| Modelo | Colección | Descripción breve |
|--------|-----------|-------------------|
| **User** | `users` | Usuarios (nombre, email, password hasheado, rol, avatar). |
| **Project** | `projects` | Proyectos con `leader` (ObjectId → User) y `members` (array ObjectId → User). |
| **Task** | `tasks` | Tareas con `projectId`, `assignees`, `status`, `priority`, `dueDate`. |
| **Comment** | `comments` | Comentarios asociados a `taskId` y `author` (User). |
| **Meeting** | `meetings` | Reuniones (virtual/presencial) con `projectId`, `participants`, `createdBy`. |
| **Notification** | `notifications` | Notificaciones por usuario (`userId`), tipo (asignación, comentario, etc.). |

**Relaciones:**

- `Project` → `User` (leader, members).
- `Task` → `Project`, `User` (assignees).
- `Comment` → `Task`, `User` (author).
- `Meeting` → `Project`, `User` (participants, createdBy).
- `Notification` → `User`, opcionalmente `Task`, `Project`.

Se usan `populate()` en las consultas para resolver referencias y devolver objetos anidados (p. ej. proyecto con líder y miembros).

### 4.3 Índices

- **User**: implícito en `email` (unique).
- **Project**: `leader`, `members`.
- **Task**: `projectId`, `assignees`, `status`.
- **Meeting**: `startDate`, `projectId`, `createdBy`, `participants`, `status`.
- **Notification**: `userId`, `userId + read`, `userId + createdAt`.

### 4.4 Validaciones y hooks

- **User**: `pre('save')` para hashear contraseña con bcrypt; `comparePassword` para login.
- **Meeting**: `pre('save')` para validar `endDate > startDate` y que reuniones virtuales tengan `meetLink`.

### 4.5 Seed

- Script `npm run seed` (`src/scripts/seed.ts`): limpia colecciones, crea usuarios de ejemplo (admin, líder, desarrolladores), proyectos y tareas.
- En Docker se puede ejecutar al arrancar con `RUN_SEED=true`.

---

## 5. Patrones de diseño y arquitectura

### 5.1 API REST

- Recursos: `/api/auth/*`, `/api/projects`, `/api/projects/[id]`, `/api/projects/[id]/members`, `/api/tasks`, `/api/tasks/[id]`, `/api/comments`, `/api/meetings`, `/api/notifications`, `/api/users`.
- Métodos HTTP: `GET`, `POST`, `PUT`, `DELETE`.
- Respuestas JSON con estructura común: `{ success, message?, data?, count? }`.

### 5.2 Cliente HTTP (API Client)

- Clase `ApiClient` en `src/lib/api/client.ts` centraliza `fetch`.
- Añade `Content-Type: application/json` y `Authorization: Bearer <token>` (token desde `localStorage`).
- Métodos `get`, `post`, `put`, `delete`; manejo de 401 (logout) y errores de red.

### 5.3 Capa de API por recurso

- Módulos como `projectsApi`, `tasksApi`, `authApi`, `usersApi`, `meetingsApi`, `notificationsApi`, `commentsApi` en `src/lib/api/`.
- Cada uno usa `apiClient` y transforma las respuestas al formato usado en frontend (p. ej. `_id` → `id`, tipos `Project`, `Task`, etc.).

### 5.4 Estado global (Zustand)

- Store único `useAppStore` en `src/lib/store.ts`.
- Contiene: usuario actual, proyectos, tareas, reuniones, notificaciones, loading, error, proyecto seleccionado.
- Acciones que llaman a los `*Api` y actualizan el estado (p. ej. `loadData`, `createProject`, `updateTask`, `addComment`).
- Helpers como `useProjectsWithTasks` y `search` para búsqueda global.

### 5.5 Autenticación y autorización

- **Login**: `POST /api/auth/login` → bcrypt `comparePassword` → JWT (`generateToken`) → cookie `fesc-token` (HttpOnly) + token en respuesta para `localStorage` en cliente.
- **Auth en API**: middleware `authenticate(context)` en `src/lib/middleware/auth.ts` — extrae `Bearer` token, `jwt.verify`, carga `User` desde MongoDB y devuelve `{ user }` o `null`.
- **Autorización por rol**: `authorize(...roles)` en `src/lib/middleware/authorize.ts` para restringir por rol.
- **Proyectos**: `isProjectLeader` e `isProjectMember` para restringir acceso a recursos de un proyecto.
- **Frontend**: `permissions.ts` define `canCreateOrEdit`, `canViewAllTasks`, `filterTasksByRole`, `canMoveTask` según rol (administrador, líder, desarrollador).

### 5.6 RBAC (Control de acceso basado en roles)

| Rol | Permisos típicos |
|-----|-------------------|
| **Administrador** | Acceso total; CRUD usuarios; todos los proyectos y tareas. |
| **Líder** | Crear/editar proyectos y tareas; ver todos los proyectos y tareas; gestionar reuniones. |
| **Desarrollador** | Ver solo proyectos donde es miembro; solo tareas asignadas; no accede a `/dashboard/usuarios`. |

El middleware de Astro en `src/middleware.ts` restringe `/dashboard/usuarios` a admin y líder; desarrolladores son redirigidos al dashboard.

### 5.7 Configuración centralizada

- `src/lib/config/env.ts`: lee variables de entorno (MongoDB, JWT, SMTP, etc.) con valores por defecto.
- `src/lib/config/database.ts`: configuración de conexión a MongoDB.

### 5.8 Tipos compartidos

- `src/lib/types.ts`: interfaces TypeScript para frontend y transformaciones (User, Project, Task, Meeting, Notification, etc.).
- Modelos en `src/lib/models/` definen interfaces Mongoose y esquemas.

---

## 6. Estructura de carpetas (resumida)

```
src/
├── islands/          # Componentes React interactivos (Kanban, formularios, etc.)
├── layouts/          # Layout.astro, DashboardLayout.astro
├── lib/
│   ├── api/          # client.ts, auth, projects, tasks, users, meetings, etc.
│   ├── config/       # database, env
│   ├── middleware/   # auth, authorize (uso en API)
│   ├── models/       # User, Project, Task, Meeting, Notification, Comment
│   ├── utils/        # jwt, permissions, email, task-helpers, etc.
│   ├── store.ts      # Zustand
│   └── types.ts      # Tipos globales
├── pages/
│   ├── api/          # Rutas API (auth, projects, tasks, users, meetings, …)
│   ├── dashboard/    # Vistas del dashboard (index, proyectos, kanban, etc.)
│   ├── index.astro   # Landing
│   └── login.astro   # Login
├── scripts/          # seed.ts
├── styles/           # globals.css
└── middleware.ts     # Middleware Astro (protección rutas dashboard)
```

---

## 7. Despliegue (Docker)

- **Dockerfile**: multi-stage (deps → builder → runner); construye la app Astro y sirve con un servidor Node custom (`server-wrapper.js`).
- **Docker Compose**:
  - Servicio **mongodb**: MongoDB 7, volumen persistente, healthcheck.
  - Servicio **app**: app Astro, depende de MongoDB; variables para `MONGODB_URI`, `JWT_SECRET`, etc.; opción `RUN_SEED`.
  - Servicio **seed** (perfil `seed-only`): solo ejecuta el seed.
- Red `fesc-network` une app y MongoDB.

---

## 8. Puntos clave para la sustentación

1. **Arquitectura**: monolito Astro (frontend + API), React por “islands”, API REST sobre Node.
2. **Base de datos**: MongoDB + Mongoose; modelos relacionados vía `ObjectId` y `populate`; índices y validaciones en esquemas.
3. **Patrones**: API REST, cliente HTTP único, capa de servicios por recurso, estado global con Zustand, configuración centralizada.
4. **Seguridad**: JWT + cookies HttpOnly, bcrypt para contraseñas, middleware de auth en API y en Astro, RBAC (administrador, líder, desarrollador) y reglas por proyecto.
5. **Despliegue**: Docker + Docker Compose para app y MongoDB, con seed opcional.

Si durante la sustentación te piden detallar algo concreto (por ejemplo “cómo se filtra por rol” o “cómo se protege un endpoint”), se puede ampliar con los archivos concretos (`permissions.ts`, `authenticate`, `projects/index.ts`, etc.).
