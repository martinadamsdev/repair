# CLAUDE.md

Guidance for Claude Code when working with this NX Monorepo microservices project.

## Project Overview

Modern microservices architecture built with NX Monorepo, featuring:
- **NX Monorepo** - Intelligent build system with caching and dependency management
- **5 Microservices** - Auth, User, Order, Payment, Message (Elysia + Bun)
- **Traefik** - API Gateway with service discovery and load balancing
- **Better Auth** - Authentication system (used in Auth Service)
- **Drizzle ORM** - Type-safe database ORM (PostgreSQL 18)
- **MinIO** - S3-compatible object storage
- **BullMQ** - Redis-based task queues
- **Redis** - Caching, sessions, pub/sub
- **Scalar UI** - Auto-generated API documentation

## NX Workspace Structure

```
repair/                           # NX Workspace root
├── nx.json                       # NX configuration
├── package.json                  # Root dependencies and scripts
├── tsconfig.base.json           # TypeScript path mappings
│
├── apps/                        # Microservices (5 services)
│   ├── auth-service/           # Port 3001 - Authentication
│   ├── user-service/           # Port 3002 - User management
│   ├── order-service/          # Port 3003 - Orders & cart
│   ├── payment-service/        # Port 3004 - Payment processing
│   └── message-service/        # Port 3005 - Notifications
│
├── libs/                        # Shared libraries
│   ├── shared/
│   │   ├── types/              # @repair/shared-types
│   │   ├── utils/              # @repair/shared-utils
│   │   ├── config/             # @repair/shared-config
│   │   └── api-client/         # @repair/api-client
│   └── infrastructure/
│       ├── bullmq/             # @repair/infrastructure-bullmq
│       ├── minio/              # @repair/infrastructure-minio
│       └── redis/              # @repair/infrastructure-redis
│
├── docs/micro/                  # Complete microservices documentation (17 docs)
└── tools/scripts/               # Deployment and utility scripts
```

## Architecture Patterns

### Microservices Structure
Each service in `apps/*` follows this structure:
```
apps/auth-service/
├── src/
│   ├── index.ts              # Main entry point (Elysia app)
│   ├── modules/
│   │   └── auth/
│   │       ├── index.ts      # Routes (Elysia plugin)
│   │       ├── model.ts      # TypeBox schemas
│   │       └── service.ts    # Business logic
│   └── database/
│       ├── index.ts          # Database connection
│       └── schema.ts         # Drizzle schema
├── project.json              # NX project configuration
└── tsconfig.json             # Service-specific TS config
```

### Module Pattern (within each service)
- **index.ts** - Elysia routes and HTTP handlers
- **model.ts** - TypeBox schemas for validation
- **service.ts** - Business logic and database operations

### Shared Libraries Pattern
Use path aliases from `tsconfig.base.json`:
```typescript
import { UserType } from '@repair/shared-types';
import { logger } from '@repair/shared-utils';
import { UserClient } from '@repair/api-client';
import { QueueFactory } from '@repair/infrastructure-bullmq';
```

### Service Communication

**1. Synchronous (HTTP/REST)**
```typescript
// Order Service calls User Service
import { UserClient } from '@repair/api-client';

const user = await UserClient.getUserById(userId);
```

**2. Asynchronous (BullMQ)**
```typescript
// Payment Service triggers notification
import { QueueFactory } from '@repair/infrastructure-bullmq';

const queue = QueueFactory.create('notifications');
await queue.add('payment-success', { userId, orderId });
```

**3. Event-Driven (Redis Pub/Sub)**
```typescript
// Order Service publishes event
import { PubSubService } from '@repair/infrastructure-redis';

await PubSubService.publish('order.created', { orderId, userId });
```

## Development Workflow

### Starting Services

```bash
# Start all 5 services in parallel
nx run-many -t serve --parallel=5

# Start a specific service
nx serve auth-service

# Start specific services
nx run-many -t serve --projects=auth-service,user-service
```

### Building Services

```bash
# Build all services
nx run-many -t build

# Build only affected services (based on git changes)
nx affected -t build

# Build for production
nx run-many -t build --configuration=production
```

### Creating New Services

```bash
# NX will create the full structure
nx g @nx/node:application notification-service
```

### Creating Shared Libraries

```bash
# Create a new shared library
nx g @nx/js:library my-lib --directory=libs/shared/my-lib
```

### Adding Service Routes

1. Create/update module in `apps/*/src/modules/*/index.ts`
2. Define TypeBox schemas in `model.ts`
3. Implement logic in `service.ts`
4. Use shared libraries via `@repair/*` imports
5. Add OpenAPI metadata with `detail` object

