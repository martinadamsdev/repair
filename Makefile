.PHONY: help install dev build clean docker-up docker-down docker-logs docker-restart db-generate db-migrate db-push db-studio db-reset auth-generate auth-migrate setup start stop restart logs test ensure-migrated wait-for-db

# 默认目标
.DEFAULT_GOAL := help

# 颜色定义
BLUE := \033[0;34m
GREEN := \033[0;32m
YELLOW := \033[1;33m
RED := \033[0;31m
NC := \033[0m # No Color

# 容器工具配置 (使用 Podman)
COMPOSE_CMD := podman compose

##@ 帮助

help: ## 显示帮助信息
	@echo "$(BLUE)Repair API - Makefile 命令$(NC)"
	@echo ""
	@awk 'BEGIN {FS = ":.*##"; printf "使用方法: make $(GREEN)<target>$(NC)\n\n"} /^[a-zA-Z_-]+:.*?##/ { printf "  $(GREEN)%-18s$(NC) %s\n", $$1, $$2 } /^##@/ { printf "\n$(BLUE)%s$(NC)\n", substr($$0, 5) } ' $(MAKEFILE_LIST)

##@ 开发

install: ## 安装依赖
	@echo "$(BLUE)安装依赖...$(NC)"
	bun install

dev: ## 启动开发服务器 (自动迁移 + 热重载)
	@echo "$(BLUE)检查数据库迁移状态...$(NC)"
	@$(MAKE) -s ensure-migrated
	@echo "$(GREEN)启动开发服务器...$(NC)"
	bun run dev

ensure-migrated: ## 确保数据库已迁移 (内部使用)
	@if ! $(COMPOSE_CMD) exec -T postgres psql -U postgres -d repair -c "\dt" 2>/dev/null | grep -q "user" 2>/dev/null; then \
		echo "$(YELLOW)⚠️  检测到数据库未初始化，正在运行迁移...$(NC)"; \
		$(MAKE) auth-setup > /dev/null 2>&1; \
		echo "$(GREEN)✅ 数据库迁移完成$(NC)"; \
	else \
		echo "$(GREEN)✅ 数据库已就绪$(NC)"; \
	fi

build: ## 构建生产版本
	@echo "$(BLUE)构建项目...$(NC)"
	bun build src/index.ts --target=bun --outdir=dist

##@ 数据库 (Drizzle)

db-generate: ## 生成迁移文件
	@echo "$(BLUE)生成 Drizzle 迁移文件...$(NC)"
	bun run db:generate

db-migrate: ## 执行迁移
	@echo "$(GREEN)执行数据库迁移...$(NC)"
	bun run db:migrate

db-push: ## 推送 schema (无迁移文件)
	@echo "$(YELLOW)推送 schema 到数据库...$(NC)"
	bun run db:push

db-studio: ## 打开 Drizzle Studio
	@echo "$(GREEN)启动 Drizzle Studio...$(NC)"
	@echo "访问: http://localhost:4983"
	bun run db:studio

db-reset: ## 删除所有数据库表 (慎用!)
	@echo "$(YELLOW)删除所有数据库表...$(NC)"
	@$(COMPOSE_CMD) exec -T postgres psql -U postgres -d repair -c "DROP TABLE IF EXISTS verification CASCADE;" > /dev/null 2>&1 || true
	@$(COMPOSE_CMD) exec -T postgres psql -U postgres -d repair -c "DROP TABLE IF EXISTS session CASCADE;" > /dev/null 2>&1 || true
	@$(COMPOSE_CMD) exec -T postgres psql -U postgres -d repair -c "DROP TABLE IF EXISTS account CASCADE;" > /dev/null 2>&1 || true
	@$(COMPOSE_CMD) exec -T postgres psql -U postgres -d repair -c 'DROP TABLE IF EXISTS "user" CASCADE;' > /dev/null 2>&1 || true
	@echo "$(GREEN)✅ 数据库表已清理$(NC)"

##@ 认证 (Better Auth)

auth-generate: ## 生成 Better Auth schema
	@echo "$(BLUE)生成 Better Auth schema...$(NC)"
	bun run auth:generate

auth-setup: ## 完整设置 Better Auth (生成 schema + 推送到数据库)
	@echo "$(BLUE)设置 Better Auth...$(NC)"
	@echo "$(BLUE)1. 生成 Better Auth schema...$(NC)"
	@bun run auth:generate
	@echo "$(BLUE)2. 推送 schema 到数据库...$(NC)"
	@bunx drizzle-kit push --force
	@echo "$(GREEN)✅ Better Auth 设置完成$(NC)"

##@ Podman

docker-up: ## 启动 Podman 容器
	@echo "$(GREEN)启动 Podman 服务...$(NC)"
	$(COMPOSE_CMD) up -d

docker-down: ## 停止 Podman 容器
	@echo "$(YELLOW)停止 Podman 服务...$(NC)"
	$(COMPOSE_CMD) down

docker-restart: ## 重启 Podman 容器
	@echo "$(BLUE)重启 Podman 服务...$(NC)"
	$(COMPOSE_CMD) restart

docker-logs: ## 查看容器日志
	@echo "$(BLUE)查看 PostgreSQL 日志...$(NC)"
	$(COMPOSE_CMD) logs -f postgres

docker-ps: ## 查看容器状态
	@$(COMPOSE_CMD) ps

docker-clean: ## 停止并删除容器和数据卷
	@echo "$(RED)⚠️  警告: 将删除所有数据!$(NC)"
	@read -p "确认删除? [y/N] " -n 1 -r; \
	echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		$(COMPOSE_CMD) down -v; \
		echo "$(GREEN)✅ 清理完成$(NC)"; \
	else \
		echo "$(YELLOW)已取消$(NC)"; \
	fi

wait-for-db: ## 等待数据库就绪 (最多30秒)
	@echo "$(BLUE)等待 PostgreSQL 就绪...$(NC)"
	@attempt=1; \
	max_attempts=30; \
	while [ $$attempt -le $$max_attempts ]; do \
		if $(COMPOSE_CMD) exec -T postgres pg_isready -U postgres > /dev/null 2>&1; then \
			echo "$(GREEN)✅ 数据库已就绪$(NC)"; \
			exit 0; \
		fi; \
		printf "."; \
		sleep 1; \
		attempt=$$((attempt + 1)); \
	done; \
	echo ""; \
	echo "$(RED)❌ 数据库启动超时$(NC)"; \
	exit 1

##@ 项目管理

setup: install ## 完整项目设置 (环境变量 + Podman + 迁移)
	@echo "$(BLUE)========================================$(NC)"
	@echo "$(BLUE)开始项目环境搭建...$(NC)"
	@echo "$(BLUE)========================================$(NC)"
	@echo ""
	@echo "$(BLUE)[1/4]$(NC) 配置环境变量..."
	@if [ -f .env ]; then \
		echo "$(YELLOW)⚠️  .env 文件已存在，跳过创建$(NC)"; \
	else \
		echo "$(GREEN)创建 .env 文件...$(NC)"; \
		echo "# Database Configuration" > .env; \
		echo "# PostgreSQL connection string" >> .env; \
		echo "# Format: postgresql://username:password@host:port/database" >> .env; \
		echo "" >> .env; \
		echo "# PostgreSQL 配置" >> .env; \
		grep "^POSTGRES_" .env.docker >> .env; \
		echo "" >> .env; \
		POSTGRES_USER=$$(grep "^POSTGRES_USER=" .env.docker | cut -d'=' -f2); \
		POSTGRES_PASSWORD=$$(grep "^POSTGRES_PASSWORD=" .env.docker | cut -d'=' -f2); \
		POSTGRES_DB=$$(grep "^POSTGRES_DB=" .env.docker | cut -d'=' -f2); \
		echo "DATABASE_URL=\"postgresql://$$POSTGRES_USER:$$POSTGRES_PASSWORD@localhost:5432/$$POSTGRES_DB\"" >> .env; \
		echo "" >> .env; \
		echo "# Better Auth Configuration" >> .env; \
		echo "# Generate a secret: openssl rand -base64 32" >> .env; \
		SECRET=$$(openssl rand -base64 32); \
		echo "BETTER_AUTH_SECRET=\"$$SECRET\"" >> .env; \
		echo "BETTER_AUTH_URL=\"http://localhost:3000\"" >> .env; \
		echo "" >> .env; \
		echo "# Environment" >> .env; \
		echo "NODE_ENV=\"development\"" >> .env; \
		echo "" >> .env; \
		echo "# Optional: OAuth Providers (uncomment if needed)" >> .env; \
		echo "# GITHUB_CLIENT_ID=\"\"" >> .env; \
		echo "# GITHUB_CLIENT_SECRET=\"\"" >> .env; \
		echo "# GOOGLE_CLIENT_ID=\"\"" >> .env; \
		echo "# GOOGLE_CLIENT_SECRET=\"\"" >> .env; \
		echo "$(GREEN)✅ .env 文件创建成功$(NC)"; \
	fi
	@echo ""
	@echo "$(BLUE)[2/4]$(NC) 启动 Docker 数据库..."
	@$(MAKE) docker-up
	@echo ""
	@echo "$(BLUE)[3/4]$(NC) 等待数据库就绪..."
	@$(MAKE) wait-for-db
	@echo ""
	@echo "$(BLUE)[4/4]$(NC) 清理旧表并运行数据库迁移..."
	@$(MAKE) db-reset
	@$(MAKE) auth-setup
	@echo ""
	@echo "$(GREEN)========================================$(NC)"
	@echo "$(GREEN)✅ 项目环境搭建完成！$(NC)"
	@echo "$(GREEN)========================================$(NC)"
	@echo ""
	@echo "$(BLUE)下一步：$(NC)"
	@echo "  运行 $(GREEN)make dev$(NC) 启动开发服务器"
	@echo "  访问 $(GREEN)http://localhost:3000/openapi$(NC) 查看 API 文档"
	@echo ""

start: docker-up dev ## 启动完整开发环境 (Podman + 开发服务器)

stop: docker-down ## 停止所有服务

restart: docker-restart ## 重启 Podman 服务

logs: ## 查看应用日志
	@echo "$(BLUE)查看日志 (Ctrl+C 退出)...$(NC)"
	@$(MAKE) docker-logs

##@ 维护

clean: ## 清理构建文件
	@echo "$(YELLOW)清理构建文件...$(NC)"
	@rm -rf dist
	@rm -rf node_modules
	@rm -rf bun.lock
	@echo "$(GREEN)✅ 清理完成$(NC)"

reset: docker-clean clean ## 完全重置项目 (删除所有数据和依赖)
	@echo "$(RED)⚠️  项目已重置$(NC)"
	@echo "$(BLUE)运行 'make install && make setup' 重新开始$(NC)"

env: ## 创建 .env 文件
	@if [ -f .env ]; then \
		echo "$(YELLOW).env 文件已存在$(NC)"; \
	else \
		cp .env.example .env; \
		echo "$(GREEN)✅ 创建 .env 文件成功$(NC)"; \
		echo "$(YELLOW)⚠️  请编辑 .env 文件填写配置$(NC)"; \
	fi

secret: ## 生成 BETTER_AUTH_SECRET
	@echo "$(GREEN)生成的 BETTER_AUTH_SECRET:$(NC)"
	@openssl rand -base64 32

##@ 测试和检查

test: ## 运行测试 (待实现)
	@echo "$(YELLOW)测试功能待实现...$(NC)"

check: ## 检查项目健康状态
	@echo "$(BLUE)检查项目状态...$(NC)"
	@echo ""
	@echo "$(GREEN)✓$(NC) Bun 版本:"
	@bun --version
	@echo ""
	@echo "$(GREEN)✓$(NC) 容器工具: Podman"
	@echo ""
	@if [ -f .env ]; then \
		echo "$(GREEN)✓$(NC) .env 文件存在"; \
	else \
		echo "$(RED)✗$(NC) .env 文件不存在 (运行 'make env')"; \
	fi
	@echo ""
	@echo "$(GREEN)✓$(NC) 容器状态:"
	@$(COMPOSE_CMD) ps 2>/dev/null || echo "$(YELLOW)⚠$(NC)  容器未运行"
	@echo ""
	@echo "$(BLUE)提示: 运行 'curl http://localhost:3000/health' 检查 API 健康状态$(NC)"

##@ 快捷方式

i: install ## 快捷方式: install
d: dev ## 快捷方式: dev
up: docker-up ## 快捷方式: docker-up
down: docker-down ## 快捷方式: docker-down
l: logs ## 快捷方式: logs
