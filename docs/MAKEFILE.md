# 📘 Makefile - NX Commands Wrapper

NX Monorepo 微服务项目的 Makefile 命令包装器。

> **Note**: 本项目使用 NX Monorepo 管理 5 个微服务。Makefile 提供了常用 NX 命令的简化包装。

## 🎯 为什么使用 Makefile？

虽然 NX 提供了强大的命令行工具，但 Makefile 可以：
- ✅ 简化常用命令（`make dev` vs `nx run-many -t serve --parallel=5`）
- ✅ 提供一致的开发体验
- ✅ 组合多个命令为一个工作流
- ✅ 方便新开发者上手

## 📋 所有可用命令

### 查看帮助
```bash
make help
# 或
make
```

## 🚀 开发命令

### 启动服务
```bash
# 启动所有 5 个微服务
make dev
# 实际执行: nx run-many -t serve --parallel=5

# 启动特定服务
make dev-auth        # Auth Service (3001)
make dev-user        # User Service (3002)
make dev-order       # Order Service (3003)
make dev-payment     # Payment Service (3004)
make dev-message     # Message Service (3005)

# 启动基础设施
make infra
# 实际执行: podman-compose up -d postgres redis minio
```

### 构建
```bash
# 构建所有服务
make build
# 实际执行: nx run-many -t build

# 只构建变更的服务（增量构建）
make build-affected
# 实际执行: nx affected -t build

# 生产构建
make build-prod
# 实际执行: nx run-many -t build --configuration=production
```

### 测试
```bash
# 测试所有服务
make test
# 实际执行: nx run-many -t test

# 只测试变更的服务
make test-affected
# 实际执行: nx affected -t test

# 测试特定服务
make test-auth
# 实际执行: nx test auth-service
```

### 代码检查
```bash
# Lint 所有代码
make lint
# 实际执行: nx run-many -t lint

# Lint 变更的代码
make lint-affected
# 实际执行: nx affected -t lint
```

## 🗄️ 数据库命令

### Drizzle
```bash
# 生成迁移文件
make db-generate
# 实际执行: bun run db:generate

# 执行迁移
make db-migrate
# 实际执行: bun run db:migrate

# 推送 schema（无迁移文件）
make db-push
# 实际执行: bun run db:push

# 打开 Drizzle Studio
make db-studio
# 实际执行: bun run db:studio
```

### Better Auth
```bash
# 生成 Better Auth schema
make auth-generate
# 实际执行: cd apps/auth-service && bun run auth:generate

# 完整 Auth 设置（生成 + 推送）
make auth-setup
# 实际执行: make auth-generate && make db-push
```

## 🐳 容器管理

### Podman Compose
```bash
# 启动所有基础设施
make docker-up
make up              # 快捷方式
# 实际执行: podman-compose up -d

# 停止所有容器
make docker-down
make down            # 快捷方式
# 实际执行: podman-compose down

# 查看日志
make docker-logs
make logs            # 快捷方式
# 实际执行: podman-compose logs -f

# 重启所有容器
make docker-restart
# 实际执行: podman-compose restart

# 查看容器状态
make docker-ps
# 实际执行: podman-compose ps
```

### 单独容器控制
```bash
# PostgreSQL
make postgres-up
make postgres-down
make postgres-logs

# Redis
make redis-up
make redis-down
make redis-logs

# MinIO
make minio-up
make minio-down
make minio-logs
```

## 📦 依赖管理

```bash
# 安装依赖
make install
make i               # 快捷方式
# 实际执行: bun install

# 清理并重装
make clean-install
# 实际执行: rm -rf node_modules && bun install
```

## 🧹 清理命令

```bash
# 清理 NX 缓存
make clean-nx
# 实际执行: nx reset

# 清理构建产物
make clean-dist
# 实际执行: rm -rf dist

# 清理所有
make clean
# 实际执行: make clean-nx && make clean-dist && rm -rf node_modules
```

## 🔍 NX 工具

```bash
# 查看依赖图
make graph
# 实际执行: nx graph

# 查看受影响的项目图
make affected-graph
# 实际执行: nx affected:graph

# 列出所有项目
make list
# 实际执行: nx list
```

## 🚀 完整工作流

### 初次设置
```bash
# 一键完整环境搭建
make setup

# 实际执行:
# 1. bun install
# 2. podman-compose up -d
# 3. 等待数据库就绪
# 4. cd apps/auth-service && bun run auth:generate
# 5. bun run db:push
```

### 日常开发
```bash
# 启动基础设施
make infra

# 启动所有服务
make dev

# 在新终端查看日志
make logs
```

### 提交前检查
```bash
# Lint + Test + Build 受影响的项目
make check
# 实际执行: make lint-affected && make test-affected && make build-affected
```

## 📝 Makefile 示例

完整的 `Makefile` 内容：

