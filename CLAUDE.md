# CLAUDE.md

Guidance for Claude Code when working with this repository.

## Project Overview

Elysia-based REST API with Bun runtime, featuring:
- **Elysia** - Fast web framework
- **Better Auth** - Authentication system
- **Drizzle ORM** - Type-safe database ORM
- **PostgreSQL** - Relational database
- **OpenAPI/Scalar UI** - Auto-generated API documentation

## Project Structure

```
src/
├── database/            # Database layer
│   ├── index.ts         # Connection pool (PostgreSQL + Drizzle)
│   └── schema.ts        # Database schema (managed by Better Auth CLI)
├── modules/             # Feature modules (Elysia plugins)
│   ├── auth/           # Authentication (Better Auth)
│   │   ├── index.ts    # Auth routes
│   │   ├── model.ts    # Auth types/schemas
│   │   └── service.ts  # Better Auth config
│   └── user/           # User management
│       ├── index.ts    # User CRUD routes
│       ├── model.ts    # User types/schemas
│       └── service.ts  # User business logic
└── index.ts            # Main app (Elysia + OpenAPI config)
```

## Architecture Patterns

### Module Structure
Each module is an **Elysia plugin** with three layers:
- **index.ts** - Routes and HTTP handlers (registers with `.use()`)
- **model.ts** - Data models and TypeBox schemas
- **service.ts** - Business logic and database operations

### Database Layer
- **Connection**: `src/database/index.ts` exports PostgreSQL pool and Drizzle instance
- **Schema**: `src/database/schema.ts` - managed by Better Auth CLI (`bun run auth:generate`)
- **ORM**: Drizzle with TypeBox integration for type-safe queries
- **Migrations**: Use Better Auth CLI for auth tables, Drizzle Kit for custom tables

### Authentication
- **Library**: Better Auth (Drizzle adapter)
- **Config**: `src/modules/auth/service.ts`
- **Storage**: PostgreSQL via Drizzle
- **Methods**: Email/password, JWT + Cookie sessions

### API Documentation
- **OpenAPI**: Auto-generated from TypeBox schemas
- **UI**: Scalar UI at `/openapi`
- **Config**: `src/index.ts` with `openapi()` plugin
- **Docs**: Use `detail` object on routes for descriptions

## Development Workflow

### Adding Routes
1. Create/update module in `src/modules/*/index.ts`
2. Define schemas in `model.ts` using TypeBox
3. Implement logic in `service.ts`
4. Register plugin in `src/index.ts` with `.use()`
5. Add OpenAPI metadata via `detail` object

### Database Changes
- **Auth tables**: `bun run auth:generate && bun run auth:migrate`
- **Custom tables**: Define in `schema.ts`, use `bun run db:generate && bun run db:migrate`

### Environment
- `.env` - Local config (gitignored)
- Required: `DATABASE_URL`, `BETTER_AUTH_SECRET`, `BETTER_AUTH_URL`

## Key Commands

```bash
# Development
bun run dev              # Start dev server

# Better Auth (使用 Drizzle)
bun run auth:setup       # Generate schema + push to database
# 或分步执行
bun run auth:generate    # Generate Better Auth schema
bun run db:push          # Push schema to database (Drizzle)

# Database
bun run db:studio        # Open Drizzle Studio

# Podman
podman compose up -d     # Start PostgreSQL
```

## Code Conventions

- **TypeScript**: Strict mode, ES2022 modules
- **Plugins**: Export as Elysia instances from module `index.ts`
- **Validation**: TypeBox schemas in `model.ts`
- **Auth**: Use `requireAuth()` middleware from user module
- **Docs**: Always add `detail` metadata to routes

## Important Notes

- Better Auth CLI manages auth schema - don't manually edit auth tables
- OpenAPI docs auto-generate from TypeBox types
- All modules are composable Elysia plugins
- Database connection pool is configured in `src/database/index.ts`
