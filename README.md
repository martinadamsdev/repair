# 🦊 Repair API

现代化微服务架构 - **Elysia + Better Auth + Drizzle ORM + PostgreSQL + Scalar UI + Traefik + NX Monorepo + MinIO + BullMQ + Redis + Bun**

![Architecture](./architecture.jpeg)

## ✨ 特性

### 🏗️ 微服务架构
- 📦 **NX Monorepo** - 智能增量构建、依赖管理
- 🌐 **Traefik API Gateway** - 服务发现、负载均衡、SSL 终止
- 🔧 **5 个微服务** - Auth / User / Order / Payment / Message
- 🔄 **BullMQ** - 基于 Redis 的异步任务队列
- 📦 **MinIO** - S3 兼容对象存储

### 🚀 核心技术
- ⚡ **Elysia** - 超快的 Bun 原生 Web 框架
- 🔐 **Better Auth** - 完整的认证解决方案
- 🗄️ **Drizzle ORM** - 类型安全的 TypeScript ORM
- 🐘 **PostgreSQL 18** - 主从复制 + Patroni 高可用
- 📚 **Scalar UI** - 现代化 API 文档界面

### 🎯 生产级特性
- 🐳 **Podman Compose** - 容器化部署
- 🔄 **Redis Cluster** - 缓存 + 会话 + 队列
- 📊 **Prometheus + Grafana** - 全栈监控
- 🔒 **SSL/TLS** - Let's Encrypt 自动证书

## 🎯 技术栈

| 层级 | 技术 | 版本 | 职责 |
|------|------|------|------|
| **Monorepo** | NX | ^22.0 | 增量构建、依赖管理、任务编排 |
| **运行时** | Bun | latest | JavaScript/TypeScript 运行时 |
| **框架** | Elysia | latest | 高性能 Web 框架 |
| **API Gateway** | Traefik | v3.x | 路由、负载均衡、SSL、服务发现 |
| **认证** | Better Auth | ^1.3.34 | 用户认证、JWT、OAuth |
| **ORM** | Drizzle ORM | ^0.44.7 | 类型安全数据库操作 |
| **数据库** | PostgreSQL | 18 | 主从复制 + Patroni HA |
| **缓存/队列** | Redis | 7.x | 会话、缓存、BullMQ 队列 |
| **消息队列** | BullMQ | latest | 异步任务处理 |
| **对象存储** | MinIO | latest | S3 兼容文件存储 |
| **监控** | Prometheus + Grafana | latest | 指标收集、可视化 |
| **API 文档** | Scalar UI | ^1.4.11 | 交互式 API 文档 |

## 📦 NX Monorepo 结构

```
repair/                           # NX Workspace 根目录
├── nx.json                       # NX 配置
├── package.json                  # 根依赖和脚本
├── tsconfig.base.json           # TypeScript 路径映射
├── architecture.jpeg            # 架构图 🎨
│
├── apps/                        # 🚀 微服务应用 (5 个)
│   ├── auth-service/           # 认证服务 (3001)
│   ├── user-service/           # 用户服务 (3002)
│   ├── order-service/          # 订单服务 (3003)
│   ├── payment-service/        # 支付服务 (3004)
│   └── message-service/        # 消息服务 (3005)
│
├── libs/                        # 📚 共享库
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
├── docs/                        # 📚 完整文档
│   ├── micro/                  # 微服务架构文档 (17 篇)
│   │   ├── README.md          # 总览
│   │   ├── INDEX.md           # 完整索引
│   │   ├── 01-architecture.md # 架构设计
│   │   ├── 10-microservices.md # 微服务开发
│   │   ├── 15-nx-monorepo.md  # NX 指南
│   │   └── ...                # 更多文档
│   └── configs/                # 所有配置文件
│
├── tools/                       # 🔧 工具和脚本
│   └── scripts/
│       └── deploy.sh           # 部署脚本
│
└── .github/                     # CI/CD
    └── workflows/
        ├── ci.yml              # 持续集成
        └── cd.yml              # 持续部署
```

> 📖 详细文档请查看 [docs/micro/](./docs/micro/)

## 🚀 快速开始

