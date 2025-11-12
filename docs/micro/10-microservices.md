# 10 - 微服务开发指南

> **主题**: Repair 微服务架构设计与开发规范
> **难度**: ⭐⭐⭐⭐☆
> **预计阅读**: 30 分钟

---

## 目录

1. [Monorepo 结构详解](#monorepo-结构详解)
2. [微服务拆分策略](#微服务拆分策略)
3. [服务边界设计](#服务边界设计)
4. [Gateway/Auth/User 服务架构](#gatewayauthuser-服务架构)
5. [Elysia 插件开发](#elysia-插件开发)
6. [Better Auth 集成](#better-auth-集成)
7. [Drizzle ORM 使用](#drizzle-orm-使用)
8. [服务间通信](#服务间通信)
9. [API 设计规范](#api-设计规范)
10. [OpenAPI 文档生成](#openapi-文档生成)
11. [认证与授权](#认证与授权)
12. [错误处理](#错误处理)
13. [日志规范](#日志规范)
14. [开发工作流](#开发工作流)
15. [测试策略](#测试策略)
16. [CI/CD 集成](#cicd-集成)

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

### 目录结构设计

```
repair/
├── apps/                      # 微服务应用
│   ├── gateway/               # API 网关
│   │   ├── src/
│   │   │   ├── index.ts       # 入口文件
│   │   │   ├── routes/        # 路由定义
│   │   │   └── middleware/    # 中间件
│   │   ├── package.json
│   │   └── tsconfig.json
│   │
│   ├── auth-service/          # 认证服务
│   │   ├── src/
│   │   │   ├── index.ts
│   │   │   ├── modules/
│   │   │   │   └── auth/
│   │   │   │       ├── index.ts     # 路由
│   │   │   │       ├── model.ts     # 数据模型
│   │   │   │       └── service.ts   # 业务逻辑
│   │   │   └── database/
│   │   │       ├── index.ts         # 连接池
│   │   │       └── schema.ts        # Better Auth schema
│   │   └── package.json
│   │
│   └── user-service/          # 用户服务
│       ├── src/
│       │   ├── index.ts
│       │   ├── modules/
│       │   │   └── user/
│       │   │       ├── index.ts
│       │   │       ├── model.ts
│       │   │       └── service.ts
│       │   └── database/
│       └── package.json
│
├── packages/                  # 共享包
│   ├── shared-types/          # 通用类型
│   │   ├── src/
│   │   │   ├── api.ts         # API 响应类型
│   │   │   ├── user.ts        # 用户类型
│   │   │   └── auth.ts        # 认证类型
│   │   └── package.json
│   │
│   ├── shared-utils/          # 工具函数
│   │   ├── src/
│   │   │   ├── crypto.ts      # 加密工具
│   │   │   ├── validation.ts  # 验证器
│   │   │   └── logger.ts      # 日志工具
│   │   └── package.json
│   │
│   └── shared-config/         # 共享配置
│       ├── eslint.config.js
│       ├── prettier.config.js
│       └── tsconfig.base.json
│
├── infrastructure/            # 基础设施
│   └── podman/
│       ├── docker-compose.yml
│       └── traefik.yml
│
├── docs/                      # 文档
├── scripts/                   # 脚本
│   ├── dev.sh                 # 开发启动脚本
│   └── deploy.sh              # 部署脚本
│
├── bun.lockb                  # 依赖锁文件
├── package.json               # Workspace 配置
└── README.md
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

| 服务 | 职责 | 数据库 | 端口 |
|------|------|--------|------|
| **Gateway** | API 路由、速率限制、聚合 | 无（Stateless） | 3000 |
| **Auth Service** | 认证、授权、Session 管理 | auth_db (独立) | 3001 |
| **User Service** | 用户 CRUD、Profile | user_db (独立) | 3002 |
| **Order Service** | 订单管理（后续扩展） | order_db | 3003 |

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

## Gateway/Auth/User 服务架构

### Gateway Service (API 网关)

**职责**:
- 统一入口（客户端仅调用 Gateway）
- 路由转发（转发请求到后端服务）
- 速率限制（防止 DDoS）
- 请求聚合（合并多个服务的响应）

**实现**: `apps/gateway/src/index.ts`

```typescript
import { Elysia } from 'elysia';
import { rateLimit } from 'elysia-rate-limit';
import { cors } from '@elysiajs/cors';

const app = new Elysia()
  .use(cors())
  .use(
    rateLimit({
      max: 100, // 每个 IP 每分钟 100 请求
      timeWindow: 60 * 1000,
    })
  )

  // 健康检查
  .get('/health', () => ({ status: 'ok' }))

  // 转发认证请求到 Auth Service
  .all('/api/auth/*', async ({ request }) => {
    const url = new URL(request.url);
    url.host = 'auth-service:3001';
    return fetch(url, request);
  })

  // 转发用户请求到 User Service
  .all('/api/users/*', async ({ request }) => {
    const url = new URL(request.url);
    url.host = 'user-service:3002';
    return fetch(url, request);
  })

  // 聚合示例：获取用户完整信息（User + Auth）
  .get('/api/me/full', async ({ request }) => {
    // 1. 从 Auth Service 获取 session
    const authRes = await fetch('http://auth-service:3001/api/auth/session', {
      headers: request.headers,
    });
    const session = await authRes.json();

    if (!session.user) {
      throw new Error('Unauthorized');
    }

    // 2. 从 User Service 获取详细信息
    const userRes = await fetch(
      `http://user-service:3002/api/users/${session.user.id}`,
      { headers: request.headers }
    );
    const userProfile = await userRes.json();

    // 3. 聚合返回
    return {
      ...session.user,
      profile: userProfile,
    };
  })

  .listen(3000);

console.log('🚀 Gateway running on http://localhost:3000');
```

### Auth Service (认证服务)

**职责**:
- 用户注册/登录
- Session/JWT 管理
- 密码重置
- 邮箱验证
- 社交登录（GitHub/Google）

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

**`service.ts`** (Better Auth 配置):

```typescript
import { betterAuth } from 'better-auth';
import { drizzleAdapter } from 'better-auth/adapters/drizzle';
import { db } from '../../database';

export const auth = betterAuth({
  database: drizzleAdapter(db, { provider: 'pg' }),

  emailAndPassword: {
    enabled: true,
    requireEmailVerification: false, // 开发环境关闭
  },

  session: {
    expiresIn: 60 * 60 * 24 * 7, // 7 天
    updateAge: 60 * 60 * 24, // 1 天
  },

  // 社交登录（可选）
  socialProviders: {
    github: {
      clientId: process.env.GITHUB_CLIENT_ID!,
      clientSecret: process.env.GITHUB_CLIENT_SECRET!,
    },
  },

  advanced: {
    generateId: () => crypto.randomUUID(),
  },
});

export type Session = typeof auth.$Infer.Session;
```

### User Service (用户服务)

**职责**:
- 用户 CRUD
- Profile 管理
- 用户搜索
- 头像上传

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
import { auth } from '../../../auth-service/src/modules/auth/service';

export async function requireAuth(request: Request) {
  const session = await auth.api.getSession({ headers: request.headers });

  if (!session) {
    throw new Error('Unauthorized: Authentication required');
  }

  return session;
}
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

1. **Monorepo**: 使用 Bun Workspaces 管理多服务
2. **服务拆分**: 按业务领域拆分（Auth/User/Order）
3. **数据库隔离**: 每个服务独立数据库
4. **通信方式**: HTTP（同步）+ Redis Pub/Sub（异步）
5. **认证**: Better Auth + Session Cookie
6. **ORM**: Drizzle 读写分离
7. **文档**: OpenAPI + Scalar UI
8. **错误处理**: 统一 APIError 类
9. **日志**: 结构化日志（Pino）
10. **测试**: 单元测试 + 集成测试

---

**下一篇**: [部署流程](./11-deployment.md) →
