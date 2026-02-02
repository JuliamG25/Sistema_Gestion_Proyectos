# Software completo y arquitectura del frontend

**Sistema de Gestión de Proyectos FESC**

---

## 1. Qué es el software

Aplicación web para la **gestión de proyectos** de la FESC (Fundación de Educación Superior de Cundinamar​ca). Permite:

- **Proyectos**: crear, ver, editar; líder, miembros, detalle por proyecto.
- **Tareas**: CRUD, estados (pendiente, en progreso, hecha), prioridades, asignados, fechas de entrega, comentarios.
- **Kanban**: tablero arrastrar/soltar por estados.
- **Backlog/Estadísticas**: vistas y métricas de tareas.
- **Calendario**: fechas de entrega y reuniones por día; indicadores (pendientes, vencidas, completadas).
- **Reuniones**: virtuales/presenciales, enlace, ubicación, participantes, proyecto opcional.
- **Usuarios**: CRUD (admin/líder); perfiles, avatares.
- **Notificaciones**: asignación, comentarios, vencimientos, actualizaciones.
- **Configuración**: perfil, tema claro/oscuro/system.
- **Buscador global**: proyectos, tareas, usuarios, reuniones; acciones rápidas (navegar, crear) y atajo `Ctrl+K`.

**Roles**: `administrador`, `líder`, `desarrollador`. Permisos y filtros (proyectos, tareas, rutas) según rol.

---

## 2. Stack global

| Capa | Tecnologías |
|------|-------------|
| **Frontend** | Astro 4, React 19, Tailwind CSS, Radix UI, Zustand, Lucide, React Hook Form, Zod |
| **Backend** | Astro API Routes (Node), `@astrojs/node` |
| **Base de datos** | MongoDB 7, Mongoose 8 |
| **Auth** | JWT, bcrypt, cookies HttpOnly |
| **Despliegue** | Docker, Docker Compose |

---

## 3. Arquitectura general (monolito full‑stack)

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           NAVEGADOR                                      │
│  Astro (HTML/CSS) + React Islands (interactividad) + Zustand + API Client│
└─────────────────────────────────────┬───────────────────────────────────┘
                                      │ HTTP / REST, JWT
                                      ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                    SERVIDOR ASTRO (Node)                                 │