### 前置要求
- [Bun](https://bun.sh) >= 1.3
- [NX](https://nx.dev) >= 22.0
- [Podman](https://podman.io/) 或 Docker

### 一键启动

```bash
# 1. 安装依赖
bun install

# 2. 启动所有微服务（并行）
nx run-many -t serve --parallel=5

# 3. 查看依赖图
nx graph
```

### NX 常用命令

```bash
# 启动单个服务
nx serve auth-service

# 构建所有服务
nx run-many -t build

# 只构建变更的服务（增量构建）
nx affected -t build

# 运行测试
nx run-many -t test
```

> 📖 完整文档: [15-nx-monorepo.md](./docs/micro/15-nx-monorepo.md)

## 📚 微服务端口

| 服务 | 端口 | 说明 |
|------|-----|------|
| **Traefik** | 80/443 | API Gateway (生产环境) |
| **Auth Service** | 3001 | 认证服务 |
| **User Service** | 3002 | 用户管理 |
| **Order Service** | 3003 | 订单管理 |
| **Payment Service** | 3004 | 支付处理 |
| **Message Service** | 3005 | 消息推送 |
| **PostgreSQL** | 5432 | 主数据库 |
| **Redis** | 6379 | 缓存/队列 |
| **MinIO** | 9000/9001 | 对象存储 |

## 🔐 微服务 API

### Auth Service (3001)
- `POST /auth/sign-up` - 注册
- `POST /auth/sign-in` - 登录
- `POST /auth/sign-out` - 登出
- `GET /auth/session` - 会话信息

### User Service (3002)
- `GET /users` - 用户列表
- `GET /users/:id` - 用户详情
- `PATCH /users/:id` - 更新用户
- `POST /users/:id/avatar` - 上传头像 (MinIO)

### Order Service (3003)
- `GET /orders` - 订单列表
- `POST /orders` - 创建订单
- `GET /cart` - 购物车
- `POST /cart/items` - 添加商品

### Payment Service (3004)
- `POST /payments` - 创建支付
- `GET /payments/:id` - 支付状态
- `POST /refunds` - 退款处理

### Message Service (3005)
- `GET /notifications` - 通知列表
- `POST /notifications/read` - 标记已读
- `WS /ws` - WebSocket 实时推送

## 🛠️ 常用命令

使用 **Makefile** (推荐):

```bash
# 查看所有可用命令
make help

# 开发
make dev                 # 启动开发服务器
make start               # 启动 Docker + 开发服务器

# 数据库
make db-studio           # 打开 Drizzle Studio
make db-generate         # 生成迁移文件
make db-migrate          # 执行迁移

# 认证
make auth-setup          # 设置 Better Auth (生成 + 推送)

# Podman
make docker-up           # 启动 Podman 容器
make docker-down         # 停止 Podman 容器
make docker-logs         # 查看日志

# 快捷方式
make i                   # = make install
make d                   # = make dev
make up                  # = make docker-up
```

<details>
<summary><b>或使用 bun/docker 命令</b></summary>

```bash
# 开发
bun run dev              # 启动服务器 (热重载)

# 数据库
bun run db:generate      # 生成迁移文件
bun run db:migrate       # 执行迁移
bun run db:studio        # 打开 Drizzle Studio

# 认证
bun run auth:generate    # 生成 Better Auth schema
bun run auth:setup       # 生成 schema + 推送到数据库

# Podman
podman compose up -d     # 启动服务
podman compose down      # 停止服务
podman compose logs -f   # 查看日志
```
</details>

## 📖 详细文档

**[📚 文档中心](./docs/)** - 完整文档索引

- [SETUP.md](./docs/SETUP.md) - 完整设置指南
- [MAKEFILE.md](./docs/MAKEFILE.md) - Makefile 使用指南
- [PODMAN.md](./docs/PODMAN.md) - Podman 完整指南 (安装 + 使用)
- [CLAUDE.md](./CLAUDE.md) - 架构和开发规范

## 🔒 认证方式

### Bearer Token
```bash
Authorization: Bearer <token>
```

### Cookie (自动)
Better Auth 自动设置 `auth_session` cookie

## 🎨 API 使用

所有 API 端点都可以通过 [Scalar UI 文档](http://localhost:3000/openapi) 在线测试，支持：
- 交互式 API 调用
- 自动请求/响应示例
- 内置认证测试

## 🐳 Podman 支持

- **PostgreSQL 18 Alpine** - 最新最小化镜像 (~240MB)
- 自动健康检查 + 数据持久化
- 无需 root 权限（rootless）

```bash
# 启动 PostgreSQL
podman compose up -d

# 查看日志
podman compose logs -f

# 查看状态
podman compose ps
```

## 🔧 环境变量配置

```env
# 数据库 (Docker 默认)
DATABASE_URL="postgresql://postgres:postgres123@localhost:5432/repair_db"

# Better Auth (生成密钥: openssl rand -base64 32)
BETTER_AUTH_SECRET="your-generated-secret"
BETTER_AUTH_URL="http://localhost:3000"

# 环境
NODE_ENV="development"
```

## 🎯 微服务架构路线图

### ✅ Phase 1: 基础架构 (已完成)
- [x] **NX Monorepo** - 智能构建系统
- [x] **5 个微服务** - Auth / User / Order / Payment / Message
- [x] **Traefik Gateway** - API 网关 + 服务发现
- [x] **共享库** - 7 个共享库 (@repair/*)
- [x] **CI/CD** - GitHub Actions + NX affected
- [x] **完整文档** - 17 篇架构文档 (25,000+ 行)

### ✅ Phase 2: 数据层 (已完成)
- [x] **PostgreSQL HA** - 主从复制 + Patroni
- [x] **Redis Cluster** - 缓存 + 会话 + Pub/Sub
- [x] **MinIO** - S3 兼容对象存储
- [x] **BullMQ** - 异步任务队列
- [x] **Drizzle ORM** - 类型安全数据库操作

### ✅ Phase 3: 监控运维 (已完成)
- [x] **Prometheus + Grafana** - 全栈监控
- [x] **Traefik** - SSL/TLS 自动证书
- [x] **Health Checks** - 服务健康检查
- [x] **自动部署** - 三服务器部署方案

### 🚧 Phase 4: 业务功能 (进行中)
- [ ] **Auth Service** - OAuth 社交登录
- [ ] **User Service** - 完整用户管理
- [ ] **Order Service** - 订单状态机
- [ ] **Payment Service** - Stripe 集成
- [ ] **Message Service** - 邮件/短信/WebSocket

### 📋 Phase 5: 测试与优化 (计划中)
- [ ] **单元测试** - Jest + 覆盖率 >80%
- [ ] **E2E 测试** - 服务间集成测试
- [ ] **性能优化** - 压力测试 + 调优
- [ ] **安全加固** - OWASP Top 10
- [ ] **文档完善** - API 文档 + 用户手册

### 🎯 当前进度
**架构**: ████████████████████ 100% (25,000+ 行文档)
**基础设施**: ████████████████████ 100% (67+ 配置文件)
**业务功能**: ████░░░░░░░░░░░░░░░░ 20% (5 服务骨架)

## 📄 许可证

MIT License

## 🔗 相关链接

### 核心技术
- [Bun](https://bun.sh) - JavaScript/TypeScript 运行时
- [Elysia](https://elysiajs.com) - 高性能 Web 框架
- [Better Auth](https://better-auth.com) - 认证解决方案
- [Drizzle ORM](https://orm.drizzle.team) - 类型安全 ORM
- [PostgreSQL](https://www.postgresql.org/docs/) - 关系型数据库

### 微服务架构
- [NX](https://nx.dev) - Monorepo 管理工具
- [Traefik](https://traefik.io) - 云原生 API Gateway
- [MinIO](https://min.io) - S3 兼容对象存储
- [BullMQ](https://docs.bullmq.io) - Redis 任务队列
- [Redis](https://redis.io) - 内存数据库

### 监控与文档
- [Prometheus](https://prometheus.io) - 监控系统
- [Grafana](https://grafana.com) - 可视化平台
- [Scalar](https://github.com/scalar/scalar) - API 文档

### 完整文档
- [📚 微服务架构文档](./docs/micro/) - 17 篇完整文档
- [📖 NX Monorepo 指南](./docs/micro/15-nx-monorepo.md)
- [🏗️ 架构设计](./docs/micro/01-architecture.md)

---

Made with ❤️ using **Bun + NX + Elysia + Traefik + Better Auth + PostgreSQL**
