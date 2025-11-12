# 🚀 Repair API - Setup Guide

完整的 Better Auth + Drizzle ORM + PostgreSQL + Elysia + Scalar UI 集成方案

## 📋 项目结构

```
repair/
├── src/
│   ├── database/
│   │   ├── index.ts          # 数据库连接配置
│   │   └── schema.ts         # Drizzle Schema (Better Auth 会生成)
│   ├── modules/
│   │   ├── auth/
│   │   │   ├── index.ts      # 认证路由 (Better Auth)
│   │   │   ├── model.ts      # 认证数据模型
│   │   │   └── service.ts    # Better Auth 配置
│   │   └── user/
│   │       ├── index.ts      # 用户 CRUD 路由
│   │       ├── model.ts      # 用户数据模型
│   │       └── service.ts    # 用户业务逻辑
│   └── index.ts              # 主应用入口 (Elysia + Scalar UI)
├── drizzle.config.ts         # Drizzle Kit 配置
├── .env.example              # 环境变量示例
└── package.json              # 依赖和脚本
```

## 🔧 快速开始

### 方式 1: 一键启动 (推荐) 🚀

使用 Makefile (完全自动化)：

```bash
make setup  # 一键完整环境搭建
make dev    # 启动开发服务器
```

`make setup` 会自动完成：
1. ✅ 安装所有依赖 (`bun install`)
2. ✅ 创建完整配置的 `.env` 文件（自动生成密钥）
3. 🐳 启动 Podman PostgreSQL 服务
4. ⏳ 等待数据库就绪并验证连接
5. 🗄️ 运行数据库迁移 (Better Auth)

**完全自动化，无需手动配置任何文件！**

### 方式 2: 使用 Podman Compose (推荐) 🐳

```bash
# 1. 启动 PostgreSQL
podman compose up -d

# 2. 等待数据库就绪 (大约 10 秒)
podman compose logs -f postgres

# 3. 运行迁移
bun run auth:setup

# 4. 启动应用
bun run dev
```

**Podman 文档：**
- [PODMAN.md](./PODMAN.md) - 完整指南 (安装 + 使用)
- [返回主文档](../README.md)

### 方式 3: 手动配置

#### 1. 配置环境变量

复制环境变量示例文件：

```bash
cp .env.example .env
```

编辑 `.env` 文件，填写你的数据库连接信息：

```env
# PostgreSQL 连接字符串
DATABASE_URL="postgresql://username:password@localhost:5432/repair_db"

# Better Auth 密钥 (生成方法见下面)
BETTER_AUTH_SECRET="your-generated-secret-key"
BETTER_AUTH_URL="http://localhost:3000"

# 环境
NODE_ENV="development"
```

生成 Better Auth 密钥：

```bash
openssl rand -base64 32
```

#### 2. 创建 PostgreSQL 数据库

**选项 A: 使用 Podman (推荐)**

```bash
podman compose up -d postgres
```

**选项 B: 使用本地 PostgreSQL**

确保你已经安装了 PostgreSQL，然后创建数据库：

```bash
# 使用 psql
psql -U postgres
CREATE DATABASE repair_db;
\q

# 或使用命令行
createdb repair_db
```

#### 3. 生成 Better Auth Schema

Better Auth CLI 会自动生成所需的数据库表：

```bash
# 生成 migration 文件
bun run auth:generate

# 执行 migration (创建表)
bun run auth:migrate
```

这会创建以下表：
- `user` - 用户表
- `session` - 会话表
- `account` - 账号表
- `verification` - 验证令牌表

#### 4. 启动开发服务器

```bash
bun run dev
```

服务器将在 `http://localhost:3000` 启动

## 📚 访问 API 文档

服务器启动后，你可以访问：

- **Scalar UI 文档**: http://localhost:3000/openapi
- **OpenAPI JSON**: http://localhost:3000/openapi/json
- **API 根路径**: http://localhost:3000
- **健康检查**: http://localhost:3000/health

## 🔐 Better Auth 端点

Better Auth 自动提供以下端点：

### 注册
```bash
POST /api/auth/sign-up/email
Content-Type: application/json

{
  "email": "user@example.com",
  "password": "your-password",
  "name": "Your Name"
}
```

### 登录
```bash
POST /api/auth/sign-in/email
Content-Type: application/json

{
  "email": "user@example.com",
  "password": "your-password"
}
```

### 获取会话
```bash
GET /api/auth/session
Cookie: auth_session=<session-token>
```

### 登出
```bash
POST /api/auth/sign-out
Cookie: auth_session=<session-token>
```

### 忘记密码
```bash
POST /api/auth/forget-password
Content-Type: application/json

{
  "email": "user@example.com"
}
```