### Database Changes

**Per-service databases** (recommended for microservices):
- Each service has its own schema in `src/database/schema.ts`
- Run `bun run db:generate` in service directory
- Run `bun run db:migrate` to apply migrations

**Shared database** (simpler for small projects):
- Define schema in service's `database/schema.ts`
- Use Drizzle migrations per service

### Inter-Service Communication

**Use @repair/api-client for HTTP calls**:
```typescript
import { UserClient, OrderClient } from '@repair/api-client';

// In Payment Service
const user = await UserClient.getUserById(order.userId);
```

**Use BullMQ for async tasks**:
```typescript
import { QueueFactory } from '@repair/infrastructure-bullmq';

// In Order Service
const notificationQueue = QueueFactory.create('notifications');
await notificationQueue.add('order-confirmed', { orderId });
```

## NX Commands Reference

### Development
```bash
nx serve <service>              # Start single service with watch mode
nx run-many -t serve --all      # Start all services
nx graph                        # View dependency graph
```

### Building
```bash
nx build <service>              # Build single service
nx affected -t build            # Build only affected services
nx run-many -t build --all      # Build all services
```

### Testing
```bash
nx test <service>               # Test single service
nx affected -t test             # Test only affected services
nx run-many -t test --all       # Test all services
```

### Utilities
```bash
nx reset                        # Clear NX cache
nx affected:graph              # View affected projects graph
nx list                        # List available plugins
```

## Code Conventions

- **TypeScript**: Strict mode, ES2022+ features
- **Bun Runtime**: All services use `bun run --watch` for development
- **Elysia Plugins**: Export services as Elysia instances
- **TypeBox Validation**: All request/response schemas in `model.ts`
- **Shared Libraries**: Always use `@repair/*` path aliases
- **API Documentation**: Always add `detail` metadata to routes
- **Error Handling**: Use Elysia's error handler, return proper HTTP codes
- **Naming**: Services use kebab-case (auth-service), libraries use kebab-case

## Environment Variables

Each service can have its own `.env` or share a root `.env`:

```env
# Database
DATABASE_URL="postgresql://postgres:postgres@localhost:5432/repair_db"

# Redis
REDIS_URL="redis://localhost:6379"

# MinIO
MINIO_ENDPOINT="localhost"
MINIO_PORT="9000"
MINIO_ACCESS_KEY="minioadmin"
MINIO_SECRET_KEY="minioadmin"

# Better Auth (Auth Service)
BETTER_AUTH_SECRET="your-secret-key"
BETTER_AUTH_URL="http://localhost:3001"

# Service Ports
AUTH_SERVICE_PORT=3001
USER_SERVICE_PORT=3002
ORDER_SERVICE_PORT=3003
PAYMENT_SERVICE_PORT=3004
MESSAGE_SERVICE_PORT=3005
```

## Important Notes

- **NX Caching**: NX caches build outputs. Use `nx reset` if you encounter stale builds
- **Service Independence**: Each service should be independently deployable
- **Shared Code**: Use shared libraries (`@repair/*`) instead of duplicating code
- **Better Auth**: Only Auth Service uses Better Auth; other services verify JWT tokens
- **Database**: Each service CAN have its own database or share one (configure per service)
- **Traefik**: In production, Traefik routes requests to services (not needed in development)
- **File Uploads**: Use MinIO (`@repair/infrastructure-minio`) for file storage
- **Async Tasks**: Use BullMQ (`@repair/infrastructure-bullmq`) for background jobs

## Documentation

- **Complete Architecture Docs**: `docs/micro/` (17 comprehensive documents)
- **NX Monorepo Guide**: `docs/micro/15-nx-monorepo.md`
- **Microservices Development**: `docs/micro/10-microservices.md`
- **Architecture Design**: `docs/micro/01-architecture.md`
- **Deployment Guide**: `docs/micro/11-deployment.md`

## Quick References

**Service Ports**:
- Auth: 3001
- User: 3002
- Order: 3003
- Payment: 3004
- Message: 3005

**Shared Library Imports**:
- `@repair/shared-types` - Common types
- `@repair/shared-utils` - Utilities (logger, crypto, validation)
- `@repair/shared-config` - Configuration management
- `@repair/api-client` - HTTP clients for inter-service calls
- `@repair/infrastructure-bullmq` - Queue management
- `@repair/infrastructure-minio` - File storage
- `@repair/infrastructure-redis` - Cache and pub/sub
