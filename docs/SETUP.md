# 🚀 Repair - NX Monorepo Microservices Setup Guide

Complete setup guide for the NX Monorepo microservices architecture with 5 services.

## 📋 Architecture Overview

**5 Microservices**:
- Auth Service (3001) - Authentication with Better Auth
- User Service (3002) - User management + MinIO file uploads
- Order Service (3003) - Orders and shopping cart
- Payment Service (3004) - Payment processing + BullMQ
- Message Service (3005) - Notifications (email/SMS/WebSocket)

**Infrastructure**:
- PostgreSQL 18 - Primary database
- Redis 7.x - Caching, sessions, BullMQ queues
- MinIO - S3-compatible object storage
- Traefik - API Gateway (production only)

## 🎯 Prerequisites

- **Bun** >= 1.3 ([Install](https://bun.sh))
- **NX** >= 22.0 (will be installed via `bun install`)
- **Podman** or **Docker** ([Podman Recommended](./PODMAN.md))

## 🚀 Quick Start (Recommended)

### Option 1: NX All Services

```bash
# 1. Install dependencies
bun install

# 2. Start infrastructure (PostgreSQL, Redis, MinIO)
podman-compose up -d postgres redis minio

# 3. Generate Better Auth schema
cd apps/auth-service
bun run auth:generate
cd ../..

# 4. Run database migrations
bun run db:push

# 5. Start all 5 microservices in parallel
nx run-many -t serve --parallel=5

# ✅ Services running at:
# - Auth:    http://localhost:3001
# - User:    http://localhost:3002
# - Order:   http://localhost:3003
# - Payment: http://localhost:3004
# - Message: http://localhost:3005
```

### Option 2: Individual Services

```bash
# Start specific services
nx serve auth-service
nx serve user-service

# Or start a subset
nx run-many -t serve --projects=auth-service,user-service,order-service
```

## 📦 Detailed Setup Steps

### Step 1: Clone and Install

```bash
# Clone repository
git clone https://github.com/your-org/repair.git
cd repair

# Install all dependencies (NX + service dependencies)
bun install

# Verify NX installation
npx nx --version
```

### Step 2: Infrastructure Setup

#### Using Podman Compose (Recommended)

```bash
# Start PostgreSQL
podman-compose up -d postgres

# Start Redis
podman-compose up -d redis

# Start MinIO
podman-compose up -d minio

# Verify all services are running
podman-compose ps
```

#### Manual Infrastructure

**PostgreSQL**:
```bash
podman run -d \
  --name postgres \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_PASSWORD=postgres123 \
  -e POSTGRES_DB=repair_db \
  -p 5432:5432 \
  postgres:18-alpine
```

**Redis**:
```bash
podman run -d \
  --name redis \
  -p 6379:6379 \
  redis:7-alpine
```

**MinIO**:
```bash
podman run -d \
  --name minio \
  -p 9000:9000 \
  -p 9001:9001 \
  -e MINIO_ROOT_USER=minioadmin \
  -e MINIO_ROOT_PASSWORD=minioadmin \
  minio/minio server /data --console-address ":9001"
```

### Step 3: Environment Configuration

Create `.env` in the root directory:

```env
# Database
DATABASE_URL="postgresql://postgres:postgres123@localhost:5432/repair_db"

# Redis
REDIS_URL="redis://localhost:6379"

# MinIO
MINIO_ENDPOINT="localhost"
MINIO_PORT="9000"
MINIO_ACCESS_KEY="minioadmin"
MINIO_SECRET_KEY="minioadmin"

# Better Auth (used by Auth Service)
BETTER_AUTH_SECRET="your-32-char-secret-key-here"
BETTER_AUTH_URL="http://localhost:3001"

# Service Ports (optional, defaults shown)
AUTH_SERVICE_PORT=3001
USER_SERVICE_PORT=3002
ORDER_SERVICE_PORT=3003
PAYMENT_SERVICE_PORT=3004
MESSAGE_SERVICE_PORT=3005

# Environment
NODE_ENV="development"
```

**Generate Better Auth Secret**:
```bash
openssl rand -base64 32
```

### Step 4: Database Setup

```bash
# Option A: Using Better Auth CLI (Auth Service)
cd apps/auth-service
bun run auth:generate  # Generates schema.ts
cd ../..
bun run db:push        # Pushes to database

# Option B: Manual Drizzle migrations
bun run db:generate    # Generate migration files
bun run db:migrate     # Run migrations
```

### Step 5: Start Services

#### Development Mode (All Services)

```bash
# Start all 5 services with hot reload
nx run-many -t serve --parallel=5

# Services will be available at:
# http://localhost:3001 - Auth Service
# http://localhost:3002 - User Service
# http://localhost:3003 - Order Service
# http://localhost:3004 - Payment Service
# http://localhost:3005 - Message Service
```

#### Development Mode (Selective)

```bash
# Start only Auth and User services
nx run-many -t serve --projects=auth-service,user-service

# Start a single service
nx serve auth-service
```

#### Production Build

```bash
# Build all services
nx run-many -t build --configuration=production

# Run built services
bun dist/apps/auth-service/index.js &
bun dist/apps/user-service/index.js &
# ... etc
```

## 🧪 Verify Installation

### Check Services

```bash
# Auth Service
curl http://localhost:3001/health

# User Service
curl http://localhost:3002/health

# Order Service
curl http://localhost:3003/health

# Payment Service
curl http://localhost:3004/health

# Message Service
curl http://localhost:3005/health
```

### Check Infrastructure

```bash
# PostgreSQL
psql -h localhost -U postgres -d repair_db -c "SELECT version();"

# Redis
redis-cli ping

# MinIO (browser)
open http://localhost:9001
```

### View Dependency Graph

```bash
# Visualize service dependencies
nx graph
```

## 🛠️ NX Development Commands

### Running Services

```bash
# All services
nx run-many -t serve --all --parallel=5

# Specific service
nx serve auth-service

# With production config
nx serve auth-service --configuration=production
```

### Building

```bash
# Build all
nx run-many -t build

# Build affected only (based on git changes)
nx affected -t build

# Production build
nx run-many -t build --configuration=production
```

### Testing

```bash
# Test all
nx run-many -t test

# Test affected
nx affected -t test

# Test specific service
nx test auth-service
```

### Linting

```bash
# Lint all
nx run-many -t lint

# Lint affected
nx affected -t lint
```

## 📚 API Documentation

Each service exposes OpenAPI documentation:

- Auth: http://localhost:3001/docs
- User: http://localhost:3002/docs
- Order: http://localhost:3003/docs
- Payment: http://localhost:3004/docs
- Message: http://localhost:3005/docs

## 🔧 Common Tasks

### Add a New Service

```bash
# Generate new service
nx g @nx/node:application notification-service

# It creates:
# - apps/notification-service/
# - apps/notification-service/project.json
# - apps/notification-service/src/
```

### Add a Shared Library

```bash
# Generate shared library
nx g @nx/js:library analytics --directory=libs/shared/analytics

# Use it in services:
import { trackEvent } from '@repair/shared-analytics';
```

### Database Migrations

```bash
# Generate migration
bun run db:generate

# Apply migration
bun run db:migrate

# Open Drizzle Studio
bun run db:studio
```

### Reset NX Cache

```bash
# If builds are stale
nx reset
```

## 🐛 Troubleshooting

### Services Won't Start

```bash
# Check if ports are in use
lsof -i :3001
lsof -i :3002

# Kill processes if needed
kill -9 <PID>
```

### Database Connection Issues

```bash
# Verify PostgreSQL is running
podman ps | grep postgres

# Check connection
psql -h localhost -U postgres -d repair_db

# Restart PostgreSQL
podman-compose restart postgres
```

### NX Build Issues

```bash
# Clear NX cache
nx reset

# Reinstall dependencies
rm -rf node_modules
bun install

# Rebuild all
nx run-many -t build --all
```

### Port Conflicts

Edit service ports in `.env`:
```env
AUTH_SERVICE_PORT=4001
USER_SERVICE_PORT=4002
# etc.
```

Or modify in `apps/*/src/index.ts`:
```typescript
.listen(process.env.AUTH_SERVICE_PORT || 3001)
```

## 📖 Next Steps

1. **Read Architecture Docs**: [docs/micro/01-architecture.md](./micro/01-architecture.md)
2. **Learn NX Monorepo**: [docs/micro/15-nx-monorepo.md](./micro/15-nx-monorepo.md)
3. **Service Development**: [docs/micro/10-microservices.md](./micro/10-microservices.md)
4. **Deployment Guide**: [docs/micro/11-deployment.md](./micro/11-deployment.md)

## 🔗 Additional Resources

- [NX Documentation](https://nx.dev)
- [Elysia Documentation](https://elysiajs.com)
- [Better Auth Documentation](https://better-auth.com)
- [Drizzle ORM Documentation](https://orm.drizzle.team)
- [BullMQ Documentation](https://docs.bullmq.io)
- [MinIO Documentation](https://min.io/docs)