### 重置密码
```bash
POST /api/auth/reset-password
Content-Type: application/json

{
  "token": "reset-token",
  "password": "new-password"
}
```

## 👤 用户管理端点

### 获取用户列表
```bash
GET /api/users?page=1&limit=10
Authorization: Bearer <token>
```

### 获取单个用户
```bash
GET /api/users/:id
Authorization: Bearer <token>
```

### 获取当前用户
```bash
GET /api/users/me
Authorization: Bearer <token>
```

### 更新用户信息
```bash
PATCH /api/users/:id
Authorization: Bearer <token>
Content-Type: application/json

{
  "name": "New Name"
}
```

### 删除用户
```bash
DELETE /api/users/:id
Authorization: Bearer <token>
```

## 🗄️ 数据库命令

### Drizzle Kit 命令

```bash
# 生成 migration 文件
bun run db:generate

# 执行 migration
bun run db:migrate

# 推送 schema 到数据库 (无 migration 文件)
bun run db:push

# 打开 Drizzle Studio (数据库 GUI)
bun run db:studio
```

### Better Auth 命令

```bash
# 生成 Better Auth schema
bun run auth:generate

# 执行 Better Auth migration
bun run auth:migrate
```

## 🎨 OpenAPI / Scalar UI 配置

当前配置使用 **Scalar UI** (推荐)，特性：

- 🎨 现代化、美观的界面
- 🌙 深色模式
- 🔐 内置认证测试
- 📝 自动生成的文档
- 🚀 实时 API 测试

你也可以切换到 **Swagger UI**：

```typescript
// src/index.ts
openapi({
  provider: 'swagger-ui',  // 改为 swagger-ui
  // ...
})
```

或者禁用 UI，仅提供 JSON：

```typescript
openapi({
  provider: false,  // 仅 JSON API
  // ...
})
```

## 🔒 认证方式

API 支持两种认证方式：

### 1. Bearer Token
```bash
Authorization: Bearer <token>
```

### 2. Cookie (自动)
Better Auth 会自动设置 `auth_session` cookie

## 🧪 测试 API

使用 curl 测试：

```bash
# 注册用户
curl -X POST http://localhost:3000/api/auth/sign-up/email \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"password123","name":"Test User"}'

# 登录
curl -X POST http://localhost:3000/api/auth/sign-in/email \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"password123"}' \
  -c cookies.txt

# 获取会话 (使用 cookie)
curl -X GET http://localhost:3000/api/auth/session \
  -b cookies.txt

# 获取当前用户
curl -X GET http://localhost:3000/api/users/me \
  -b cookies.txt
```

## 📦 已安装的包

### 核心依赖
- `elysia` - Web 框架
- `better-auth` - 认证库
- `drizzle-orm` - ORM
- `pg` / `postgres` - PostgreSQL 驱动
- `drizzle-typebox` - TypeBox 集成

### 开发依赖
- `@elysiajs/openapi` - OpenAPI/Swagger 支持
- `drizzle-kit` - Drizzle 迁移工具
- `@types/pg` - PostgreSQL 类型定义
- `bun-types` - Bun 运行时类型

## 🚧 待办事项

项目已经配置完成，但还需要实现：

1. **用户模块数据库操作** (`src/modules/user/service.ts`)
   - 实现真实的数据库查询
   - 添加分页逻辑
   - 添加用户权限检查

2. **自定义数据模型** (`src/database/schema.ts`)
   - 添加你的业务表
   - 定义表关系

3. **邮件服务** (可选)
   - 配置邮件发送
   - 实现邮件验证

4. **OAuth 提供商** (可选)
   - 配置 GitHub/Google OAuth
   - 添加社交登录

## 🔍 调试技巧

### 查看数据库表
```bash
# 使用 Drizzle Studio
bun run db:studio

# 或使用 psql
psql -U postgres -d repair_db
\dt
```

### 查看日志
```bash
# 开发模式会自动显示日志
bun run dev
```

### 测试数据库连接
访问健康检查端点：
```bash
curl http://localhost:3000/health
```

## 📖 更多资源

- [Elysia 文档](https://elysiajs.com)
- [Better Auth 文档](https://better-auth.com)
- [Drizzle ORM 文档](https://orm.drizzle.team)
- [OpenAPI 规范](https://swagger.io/specification/)
- [Scalar 文档](https://github.com/scalar/scalar)

## 🤝 下一步

1. ✅ 配置完成所有环境变量
2. ✅ 创建数据库
3. ✅ 运行 migrations
4. ✅ 启动开发服务器
5. 🔨 实现用户模块的数据库操作
6. 🎨 根据需求自定义 API
7. 🚀 部署到生产环境

祝你开发愉快！🎉
