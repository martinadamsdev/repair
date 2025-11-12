# 🦊 Repair API

现代化 REST API 项目 - **Elysia + Better Auth + Drizzle ORM + PostgreSQL + Scalar UI**

## ✨ 特性

- 🚀 **Elysia** - 超快的 Bun 原生 Web 框架
- 🔐 **Better Auth** - 完整的认证解决方案
- 🗄️ **Drizzle ORM** - 类型安全的 TypeScript ORM
- 🐘 **PostgreSQL 17** - 最新版关系型数据库
- 📚 **Scalar UI** - 现代化 API 文档界面
- 🐳 **Podman Compose** - 一键启动数据库
- 🎨 **模块化架构** - 清晰的代码组织
- 🔒 **双重认证** - Bearer Token + Cookie 支持

## 🎯 技术栈

| 类别 | 技术 | 版本 |
|------|------|------|
| 运行时 | Bun | latest |
| 框架 | Elysia | latest |
| 认证 | Better Auth | ^1.3.34 |
| ORM | Drizzle ORM | ^0.44.7 |
| 数据库 | PostgreSQL | 17-alpine |
| API 文档 | @elysiajs/openapi | ^1.4.11 |

## 📦 项目结构

```
repair/
├── README.md              # 项目主页 ⭐
├── CLAUDE.md             # 开发规范 (Claude Code)
├── Makefile              # 自动化命令
├── package.json          # 项目配置
├── docker-compose.yml    # Podman 配置
├── drizzle.config.ts     # Drizzle ORM 配置
├── .env                  # 环境变量 (gitignored)
├── .env.example          # 环境变量模板
│
├── docs/                 # 📚 文档中心
│   ├── README.md        # 文档索引
│   ├── SETUP.md         # 完整设置指南
│   ├── MAKEFILE.md      # Makefile 使用指南
│   └── PODMAN.md        # Podman 完整指南
│
└── src/                  # 源代码
    ├── index.ts         # 主应用 (Elysia + OpenAPI)
    ├── database/        # 数据库层
    │   ├── index.ts    # PostgreSQL 连接池
    │   └── schema.ts   # Drizzle Schema (Better Auth)
    └── modules/         # 功能模块 (Elysia 插件)
        ├── auth/       # 认证模块 (Better Auth)
        │   ├── index.ts    # 认证路由
        │   ├── model.ts    # 数据模型
        │   └── service.ts  # Better Auth 配置
        └── user/       # 用户管理
            ├── index.ts    # 用户 CRUD
            ├── model.ts    # 用户模型
            └── service.ts  # 业务逻辑
```

## 🚀 快速开始

### 前置要求
- [Bun](https://bun.sh) >= 1.0
- [Podman](https://podman.io/) (推荐) 或 PostgreSQL 17
  - Mac M1/M2: 参考 [PODMAN.md](./docs/PODMAN.md) 完整安装指南
  - 快速安装: [Podman v5.6.2](https://github.com/containers/podman/releases/download/v5.6.2/podman-installer-macos-universal.pkg)

### 一键启动 (推荐使用 Makefile)

```bash
# 🚀 一键完整设置（自动配置所有环境）
make setup

# 启动开发服务器
make dev
```

**`make setup` 会自动完成：**
- ✅ 安装所有依赖
- ✅ 创建 `.env` 文件（自动生成密钥）
- ✅ 启动 Podman PostgreSQL
- ✅ 运行数据库迁移

**完全自动化，无需手动配置！**

<details>
<summary><b>手动启动步骤</b></summary>

```bash
# 1. 启动 PostgreSQL
podman compose up -d

# 2. 配置 .env 文件
cp .env.example .env
# 编辑 DATABASE_URL 和 BETTER_AUTH_SECRET

# 3. 运行数据库迁移
bun run auth:generate
bun run auth:migrate

# 4. 启动开发服务器
bun run dev
```
</details>

## 📚 访问地址

| 服务 | URL |
|------|-----|
| 🌐 API 根路径 | http://localhost:3000 |
| 📖 Scalar UI 文档 | http://localhost:3000/openapi |
| 📄 OpenAPI JSON | http://localhost:3000/openapi/json |
| 💚 健康检查 | http://localhost:3000/health |
| 🗄️ Drizzle Studio | http://localhost:4983 |

## 🔐 API 端点

### 认证 (Better Auth)
- `POST /api/auth/sign-up/email` - 注册
- `POST /api/auth/sign-in/email` - 登录
- `POST /api/auth/sign-out` - 登出
- `GET /api/auth/session` - 获取会话
- `POST /api/auth/forget-password` - 忘记密码
- `POST /api/auth/reset-password` - 重置密码

### 用户管理
- `GET /api/users` - 获取用户列表 (需认证)
- `GET /api/users/:id` - 获取用户详情
- `GET /api/users/me` - 获取当前用户
- `PATCH /api/users/:id` - 更新用户
- `DELETE /api/users/:id` - 删除用户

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

## 🎯 开发路线图

**已完成:**
- [x] Elysia + Better Auth + Drizzle + PostgreSQL
- [x] OpenAPI + Scalar UI
- [x] Podman Compose
- [x] 认证中间件
- [x] 用户 CRUD

**待完成:**
- [ ] 用户模块数据库实现
- [ ] 邮件服务
- [ ] OAuth (GitHub, Google)
- [ ] 单元测试 + 集成测试
- [ ] CI/CD

## 📄 许可证

MIT License

## 🔗 相关链接

- [Elysia](https://elysiajs.com)
- [Better Auth](https://better-auth.com)
- [Drizzle ORM](https://orm.drizzle.team)
- [PostgreSQL](https://www.postgresql.org/docs/)
- [Scalar](https://github.com/scalar/scalar)

---

Made with ❤️ using Bun + Elysia + Better Auth + Drizzle
