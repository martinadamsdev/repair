# 📘 Makefile 使用指南

本项目使用 Makefile 简化开发流程，所有常用命令都可以通过 `make` 执行。

## 🚀 快速开始

```bash
# 查看所有可用命令
make help

# 完整项目设置 (首次使用)
make install        # 安装依赖
make setup          # 设置环境 + 启动 Docker + 迁移
make dev            # 启动开发服务器
```

## 📋 命令分类

### 帮助

```bash
make help           # 显示所有可用命令和说明
```

### 开发命令

```bash
make install        # 安装项目依赖 (bun install)
make dev            # 启动开发服务器 (热重载)
make build          # 构建生产版本
```

### 数据库命令 (Drizzle)

```bash
make db-generate    # 生成数据库迁移文件
make db-migrate     # 执行数据库迁移
make db-push        # 直接推送 schema (跳过迁移文件)
make db-studio      # 打开 Drizzle Studio (http://localhost:4983)
```

### 认证命令 (Better Auth)

```bash
make auth-generate  # 生成 Better Auth 数据库 schema
make auth-setup     # 完整设置 (生成 + 推送到数据库)
```

### Podman 命令

```bash
make docker-up      # 启动 Podman 容器
make docker-down    # 停止 Podman 容器
make docker-restart # 重启 Podman 容器
make docker-logs    # 查看 PostgreSQL 日志 (实时)
make docker-ps      # 查看容器状态
make docker-clean   # 停止并删除容器和数据 (需确认)
```

### 项目管理

```bash
make setup          # 完整项目设置 (环境 + Docker + 迁移)
make start          # 启动开发环境 (Docker + 开发服务器)
make stop           # 停止所有服务
make restart        # 重启 Docker 服务
make logs           # 查看应用日志
```

### 维护命令

```bash
make clean          # 清理构建文件和依赖
make reset          # 完全重置项目 (删除所有数据)
make env            # 创建 .env 文件 (从 .env.example)
make secret         # 生成 BETTER_AUTH_SECRET
```

### 测试和检查

```bash
make test           # 运行测试 (待实现)
make check          # 检查项目健康状态
```

### 快捷方式

```bash
make i              # = make install
make d              # = make dev
make up             # = make docker-up
make down           # = make docker-down
make l              # = make logs
```

## 🎯 常见使用场景

### 场景 1: 首次设置项目（完全自动化）

```bash
# 1. 克隆项目
git clone <repository-url>
cd repair

# 2. 一键完整设置（自动完成所有配置）
make setup

# 3. 启动开发
make dev
```

**注意**: `make setup` 会自动：
- 安装所有依赖
- 创建配置好的 `.env` 文件（包含自动生成的密钥）
- 启动 Docker PostgreSQL
- 运行数据库迁移

无需任何手动配置！

### 场景 2: 日常开发

```bash
# 启动完整开发环境
make start

# 或分步启动
make up              # 启动 Docker
make dev             # 启动开发服务器
```

### 场景 3: 数据库变更

```bash
# 修改 src/database/schema.ts 后

# 生成迁移文件
make db-generate

# 执行迁移
make db-migrate

# 或直接推送 (开发环境)
make db-push
```

### 场景 4: 查看数据库

```bash
# 使用 Drizzle Studio (推荐)
make db-studio

# 或使用 psql
podman compose exec postgres psql -U postgres -d repair
```

### 场景 5: 重置项目

```bash
# 清理所有数据和依赖
make reset

# 重新开始
make install
make setup
```

### 场景 6: 生成认证密钥

```bash
# 生成新的 BETTER_AUTH_SECRET
make secret

# 复制输出并更新到 .env 文件
```

## 🔍 命令详解

### `make setup` 详细流程

这是一个完全自动化的环境搭建命令，无需任何手动配置！

**步骤 1: 安装依赖**
- 执行 `bun install` 安装所有项目依赖

**步骤 2: 配置环境变量**
- 检查 `.env` 文件是否存在，存在则跳过
- 合并 `.env.example` 和 `.env.docker` 的内容
- 从 `.env.docker` 读取 PostgreSQL 配置
- 自动生成 `DATABASE_URL` (格式: `postgresql://user:pass@localhost:5432/db`)
- 自动生成 `BETTER_AUTH_SECRET` (使用 `openssl rand -base64 32`)
- 写入完整的 `.env` 文件

**步骤 3: 启动 Podman 数据库**
- 执行 `podman compose up -d` 启动 PostgreSQL 容器
- 显示启动状态

**步骤 4: 等待数据库就绪**
- 等待 5 秒让数据库初始化
- 使用 `pg_isready` 检查数据库连接状态

**步骤 5: 运行数据库迁移**
- 执行 `make auth-setup` (包含生成 schema 和推送到数据库)
- 创建 Better Auth 所需的数据库表

**步骤 6: 完成提示**
- 显示成功信息和下一步操作指南

### `make start` 详细流程

1. 启动 Podman PostgreSQL 容器 (`podman compose up -d`)
2. 启动开发服务器 (`bun run dev`)
3. API 服务器在 http://localhost:3000 可用

### `make docker-clean` 详细流程

1. 显示警告信息 (会删除所有数据)
2. 提示用户确认 (y/N)
3. 如果确认，执行 `podman compose down -v`
4. 删除所有容器、网络和数据卷

## ⚙️ 自定义配置

### 修改默认端口

编辑 `.env` 文件：

```env
POSTGRES_PORT=5433  # 更改 PostgreSQL 端口
```

### 添加自定义命令

编辑 `Makefile`，添加新目标：

```makefile
my-command: ## 我的自定义命令
	@echo "执行自定义操作"
	# 你的命令
```

## 🐛 故障排查

### 问题: `make: command not found`

**解决方案**: 安装 Make

```bash
# macOS (自带)
xcode-select --install

# Linux
sudo apt-get install make  # Ubuntu/Debian
sudo yum install make      # CentOS/RHEL

# Windows
# 使用 WSL 或安装 Git Bash
```

### 问题: Podman 命令失败

**解决方案**: 确保 Podman 已正确安装

```bash
# 检查 Podman 状态
podman ps

# 检查 Podman 版本
podman --version

# macOS: 启动 Podman machine (如果使用)
podman machine start
```

### 问题: 数据库连接失败

**解决方案**:

```bash
# 检查 .env 配置
cat .env

# 检查 Docker 容器状态
make docker-ps

# 查看 PostgreSQL 日志
make docker-logs
```

## 💡 提示和技巧

1. **使用 Tab 补全**: 大多数 shell 支持 `make` 命令的 Tab 补全
2. **链式调用**: 可以一次运行多个命令: `make install setup dev`
3. **后台运行**: 使用 `make dev &` 在后台运行开发服务器
4. **查看执行内容**: 查看 `Makefile` 源码了解每个命令的具体操作
5. **颜色输出**: Makefile 使用 ANSI 颜色代码美化输出

## 📚 相关文档

- [README.md](../README.md) - 项目概览
- [SETUP.md](./SETUP.md) - 详细设置指南
- [PODMAN.md](./PODMAN.md) - Podman 完整指南 (安装 + 使用)
- [CLAUDE.md](../CLAUDE.md) - 开发规范

---

💡 **提示**: 随时运行 `make help` 查看最新的可用命令！