```makefile
.PHONY: help dev build test clean

# 默认目标
.DEFAULT_GOAL := help

# 颜色定义
GREEN  := \033[0;32m
YELLOW := \033[1;33m
NC     := \033[0m

##@ 帮助

help: ## 显示此帮助信息
	@echo "$(GREEN)Repair - NX Monorepo Makefile$(NC)"
	@echo ""
	@awk 'BEGIN {FS = ":.*##"; printf "使用: make $(YELLOW)<target>$(NC)\n"} /^[a-zA-Z_-]+:.*?##/ { printf "  $(GREEN)%-15s$(NC) %s\n", $$1, $$2 } /^##@/ { printf "\n$(YELLOW)%s$(NC)\n", substr($$0, 5) } ' $(MAKEFILE_LIST)

##@ 开发

dev: ## 启动所有 5 个微服务
	nx run-many -t serve --parallel=5

dev-auth: ## 启动 Auth Service
	nx serve auth-service

dev-user: ## 启动 User Service
	nx serve user-service

dev-order: ## 启动 Order Service
	nx serve order-service

dev-payment: ## 启动 Payment Service
	nx serve payment-service

dev-message: ## 启动 Message Service
	nx serve message-service

infra: ## 启动基础设施 (PostgreSQL + Redis + MinIO)
	podman-compose up -d postgres redis minio

##@ 构建

build: ## 构建所有服务
	nx run-many -t build

build-affected: ## 构建受影响的服务
	nx affected -t build

build-prod: ## 生产环境构建
	nx run-many -t build --configuration=production

##@ 测试

test: ## 测试所有服务
	nx run-many -t test

test-affected: ## 测试受影响的服务
	nx affected -t test

lint: ## Lint 所有代码
	nx run-many -t lint

lint-affected: ## Lint 受影响的代码
	nx affected -t lint

check: lint-affected test-affected build-affected ## 提交前检查

##@ 数据库

db-generate: ## 生成迁移文件
	bun run db:generate

db-migrate: ## 执行迁移
	bun run db:migrate

db-push: ## 推送 schema
	bun run db:push

db-studio: ## 打开 Drizzle Studio
	bun run db:studio

auth-generate: ## 生成 Better Auth schema
	cd apps/auth-service && bun run auth:generate

auth-setup: auth-generate db-push ## 完整 Auth 设置

##@ Docker

up: docker-up ## 启动容器（快捷方式）
down: docker-down ## 停止容器（快捷方式）
logs: docker-logs ## 查看日志（快捷方式）

docker-up: ## 启动所有容器
	podman-compose up -d

docker-down: ## 停止所有容器
	podman-compose down

docker-logs: ## 查看容器日志
	podman-compose logs -f

docker-restart: ## 重启所有容器
	podman-compose restart

docker-ps: ## 查看容器状态
	podman-compose ps

postgres-up: ## 启动 PostgreSQL
	podman-compose up -d postgres

redis-up: ## 启动 Redis
	podman-compose up -d redis

minio-up: ## 启动 MinIO
	podman-compose up -d minio

##@ NX 工具

graph: ## 查看依赖图
	nx graph

affected-graph: ## 查看受影响的项目图
	nx affected:graph

list: ## 列出所有项目
	nx list

##@ 清理

clean-nx: ## 清理 NX 缓存
	nx reset

clean-dist: ## 清理构建产物
	rm -rf dist

clean: clean-nx clean-dist ## 清理所有（缓存 + 构建产物 + node_modules）
	rm -rf node_modules

##@ 安装

install: ## 安装依赖
	bun install

i: install ## 安装依赖（快捷方式）

clean-install: ## 清理并重装
	rm -rf node_modules && bun install

##@ 完整工作流

setup: ## 一键完整环境搭建
	@echo "$(GREEN)1. 安装依赖...$(NC)"
	bun install
	@echo "$(GREEN)2. 启动基础设施...$(NC)"
	podman-compose up -d
	@echo "$(YELLOW)等待数据库就绪...$(NC)"
	sleep 5
	@echo "$(GREEN)3. 生成 Better Auth schema...$(NC)"
	cd apps/auth-service && bun run auth:generate
	@echo "$(GREEN)4. 推送 schema 到数据库...$(NC)"
	bun run db:push
	@echo "$(GREEN)✅ 设置完成！运行 'make dev' 启动服务$(NC)"
```

## 🎯 常用场景

### 场景 1: 首次启动项目
```bash
make setup
make dev
```

### 场景 2: 日常开发
```bash
# 早上开始工作
make up          # 启动容器
make dev         # 启动服务

# 晚上结束工作
# Ctrl+C 停止服务
make down        # 停止容器
```

### 场景 3: 只开发某个服务
```bash
make infra       # 启动基础设施
make dev-auth    # 只启动 Auth Service
```

### 场景 4: 提交代码前
```bash
make check       # Lint + Test + Build 受影响的项目
```

### 场景 5: 清理并重新开始
```bash
make clean
make setup
```

## 🔗 相关文档

- [NX Monorepo 指南](./micro/15-nx-monorepo.md)
- [设置指南](./SETUP.md)
- [Podman 指南](./PODMAN.md)