│  Middleware Astro → Páginas (.astro) → API Routes (/api/*)               │
│  Auth/Authorize → Mongoose → MongoDB                                     │
└─────────────────────────────────────┬───────────────────────────────────┘
                                      │
                                      ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                         MongoDB                                          │
└─────────────────────────────────────────────────────────────────────────┘
```

- **Una sola app**: frontend y API en el mismo proyecto Astro.
- **`output: 'server'`**: Astro genera un servidor Node que sirve páginas y APIs.
- **Sin SPA**: navegación por enlaces tradicionales (recargas); las “páginas” son rutas Astro que montan islands de React.

---

## 4. Arquitectura del frontend (detalle)

### 4.1 Modelo: Astro + React Islands

- **Astro** arma el HTML, las rutas y los layouts. Por defecto envía HTML estático o SSR y **casi nada de JS**.
- **React** se usa solo donde hace falta interactividad, en “islands” (componentes `.tsx` en `src/islands/`).
- Cada island se hidrata con una directiva, por ejemplo `client:load` (hidratar en cuanto carga la página).

**Ventajas**: menos JavaScript, mejor rendimiento inicial; React solo en partes interactivas (formularios, Kanban, buscador, etc.).

### 4.2 Rutas y páginas (file-based routing)

| Ruta | Archivo | Contenido |
|------|---------|-----------|
| `/` | `pages/index.astro` | Redirige a `/login` |
| `/login` | `pages/login.astro` | Layout + `LoginForm` (island) |
| `/dashboard` | `pages/dashboard/index.astro` | DashboardLayout + `DashboardPage` (island) |
| `/dashboard/proyectos` | `pages/dashboard/proyectos.astro` | DashboardLayout + `ProyectosPage` |
| `/dashboard/proyectos/[id]` | `pages/dashboard/proyectos/[id].astro` | DashboardLayout + `ProyectoDetailPage` (recibe `projectId`) |
| `/dashboard/kanban` | `pages/dashboard/kanban.astro` | DashboardLayout + `KanbanPage` |
| `/dashboard/backlog` | `pages/dashboard/backlog.astro` | DashboardLayout + `BacklogPage` |
| `/dashboard/calendario` | `pages/dashboard/calendario.astro` | DashboardLayout + `CalendarPage` |
| `/dashboard/reuniones` | `pages/dashboard/reuniones.astro` | DashboardLayout + `ReunionesPage` |
| `/dashboard/usuarios` | `pages/dashboard/usuarios.astro` | DashboardLayout + `UsuariosPage` |
| `/dashboard/perfil` | `pages/dashboard/perfil.astro` | DashboardLayout + `ProfilePage` |
| `/dashboard/configuracion` | `pages/dashboard/configuracion.astro` | DashboardLayout + `SettingsPage` |

Todas las páginas de dashboard usan el mismo **DashboardLayout** y un **island de página** distinto.

### 4.3 Layouts

```
Layout.astro (base)
├── <html>, <head>, <meta>, <title>
├── import globals.css
├── Google Fonts (Roboto, Roboto Mono)
└── <body> → <slot />

DashboardLayout.astro
├── usa Layout.astro
├── DashboardLayoutWrapper (React, client:load)
│   ├── Sidebar + Header + main
│   └── <slot /> = contenido de la página (ej. KanbanPage, CalendarPage)
└── <slot /> = island de la página (ej. <KanbanPage client:load />)
```

- **Layout.astro**: Shell HTML, CSS global, fuentes. No tiene lógica de negocio.
- **DashboardLayout.astro**: Envuelve el dashboard en `DashboardLayoutWrapper` y deja un `slot` para la página concreta.
- **DashboardLayoutWrapper** (React):
  - Verifica auth (token, `authApi.getMe`), redirige a `/login` si no hay sesión.
  - Aplica tema (light/dark/system) desde `localStorage` al `<html>`.
  - Renderiza **DashboardSidebar** (navegación, logo, ítems por rol, logout) y **DashboardHeader** (búsqueda, notificaciones, menú usuario).
  - `loadData()` del store (proyectos, tareas, reuniones, etc.) al entrar al dashboard.
  - `main` contiene `children` = island de la página (DashboardPage, KanbanPage, etc.).

### 4.4 Estructura de carpetas del frontend

```
src/
├── islands/           # Componentes React (interactivos)
│   ├── *Page.tsx      # Páginas de contenido (Dashboard, Kanban, Calendar, etc.)
│   ├── *Form.tsx      # Formularios (Login, CreateProject, CreateTask, etc.)
│   ├── UI primitivos  # Button, Input, Card, Badge, Dialog, Select, etc.
│   ├── DashboardSidebar, DashboardHeader, DashboardLayoutWrapper
│   ├── SearchBar, NotificationsDropdown, MiniKanban, Calendar, …
│   └── ...
├── layouts/
│   ├── Layout.astro       # Base HTML/CSS
│   └── DashboardLayout.astro
├── pages/
│   ├── index.astro        # Redirige a /login
│   ├── login.astro
│   ├── dashboard/         # Rutas /dashboard/*
│   │   ├── index.astro, kanban.astro, calendario.astro, …
│   │   └── proyectos/[id].astro
│   └── api/               # REST API (no es “frontend” de UI)
├── styles/
│   └── globals.css        # Tailwind + variables CSS (tema)
├── lib/                   # Lógica compartida (store, API client, types, utils)
│   ├── api/               # auth, projects, tasks, users, meetings, …
│   ├── store.ts           # Zustand
│   ├── types.ts
│   └── utils/
└── middleware.ts          # Middleware Astro (protección /dashboard/usuarios, etc.)
```

### 4.5 Hidratación de islands

Solo se usa **`client:load`**: el componente React se hidrata en cuanto carga la página.

- **Layout**: `DashboardLayoutWrapper` con `client:load`.
- **Páginas**: cada `*Page` (DashboardPage, KanbanPage, CalendarPage, etc.) con `client:load`.
- **Login**: `LoginForm` con `client:load`.

No se usan `client:visible`, `client:idle` ni `client:only` en este proyecto.

### 4.6 Navegación

- **Enlaces estándar** (`<a href="...">`): cada clic es una nueva petición al servidor, Astro sirve la nueva página y se hidratan los islands correspondientes.
- **Sin React Router**: no hay routing del lado cliente; el “router” es el file-based routing de Astro.
- **Sidebar**: enlaces a `/dashboard`, `/dashboard/proyectos`, etc. Algunos ítems se ocultan por rol (`Estadísticas`, `Usuarios` solo para admin/líder).
- **Buscador / acciones rápidas**: navegación vía `window.location.href` a las rutas anteriores o apertura de modales (crear proyecto, tarea, etc.).

---

## 5. Estado global (Zustand)

- **Store único**: `useAppStore` en `src/lib/store.ts`.
- **Estado**: `currentUser`, `projects`, `tasks`, `meetings`, `notifications`, `users`, `selectedProject`, `loading`, `error`, `unreadNotificationsCount`, etc.
- **Acciones**: `loadData`, `loadNotifications`, `createProject`, `updateTask`, `addTask`, `addComment`, `createMeeting`, `loadUsers`, `createUser`, `updateUser`, `deleteUser`, `search`, etc. Las que tocan backend usan los módulos de `lib/api/*`.
- **Uso**: los islands leen y escriben en el store (`useAppStore(...)`). Las páginas (Kanban, Calendario, Proyectos, etc.) y el buscador dependen de esos datos.
- **Helpers**: por ejemplo `useProjectsWithTasks` para “proyectos con sus tareas”.

---

## 6. Capa de API (frontend)

- **Cliente HTTP**: `apiClient` en `src/lib/api/client.ts`. Hace `fetch` a `window.location.origin` (mismo origen que la app), envía `Authorization: Bearer <token>` (token en `localStorage`), métodos `get`, `post`, `put`, `delete`.
- **Módulos por recurso**: `auth`, `projects`, `tasks`, `users`, `meetings`, `notifications`, `comments`. Cada uno usa `apiClient` y devuelve datos ya adaptados a los tipos de `lib/types` (p. ej. `_id` → `id`).
- **Store ↔ API**: las acciones del store llaman a estos módulos y actualizan el estado.

---

## 7. UI y diseño

- **Tailwind CSS**: utilidades y diseño responsive. Config en `tailwind.config.mjs` (colores desde variables CSS, tipografías Roboto/Roboto Mono).
- **Variables CSS**: `globals.css` define `:root` y `.dark` (background, foreground, primary, sidebar, etc.). Tema FESC (rojo corporativo) y neutros.
- **Componentes**: estilo **shadcn/ui** (New York), con Radix UI. Los “componentes” viven en `islands/` (Button, Input, Card, Dialog, Select, etc.). `components.json` apunta a `@/src/islands` como `ui` y `@/lib/utils` para `cn`.
- **`cn`**: `lib/utils.ts` usa `clsx` + `tailwind-merge` para combinar clases.
- **Iconos**: Lucide React.
- **Formularios**: React Hook Form y Zod donde se usan.

---

## 8. Seguridad y permisos en el frontend

- **Auth**: token en `localStorage`; `authApi.isAuthenticated()`, `getMe()`, `logout()`. El layout wrapper redirige a `/login` si no hay sesión.
- **Permisos**: `lib/utils/permissions.ts` — `canCreateOrEdit`, `canViewAllTasks`, `filterTasksByRole`, `canMoveTask` según rol. Se usan en Kanban, listas de tareas, formularios de creación, etc.
- **Middleware Astro**: en rutas como `/dashboard/usuarios` comprueba JWT y rol; si el usuario es desarrollador, redirige a `/dashboard`.

---

## 9. Flujo de una visita típica

1. Usuario entra a `/` → redirección a `/login`.
2. **Login**: `LoginForm` (island) envía credenciales a `POST /api/auth/login`, guarda token y usuario, redirige a `/dashboard`.
3. **Dashboard**: `GET /dashboard` → Astro sirve la página con `DashboardLayout` → se hidrata `DashboardLayoutWrapper`:
   - Comprueba auth, `getMe`, `loadData` (proyectos, tareas, reuniones).
   - Renderiza Sidebar + Header + `DashboardPage` en `main`.
4. Usuario navega a **Kanban** (`/dashboard/kanban`): nueva petición, misma layout, `KanbanPage` como island. La página usa `tasks` y `projects` del store, y permisos para filtrar/mover.
5. **Búsqueda** (`Ctrl+K` o clic en lupa): `SearchBar` usa `search()` del store sobre proyectos, tareas, usuarios, reuniones, y acciones rápidas (navegar/crear).
6. **Calendario**, **Reuniones**, **Proyectos**, **Usuarios**, etc. siguen el mismo patrón: misma layout, island distinto, datos del store y de la API.

---

## 10. Resumen frontend

| Aspecto | Implementación |
|--------|-----------------|
| **Framework base** | Astro 4 (SSR, file-based routing) |
| **Interactividad** | React 19 islands, `client:load` |
| **Estado** | Zustand (store único) |
| **API** | `apiClient` + módulos por recurso, mismo origen |
| **Estilos** | Tailwind, variables CSS, shadcn-style en `islands/` |
| **Navegación** | Enlaces tradicionales, sin React Router |
| **Layout** | Layout.astro → DashboardLayout.astro → DashboardLayoutWrapper (React) |
| **Auth en UI** | Token en localStorage, `authApi`, redirección en layout y middleware |

El frontend es una **app multipágina** donde Astro controla rutas y HTML, y React solo hidrata las partes interactivas (páginas de contenido, formularios, buscador, Kanban, etc.), con estado global en Zustand y comunicación con la API REST del mismo proyecto.
