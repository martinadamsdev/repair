# 10 - 微服务开发指南

> **主题**: Repair 微服务架构设计与开发规范
> **难度**: ⭐⭐⭐⭐☆
> **预计阅读**: 30 分钟

---

## 目录

1. [NX Monorepo 架构概述](#nx-monorepo-架构概述)
2. [Monorepo 结构详解](#monorepo-结构详解)
3. [微服务拆分策略](#微服务拆分策略)
4. [服务边界设计](#服务边界设计)
5. [五大核心服务详解](#五大核心服务详解)
6. [服务间通信模式](#服务间通信模式)
7. [MinIO 文件存储集成](#minio-文件存储集成)
8. [BullMQ 队列设计](#bullmq-队列设计)
9. [共享库使用指南](#共享库使用指南)
10. [NX 开发工作流](#nx-开发工作流)
11. [Elysia 插件开发](#elysia-插件开发)
12. [Better Auth 集成](#better-auth-集成)
13. [Drizzle ORM 使用](#drizzle-orm-使用)
14. [API 设计规范](#api-设计规范)
15. [OpenAPI 文档生成](#openapi-文档生成)
16. [认证与授权](#认证与授权)
17. [错误处理](#错误处理)
18. [日志规范](#日志规范)
19. [测试策略](#测试策略)
20. [CI/CD 集成](#cicd-集成)

---

## NX Monorepo 架构概述

### 为什么选择 NX？

NX 是现代 Monorepo 管理工具,为微服务架构提供强大支持:

**核心优势**:

1. **智能构建缓存**
   - 分布式任务缓存,避免重复构建
   - 增量构建,只构建变更的部分
   - 云端缓存共享(NX Cloud)

2. **依赖图管理**
   - 自动分析项目依赖关系
   - 可视化依赖图: `nx graph`
   - 智能影响分析: `nx affected`

3. **任务编排**
   - 并行执行任务提升效率
   - 任务依赖自动处理
   - 支持复杂工作流

4. **代码生成器**
   - 快速生成标准化服务/库
   - 自定义生成器模板
   - 保证项目结构一致性

5. **统一工具链**
   - 统一的测试、构建、部署
   - 插件生态系统丰富
   - 多框架支持

### NX vs 传统 Monorepo

| 特性 | NX | Lerna/Yarn Workspaces |
|------|----|-----------------------|
| **构建缓存** | ✅ 分布式缓存 | ❌ 无缓存 |
| **增量构建** | ✅ 自动检测变更 | ❌ 需手动配置 |
| **依赖图** | ✅ 可视化 + 分析 | ❌ 基础依赖管理 |
| **任务编排** | ✅ 智能并行 | ⚠️ 基础并行 |
| **代码生成** | ✅ 强大生成器 | ❌ 无内置支持 |
| **性能** | ⚡ 快 10-100 倍 | 🐌 慢 |

### NX Workspace 结构

```
repair/                          # NX Workspace 根目录
├── apps/                        # 应用程序（可部署的微服务）
│   ├── gateway/                 # API 网关
│   ├── auth-service/            # 认证服务
│   ├── user-service/            # 用户服务
│   ├── order-service/           # 订单服务
│   ├── payment-service/         # 支付服务
│   └── message-service/         # 消息服务
│
├── libs/                        # 共享库（不可单独部署）
│   ├── shared/                  # 通用共享库
│   │   ├── types/               # @repair/shared-types
│   │   ├── utils/               # @repair/shared-utils
│   │   └── config/              # @repair/shared-config
│   │
│   ├── infrastructure/          # 基础设施库
│   │   ├── redis/               # @repair/infrastructure-redis
│   │   ├── minio/               # @repair/infrastructure-minio
│   │   ├── bullmq/              # @repair/infrastructure-bullmq
│   │   └── database/            # @repair/infrastructure-database
│   │
│   └── api-client/              # 服务间通信客户端
│       └── src/                 # @repair/api-client
│
├── tools/                       # 工具和脚本
│   ├── generators/              # 自定义代码生成器
│   └── scripts/                 # 构建脚本
│
├── nx.json                      # NX 配置
├── workspace.json               # Workspace 配置
└── tsconfig.base.json           # TypeScript 基础配置
```

### Path Alias 配置

NX 自动配置 `@repair/*` 路径别名,简化导入:

```json
// tsconfig.base.json
{
  "compilerOptions": {
    "paths": {
      "@repair/shared-types": ["libs/shared/types/src/index.ts"],
      "@repair/shared-utils": ["libs/shared/utils/src/index.ts"],
      "@repair/api-client": ["libs/api-client/src/index.ts"],
      "@repair/infrastructure-redis": ["libs/infrastructure/redis/src/index.ts"],
      "@repair/infrastructure-minio": ["libs/infrastructure/minio/src/index.ts"],
      "@repair/infrastructure-bullmq": ["libs/infrastructure/bullmq/src/index.ts"]
    }
  }
}
```

**使用示例**:

```typescript
// ✅ 使用路径别名（推荐）
import { User } from '@repair/shared-types';
import { hashPassword } from '@repair/shared-utils';
import { PaymentClient } from '@repair/api-client';

// ❌ 相对路径（避免）
import { User } from '../../../libs/shared/types/src/user';
```

### 依赖图示例

```typescript
// apps/order-service 的依赖
order-service
  ├── @repair/shared-types       // 共享类型
  ├── @repair/shared-utils       // 工具函数
  ├── @repair/api-client         // API 客户端
  ├── @repair/infrastructure-redis    // Redis 连接
  └── @repair/infrastructure-bullmq   // 队列管理

// 查看完整依赖图
// nx graph
```

### 快速参考

详细 NX 配置和使用请参考: [15-nx-monorepo.md](./15-nx-monorepo.md)

---

## Monorepo 结构详解

### 为什么使用 Monorepo？

**优点**:
- **代码复用**: 共享类型、工具、配置
- **统一依赖**: 版本管理简单，避免冲突
- **原子提交**: 跨服务修改在一个 PR 完成
- **统一构建**: 共享 CI/CD 流程

**缺点**:
- **仓库体积大**: 需要 Git LFS 管理大文件
- **构建时间长**: 需要增量构建优化
- **权限管理**: 需要 CODEOWNERS 配置

### NX 目录结构（完整版）

```
repair/                                    # NX Workspace
├── apps/                                  # 微服务应用（可部署）
│   ├── gateway/                           # API 网关
│   │   ├── src/
│   │   │   ├── main.ts                    # 入口文件
│   │   │   ├── routes/                    # 路由定义
│   │   │   └── middleware/                # 中间件
│   │   ├── project.json                   # NX 项目配置
│   │   └── tsconfig.json
│   │
│   ├── auth-service/                      # 认证服务
│   │   ├── src/
│   │   │   ├── main.ts
│   │   │   ├── modules/
│   │   │   │   └── auth/
│   │   │   │       ├── index.ts           # 路由
│   │   │   │       ├── model.ts           # 数据模型
│   │   │   │       └── service.ts         # 业务逻辑
│   │   │   └── database/
│   │   │       ├── index.ts               # 连接池
│   │   │       └── schema.ts              # Better Auth schema
│   │   └── project.json
│   │
│   ├── user-service/                      # 用户服务
│   │   ├── src/
│   │   │   ├── main.ts
│   │   │   ├── modules/user/
│   │   │   └── database/
│   │   └── project.json
│   │
│   ├── order-service/                     # 订单服务
│   │   ├── src/
│   │   │   ├── main.ts
│   │   │   ├── modules/
│   │   │   │   ├── order/                 # 订单管理
│   │   │   │   └── cart/                  # 购物车
│   │   │   └── database/
│   │   └── project.json
│   │
│   ├── payment-service/                   # 支付服务
│   │   ├── src/
│   │   │   ├── main.ts
│   │   │   ├── modules/
│   │   │   │   ├── payment/               # 支付处理
│   │   │   │   └── refund/                # 退款处理
│   │   │   ├── workers/                   # BullMQ 消费者
│   │   │   └── database/
│   │   └── project.json
│   │
│   └── message-service/                   # 消息服务
│       ├── src/
│       │   ├── main.ts
│       │   ├── modules/
│       │   │   ├── notification/          # 通知管理
│       │   │   ├── email/                 # 邮件发送
│       │   │   └── sms/                   # 短信发送
│       │   ├── workers/                   # 队列消费者
│       │   └── websocket/                 # WebSocket 服务器
│       └── project.json
│
├── libs/                                  # 共享库（不可部署）
│   ├── shared/                            # 通用共享库
│   │   ├── types/                         # @repair/shared-types
│   │   │   ├── src/
│   │   │   │   ├── index.ts
│   │   │   │   ├── user.ts                # 用户类型
│   │   │   │   ├── order.ts               # 订单类型
│   │   │   │   ├── payment.ts             # 支付类型
│   │   │   │   └── api.ts                 # API 响应类型
│   │   │   └── project.json
│   │   │
│   │   ├── utils/                         # @repair/shared-utils
│   │   │   ├── src/
│   │   │   │   ├── index.ts
│   │   │   │   ├── crypto.ts              # 加密工具
│   │   │   │   ├── validation.ts          # 验证器
│   │   │   │   ├── date.ts                # 日期处理
│   │   │   │   └── logger.ts              # 日志工具
│   │   │   └── project.json
│   │   │
│   │   └── config/                        # @repair/shared-config
│   │       ├── src/
│   │       │   ├── env.ts                 # 环境变量
│   │       │   └── constants.ts           # 常量
│   │       └── project.json
│   │
│   ├── infrastructure/                    # 基础设施库
│   │   ├── redis/                         # @repair/infrastructure-redis
│   │   │   ├── src/
│   │   │   │   ├── index.ts
│   │   │   │   ├── client.ts              # Redis 客户端
│   │   │   │   ├── cache.ts               # 缓存服务
│   │   │   │   └── pubsub.ts              # 发布订阅
│   │   │   └── project.json
│   │   │
│   │   ├── minio/                         # @repair/infrastructure-minio
│   │   │   ├── src/
│   │   │   │   ├── index.ts
│   │   │   │   ├── client.ts              # MinIO 客户端
│   │   │   │   └── storage.ts             # 文件存储
│   │   │   └── project.json
│   │   │
│   │   ├── bullmq/                        # @repair/infrastructure-bullmq
│   │   │   ├── src/
│   │   │   │   ├── index.ts
│   │   │   │   ├── factory.ts             # 队列工厂
│   │   │   │   └── worker.ts              # Worker 基类
│   │   │   └── project.json
│   │   │
│   │   └── database/                      # @repair/infrastructure-database
│   │       ├── src/
│   │       │   ├── index.ts
│   │       │   └── pool.ts                # 连接池配置
│   │       └── project.json
│   │
│   └── api-client/                        # @repair/api-client
│       ├── src/
│       │   ├── index.ts
│       │   ├── auth.ts                    # Auth Service 客户端
│       │   ├── user.ts                    # User Service 客户端
│       │   ├── order.ts                   # Order Service 客户端
│       │   └── payment.ts                 # Payment Service 客户端
│       └── project.json
│
├── tools/                                 # 工具和脚本
│   ├── generators/                        # 自定义代码生成器
│   │   ├── service/                       # 生成微服务
│   │   └── lib/                           # 生成共享库
│   └── scripts/                           # 构建脚本
│       ├── setup-db.ts
│       └── seed-data.ts
│
├── infrastructure/                        # 基础设施配置
│   └── podman/
│       ├── docker-compose.yml
│       ├── postgres.yml
│       ├── redis.yml
│       └── minio.yml
│
├── docs/                                  # 文档
│   └── micro/
│
├── nx.json                                # NX 配置
├── workspace.json                         # Workspace 配置
├── tsconfig.base.json                     # TypeScript 基础配置
├── package.json                           # 根 package.json
└── bun.lockb                              # 依赖锁文件
```

### Workspace 配置

**根 `package.json`**:

```json
{
  "name": "repair",
  "version": "1.0.0",
  "private": true,
  "workspaces": [
    "apps/*",
    "packages/*"
  ],
  "scripts": {
    "dev": "bun run --filter ./apps/* dev",
    "dev:gateway": "bun run --filter ./apps/gateway dev",
    "dev:auth": "bun run --filter ./apps/auth-service dev",
    "dev:user": "bun run --filter ./apps/user-service dev",
    "build": "bun run --filter ./apps/* build",
    "test": "bun test",
    "lint": "eslint apps packages",
    "format": "prettier --write \"**/*.{ts,tsx,json,md}\""
  },
  "devDependencies": {
    "@types/bun": "latest",
    "typescript": "^5.3.0",
    "eslint": "^8.56.0",
    "prettier": "^3.2.0"
  }
}
```

### 依赖管理

**共享依赖** (根 `package.json`):

```json
{
  "dependencies": {
    "elysia": "latest",
    "drizzle-orm": "^0.44.0"
  }
}
```

**服务特定依赖** (apps/auth-service/package.json):

```json
{
  "name": "@repair/auth-service",
  "version": "1.0.0",
  "dependencies": {
    "@repair/shared-types": "workspace:*",
    "@repair/shared-utils": "workspace:*",
    "better-auth": "^1.3.0"
  },
  "scripts": {
    "dev": "bun run --watch src/index.ts",
    "start": "bun run src/index.ts",
    "build": "bun build src/index.ts --outdir ./dist --target node"
  }
}
```

---

## 微服务拆分策略

### 拆分原则

**DDD (Domain-Driven Design)**:
1. **按业务领域拆分**: 认证、用户、订单、支付
2. **高内聚低耦合**: 服务内部功能强相关，服务间独立
3. **单一职责**: 每个服务负责一个业务边界

**拆分示例**:

```
原单体应用:
├── src/
│   ├── auth.ts          # 认证逻辑
│   ├── user.ts          # 用户管理
│   ├── order.ts         # 订单处理
│   └── payment.ts       # 支付处理

拆分后:
├── auth-service         # 认证服务（JWT、Session）
├── user-service         # 用户服务（CRUD、Profile）
├── order-service        # 订单服务（创建、查询）
└── payment-service      # 支付服务（第三方集成）
```

### 何时拆分？

**适合拆分的场景**:
- ✅ 不同团队负责不同业务
- ✅ 业务模块需要独立扩展
- ✅ 技术栈差异（Node.js + Python）
- ✅ 数据安全隔离（用户数据 vs 日志数据）

**不适合拆分的场景**:
- ❌ 团队人数 < 5 人
- ❌ 业务逻辑高度耦合
- ❌ 没有清晰的业务边界
- ❌ 基础设施不成熟（无 DevOps）

### Repair 项目拆分方案

**注意**: Traefik 作为 API Gateway 提供路由、速率限制、负载均衡、SSL 终止等功能,不属于业务微服务。

| 服务 | 职责 | 数据库 | 端口 |
|------|------|--------|------|
| **Auth Service** | 认证、授权、Session 管理 | auth_db (独立) | 3001 |
| **User Service** | 用户 CRUD、Profile、头像上传 | user_db (独立) | 3002 |
| **Order Service** | 订单管理、购物车 | order_db | 3003 |
| **Payment Service** | 支付处理、退款、第三方集成 | payment_db | 3004 |
| **Message Service** | 通知、邮件、短信、WebSocket | message_db | 3005 |

**API Gateway (Traefik)**:
- 统一入口、路由转发
- 速率限制、SSL/TLS 终止
- 服务发现、负载均衡
- 不需要独立数据库 (Stateless)

---

## 服务边界设计

### 数据库隔离策略

**每个服务独立数据库**:

```yaml
# docker-compose.yml
services:
  postgres-auth:
    image: postgres:18-alpine
    environment:
      POSTGRES_DB: auth_db
      POSTGRES_USER: auth_user
      POSTGRES_PASSWORD: auth_pass

  postgres-user:
    image: postgres:18-alpine
    environment:
      POSTGRES_DB: user_db
      POSTGRES_USER: user_user
      POSTGRES_PASSWORD: user_pass
```

**共享数据库不同 Schema** (不推荐):

```sql
-- 仅用于开发环境简化
CREATE SCHEMA auth;
CREATE SCHEMA users;
CREATE SCHEMA orders;

-- Auth Service 仅访问 auth schema
SET search_path TO auth;
```

### 跨服务数据访问

**错误做法** (直接跨库查询):

```typescript
// ❌ User Service 直接查询 Auth DB
import { authDb } from '@repair/auth-service/database';

const user = await authDb.select().from(authUsers).where(...);
```

**正确做法** (通过 API 调用):

```typescript
// ✅ User Service 调用 Auth Service API
const authClient = createAuthClient('http://auth-service:3001');
const session = await authClient.validateSession(token);
```

---

## 五大核心服务详解

**注意**: 本项目使用 **Traefik** 作为 API Gateway,负责路由转发、速率限制、负载均衡、SSL 终止等功能。Traefik 不属于业务微服务,而是基础设施层组件。以下介绍的是 5 个业务微服务。

**Traefik 的职责** (API Gateway):
- 统一入口 (https://localhost)
- 路由转发到后端服务
- 速率限制和 DDoS 防护
- SSL/TLS 终止
- 服务发现和负载均衡
- 健康检查和故障转移

**Traefik 配置示例** (`traefik/dynamic.yml`):

```yaml
http:
  routers:
    auth-router:
      rule: "PathPrefix(`/api/auth`)"
      service: auth-service
      tls: {}

    user-router:
      rule: "PathPrefix(`/api/users`)"
      service: user-service
      tls: {}

  services:
    auth-service:
      loadBalancer:
        servers:
          - url: "http://auth-service:3001"

    user-service:
      loadBalancer:
        servers:
          - url: "http://user-service:3002"
```

---

### 1. Auth Service (认证服务)

**职责**:
- 用户注册/登录
- JWT 生成和验证
- Session 管理（Redis 存储）
- 密码重置
- 邮箱验证
- OAuth 社交登录（GitHub/Google/微信）

**实现**: `apps/auth-service/src/modules/auth/index.ts`

```typescript
import { Elysia, t } from 'elysia';
import { auth } from './service';

export const authPlugin = new Elysia({ prefix: '/api/auth' })
  // Better Auth 原生路由
  .all('/*', async ({ request }) => {
    return auth.handler(request);
  })

  // 获取当前 Session
  .get('/session', async ({ request }) => {
    const session = await auth.api.getSession({
      headers: request.headers,
    });

    return session || { user: null, session: null };
  }, {
    response: t.Object({
      user: t.Nullable(t.Object({
        id: t.String(),
        email: t.String(),
        name: t.String(),
        emailVerified: t.Boolean(),
      })),
      session: t.Nullable(t.Object({
        id: t.String(),
        expiresAt: t.Date(),
      })),
    }),
  })

  // 登出
  .post('/signout', async ({ request }) => {
    await auth.api.signOut({ headers: request.headers });
    return { success: true };
  });
```

**`service.ts`** (Better Auth 配置 + Redis Session):

```typescript
import { betterAuth } from 'better-auth';
import { drizzleAdapter } from 'better-auth/adapters/drizzle';
import { db } from '../../database';
import { RedisClient } from '@repair/infrastructure-redis';

export const auth = betterAuth({
  database: drizzleAdapter(db, { provider: 'pg' }),

  emailAndPassword: {
    enabled: true,
    requireEmailVerification: true,
    sendEmailVerificationOnSignUp: true,
  },

  // Session 存储在 Redis
  session: {
    expiresIn: 60 * 60 * 24 * 7, // 7 天
    updateAge: 60 * 60 * 24, // 1 天
    cookieName: 'repair_session',

    // 自定义 Session 存储（Redis）
    customSessionStorage: {
      async get(sessionId: string) {
        const data = await RedisClient.get(`session:${sessionId}`);
        return data ? JSON.parse(data) : null;
      },

      async set(sessionId: string, session: any) {
        await RedisClient.setex(
          `session:${sessionId}`,
          60 * 60 * 24 * 7, // 7 天过期
          JSON.stringify(session)
        );
      },

      async delete(sessionId: string) {
        await RedisClient.del(`session:${sessionId}`);
      },
    },
  },

  // OAuth 社交登录
  socialProviders: {
    github: {
      clientId: process.env.GITHUB_CLIENT_ID!,
      clientSecret: process.env.GITHUB_CLIENT_SECRET!,
    },
    google: {
      clientId: process.env.GOOGLE_CLIENT_ID!,
      clientSecret: process.env.GOOGLE_CLIENT_SECRET!,
    },
  },

  // JWT 配置
  jwt: {
    secret: process.env.JWT_SECRET!,
    expiresIn: '7d',
  },

  advanced: {
    generateId: () => crypto.randomUUID(),
  },
});

export type Session = typeof auth.$Infer.Session;
export type User = typeof auth.$Infer.User;
```

### 2. User Service (用户服务)

**职责**:
- 用户 CRUD 操作
- Profile 管理
- 头像上传（MinIO 集成）
- 用户搜索
- 权限管理

**技术栈**:
- Drizzle ORM 读写分离
- MinIO 文件存储
- Redis 缓存用户信息

**实现**: `apps/user-service/src/modules/user/index.ts`

```typescript
import { Elysia, t } from 'elysia';
import { userService } from './service';
import { requireAuth } from './middleware';

export const userPlugin = new Elysia({ prefix: '/api/users' })
  // 获取用户列表（需认证）
  .get('/', async ({ request, query }) => {
    await requireAuth(request);

    const { page = 1, limit = 10 } = query;
    return userService.listUsers({ page, limit });
  }, {
    query: t.Object({
      page: t.Optional(t.Number({ minimum: 1 })),
      limit: t.Optional(t.Number({ minimum: 1, maximum: 100 })),
    }),
  })

  // 获取单个用户
  .get('/:id', async ({ request, params }) => {
    await requireAuth(request);
    return userService.getUserById(params.id);
  })

  // 获取当前用户
  .get('/me', async ({ request }) => {
    const session = await requireAuth(request);
    return session.user;
  })

  // 更新用户信息
  .patch('/:id', async ({ request, params, body }) => {
    const session = await requireAuth(request);

    // 权限检查
    if (session.user.id !== params.id) {
      throw new Error('Forbidden');
    }

    return userService.updateUser(params.id, body);
  }, {
    body: t.Object({
      name: t.Optional(t.String()),
      avatar: t.Optional(t.String({ format: 'uri' })),
    }),
  })

  // 上传头像（MinIO 集成）
  .post('/avatar', async ({ request, body }) => {
    const session = await requireAuth(request);

    // 上传文件到 MinIO
    const { MinIOClient } = await import('@repair/infrastructure-minio');

    const fileName = `avatars/${session.user.id}-${Date.now()}.${body.file.type.split('/')[1]}`;
    await MinIOClient.putObject('repair-users', fileName, body.file, {
      'Content-Type': body.file.type,
    });

    // 生成访问 URL（7 天有效期）
    const avatarUrl = await MinIOClient.presignedGetObject('repair-users', fileName, 7 * 24 * 60 * 60);

    // 更新用户头像 URL
    await userService.updateUser(session.user.id, { avatar: avatarUrl });

    return { avatarUrl };
  }, {
    body: t.Object({
      file: t.File({
        type: ['image/jpeg', 'image/png', 'image/webp'],
        maxSize: 5 * 1024 * 1024, // 5MB
      }),
    }),
  });
```

**`service.ts`** (业务逻辑):

```typescript
import { db } from '../../database';
import { users } from '../../database/schema';
import { eq } from 'drizzle-orm';

export const userService = {
  async listUsers({ page, limit }: { page: number; limit: number }) {
    const offset = (page - 1) * limit;

    const results = await db
      .select()
      .from(users)
      .limit(limit)
      .offset(offset);

    const total = await db.select({ count: count() }).from(users);

    return {
      users: results,
      pagination: {
        page,
        limit,
        total: total[0].count,
        totalPages: Math.ceil(total[0].count / limit),
      },
    };
  },

  async getUserById(id: string) {
    const [user] = await db.select().from(users).where(eq(users.id, id));

    if (!user) {
      throw new Error('User not found');
    }

    return user;
  },

  async updateUser(id: string, data: { name?: string; avatar?: string }) {
    const [updated] = await db
      .update(users)
      .set({ ...data, updatedAt: new Date() })
      .where(eq(users.id, id))
      .returning();

    return updated;
  },
};
```

**`middleware.ts`** (认证中间件):

```typescript
import { AuthClient } from '@repair/api-client';

export async function requireAuth(request: Request) {
  const session = await AuthClient.getSession({ headers: request.headers });

  if (!session || !session.user) {
    throw new Error('Unauthorized: Authentication required');
  }

  return session;
}
```

### 3. Order Service (订单服务)

**职责**:
- 订单创建和管理
- 购物车管理
- 订单状态流转
- 与 Payment Service 集成

**订单状态机**:

```
CART (购物车)
  → PENDING (待支付)
    → PAID (已支付)
      → PROCESSING (处理中)
        → SHIPPED (已发货)
          → COMPLETED (已完成)

可能的状态:
- CANCELLED (已取消) - 可从 PENDING/PAID 转换
- REFUNDED (已退款) - 可从 PAID/PROCESSING 转换
```

**实现**: `apps/order-service/src/modules/order/index.ts`

```typescript
import { Elysia, t } from 'elysia';
import { orderService } from './service';
import { requireAuth } from './middleware';

export const orderPlugin = new Elysia({ prefix: '/api/orders' })
  // 创建订单
  .post('/', async ({ request, body }) => {
    const session = await requireAuth(request);

    // 1. 创建订单
    const order = await orderService.createOrder({
      userId: session.user.id,
      items: body.items,
      shippingAddress: body.shippingAddress,
    });

    // 2. 调用 Payment Service 创建支付单
    const { PaymentClient } = await import('@repair/api-client');
    const payment = await PaymentClient.createPayment({
      orderId: order.id,
      amount: order.total,
      userId: session.user.id,
    });

    return {
      order,
      paymentId: payment.id,
      payUrl: payment.payUrl,
    };
  }, {
    body: t.Object({
      items: t.Array(t.Object({
        productId: t.String(),
        quantity: t.Number({ minimum: 1 }),
        price: t.Number({ minimum: 0 }),
      })),
      shippingAddress: t.Object({
        address: t.String(),
        city: t.String(),
        postalCode: t.String(),
      }),
    }),
  })

  // 获取订单列表
  .get('/', async ({ request, query }) => {
    const session = await requireAuth(request);

    return orderService.listOrders({
      userId: session.user.id,
      status: query.status,
      page: query.page || 1,
      limit: query.limit || 10,
    });
  })

  // 获取订单详情
  .get('/:id', async ({ request, params }) => {
    const session = await requireAuth(request);

    const order = await orderService.getOrderById(params.id);

    // 权限检查
    if (order.userId !== session.user.id) {
      throw new Error('Forbidden');
    }

    return order;
  })

  // 取消订单
  .post('/:id/cancel', async ({ request, params }) => {
    const session = await requireAuth(request);

    const order = await orderService.cancelOrder(params.id, session.user.id);

    // 如果已支付,触发退款
    if (order.status === 'PAID') {
      const { PaymentClient } = await import('@repair/api-client');
      await PaymentClient.refund({
        orderId: order.id,
        reason: 'User cancelled',
      });
    }

    return order;
  });
```

**`service.ts`** (订单业务逻辑):

```typescript
import { db } from '../../database';
import { orders, orderItems } from '../../database/schema';
import { eq, and } from 'drizzle-orm';

type OrderStatus = 'CART' | 'PENDING' | 'PAID' | 'PROCESSING' | 'SHIPPED' | 'COMPLETED' | 'CANCELLED' | 'REFUNDED';

export const orderService = {
  async createOrder(data: {
    userId: string;
    items: Array<{ productId: string; quantity: number; price: number }>;
    shippingAddress: any;
  }) {
    return await db.transaction(async (tx) => {
      // 1. 计算总价
      const total = data.items.reduce((sum, item) => sum + item.price * item.quantity, 0);

      // 2. 创建订单
      const [order] = await tx.insert(orders).values({
        userId: data.userId,
        total,
        status: 'PENDING',
        shippingAddress: data.shippingAddress,
      }).returning();

      // 3. 创建订单项
      await tx.insert(orderItems).values(
        data.items.map(item => ({
          orderId: order.id,
          productId: item.productId,
          quantity: item.quantity,
          price: item.price,
        }))
      );

      return order;
    });
  },

  async updateOrderStatus(orderId: string, status: OrderStatus) {
    const [order] = await db
      .update(orders)
      .set({ status, updatedAt: new Date() })
      .where(eq(orders.id, orderId))
      .returning();

    // 发布事件到 Redis
    const { PubSubService } = await import('@repair/infrastructure-redis');
    await PubSubService.publish('order.status.changed', {
      orderId,
      status,
    });

    return order;
  },

  async listOrders({ userId, status, page, limit }: any) {
    const offset = (page - 1) * limit;

    const conditions = [eq(orders.userId, userId)];
    if (status) {
      conditions.push(eq(orders.status, status));
    }

    const results = await db
      .select()
      .from(orders)
      .where(and(...conditions))
      .limit(limit)
      .offset(offset)
      .orderBy(orders.createdAt);

    return results;
  },

  async getOrderById(orderId: string) {
    const [order] = await db
      .select()
      .from(orders)
      .where(eq(orders.id, orderId));

    if (!order) {
      throw new Error('Order not found');
    }

    // 查询订单项
    const items = await db
      .select()
      .from(orderItems)
      .where(eq(orderItems.orderId, orderId));

    return { ...order, items };
  },

  async cancelOrder(orderId: string, userId: string) {
    const order = await this.getOrderById(orderId);

    if (order.userId !== userId) {
      throw new Error('Forbidden');
    }

    if (!['PENDING', 'PAID'].includes(order.status)) {
      throw new Error('Order cannot be cancelled');
    }

    return this.updateOrderStatus(orderId, 'CANCELLED');
  },
};
```

### 4. Payment Service (支付服务)

**职责**:
- 创建支付订单
- 第三方支付集成（Stripe 示例）
- 支付回调处理（BullMQ 异步）
- 退款处理
- 支付状态查询

**技术栈**:
- BullMQ 异步队列
- Stripe SDK
- Webhook 处理

**实现**: `apps/payment-service/src/modules/payment/index.ts`

```typescript
import { Elysia, t } from 'elysia';
import { paymentService } from './service';
import { requireAuth } from './middleware';
import Stripe from 'stripe';

const stripe = new Stripe(process.env.STRIPE_SECRET_KEY!, {
  apiVersion: '2023-10-16',
});

export const paymentPlugin = new Elysia({ prefix: '/api/payments' })
  // 创建支付订单
  .post('/', async ({ request, body }) => {
    const session = await requireAuth(request);

    // 1. 创建支付记录
    const payment = await paymentService.createPayment({
      orderId: body.orderId,
      amount: body.amount,
      userId: session.user.id,
    });

    // 2. 调用 Stripe 创建支付意图
    const paymentIntent = await stripe.paymentIntents.create({
      amount: body.amount * 100, // Stripe 使用分
      currency: 'usd',
      metadata: {
        paymentId: payment.id,
        orderId: body.orderId,
      },
    });

    // 3. 更新支付记录
    await paymentService.updatePayment(payment.id, {
      stripePaymentIntentId: paymentIntent.id,
      status: 'PENDING',
    });

    return {
      id: payment.id,
      clientSecret: paymentIntent.client_secret,
      payUrl: `/checkout?payment_intent=${paymentIntent.id}`,
    };
  }, {
    body: t.Object({
      orderId: t.String(),
      amount: t.Number({ minimum: 0 }),
    }),
  })

  // Stripe Webhook（处理支付回调）
  .post('/webhook/stripe', async ({ request }) => {
    const sig = request.headers.get('stripe-signature')!;
    const payload = await request.text();

    const event = stripe.webhooks.constructEvent(
      payload,
      sig,
      process.env.STRIPE_WEBHOOK_SECRET!
    );

    // 将事件放入队列异步处理
    const { QueueFactory } = await import('@repair/infrastructure-bullmq');
    const paymentQueue = QueueFactory.create('payments');

    await paymentQueue.add('stripe-webhook', {
      eventType: event.type,
      eventData: event.data,
    });

    return { received: true };
  })

  // 查询支付状态
  .get('/:id', async ({ request, params }) => {
    await requireAuth(request);

    return paymentService.getPaymentById(params.id);
  })

  // 退款
  .post('/:id/refund', async ({ request, params, body }) => {
    await requireAuth(request);

    const payment = await paymentService.getPaymentById(params.id);

    // 调用 Stripe 退款
    const refund = await stripe.refunds.create({
      payment_intent: payment.stripePaymentIntentId,
      reason: body.reason,
    });

    // 更新支付状态
    await paymentService.updatePayment(params.id, {
      status: 'REFUNDED',
      refundId: refund.id,
    });

    return { success: true, refundId: refund.id };
  }, {
    body: t.Object({
      reason: t.String(),
    }),
  });
```

**BullMQ Worker** (异步处理支付回调):

```typescript
// apps/payment-service/src/workers/payment-worker.ts
import { Worker } from 'bullmq';
import { RedisClient } from '@repair/infrastructure-redis';
import { paymentService } from '../modules/payment/service';
import { OrderClient } from '@repair/api-client';

const paymentWorker = new Worker(
  'payments',
  async (job) => {
    const { eventType, eventData } = job.data;

    switch (eventType) {
      case 'payment_intent.succeeded': {
        const paymentIntent = eventData.object;
        const paymentId = paymentIntent.metadata.paymentId;

        // 1. 更新支付状态
        await paymentService.updatePayment(paymentId, {
          status: 'SUCCESS',
          paidAt: new Date(),
        });

        // 2. 通知 Order Service 更新订单状态
        const payment = await paymentService.getPaymentById(paymentId);
        await OrderClient.updateStatus(payment.orderId, 'PAID');

        // 3. 发送通知（调用 Message Service）
        const { MessageClient } = await import('@repair/api-client');
        await MessageClient.sendNotification({
          userId: payment.userId,
          type: 'payment_success',
          data: { orderId: payment.orderId, amount: payment.amount },
        });

        break;
      }

      case 'payment_intent.payment_failed': {
        const paymentIntent = eventData.object;
        const paymentId = paymentIntent.metadata.paymentId;

        await paymentService.updatePayment(paymentId, {
          status: 'FAILED',
          failureReason: paymentIntent.last_payment_error?.message,
        });

        break;
      }
    }
  },
  {
    connection: RedisClient,
    concurrency: 5,
  }
);

export default paymentWorker;
```

### 5. Message Service (消息服务)

**职责**:
- 站内通知管理
- 邮件发送（异步队列）
- 短信发送（异步队列）
- WebSocket 实时推送
- 消息模板管理

**技术栈**:
- BullMQ 消息队列
- WebSocket (Elysia WS)
- Resend (邮件)
- Twilio (短信)

**实现**: `apps/message-service/src/modules/notification/index.ts`

```typescript
import { Elysia, t } from 'elysia';
import { notificationService } from './service';
import { requireAuth } from './middleware';
import { QueueFactory } from '@repair/infrastructure-bullmq';

const emailQueue = QueueFactory.create('emails');
const smsQueue = QueueFactory.create('sms');

export const notificationPlugin = new Elysia({ prefix: '/api/notifications' })
  // 发送通知
  .post('/', async ({ request, body }) => {
    await requireAuth(request);

    // 1. 创建站内通知
    const notification = await notificationService.create({
      userId: body.userId,
      type: body.type,
      title: body.title,
      content: body.content,
    });

    // 2. 通过 WebSocket 实时推送
    const { WSManager } = await import('../../websocket');
    WSManager.sendToUser(body.userId, {
      type: 'notification',
      data: notification,
    });

    // 3. 如果需要发送邮件
    if (body.sendEmail) {
      await emailQueue.add('send-email', {
        to: body.userEmail,
        subject: body.title,
        html: body.content,
      });
    }

    // 4. 如果需要发送短信
    if (body.sendSMS) {
      await smsQueue.add('send-sms', {
        to: body.userPhone,
        message: body.content,
      });
    }

    return notification;
  }, {
    body: t.Object({
      userId: t.String(),
      type: t.String(),
      title: t.String(),
      content: t.String(),
      sendEmail: t.Optional(t.Boolean()),
      sendSMS: t.Optional(t.Boolean()),
      userEmail: t.Optional(t.String()),
      userPhone: t.Optional(t.String()),
    }),
  })

  // 获取用户通知列表
  .get('/', async ({ request, query }) => {
    const session = await requireAuth(request);

    return notificationService.listByUser({
      userId: session.user.id,
      unreadOnly: query.unreadOnly === 'true',
      page: query.page || 1,
      limit: query.limit || 20,
    });
  })

  // 标记为已读
  .patch('/:id/read', async ({ request, params }) => {
    const session = await requireAuth(request);

    return notificationService.markAsRead(params.id, session.user.id);
  });
```

**WebSocket 服务器** (`apps/message-service/src/websocket/index.ts`):

```typescript
import { Elysia } from 'elysia';
import { ws } from '@elysiajs/ws';

// WebSocket 连接管理
const connections = new Map<string, Set<WebSocket>>();

export const WSManager = {
  addConnection(userId: string, socket: WebSocket) {
    if (!connections.has(userId)) {
      connections.set(userId, new Set());
    }
    connections.get(userId)!.add(socket);
  },

  removeConnection(userId: string, socket: WebSocket) {
    const userSockets = connections.get(userId);
    if (userSockets) {
      userSockets.delete(socket);
      if (userSockets.size === 0) {
        connections.delete(userId);
      }
    }
  },

  sendToUser(userId: string, message: any) {
    const userSockets = connections.get(userId);
    if (userSockets) {
      const payload = JSON.stringify(message);
      userSockets.forEach(socket => {
        if (socket.readyState === WebSocket.OPEN) {
          socket.send(payload);
        }
      });
    }
  },
};

export const wsPlugin = new Elysia()
  .use(ws())
  .ws('/ws', {
    open(ws) {
      // 从查询参数获取 userId
      const userId = new URL(ws.data.request.url).searchParams.get('userId');
      if (userId) {
        ws.data.userId = userId;
        WSManager.addConnection(userId, ws.raw);
        console.log(`User ${userId} connected`);
      }
    },

    message(ws, message) {
      // 处理客户端消息（如心跳）
      if (message === 'ping') {
        ws.send('pong');
      }
    },

    close(ws) {
      if (ws.data.userId) {
        WSManager.removeConnection(ws.data.userId, ws.raw);
        console.log(`User ${ws.data.userId} disconnected`);
      }
    },
  });
```

**邮件队列 Worker**:

```typescript
// apps/message-service/src/workers/email-worker.ts
import { Worker } from 'bullmq';
import { RedisClient } from '@repair/infrastructure-redis';
import { Resend } from 'resend';

const resend = new Resend(process.env.RESEND_API_KEY);

const emailWorker = new Worker(
  'emails',
  async (job) => {
    const { to, subject, html } = job.data;

    await resend.emails.send({
      from: 'noreply@repair.com',
      to,
      subject,
      html,
    });

    console.log(`Email sent to ${to}`);
  },
  {
    connection: RedisClient,
    concurrency: 10,
  }
);

export default emailWorker;
```

---

## 服务间通信模式

微服务间通信支持三种模式:同步 HTTP、异步消息队列、事件驱动。

### 1. 同步通信 (HTTP/REST)

**适用场景**: 需要立即响应的操作

**使用 @repair/api-client**:

```typescript
// Order Service 调用 Payment Service
import { PaymentClient } from '@repair/api-client';

export const orderService = {
  async createOrder(orderData) {
    // 1. 创建订单
    const order = await db.insert(orders).values(orderData).returning();

    // 2. 同步调用 Payment Service 创建支付
    const payment = await PaymentClient.createPayment({
      orderId: order.id,
      amount: order.total,
      userId: orderData.userId,
    });

    return { order, payment };
  },
};
```

**API Client 实现** (`libs/api-client/src/payment.ts`):

```typescript
export const PaymentClient = {
  baseUrl: process.env.PAYMENT_SERVICE_URL || 'http://payment-service:3004',

  async createPayment(data: { orderId: string; amount: number; userId: string }) {
    const response = await fetch(`${this.baseUrl}/api/payments`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(data),
    });

    if (!response.ok) {
      throw new Error(`Payment creation failed: ${response.statusText}`);
    }

    return response.json();
  },

  async getPayment(paymentId: string) {
    const response = await fetch(`${this.baseUrl}/api/payments/${paymentId}`);
    return response.json();
  },

  async refund(data: { orderId: string; reason: string }) {
    const response = await fetch(`${this.baseUrl}/api/payments/refund`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(data),
    });

    return response.json();
  },
};

// 类似地定义 OrderClient, UserClient, MessageClient
```

### 2. 异步通信 (BullMQ)

**适用场景**: 不需要立即响应、耗时操作、解耦服务

**Payment Service 触发通知**:

```typescript
// apps/payment-service/src/modules/payment/service.ts
import { QueueFactory } from '@repair/infrastructure-bullmq';

export const paymentService = {
  async processPaymentSuccess(paymentId: string) {
    const payment = await this.getPaymentById(paymentId);

    // 将通知任务放入队列（异步执行）
    const notificationQueue = QueueFactory.create('notifications');

    await notificationQueue.add('payment-success', {
      userId: payment.userId,
      orderId: payment.orderId,
      amount: payment.amount,
      type: 'payment_success',
    });

    // 立即返回,不等待通知发送完成
  },
};
```

**Message Service 消费队列**:

```typescript
// apps/message-service/src/workers/notification-worker.ts
import { Worker } from 'bullmq';
import { RedisClient } from '@repair/infrastructure-redis';
import { notificationService } from '../modules/notification/service';

const notificationWorker = new Worker(
  'notifications',
  async (job) => {
    const { userId, orderId, amount, type } = job.data;

    // 1. 创建站内通知
    await notificationService.create({
      userId,
      type,
      title: '支付成功',
      content: `您的订单 ${orderId} 已支付 $${amount}`,
    });

    // 2. 发送邮件（异步）
    const emailQueue = QueueFactory.create('emails');
    await emailQueue.add('send-email', {
      userId,
      template: 'payment-success',
      data: { orderId, amount },
    });
  },
  {
    connection: RedisClient,
    concurrency: 10, // 并发处理 10 个任务
  }
);

export default notificationWorker;
```

### 3. 事件驱动 (Redis Pub/Sub)

**适用场景**: 多个服务需要监听同一事件、实时性要求高

**Order Service 发布事件**:

```typescript
// apps/order-service/src/modules/order/service.ts
import { PubSubService } from '@repair/infrastructure-redis';

export const orderService = {
  async updateOrderStatus(orderId: string, status: string) {
    // 1. 更新数据库
    const [order] = await db
      .update(orders)
      .set({ status, updatedAt: new Date() })
      .where(eq(orders.id, orderId))
      .returning();

    // 2. 发布事件（多个服务可订阅）
    await PubSubService.publish('order.status.changed', {
      orderId: order.id,
      userId: order.userId,
      status: order.status,
      timestamp: Date.now(),
    });

    return order;
  },
};
```

**多个服务订阅同一事件**:

```typescript
// apps/message-service/src/subscribers/order-subscriber.ts
import { PubSubService } from '@repair/infrastructure-redis';
import { notificationService } from '../modules/notification/service';

// Message Service 订阅
PubSubService.subscribe('order.status.changed', async (data) => {
  await notificationService.create({
    userId: data.userId,
    type: 'order_status_update',
    title: '订单状态更新',
    content: `您的订单状态已变更为: ${data.status}`,
  });
});

// apps/analytics-service/src/subscribers/order-subscriber.ts
// Analytics Service 也订阅同一事件
PubSubService.subscribe('order.status.changed', async (data) => {
  await analyticsService.trackEvent({
    eventType: 'order_status_change',
    userId: data.userId,
    orderId: data.orderId,
    properties: { status: data.status },
  });
});
```

### 通信模式对比

| 特性 | HTTP (同步) | BullMQ (异步) | Redis Pub/Sub (事件) |
|------|------------|---------------|---------------------|
| **延迟** | 低（毫秒级） | 中（秒级） | 低（毫秒级） |
| **可靠性** | 失败立即返回 | 持久化,可重试 | 消息可能丢失 |
| **耦合度** | 高（直接依赖） | 低（队列解耦） | 极低（事件解耦） |
| **使用场景** | 同步查询/操作 | 耗时任务,批处理 | 广播通知,实时更新 |
| **示例** | 订单调支付 | 发送邮件 | 订单状态广播 |

---

## MinIO 文件存储集成

MinIO 用于存储用户头像、订单附件等文件。

### MinIO 基础设施库

**`libs/infrastructure/minio/src/client.ts`**:

```typescript
import { Client } from 'minio';

export const MinIOClient = new Client({
  endPoint: process.env.MINIO_ENDPOINT || 'localhost',
  port: parseInt(process.env.MINIO_PORT || '9000'),
  useSSL: process.env.MINIO_USE_SSL === 'true',
  accessKey: process.env.MINIO_ACCESS_KEY!,
  secretKey: process.env.MINIO_SECRET_KEY!,
});

// 确保 bucket 存在
export async function ensureBucket(bucketName: string) {
  const exists = await MinIOClient.bucketExists(bucketName);

  if (!exists) {
    await MinIOClient.makeBucket(bucketName, 'us-east-1');
    console.log(`Bucket "${bucketName}" created`);

    // 设置匿名只读策略（可选）
    const policy = {
      Version: '2012-10-17',
      Statement: [
        {
          Effect: 'Allow',
          Principal: { AWS: ['*'] },
          Action: ['s3:GetObject'],
          Resource: [`arn:aws:s3:::${bucketName}/*`],
        },
      ],
    };

    await MinIOClient.setBucketPolicy(bucketName, JSON.stringify(policy));
  }
}
```

**`libs/infrastructure/minio/src/storage.ts`**:

```typescript
import { MinIOClient } from './client';
import { Readable } from 'stream';

export const StorageService = {
  /**
   * 上传文件
   */
  async uploadFile(
    bucketName: string,
    fileName: string,
    file: File | Buffer | Readable,
    metadata?: Record<string, string>
  ) {
    await MinIOClient.putObject(bucketName, fileName, file, metadata);

    return {
      bucket: bucketName,
      fileName,
      url: `${process.env.MINIO_PUBLIC_URL}/${bucketName}/${fileName}`,
    };
  },

  /**
   * 生成预签名 URL（临时访问链接）
   */
  async getPresignedUrl(
    bucketName: string,
    fileName: string,
    expirySeconds: number = 3600 // 默认 1 小时
  ) {
    return await MinIOClient.presignedGetObject(bucketName, fileName, expirySeconds);
  },

  /**
   * 删除文件
   */
  async deleteFile(bucketName: string, fileName: string) {
    await MinIOClient.removeObject(bucketName, fileName);
  },

  /**
   * 列出文件
   */
  async listFiles(bucketName: string, prefix?: string) {
    const stream = MinIOClient.listObjectsV2(bucketName, prefix, true);
    const files: any[] = [];

    return new Promise((resolve, reject) => {
      stream.on('data', (obj) => files.push(obj));
      stream.on('end', () => resolve(files));
      stream.on('error', reject);
    });
  },
};
```

### User Service 头像上传完整示例

```typescript
// apps/user-service/src/modules/user/index.ts
import { Elysia, t } from 'elysia';
import { MinIOClient, StorageService, ensureBucket } from '@repair/infrastructure-minio';
import { userService } from './service';
import { requireAuth } from './middleware';

// 启动时确保 bucket 存在
await ensureBucket('repair-avatars');

export const userPlugin = new Elysia({ prefix: '/api/users' })
  // 上传头像
  .post('/avatar', async ({ request, body }) => {
    const session = await requireAuth(request);

    // 1. 验证文件类型和大小
    const allowedTypes = ['image/jpeg', 'image/png', 'image/webp'];
    if (!allowedTypes.includes(body.file.type)) {
      throw new Error('Invalid file type. Only JPEG, PNG, WEBP allowed.');
    }

    if (body.file.size > 5 * 1024 * 1024) {
      throw new Error('File size exceeds 5MB');
    }

    // 2. 生成唯一文件名
    const ext = body.file.type.split('/')[1];
    const fileName = `${session.user.id}-${Date.now()}.${ext}`;

    // 3. 上传到 MinIO
    const buffer = await body.file.arrayBuffer();
    await StorageService.uploadFile(
      'repair-avatars',
      fileName,
      Buffer.from(buffer),
      { 'Content-Type': body.file.type }
    );

    // 4. 生成访问 URL（7 天有效）
    const avatarUrl = await StorageService.getPresignedUrl(
      'repair-avatars',
      fileName,
      7 * 24 * 60 * 60
    );

    // 5. 更新用户记录
    await userService.updateUser(session.user.id, { avatar: avatarUrl });

    return {
      avatarUrl,
      fileName,
      expiresIn: 7 * 24 * 60 * 60,
    };
  }, {
    body: t.Object({
      file: t.File({
        type: ['image/jpeg', 'image/png', 'image/webp'],
        maxSize: 5 * 1024 * 1024,
      }),
    }),
  })

  // 删除头像
  .delete('/avatar', async ({ request }) => {
    const session = await requireAuth(request);
    const user = await userService.getUserById(session.user.id);

    if (user.avatar) {
      // 从 URL 提取文件名
      const fileName = user.avatar.split('/').pop()!;
      await StorageService.deleteFile('repair-avatars', fileName);

      // 清除数据库中的 avatar 字段
      await userService.updateUser(session.user.id, { avatar: null });
    }

    return { success: true };
  });
```

---

## BullMQ 队列设计

BullMQ 用于异步任务处理（邮件、短信、支付回调等）。

### 队列工厂库

**`libs/infrastructure/bullmq/src/factory.ts`**:

```typescript
import { Queue, Worker, QueueOptions, WorkerOptions } from 'bullmq';
import { RedisClient } from '@repair/infrastructure-redis';

const defaultQueueOptions: QueueOptions = {
  connection: RedisClient,
  defaultJobOptions: {
    attempts: 3, // 失败重试 3 次
    backoff: {
      type: 'exponential',
      delay: 5000, // 初始延迟 5 秒
    },
    removeOnComplete: {
      age: 3600, // 完成后 1 小时删除
      count: 1000, // 最多保留 1000 条
    },
    removeOnFail: {
      age: 7 * 24 * 3600, // 失败后保留 7 天
    },
  },
};

const queues = new Map<string, Queue>();

export const QueueFactory = {
  /**
   * 创建或获取队列
   */
  create(queueName: string, options?: Partial<QueueOptions>): Queue {
    if (queues.has(queueName)) {
      return queues.get(queueName)!;
    }

    const queue = new Queue(queueName, {
      ...defaultQueueOptions,
      ...options,
    });

    queues.set(queueName, queue);
    return queue;
  },

  /**
   * 获取所有队列
   */
  getAll(): Map<string, Queue> {
    return queues;
  },

  /**
   * 关闭所有队列
   */
  async closeAll() {
    for (const [name, queue] of queues) {
      await queue.close();
      console.log(`Queue "${name}" closed`);
    }
    queues.clear();
  },
};
```

**`libs/infrastructure/bullmq/src/worker.ts`**:

```typescript
import { Worker, WorkerOptions, Job } from 'bullmq';
import { RedisClient } from '@repair/infrastructure-redis';

export type JobHandler<T = any> = (job: Job<T>) => Promise<void>;

export function createWorker<T = any>(
  queueName: string,
  handler: JobHandler<T>,
  options?: Partial<WorkerOptions>
): Worker {
  const worker = new Worker<T>(queueName, handler, {
    connection: RedisClient,
    concurrency: 5, // 默认并发 5
    ...options,
  });

  // 监听事件
  worker.on('completed', (job) => {
    console.log(`[${queueName}] Job ${job.id} completed`);
  });

  worker.on('failed', (job, err) => {
    console.error(`[${queueName}] Job ${job?.id} failed:`, err.message);
  });

  return worker;
}
```

### 队列命名规范

| 队列名称 | 用途 | 服务 | 优先级 |
|---------|------|------|--------|
| `emails` | 发送邮件 | Message Service | Normal |
| `sms` | 发送短信 | Message Service | High |
| `notifications` | 站内通知 | Message Service | Normal |
| `payments` | 支付回调处理 | Payment Service | Critical |
| `exports` | 数据导出 | User/Order Service | Low |
| `analytics` | 数据分析 | Analytics Service | Low |

### Job 类型和优先级

```typescript
// Payment Service 示例
const paymentQueue = QueueFactory.create('payments');

// 高优先级:支付成功回调
await paymentQueue.add(
  'payment-success',
  { paymentId: '123', orderId: '456' },
  { priority: 1 } // 1 最高优先级
);

// 普通优先级:退款处理
await paymentQueue.add(
  'refund-process',
  { paymentId: '123', reason: 'User request' },
  { priority: 5 }
);

// 低优先级:数据同步
await paymentQueue.add(
  'sync-to-analytics',
  { paymentId: '123' },
  { priority: 10, delay: 60000 } // 延迟 1 分钟
);
```

### 重试策略

```typescript
// 自定义重试策略
const emailQueue = QueueFactory.create('emails', {
  defaultJobOptions: {
    attempts: 5, // 重试 5 次
    backoff: {
      type: 'exponential',
      delay: 10000, // 起始延迟 10 秒
    },
  },
});

// 特定任务的重试策略
await emailQueue.add(
  'send-welcome-email',
  { userId: '123' },
  {
    attempts: 3,
    backoff: {
      type: 'fixed',
      delay: 30000, // 固定延迟 30 秒
    },
  }
);
```

### 队列监控

```typescript
// apps/payment-service/src/monitoring/queue-monitor.ts
import { QueueFactory } from '@repair/infrastructure-bullmq';

export async function getQueueStats(queueName: string) {
  const queue = QueueFactory.create(queueName);

  const [waiting, active, completed, failed, delayed] = await Promise.all([
    queue.getWaitingCount(),
    queue.getActiveCount(),
    queue.getCompletedCount(),
    queue.getFailedCount(),
    queue.getDelayedCount(),
  ]);

  return {
    queueName,
    waiting,
    active,
    completed,
    failed,
    delayed,
    total: waiting + active + delayed,
  };
}

// 监控所有队列
export async function monitorAllQueues() {
  const queues = QueueFactory.getAll();
  const stats = [];

  for (const [name] of queues) {
    stats.push(await getQueueStats(name));
  }

  return stats;
}
```

---

## 共享库使用指南

### @repair/shared-types

通用类型定义,所有服务共享。

```typescript
// libs/shared/types/src/user.ts
export interface User {
  id: string;
  email: string;
  name: string;
  avatar?: string;
  createdAt: Date;
  updatedAt: Date;
}

export interface CreateUserInput {
  email: string;
  name: string;
  password: string;
}

// libs/shared/types/src/api.ts
export interface ApiResponse<T = any> {
  data?: T;
  error?: {
    code: string;
    message: string;
    details?: any;
  };
  meta?: {
    page?: number;
    total?: number;
    timestamp: number;
  };
}

// 使用
import { User, ApiResponse } from '@repair/shared-types';

const response: ApiResponse<User> = {
  data: { id: '1', email: 'user@example.com', ... },
  meta: { timestamp: Date.now() },
};
```

### @repair/shared-utils

通用工具函数。

```typescript
// libs/shared/utils/src/crypto.ts
import { hash, verify } from '@node-rs/argon2';

export const CryptoUtils = {
  async hashPassword(password: string): Promise<string> {
    return await hash(password, {
      memoryCost: 19456,
      timeCost: 2,
      outputLen: 32,
      parallelism: 1,
    });
  },

  async verifyPassword(hash: string, password: string): Promise<boolean> {
    return await verify(hash, password);
  },

  generateToken(length: number = 32): string {
    return crypto.randomBytes(length).toString('hex');
  },
};

// libs/shared/utils/src/validation.ts
export const ValidationUtils = {
  isEmail(email: string): boolean {
    return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email);
  },

  isStrongPassword(password: string): boolean {
    // 至少 8 位,包含大小写字母和数字
    return /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).{8,}$/.test(password);
  },

  isUUID(str: string): boolean {
    return /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(str);
  },
};

// 使用
import { CryptoUtils, ValidationUtils } from '@repair/shared-utils';

if (ValidationUtils.isStrongPassword(password)) {
  const hashedPassword = await CryptoUtils.hashPassword(password);
}
```

### @repair/api-client

服务间通信客户端。

```typescript
// libs/api-client/src/index.ts
export { AuthClient } from './auth';
export { UserClient } from './user';
export { OrderClient } from './order';
export { PaymentClient } from './payment';
export { MessageClient } from './message';

// libs/api-client/src/base.ts
export class BaseClient {
  constructor(private baseUrl: string) {}

  protected async request<T>(
    path: string,
    options?: RequestInit
  ): Promise<T> {
    const url = `${this.baseUrl}${path}`;
    const response = await fetch(url, options);

    if (!response.ok) {
      throw new Error(`Request failed: ${response.statusText}`);
    }

    return response.json();
  }

  protected async post<T>(path: string, data: any): Promise<T> {
    return this.request(path, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(data),
    });
  }

  protected async get<T>(path: string): Promise<T> {
    return this.request(path, { method: 'GET' });
  }
}

// libs/api-client/src/order.ts
import { BaseClient } from './base';

class OrderClientClass extends BaseClient {
  constructor() {
    super(process.env.ORDER_SERVICE_URL || 'http://order-service:3003');
  }

  async createOrder(data: CreateOrderInput) {
    return this.post('/api/orders', data);
  }

  async getOrder(orderId: string) {
    return this.get(`/api/orders/${orderId}`);
  }

  async updateStatus(orderId: string, status: string) {
    return this.post(`/api/orders/${orderId}/status`, { status });
  }
}

export const OrderClient = new OrderClientClass();
```

### @repair/infrastructure-redis

Redis 客户端和工具。

```typescript
// libs/infrastructure/redis/src/client.ts
import Redis from 'ioredis';

export const RedisClient = new Redis(process.env.REDIS_URL || 'redis://localhost:6379');

// libs/infrastructure/redis/src/cache.ts
import { RedisClient } from './client';

export const CacheService = {
  async get<T = any>(key: string): Promise<T | null> {
    const data = await RedisClient.get(key);
    return data ? JSON.parse(data) : null;
  },

  async set(key: string, value: any, ttl?: number): Promise<void> {
    const data = JSON.stringify(value);
    if (ttl) {
      await RedisClient.setex(key, ttl, data);
    } else {
      await RedisClient.set(key, data);
    }
  },

  async del(key: string): Promise<void> {
    await RedisClient.del(key);
  },

  async exists(key: string): Promise<boolean> {
    return (await RedisClient.exists(key)) === 1;
  },
};

// libs/infrastructure/redis/src/pubsub.ts
import Redis from 'ioredis';

const pub = new Redis(process.env.REDIS_URL);
const sub = new Redis(process.env.REDIS_URL);

export const PubSubService = {
  async publish(channel: string, message: any): Promise<void> {
    await pub.publish(channel, JSON.stringify(message));
  },

  subscribe(channel: string, handler: (message: any) => void): void {
    sub.subscribe(channel);
    sub.on('message', (ch, msg) => {
      if (ch === channel) {
        handler(JSON.parse(msg));
      }
    });
  },

  unsubscribe(channel: string): void {
    sub.unsubscribe(channel);
  },
};

// 使用
import { CacheService, PubSubService } from '@repair/infrastructure-redis';

// 缓存用户信息
await CacheService.set('user:123', user, 3600);
const cachedUser = await CacheService.get('user:123');

// 发布订阅
PubSubService.subscribe('order.created', (data) => {
  console.log('New order:', data);
});

await PubSubService.publish('order.created', { orderId: '123' });
```

---

## NX 开发工作流

### 创建新服务

```bash
# 使用 NX 生成器创建新服务
nx generate @nx/node:application --name=analytics-service --directory=apps/analytics-service

# 或使用自定义生成器
nx generate @repair/generators:service --name=analytics --port=3006
```

### 运行服务

```bash
# 运行单个服务
nx serve auth-service

# 运行多个服务
nx run-many --target=serve --projects=auth-service,user-service

# 运行所有服务
nx run-many --target=serve --all

# 并行运行（指定并发数）
nx run-many --target=serve --all --parallel=3
```

### 构建和测试

```bash
# 构建单个服务
nx build payment-service

# 构建所有服务
nx run-many --target=build --all

# 测试受影响的项目
nx affected --target=test

# 测试所有项目
nx run-many --target=test --all

# 仅测试变更的文件
nx affected:test
```

### 查看依赖图

```bash
# 可视化依赖图
nx graph

# 查看特定项目的依赖
nx graph --focus=order-service

# 查看受影响的项目
nx affected:graph
```

### 缓存和优化

```bash
# 清除缓存
nx reset

# 查看缓存统计
nx run-many --target=build --all --verbose

# 启用云端缓存（NX Cloud）
nx connect-to-nx-cloud
```

### 代码生成

```bash
# 生成新的共享库
nx generate @nx/node:library --name=shared-validators --directory=libs/shared/validators

# 生成 API 端点
nx generate @repair/generators:endpoint --service=user-service --name=profile

# 生成数据库模型
nx generate @repair/generators:model --service=order-service --name=order-item
```

### 环境配置

```bash
# 开发环境
nx serve auth-service --configuration=development

# 生产环境
nx serve auth-service --configuration=production

# 自定义环境变量
PORT=3010 nx serve auth-service
```

---

## Elysia 插件开发

### 插件模式

Elysia 的核心是 **可组合插件**，每个模块都是独立的 Elysia 实例。

**基础插件**:

```typescript
// apps/user-service/src/modules/user/index.ts
import { Elysia } from 'elysia';

export const userPlugin = new Elysia({ prefix: '/api/users' })
  .get('/', () => ({ users: [] }))
  .post('/', () => ({ created: true }));
```

**注册插件**:

```typescript
// apps/user-service/src/index.ts
import { Elysia } from 'elysia';
import { userPlugin } from './modules/user';

const app = new Elysia()
  .use(userPlugin)
  .listen(3002);
```

### 生命周期钩子

```typescript
export const loggingPlugin = new Elysia()
  .onRequest((ctx) => {
    console.log(`[${new Date().toISOString()}] ${ctx.request.method} ${ctx.path}`);
  })
  .onResponse((ctx) => {
    console.log(`[Response] ${ctx.response.status}`);
  })
  .onError(({ code, error }) => {
    console.error(`[Error] ${code}: ${error.message}`);
    return {
      error: error.message,
      code,
    };
  });
```

### 共享状态（装饰器）

```typescript
const authPlugin = new Elysia()
  .decorate('auth', auth)
  .derive(async ({ request, auth }) => {
    const session = await auth.api.getSession({ headers: request.headers });
    return { session };
  });

// 使用
app.use(authPlugin).get('/me', ({ session }) => {
  if (!session) throw new Error('Unauthorized');
  return session.user;
});
```

---

## Better Auth 集成

### 数据库 Schema 生成

Better Auth 自动管理认证表：

```bash
# 1. 生成 schema
bun run better-auth generate --adapter drizzle

# 输出: src/database/schema.ts
# - user 表
# - session 表
# - account 表 (社交登录)
# - verification 表 (邮箱验证)
```

### 配置示例

```typescript
// src/modules/auth/service.ts
import { betterAuth } from 'better-auth';
import { drizzleAdapter } from 'better-auth/adapters/drizzle';
import { db } from '../../database';

export const auth = betterAuth({
  database: drizzleAdapter(db, { provider: 'pg' }),

  emailAndPassword: {
    enabled: true,
    requireEmailVerification: true,
    sendEmailVerificationOnSignUp: true,
    autoSignInAfterEmailVerification: true,
  },

  session: {
    expiresIn: 60 * 60 * 24 * 7, // 7 天
    updateAge: 60 * 60 * 24, // 每天更新一次
    cookieName: 'auth_session',
  },

  // 邮件发送（使用 Resend）
  emailVerification: {
    sendVerificationEmail: async ({ user, url }) => {
      await fetch('https://api.resend.com/emails', {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${process.env.RESEND_API_KEY}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          from: 'noreply@repair.com',
          to: user.email,
          subject: 'Verify your email',
          html: `Click <a href="${url}">here</a> to verify.`,
        }),
      });
    },
  },

  socialProviders: {
    github: {
      clientId: process.env.GITHUB_CLIENT_ID!,
      clientSecret: process.env.GITHUB_CLIENT_SECRET!,
    },
  },
});
```

### 客户端调用

**注册**:

```typescript
const response = await fetch('http://localhost:3000/api/auth/sign-up/email', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    email: 'user@example.com',
    password: 'SecurePass123!',
    name: 'John Doe',
  }),
});

const data = await response.json();
console.log(data); // { user: {...}, session: {...} }
```

**登录**:

```typescript
const response = await fetch('http://localhost:3000/api/auth/sign-in/email', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    email: 'user@example.com',
    password: 'SecurePass123!',
  }),
  credentials: 'include', // 重要：发送 Cookie
});

// Cookie 自动设置，后续请求会携带 session
```

---

## Drizzle ORM 使用

### 数据库连接配置

**`src/database/index.ts`**:

```typescript
import { drizzle } from 'drizzle-orm/node-postgres';
import { Pool } from 'pg';
import * as schema from './schema';

// 读写分离配置
const writePool = new Pool({
  connectionString: process.env.DATABASE_URL, // 主库（PgBouncer）
  max: 10,
});

const readPool = new Pool({
  connectionString: process.env.DATABASE_READ_URL, // 从库（HAProxy）
  max: 20, // 读库可以更多连接
});

export const db = drizzle(writePool, { schema }); // 写操作
export const dbRead = drizzle(readPool, { schema }); // 读操作

// 测试连接
export async function testConnection() {
  try {
    await writePool.query('SELECT 1');
    await readPool.query('SELECT 1');
    console.log('✅ Database pools connected');
    return true;
  } catch (error) {
    console.error('❌ Database connection failed:', error);
    return false;
  }
}
```

### Schema 定义

**`src/database/schema.ts`**:

```typescript
import { pgTable, uuid, varchar, timestamp, boolean } from 'drizzle-orm/pg-core';

export const users = pgTable('users', {
  id: uuid('id').primaryKey().defaultRandom(),
  email: varchar('email', { length: 255 }).notNull().unique(),
  name: varchar('name', { length: 255 }).notNull(),
  avatar: varchar('avatar', { length: 500 }),
  emailVerified: boolean('email_verified').default(false),
  createdAt: timestamp('created_at').defaultNow(),
  updatedAt: timestamp('updated_at').defaultNow(),
});

export type User = typeof users.$inferSelect;
export type NewUser = typeof users.$inferInsert;
```

### CRUD 操作

**查询**:

```typescript
import { db, dbRead } from './database';
import { users } from './database/schema';
import { eq, like, and } from 'drizzle-orm';

// 查询所有（使用读库）
const allUsers = await dbRead.select().from(users);

// 条件查询
const user = await dbRead
  .select()
  .from(users)
  .where(eq(users.email, 'user@example.com'));

// 复杂查询
const searchResults = await dbRead
  .select()
  .from(users)
  .where(
    and(
      like(users.name, '%john%'),
      eq(users.emailVerified, true)
    )
  )
  .limit(10);
```

**插入**:

```typescript
// 单条插入
const [newUser] = await db
  .insert(users)
  .values({
    email: 'new@example.com',
    name: 'New User',
  })
  .returning();

// 批量插入
await db.insert(users).values([
  { email: 'user1@example.com', name: 'User 1' },
  { email: 'user2@example.com', name: 'User 2' },
]);
```

**更新**:

```typescript
const [updated] = await db
  .update(users)
  .set({
    name: 'Updated Name',
    updatedAt: new Date(),
  })
  .where(eq(users.id, userId))
  .returning();
```

**删除**:

```typescript
await db.delete(users).where(eq(users.id, userId));
```

### 事务

```typescript
await db.transaction(async (tx) => {
  // 创建用户
  const [user] = await tx.insert(users).values({
    email: 'test@example.com',
    name: 'Test',
  }).returning();

  // 创建 Profile
  await tx.insert(profiles).values({
    userId: user.id,
    bio: 'Hello',
  });

  // 如果任一操作失败，整个事务回滚
});
```

---

## 服务间通信

### HTTP RESTful API（推荐）

**优点**:
- 简单易用
- 无需额外组件
- 调试方便（Postman）

**实现**:

```typescript
// User Service 调用 Auth Service
async function validateToken(token: string) {
  const response = await fetch('http://auth-service:3001/api/auth/session', {
    headers: { Authorization: `Bearer ${token}` },
  });

  if (!response.ok) {
    throw new Error('Invalid token');
  }

  return response.json();
}
```

### Redis Pub/Sub（事件驱动）

**优点**:
- 异步解耦
- 发布订阅模式
- 适合事件通知

**示例**:

```typescript
// packages/shared-utils/src/eventBus.ts
import Redis from 'ioredis';

const pub = new Redis(process.env.REDIS_URL);
const sub = new Redis(process.env.REDIS_URL);

export const eventBus = {
  // 发布事件
  async publish(channel: string, data: any) {
    await pub.publish(channel, JSON.stringify(data));
  },

  // 订阅事件
  subscribe(channel: string, handler: (data: any) => void) {
    sub.subscribe(channel);
    sub.on('message', (ch, message) => {
      if (ch === channel) {
        handler(JSON.parse(message));
      }
    });
  },
};

// Auth Service: 用户注册后发布事件
await eventBus.publish('user.created', { userId, email });

// User Service: 监听事件创建 Profile
eventBus.subscribe('user.created', async ({ userId, email }) => {
  await db.insert(profiles).values({ userId, email });
});
```

### gRPC（高性能场景）

**优点**:
- 二进制传输（比 JSON 快）
- 强类型定义（Protobuf）
- 双向流

**缺点**:
- 配置复杂
- 调试困难

**适用场景**: 高频调用（如 Gateway → Auth 每秒千次验证）

---

## API 设计规范

### RESTful 最佳实践

**资源命名**:

```
✅ GET    /api/users          # 获取用户列表
✅ GET    /api/users/:id      # 获取单个用户
✅ POST   /api/users          # 创建用户
✅ PATCH  /api/users/:id      # 更新用户
✅ DELETE /api/users/:id      # 删除用户

❌ GET    /api/getUsers       # 动词命名
❌ POST   /api/user/create    # 冗余
```

**状态码**:

| 状态码 | 含义 | 场景 |
|-------|------|------|
| 200 | OK | 成功返回数据 |
| 201 | Created | 创建成功 |
| 204 | No Content | 删除成功 |
| 400 | Bad Request | 参数错误 |
| 401 | Unauthorized | 未认证 |
| 403 | Forbidden | 无权限 |
| 404 | Not Found | 资源不存在 |
| 500 | Internal Server Error | 服务器错误 |

**响应格式**:

```typescript
// 成功响应
{
  "data": { /* 数据 */ },
  "meta": {
    "page": 1,
    "total": 100
  }
}

// 错误响应
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Email is required",
    "details": [
      { "field": "email", "message": "Email is required" }
    ]
  }
}
```

### 分页

```typescript
// Query 参数
GET /api/users?page=1&limit=20&sort=-createdAt

// 响应
{
  "users": [...],
  "pagination": {
    "page": 1,
    "limit": 20,
    "total": 150,
    "totalPages": 8,
    "hasNext": true,
    "hasPrev": false
  }
}
```

### 过滤与排序

```typescript
// 过滤
GET /api/users?status=active&role=admin

// 排序（- 表示降序）
GET /api/users?sort=-createdAt,name

// 字段选择
GET /api/users?fields=id,name,email
```

---

## OpenAPI 文档生成

### Elysia OpenAPI 插件

```typescript
import { Elysia } from 'elysia';
import { openapi } from '@elysiajs/openapi';

const app = new Elysia()
  .use(
    openapi({
      provider: 'scalar', // 使用 Scalar UI
      path: '/openapi',

      documentation: {
        info: {
          title: 'Repair API',
          version: '1.0.0',
          description: 'Microservices API Documentation',
        },

        servers: [
          { url: 'http://localhost:3000', description: 'Development' },
          { url: 'https://api.repair.com', description: 'Production' },
        ],

        components: {
          securitySchemes: {
            bearerAuth: {
              type: 'http',
              scheme: 'bearer',
              bearerFormat: 'JWT',
            },
          },
        },

        tags: [
          { name: 'Authentication', description: 'Auth endpoints' },
          { name: 'Users', description: 'User management' },
        ],
      },
    })
  )

  // 添加 detail 元数据
  .get('/api/users', () => [...], {
    detail: {
      summary: 'List users',
      description: 'Returns paginated user list',
      tags: ['Users'],
      security: [{ bearerAuth: [] }],
    },
  });
```

### TypeBox Schema

```typescript
import { t } from 'elysia';

const UserSchema = t.Object({
  id: t.String({ format: 'uuid', description: 'User ID' }),
  email: t.String({ format: 'email', description: 'User email' }),
  name: t.String({ minLength: 1, maxLength: 255 }),
  createdAt: t.Date(),
}, { title: 'User' });

// 使用
app.get('/api/users/:id', () => user, {
  response: UserSchema,
  params: t.Object({
    id: t.String({ format: 'uuid' }),
  }),
});
```

---

## 认证与授权

### JWT vs Session

| 特性 | JWT | Session (Cookie) |
|------|-----|------------------|
| **存储** | 客户端 | 服务端（Redis） |
| **扩展性** | 水平扩展容易 | 需要共享存储 |
| **安全性** | 无法主动失效 | 可立即撤销 |
| **大小** | 较大（包含数据） | 仅存 ID |
| **适用场景** | 无状态 API | Web 应用 |

**Better Auth 使用 Cookie + Session**（推荐）:

```typescript
// 自动处理 Cookie
const response = await fetch('http://localhost:3000/api/auth/sign-in/email', {
  method: 'POST',
  credentials: 'include', // 重要！
  body: JSON.stringify({ email, password }),
});

// 后续请求自动携带 Cookie
fetch('http://localhost:3000/api/users/me', {
  credentials: 'include',
});
```

### 权限控制（RBAC）

**扩展 Better Auth**:

```typescript
// src/database/schema.ts
export const roles = pgTable('roles', {
  id: uuid('id').primaryKey(),
  name: varchar('name', { length: 50 }).notNull().unique(), // 'admin', 'user'
});

export const userRoles = pgTable('user_roles', {
  userId: uuid('user_id').references(() => users.id),
  roleId: uuid('role_id').references(() => roles.id),
});

// 中间件
async function requireRole(request: Request, role: string) {
  const session = await auth.api.getSession({ headers: request.headers });

  const userRole = await db
    .select()
    .from(userRoles)
    .where(eq(userRoles.userId, session.user.id));

  if (!userRole.some(r => r.name === role)) {
    throw new Error('Forbidden');
  }
}

// 使用
app.delete('/api/users/:id', async ({ request, params }) => {
  await requireRole(request, 'admin');
  // 删除逻辑
});
```

---

## 错误处理

### 统一错误格式

```typescript
// packages/shared-types/src/error.ts
export class APIError extends Error {
  constructor(
    public code: string,
    public message: string,
    public statusCode: number = 400,
    public details?: any
  ) {
    super(message);
  }
}

// 使用
throw new APIError('VALIDATION_ERROR', 'Email is required', 400, {
  field: 'email',
});
```

### 全局错误处理

```typescript
const app = new Elysia()
  .onError(({ code, error, set }) => {
    if (error instanceof APIError) {
      set.status = error.statusCode;
      return {
        error: {
          code: error.code,
          message: error.message,
          details: error.details,
        },
      };
    }

    // 未知错误
    console.error('Unhandled error:', error);
    set.status = 500;
    return {
      error: {
        code: 'INTERNAL_ERROR',
        message: 'An unexpected error occurred',
      },
    };
  });
```

---

## 日志规范

### 结构化日志（Pino）

```typescript
// packages/shared-utils/src/logger.ts
import pino from 'pino';

export const logger = pino({
  level: process.env.LOG_LEVEL || 'info',
  transport: {
    target: 'pino-pretty',
    options: { colorize: true },
  },
});

// 使用
logger.info({ userId: '123' }, 'User created');
logger.error({ err: error }, 'Database connection failed');
```

### 请求日志

```typescript
const app = new Elysia()
  .onRequest((ctx) => {
    logger.info({
      method: ctx.request.method,
      path: ctx.path,
      ip: ctx.request.headers.get('x-forwarded-for'),
    }, 'Incoming request');
  })
  .onResponse((ctx) => {
    logger.info({
      status: ctx.response.status,
      duration: Date.now() - ctx.startTime,
    }, 'Response sent');
  });
```

---

## 开发工作流

### 本地开发

**启动所有服务**:

```bash
# 方式 1: 并行启动（推荐）
bun run dev

# 方式 2: 单独启动
bun run dev:gateway
bun run dev:auth
bun run dev:user

# 方式 3: 使用 Podman Compose
cd infrastructure/podman
podman compose up -d
```

### 热重载

```json
// apps/auth-service/package.json
{
  "scripts": {
    "dev": "bun run --watch src/index.ts"
  }
}
```

---

## 测试策略

### 单元测试（Bun Test）

```typescript
// apps/user-service/src/modules/user/service.test.ts
import { describe, it, expect } from 'bun:test';
import { userService } from './service';

describe('UserService', () => {
  it('should create user', async () => {
    const user = await userService.createUser({
      email: 'test@example.com',
      name: 'Test User',
    });

    expect(user.email).toBe('test@example.com');
  });
});
```

### 集成测试

```typescript
// apps/gateway/tests/integration.test.ts
import { describe, it, expect, beforeAll, afterAll } from 'bun:test';

describe('Gateway Integration', () => {
  let server;

  beforeAll(async () => {
    // 启动测试服务器
    server = await import('../src/index');
  });

  afterAll(() => {
    server.close();
  });

  it('should proxy to auth service', async () => {
    const response = await fetch('http://localhost:3000/api/auth/session');
    expect(response.status).toBe(200);
  });
});
```

---

## CI/CD 集成

### GitHub Actions

```yaml
# .github/workflows/ci.yml
name: CI

on:
  push:
    branches: [main]
  pull_request:

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: oven-sh/setup-bun@v1

      - name: Install dependencies
        run: bun install

      - name: Run tests
        run: bun test

      - name: Build services
        run: bun run build

  deploy:
    needs: test
    if: github.ref == 'refs/heads/main'
    runs-on: ubuntu-latest
    steps:
      - name: Deploy to production
        run: ./scripts/deploy.sh
```

---

## 总结

### 关键要点

#### 1. NX Monorepo 架构
- 使用 NX 进行智能构建缓存和依赖管理
- `apps/` 存放可部署的微服务
- `libs/` 存放共享库和基础设施代码
- `@repair/*` 路径别名简化导入

#### 2. 六大核心服务
- **Gateway**: API 网关,统一入口
- **Auth Service**: Better Auth + Redis Session
- **User Service**: 用户 CRUD + MinIO 头像存储
- **Order Service**: 订单管理 + 购物车
- **Payment Service**: Stripe 集成 + BullMQ 异步处理
- **Message Service**: 通知/邮件/短信 + WebSocket 实时推送

#### 3. 服务间通信
- **HTTP (同步)**: @repair/api-client 进行服务调用
- **BullMQ (异步)**: 邮件、短信、支付回调队列处理
- **Redis Pub/Sub (事件)**: 订单状态变更广播

#### 4. 基础设施集成
- **MinIO**: 文件存储（头像、附件）,预签名 URL
- **BullMQ**: 队列工厂、Worker、重试策略、监控
- **Redis**: 缓存、Session、Pub/Sub
- **PostgreSQL**: Drizzle ORM 读写分离

#### 5. 共享库生态
- `@repair/shared-types`: 通用类型定义
- `@repair/shared-utils`: 加密、验证工具
- `@repair/api-client`: 服务间通信客户端
- `@repair/infrastructure-*`: Redis、MinIO、BullMQ 封装

#### 6. NX 开发工作流
- `nx serve` 运行服务
- `nx run-many --target=serve --all` 并行启动所有服务
- `nx affected --target=test` 仅测试受影响的代码
- `nx graph` 可视化依赖关系

#### 7. 技术栈总结
- **框架**: Elysia (Bun 运行时)
- **认证**: Better Auth + JWT/Cookie
- **ORM**: Drizzle + PostgreSQL
- **队列**: BullMQ + Redis
- **存储**: MinIO (S3 兼容)
- **实时通信**: WebSocket (Elysia WS)
- **文档**: OpenAPI + Scalar UI

---

**下一篇**: [部署流程](./11-deployment.md) →
