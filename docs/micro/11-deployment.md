# 🚀 部署流程完整指南

> 从零到生产环境的完整部署手册

---

## 📋 目录

1. [部署前准备](#部署前准备)
2. [开发环境部署](#开发环境部署)
3. [生产环境部署](#生产环境部署)
4. [验证与测试](#验证与测试)
5. [故障排查](#故障排查)

---

## 🎯 部署前准备

### NX 构建准备

在部署微服务架构之前,必须先准备好 NX 构建环境。NX 是一个强大的 monorepo 构建系统,帮助我们管理多个服务的构建、测试和部署。

#### 什么是 NX?

NX 是一个智能、可扩展的构建系统,具有以下特性:
- **增量构建**: 只构建发生变化的服务
- **智能缓存**: 本地和远程缓存,加速构建
- **依赖图分析**: 自动分析服务间依赖关系
- **任务编排**: 并行执行构建任务,提高效率
- **代码生成**: 快速生成服务和模块脚手架

#### 全局安装 NX CLI

```bash
# 使用 npm 全局安装
npm install -g nx

# 或使用 yarn
yarn global add nx

# 或使用 pnpm
pnpm add -g nx

# 验证安装
nx --version
# 预期输出: 18.x.x 或更高版本

# 查看 NX 帮助
nx --help
```

#### 理解 NX 构建流程

NX 采用了以下构建策略:

1. **依赖图分析**
   ```bash
   # 查看项目依赖图
   nx graph
   # 会在浏览器打开交互式依赖图
   ```

2. **受影响的服务检测**
   ```bash
   # 检测自上次 commit 以来受影响的服务
   nx affected:graph
   ```

3. **智能缓存机制**
   - 本地缓存: `.nx/cache/`
   - 构建产物缓存,下次相同代码直接复用
   - 可配置远程缓存(Nx Cloud)

4. **并行构建**
   - 自动分析任务依赖
   - 无依赖关系的任务并行执行
   - 充分利用多核 CPU

#### Workspace 依赖安装

```bash
# 1. 克隆项目(如果还没有)
git clone https://github.com/your-org/repair.git
cd repair

# 2. 安装所有依赖
# NX workspace 使用单一 package.json
bun install

# 3. 验证 NX 配置
nx show projects
# 应显示所有服务:
# - auth-service
# - user-service
# - order-service
# - payment-service
# - message-service
# - gateway

# 4. 检查构建配置
cat nx.json
cat apps/auth-service/project.json
```

#### NX 缓存配置

```bash
# 清理缓存(如遇到构建问题)
nx reset

# 查看缓存统计
nx show cache

# 配置缓存策略(nx.json)
# {
#   "tasksRunnerOptions": {
#     "default": {
#       "runner": "nx/tasks-runners/default",
#       "options": {
#         "cacheableOperations": ["build", "test", "lint"],
#         "cacheDirectory": ".nx/cache"
#       }
#     }
#   }
# }
```

### 系统要求

#### 开发环境（最低配置）

针对 **5 个微服务** (Auth, User, Order, Payment, Message) + Traefik API Gateway 的开发环境要求:

| 资源 | 要求 | 说明 |
|------|------|------|
| CPU | 8 核心 | NX 并行构建需要多核支持 |
| 内存 | 16GB RAM | 每个服务约需 1-2GB,加上基础设施 |
| 磁盘 | 100GB 可用空间 (SSD) | node_modules + 构建产物 + Docker 镜像 |
| Node.js | 20.x+ | 推荐使用 LTS 版本 |
| Bun | 1.0+ | 更快的包管理器和运行时 |
| NX CLI | 18.x+ | 全局安装的 NX 命令行工具 |
| OS | macOS 12+, Ubuntu 20.04+, Windows 11 + WSL2 | 推荐 Linux/macOS |

#### 生产环境（推荐配置）

针对 **5 个微服务** 在三服务器集群上的部署要求:

| 资源 | 要求 | 说明 |
|------|------|------|
| CPU | 每台服务器 8 核心+ (总计 24 核) | 支持服务实例高可用部署 |
| 内存 | 每台服务器 16GB+ (总计 48GB) | Server1: 12G, Server2: 15G, Server3: 15G |
| 磁盘 | 每台服务器 200GB+ NVMe SSD | 数据库、日志、备份存储 |
| 网络 | 1Gbps+ | 服务间通信和外部访问 |
| Docker/Podman | 4.0+ | 容器运行时 |
| PostgreSQL | 16+ | 主从复制集群 |
| Redis | 7.0+ | 主从复制 + Sentinel |
| OS | Ubuntu 22.04 LTS / RHEL 9 | 生产环境推荐 |

### 软件依赖检查

```bash
# 检查 Podman
podman --version
# 要求: 4.0+

# 检查 Podman Compose
podman compose version
# 要求: 1.0+

# 检查 Bun
bun --version
# 要求: 1.0+

# 检查 Git
git --version
# 要求: 2.30+

# 检查磁盘空间
df -h

# 检查可用内存
free -h
```

### 安装依赖（如果缺少）

#### macOS

```bash
# 安装 Homebrew（如果没有）
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# 安装 Podman
brew install podman podman-compose

# 初始化 Podman 虚拟机
podman machine init --cpus 4 --memory 8192 --disk-size 100
podman machine start

# 安装 Bun
curl -fsSL https://bun.sh/install | bash
```

#### Ubuntu/Debian

```bash
# 更新系统
sudo apt update && sudo apt upgrade -y

# 安装 Podman
sudo apt install -y podman podman-compose

# 安装 Bun
curl -fsSL https://bun.sh/install | bash

# 安装其他工具
sudo apt install -y postgresql-client redis-tools curl wget
```

### NX 构建流程

在部署前,需要先构建所有微服务。NX 提供了多种构建模式以适应不同场景。

#### 本地开发构建

```bash
# 1. 构建所有服务
nx run-many --target=build --all

# 输出示例:
# ✔  nx run auth-service:build (3s)
# ✔  nx run user-service:build (2s)
# ✔  nx run order-service:build (3s)
# ✔  nx run payment-service:build (2s)
# ✔  nx run message-service:build (2s)
# ✔  nx run gateway:build (2s)
#
# Successfully ran target build for 6 projects (14s)

# 2. 构建特定服务
nx build auth-service

# 查看详细构建日志
nx build auth-service --verbose

# 3. 仅构建受影响的服务(基于 git 变更)
# 对比 main 分支,只构建有变化的服务
nx affected --target=build --base=origin/main

# 对比特定 commit
nx affected --target=build --base=HEAD~1

# 4. 生产环境构建(带优化)
NODE_ENV=production nx build auth-service

# 或设置环境变量后构建所有服务
export NODE_ENV=production
nx run-many --target=build --all

# 5. 并行构建(控制并发数)
# 默认使用所有 CPU 核心
nx run-many --target=build --all --parallel=4

# 6. 跳过缓存强制重新构建
nx build auth-service --skip-nx-cache

# 7. 构建并监听文件变化(开发模式)
nx build auth-service --watch
```

#### 构建输出结构

NX 构建完成后,产物存储在 `dist/` 目录:

```bash
dist/
├── apps/
│   ├── auth-service/          # Auth 服务构建产物
│   │   ├── main.js           # 入口文件
│   │   ├── package.json      # 运行时依赖
│   │   └── ...
│   ├── user-service/          # User 服务构建产物
│   │   ├── main.js
│   │   ├── package.json
│   │   └── ...
│   ├── order-service/         # Order 服务构建产物
│   │   ├── main.js
│   │   ├── package.json
│   │   └── ...
│   ├── payment-service/       # Payment 服务构建产物
│   │   ├── main.js
│   │   ├── package.json
│   │   └── ...
│   ├── message-service/       # Message 服务构建产物
│   │   ├── main.js
│   │   ├── package.json
│   │   └── ...
│   └── gateway/               # API Gateway 构建产物
│       ├── main.js
│       ├── package.json
│       └── ...
└── libs/                      # 共享库构建产物
    ├── shared/
    │   └── ...
    └── ...

# 查看构建产物大小
du -sh dist/apps/*

# 输出示例:
# 12M    dist/apps/auth-service
# 10M    dist/apps/user-service
# 15M    dist/apps/order-service
# 14M    dist/apps/payment-service
# 11M    dist/apps/message-service
# 8M     dist/apps/gateway
```

#### 构建优化技巧

```bash
# 1. 使用增量构建
# NX 自动检测哪些服务需要重新构建
nx affected:build

# 2. 启用并行构建
# 充分利用多核 CPU
nx run-many --target=build --all --parallel=8

# 3. 使用构建缓存
# 相同代码不会重复构建
# 查看缓存命中率
nx show cache

# 4. 清理旧的构建产物
rm -rf dist/

# 5. 生产环境优化
# - 启用代码压缩
# - 移除 source maps
# - 优化依赖打包
NODE_ENV=production nx build auth-service --configuration=production
```

#### 验证构建结果

```bash
# 1. 检查所有服务是否构建成功
ls -la dist/apps/

# 应该看到 6 个服务目录

# 2. 验证构建产物完整性
for service in auth-service user-service order-service payment-service message-service gateway; do
  echo "Checking $service..."
  [ -f "dist/apps/$service/main.js" ] && echo "  ✓ main.js exists" || echo "  ✗ main.js missing"
  [ -f "dist/apps/$service/package.json" ] && echo "  ✓ package.json exists" || echo "  ✗ package.json missing"
done

# 3. 测试运行构建产物
cd dist/apps/auth-service
bun run main.js
# 应该看到服务启动日志

# 4. 检查构建错误
# 如果构建失败,查看详细日志
nx build auth-service --verbose
```

---

## 💻 开发环境部署

开发环境支持两种部署方式:
1. **本地 NX 运行** - 直接使用 NX 启动所有服务(推荐用于开发调试)
2. **容器化部署** - 使用 Podman/Docker 运行完整技术栈(更接近生产环境)

### 方式一: 本地 NX 运行(推荐)

适用于日常开发和快速迭代。

#### Step 1: 准备项目和依赖

```bash
# 1. 克隆项目（如果还没有）
git clone https://github.com/your-org/repair.git
cd repair

# 2. 安装依赖
bun install

# 3. 验证 NX 安装
nx --version

# 4. 查看所有可用服务
nx show projects
```

#### Step 2: 启动基础设施(PostgreSQL, Redis, MinIO)

```bash
# 进入基础设施配置目录
cd infrastructure/podman

# 启动 PostgreSQL
podman-compose up -d postgres

# 启动 Redis
podman-compose up -d redis

# 启动 MinIO(对象存储)
podman-compose up -d minio

# 验证服务启动
podman ps

# 等待服务就绪
sleep 10
```

#### Step 3: 配置环境变量

```bash
# 返回项目根目录
cd ../..

# 创建 .env 文件(如果不存在)
cat > .env << 'EOF'
# 数据库配置
DATABASE_URL=postgresql://postgres:postgres123@localhost:5432/repair

# Redis 配置
REDIS_URL=redis://:redis123@localhost:6379

# Better Auth
BETTER_AUTH_SECRET=your-32-char-secret-here-change-in-production
BETTER_AUTH_URL=http://localhost:3001/api/auth

# MinIO (S3-compatible)
MINIO_ENDPOINT=http://localhost:9000
MINIO_ACCESS_KEY=minioadmin
MINIO_SECRET_KEY=minioadmin123

# 服务端口配置
AUTH_SERVICE_PORT=3001
USER_SERVICE_PORT=3002
ORDER_SERVICE_PORT=3003
PAYMENT_SERVICE_PORT=3004
MESSAGE_SERVICE_PORT=3005
GATEWAY_PORT=3000
EOF

# 修改必要的配置
nano .env
```

#### Step 4: 数据库初始化

```bash
# 运行数据库迁移
bun run db:migrate

# 或使用 Better Auth CLI
bun run auth:setup
```

#### Step 5: 使用 NX 启动所有服务

```bash
# 启动所有服务(并行运行)
nx run-many --target=serve --all --parallel=6

# 输出示例:
# ✔  nx run gateway:serve (ready in 1.2s)
# ✔  nx run auth-service:serve (ready in 1.5s)
# ✔  nx run user-service:serve (ready in 1.3s)
# ✔  nx run order-service:serve (ready in 1.4s)
# ✔  nx run payment-service:serve (ready in 1.6s)
# ✔  nx run message-service:serve (ready in 1.5s)
#
# Successfully ran target serve for 6 projects

# 或者在单独的终端窗口启动每个服务
# 终端 1
nx serve gateway

# 终端 2
nx serve auth-service

# 终端 3
nx serve user-service

# 终端 4
nx serve order-service

# 终端 5
nx serve payment-service

# 终端 6
nx serve message-service
```

#### Step 6: 访问服务

```bash
# 服务端点
echo "
✅ 开发环境启动成功!

服务访问地址:
🌐 API Gateway:     http://localhost:3000
🔐 Auth Service:    http://localhost:3001
👤 User Service:    http://localhost:3002
📦 Order Service:   http://localhost:3003
💰 Payment Service: http://localhost:3004
📨 Message Service: http://localhost:3005

基础设施:
🐘 PostgreSQL:      localhost:5432
🔴 Redis:          localhost:6379
💾 MinIO Console:   http://localhost:9001

API 文档:
📖 Gateway Docs:    http://localhost:3000/docs
📖 Auth Docs:       http://localhost:3001/docs
📖 User Docs:       http://localhost:3002/docs
"

# 测试 API
curl http://localhost:3000/health
curl http://localhost:3001/api/auth/health
curl http://localhost:3002/api/users/health
```

#### 开发调试技巧

```bash
# 1. 启动特定服务组
# 只启动核心服务
nx serve gateway & nx serve auth-service & nx serve user-service

# 2. 监听模式(自动重启)
# NX 默认支持 hot reload
nx serve auth-service --watch

# 3. 查看服务日志
# 日志会实时显示在启动服务的终端

# 4. 调试模式
# 启用 Node.js inspector
nx serve auth-service --inspect

# 5. 运行测试
nx test auth-service

# 运行所有服务的测试
nx run-many --target=test --all

# 6. 代码检查
nx lint auth-service

# 7. 重启服务
# Ctrl+C 停止服务后重新运行 nx serve
```

### 方式二: 容器化部署

更接近生产环境,适合集成测试。

#### Step 1: 准备项目

```bash
# 1. 克隆项目（如果还没有）
git clone https://github.com/your-org/repair.git
cd repair

# 2. 备份当前工作
git stash save "backup before microservices migration"

# 3. 创建并切换到微服务分支
git switch -c feature/micro

# 4. 创建必要目录
mkdir -p infrastructure/podman
```

### Step 2: 复制配置文件

```bash
# 复制所有配置文件到 infrastructure/podman
cp -r docs/micro/configs/* infrastructure/podman/

# 进入配置目录
cd infrastructure/podman
```

### Step 3: 配置环境变量

```bash
# 复制环境变量模板
cp .env.example .env

# 编辑 .env 文件
nano .env  # 或使用 vim, code 等编辑器

# 必须修改以下配置（使用强密码）:
# - POSTGRES_PASSWORD
# - POSTGRES_REPLICATION_PASSWORD
# - REDIS_PASSWORD
# - BETTER_AUTH_SECRET
# - MINIO_ROOT_PASSWORD
# - GRAFANA_PASSWORD
```

### Step 4: 生成开发环境 SSL 证书

```bash
# 运行证书生成脚本
bash scripts/generate-ssl-dev.sh

# 验证证书已生成
ls -la traefik/certs/
# 应该看到: cert.pem, key.pem
```

### Step 5: 启动基础设施层

```bash
# 5.1 启动 etcd 集群（分布式协调）
podman compose up -d etcd1 etcd2 etcd3

# 等待 etcd 集群初始化（30秒）
echo "⏳ 等待 etcd 集群启动..."
sleep 30

# 验证 etcd 集群健康
podman exec etcd1 etcdctl \
  --endpoints=http://etcd1:2379,http://etcd2:2379,http://etcd3:2379 \
  endpoint health

# 5.2 启动 MinIO（S3 对象存储，用于备份）
podman compose up -d minio

# 等待 MinIO 启动
sleep 10

# 验证 MinIO
curl -f http://localhost:9000/minio/health/live && echo "✅ MinIO 正常"
```

### Step 6: 启动数据库集群

```bash
# 6.1 启动 PostgreSQL Primary（主库）
podman compose up -d postgres-primary

# 等待主库初始化（60秒）
echo "⏳ 等待主库初始化..."
sleep 60

# 验证主库启动
podman exec postgres-primary pg_isready -U postgres && echo "✅ 主库正常"

# 6.2 启动 PostgreSQL Replicas（从库）
podman compose up -d postgres-replica1 postgres-replica2

# 等待从库同步（30秒）
echo "⏳ 等待从库同步..."
sleep 30

# 6.3 验证 Patroni 集群
podman exec postgres-primary patronictl -c /etc/patroni.yml list

# 预期输出:
# + Cluster: repair-cluster (7xxx) -----+----+-----------+
# | Member            | Host | Role    | State   | TL | Lag in MB |
# +-------------------+------+---------+---------+----+-----------+
# | postgres-primary  | ...  | Leader  | running |  1 |           |
# | postgres-replica1 | ...  | Replica | running |  1 |         0 |
# | postgres-replica2 | ...  | Replica | running |  1 |         0 |
```

### Step 7: 启动负载均衡层

```bash
# 7.1 启动 HAProxy（数据库负载均衡）
podman compose up -d haproxy

# 验证 HAProxy
curl -f http://localhost:7000/stats && echo "✅ HAProxy 正常"

# 7.2 启动 PgBouncer（连接池）
podman compose up -d pgbouncer

# 验证 PgBouncer
podman exec pgbouncer psql -h localhost -p 6432 -U postgres -d pgbouncer -c "SHOW POOLS;"
```

### Step 8: 启动缓存层

```bash
# 8.1 启动 Redis Master
podman compose up -d redis-master

# 8.2 启动 Redis Replicas
podman compose up -d redis-replica1 redis-replica2

# 验证 Redis 集群
podman exec redis-master redis-cli -a redis123 --no-auth-warning INFO replication
```

### Step 9: 启动监控系统

```bash
# 9.1 启动 Exporters（指标导出）
podman compose up -d postgres-exporter node-exporter redis-exporter

# 9.2 启动 Prometheus
podman compose up -d prometheus

# 验证 Prometheus
curl -f http://localhost:9090/-/healthy && echo "✅ Prometheus 正常"

# 9.3 启动 Grafana
podman compose up -d grafana

# 等待 Grafana 启动
sleep 15

# 访问 Grafana
echo "📊 Grafana: http://localhost:3030 (admin/admin123)"
```

### Step 10: 启动微服务

```bash
# 10.1 启动 Traefik（API 网关）
podman compose up -d traefik

# 10.2 启动应用服务
podman compose up -d gateway auth-service user-service

# 等待服务启动
sleep 20
```

### Step 11: 验证部署

```bash
# 查看所有服务状态
podman compose ps

# 所有服务都应该是 "Up" 状态

# 测试健康检查
curl -k https://localhost/health
curl -k https://localhost/api/auth/health
curl -k https://localhost/api/users/health

# 访问管理界面
echo "
🎉 部署成功！访问以下地址:

📊 Grafana 监控: http://localhost:3030 (admin/admin123)
📈 Prometheus:   http://localhost:9090
🔀 HAProxy 统计: http://localhost:7000/stats (admin/admin)
🚦 Traefik:      http://localhost:8080
💾 MinIO:        http://localhost:9001 (minioadmin/minioadmin123)
🌐 API Gateway:  https://localhost
"
```

---

## 🐳 Docker 多阶段构建

利用 NX 和 Docker 多阶段构建,创建优化的生产镜像。

### NX 优化的 Dockerfile

为每个服务创建优化的 Dockerfile:

```dockerfile
# apps/auth-service/Dockerfile
# Stage 1: NX Build Stage
FROM imbios/bun-node:latest AS builder

# 设置工作目录
WORKDIR /app

# 复制依赖文件
COPY package.json bun.lock ./
COPY nx.json tsconfig.base.json ./

# 安装依赖(包含 devDependencies 用于构建)
RUN bun install --frozen-lockfile

# 复制源代码
COPY apps/ apps/
COPY libs/ libs/

# 使用 NX 构建特定服务
# 启用生产优化
RUN NODE_ENV=production nx build auth-service --prod

# Stage 2: Production Runtime Stage
FROM imbios/bun-node:latest AS runtime

# 设置工作目录
WORKDIR /app

# 设置环境变量
ENV NODE_ENV=production
ENV PORT=3001

# 创建非 root 用户
RUN addgroup --system --gid 1001 nodejs && \
    adduser --system --uid 1001 bunuser

# 仅复制生产依赖
COPY --from=builder /app/package.json ./
COPY --from=builder /app/bun.lock ./
RUN bun install --production --frozen-lockfile

# 复制构建产物
COPY --from=builder --chown=bunuser:nodejs /app/dist/apps/auth-service ./

# 切换到非 root 用户
USER bunuser

# 暴露端口
EXPOSE 3001

# 健康检查
HEALTHCHECK --interval=30s --timeout=3s --start-period=40s --retries=3 \
  CMD curl -f http://localhost:3001/health || exit 1

# 启动应用
CMD ["bun", "run", "main.js"]
```

### 使用 Docker Compose 构建所有服务

```yaml
# infrastructure/docker-compose.build.yml
version: '3.9'

services:
  auth-service:
    build:
      context: ../..
      dockerfile: apps/auth-service/Dockerfile
      args:
        NODE_ENV: production
    image: repair/auth-service:latest

  user-service:
    build:
      context: ../..
      dockerfile: apps/user-service/Dockerfile
    image: repair/user-service:latest

  order-service:
    build:
      context: ../..
      dockerfile: apps/order-service/Dockerfile
    image: repair/order-service:latest

  payment-service:
    build:
      context: ../..
      dockerfile: apps/payment-service/Dockerfile
    image: repair/payment-service:latest

  message-service:
    build:
      context: ../..
      dockerfile: apps/message-service/Dockerfile
    image: repair/message-service:latest

  gateway:
    build:
      context: ../..
      dockerfile: apps/gateway/Dockerfile
    image: repair/gateway:latest
```

### 构建 Docker 镜像

```bash
# 1. 使用 Docker Compose 构建所有服务
cd infrastructure/podman
docker-compose -f docker-compose.build.yml build

# 2. 或单独构建每个服务
docker build -f apps/auth-service/Dockerfile -t repair/auth-service:latest .

# 3. 使用 NX 执行器构建(如果配置了)
nx docker-build auth-service

# 4. 并行构建所有服务
nx affected --target=docker-build --parallel=6

# 5. 查看构建的镜像
docker images | grep repair

# 输出示例:
# repair/auth-service     latest    abc123    2 minutes ago   150MB
# repair/user-service     latest    def456    2 minutes ago   145MB
# repair/order-service    latest    ghi789    2 minutes ago   160MB
# repair/payment-service  latest    jkl012    2 minutes ago   155MB
# repair/message-service  latest    mno345    2 minutes ago   140MB
# repair/gateway          latest    pqr678    2 minutes ago   130MB
```

### 优化镜像大小

```dockerfile
# 使用更小的基础镜像
FROM imbios/bun-node:alpine AS runtime

# 多阶段构建,仅复制必要文件
COPY --from=builder /app/dist/apps/auth-service/main.js ./main.js

# 移除开发依赖
RUN bun install --production

# 清理缓存
RUN rm -rf ~/.bun/cache

# 使用 .dockerignore 排除不必要文件
# .dockerignore 内容:
# node_modules
# dist
# .nx
# .git
# *.md
# .env*
```

### 推送镜像到 Registry

```bash
# 1. 登录到 Docker Registry
docker login registry.example.com

# 2. 标记镜像
docker tag repair/auth-service:latest registry.example.com/repair/auth-service:v1.0.0
docker tag repair/auth-service:latest registry.example.com/repair/auth-service:latest

# 3. 推送镜像
docker push registry.example.com/repair/auth-service:v1.0.0
docker push registry.example.com/repair/auth-service:latest

# 4. 批量推送所有服务
for service in auth-service user-service order-service payment-service message-service gateway; do
  docker tag repair/$service:latest registry.example.com/repair/$service:latest
  docker push registry.example.com/repair/$service:latest
done
```

---

## 🏢 三服务器部署架构

将 5 个微服务部署到 3 台服务器上,实现高可用和负载均衡。

### 架构概览

```
┌─────────────────────────────────────────────────────────────────┐
│                        Load Balancer (外部)                      │
│                     (可选: Cloudflare, AWS ELB)                  │
└────────────────────────────────┬────────────────────────────────┘
                                 │
                ┌────────────────┼────────────────┐
                │                │                │
        ┌───────▼──────┐ ┌──────▼──────┐ ┌──────▼──────┐
        │   Server 1    │ │  Server 2    │ │  Server 3   │
        │  Gateway &    │ │  Business    │ │  Data &     │
        │  Storage      │ │  Services    │ │  Message    │
        └───────────────┘ └──────────────┘ └─────────────┘
```

### Server 1: Gateway & Storage 层

**角色**: 入口网关、负载均衡、对象存储、服务发现

```yaml
服务列表:
  网关层:
    - Traefik (2 实例)           # API 网关 + 负载均衡
      * 端口: 80, 443, 8080
      * 角色: 反向代理、SSL 终止、路由

  存储层:
    - MinIO                      # S3 兼容对象存储
      * 端口: 9000, 9001
      * 用途: 文件存储、数据库备份

  缓存层:
    - Redis Master               # 主缓存节点
      * 端口: 6379
      * 角色: 会话存储、缓存
    - Redis Sentinel (3 实例)    # 哨兵节点
      * 端口: 26379
      * 角色: 故障检测、自动切换

  服务发现:
    - etcd                       # 分布式配置
      * 端口: 2379, 2380
      * 角色: 服务注册、配置中心

资源配置:
  CPU: 7 核心
  内存: 12GB RAM
  磁盘: 200GB SSD
  网络: 1Gbps

端口映射:
  80/tcp    -> Traefik HTTP
  443/tcp   -> Traefik HTTPS
  8080/tcp  -> Traefik Dashboard
  9000/tcp  -> MinIO API
  9001/tcp  -> MinIO Console
  6379/tcp  -> Redis
```

### Server 2: Business Services 层

**角色**: 核心业务服务、主数据库、消息队列

```yaml
服务列表:
  业务服务(每个服务 2 实例):
    - Auth Service (x2)          # 认证授权服务
      * 端口: 3001, 3011
      * 数据库: PostgreSQL Primary

    - User Service (x2)          # 用户管理服务
      * 端口: 3002, 3012
      * 数据库: PostgreSQL Primary

    - Order Service (x2)         # 订单管理服务
      * 端口: 3003, 3013
      * 数据库: PostgreSQL Primary

    - Payment Service (x2)       # 支付服务
      * 端口: 3004, 3014
      * 数据库: PostgreSQL Primary

  数据库层:
    - PostgreSQL Primary         # 主数据库
      * 端口: 5432
      * 角色: 读写、流复制源
      * 连接池: PgBouncer

    - PgBouncer                  # 连接池
      * 端口: 6432
      * 最大连接: 500

  消息队列:
    - BullMQ Worker              # 异步任务处理
      * 连接: Redis
      * 队列: email, notification, export

资源配置:
  CPU: 8 核心
  内存: 15GB RAM
  磁盘: 250GB SSD
  网络: 1Gbps

服务分布:
  Auth:    2 实例 (1GB each)
  User:    2 实例 (1GB each)
  Order:   2 实例 (1.5GB each)
  Payment: 2 实例 (1.5GB each)
  Postgres: 5GB
  其他:    2GB
```

### Server 3: Data & Message 层

**角色**: 数据副本、消息服务、监控告警

```yaml
服务列表:
  业务服务:
    - Message Service (x2)       # 消息通知服务
      * 端口: 3005, 3015
      * 功能: 邮件、短信、推送

  数据库层:
    - PostgreSQL Replica         # 从数据库
      * 端口: 5433
      * 角色: 只读、故障切换备用
      * 延迟: < 1秒

    - WAL-G                      # 备份工具
      * 定时备份到 MinIO
      * 保留策略: 7 天全量 + 30 天增量

  缓存层:
    - Redis Replica              # Redis 从节点
      * 端口: 6380
      * 角色: 只读、故障切换备用

  监控层:
    - Prometheus                 # 指标收集
      * 端口: 9090
      * 采集间隔: 15s
      * 保留时间: 30 天

    - Grafana                    # 可视化监控
      * 端口: 3030
      * 仪表盘: 数据库、服务、系统

    - Alertmanager               # 告警管理
      * 端口: 9093
      * 通知渠道: 邮件、钉钉

资源配置:
  CPU: 8 核心
  内存: 15GB RAM
  磁盘: 300GB SSD (含备份)
  网络: 1Gbps

资源分布:
  PostgreSQL Replica: 4GB
  Prometheus:         3GB
  Grafana:           2GB
  Message Service:    2GB (2x1GB)
  Redis Replica:     2GB
  其他:              2GB
```

### 服务间通信拓扑

```
Server 1 (Gateway)
  ├─> Traefik ──┬─> Server 2: Auth Service (3001, 3011)
  │             ├─> Server 2: User Service (3002, 3012)
  │             ├─> Server 2: Order Service (3003, 3013)
  │             ├─> Server 2: Payment Service (3004, 3014)
  │             └─> Server 3: Message Service (3005, 3015)
  │
  ├─> Redis Master <─> Server 3: Redis Replica
  ├─> MinIO <── Server 2/3: 数据库备份
  └─> etcd

Server 2 (Business)
  ├─> PostgreSQL Primary <─> Server 3: PostgreSQL Replica
  ├─> PgBouncer ──> PostgreSQL Primary
  └─> BullMQ ──> Server 1: Redis Master

Server 3 (Data & Message)
  ├─> Prometheus ──> 所有服务 (metrics)
  ├─> Grafana ──> Prometheus
  └─> WAL-G ──> Server 1: MinIO
```

### 高可用策略

```yaml
数据库 HA:
  - 主从复制 (Server 2 -> Server 3)
  - Patroni 自动故障转移
  - PgBouncer 连接池故障转移
  - 备份保留: 7 天全量 + 30 天增量

缓存 HA:
  - Redis 主从复制 (Server 1 -> Server 3)
  - Sentinel 自动故障检测 (3 节点)
  - 30 秒内自动切换

服务 HA:
  - 每个服务 2 实例
  - Traefik 健康检查 (10s 间隔)
  - 自动剔除不健康实例
  - 滚动更新策略

网关 HA:
  - Traefik 2 实例
  - keepalived VIP (可选)
  - 外部负载均衡器
```

---

## 📜 部署脚本

自动化 NX 驱动的部署流程。

### 完整部署脚本

```bash
#!/bin/bash
# deploy.sh - NX-powered automated deployment script

set -e  # 遇到错误立即退出

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 日志函数
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查依赖
check_dependencies() {
    log_info "检查依赖..."

    command -v nx >/dev/null 2>&1 || { log_error "NX CLI 未安装"; exit 1; }
    command -v docker >/dev/null 2>&1 || { log_error "Docker 未安装"; exit 1; }
    command -v git >/dev/null 2>&1 || { log_error "Git 未安装"; exit 1; }

    log_info "依赖检查通过"
}

# 构建受影响的服务
build_affected() {
    log_info "构建受影响的服务..."

    # 基于 main 分支检测变化
    AFFECTED=$(nx show projects --affected --base=origin/main)

    if [ -z "$AFFECTED" ]; then
        log_warn "没有受影响的服务需要构建"
        return 0
    fi

    log_info "受影响的服务: $AFFECTED"

    # 并行构建
    nx affected --target=build --base=origin/main --parallel=6

    log_info "构建完成"
}

# 构建 Docker 镜像
build_docker_images() {
    log_info "构建 Docker 镜像..."

    # 获取版本号
    VERSION=$(git describe --tags --always --dirty)
    TIMESTAMP=$(date +%Y%m%d-%H%M%S)

    # 为受影响的服务构建镜像
    for service in auth-service user-service order-service payment-service message-service gateway; do
        if nx show projects --affected --base=origin/main | grep -q "$service"; then
            log_info "构建 $service 镜像..."
            docker build \
                -f apps/$service/Dockerfile \
                -t repair/$service:$VERSION \
                -t repair/$service:latest \
                --build-arg BUILD_DATE=$TIMESTAMP \
                --build-arg VERSION=$VERSION \
                .
        else
            log_info "跳过 $service (未受影响)"
        fi
    done

    log_info "Docker 镜像构建完成"
}

# 推送镜像到 Registry
push_images() {
    local registry=${1:-"registry.example.com"}

    log_info "推送镜像到 $registry..."

    VERSION=$(git describe --tags --always --dirty)

    for service in auth-service user-service order-service payment-service message-service gateway; do
        if docker images | grep -q "repair/$service"; then
            log_info "推送 $service..."
            docker tag repair/$service:latest $registry/repair/$service:$VERSION
            docker tag repair/$service:latest $registry/repair/$service:latest
            docker push $registry/repair/$service:$VERSION
            docker push $registry/repair/$service:latest
        fi
    done

    log_info "镜像推送完成"
}

# 部署到服务器
deploy_to_servers() {
    log_info "开始部署..."

    # 使用 docker-compose 部署
    cd infrastructure/podman

    # 拉取最新镜像
    docker-compose pull

    # 滚动更新
    docker-compose up -d --force-recreate --no-deps

    log_info "部署完成"
}

# 健康检查
health_check() {
    log_info "执行健康检查..."

    local max_attempts=30
    local attempt=0

    services=("auth-service:3001" "user-service:3002" "order-service:3003" \
              "payment-service:3004" "message-service:3005" "gateway:3000")

    for service_port in "${services[@]}"; do
        IFS=':' read -r service port <<< "$service_port"
        attempt=0

        while [ $attempt -lt $max_attempts ]; do
            if curl -sf http://localhost:$port/health > /dev/null; then
                log_info "$service 健康检查通过"
                break
            fi

            attempt=$((attempt + 1))
            log_warn "$service 健康检查失败 (尝试 $attempt/$max_attempts)"
            sleep 2
        done

        if [ $attempt -eq $max_attempts ]; then
            log_error "$service 健康检查失败"
            return 1
        fi
    done

    log_info "所有服务健康检查通过"
}

# 回滚
rollback() {
    log_warn "开始回滚..."

    cd infrastructure/podman
    docker-compose down

    # 恢复上一个版本
    PREVIOUS_VERSION=$(git describe --tags --abbrev=0 HEAD^)

    for service in auth-service user-service order-service payment-service message-service gateway; do
        docker pull registry.example.com/repair/$service:$PREVIOUS_VERSION
        docker tag registry.example.com/repair/$service:$PREVIOUS_VERSION repair/$service:latest
    done

    docker-compose up -d

    log_info "回滚完成"
}

# 主流程
main() {
    local environment=${1:-"staging"}
    local registry=${2:-"registry.example.com"}

    log_info "开始部署流程 (环境: $environment)"

    # 1. 检查依赖
    check_dependencies

    # 2. 构建受影响的服务
    build_affected

    # 3. 构建 Docker 镜像
    build_docker_images

    # 4. 推送镜像
    if [ "$environment" != "local" ]; then
        push_images "$registry"
    fi

    # 5. 部署
    deploy_to_servers

    # 6. 健康检查
    if health_check; then
        log_info "部署成功!"
    else
        log_error "健康检查失败,开始回滚..."
        rollback
        exit 1
    fi
}

# 执行主流程
main "$@"
```

### 使用部署脚本

```bash
# 1. 赋予执行权限
chmod +x scripts/deploy.sh

# 2. 部署到测试环境
./scripts/deploy.sh staging

# 3. 部署到生产环境
./scripts/deploy.sh production registry.example.com

# 4. 本地部署(不推送镜像)
./scripts/deploy.sh local

# 5. 查看部署日志
tail -f deployment.log
```

---

## 🏭 生产环境部署

### 生产环境检查清单

在生产环境部署前，确保完成以下检查：

- [ ] **安全检查**
  - [ ] 所有默认密码已修改为强密码
  - [ ] 已配置真实的 SSL 证书（Let's Encrypt 或购买的证书）
  - [ ] 防火墙已正确配置
  - [ ] 仅开放必要端口（80, 443）
  - [ ] SSH 密钥认证已启用

- [ ] **资源检查**
  - [ ] 服务器满足推荐配置（16GB+ RAM, 8+ CPU）
  - [ ] 磁盘空间充足（200GB+）
  - [ ] 网络带宽充足（1Gbps+）
  - [ ] 已配置磁盘监控告警

- [ ] **备份检查**
  - [ ] WAL-G 备份已配置
  - [ ] 备份存储已配置（S3 或 MinIO）
  - [ ] 已测试备份恢复流程
  - [ ] 已配置备份监控告警

- [ ] **监控检查**
  - [ ] Prometheus 告警规则已配置
  - [ ] Grafana 仪表盘已导入
  - [ ] 告警通知已配置（邮件/Slack/钉钉）
  - [ ] 日志收集已配置

- [ ] **高可用检查**
  - [ ] Patroni 自动故障转移已测试
  - [ ] 数据库主从复制正常
  - [ ] HAProxy 健康检查正常
  - [ ] Redis 主从复制正常

### 生产环境部署步骤

#### 1. 服务器准备

```bash
# 1.1 更新系统
sudo apt update && sudo apt upgrade -y

# 1.2 配置时区
sudo timedatectl set-timezone Asia/Shanghai

# 1.3 配置主机名
sudo hostnamectl set-hostname repair-prod-01

# 1.4 禁用 swap（推荐用于数据库服务器）
sudo swapoff -a
sudo sed -i '/ swap / s/^/#/' /etc/fstab

# 1.5 调整内核参数
sudo tee /etc/sysctl.d/99-postgresql.conf > /dev/null <<EOF
# 内存管理
vm.swappiness = 10
vm.overcommit_memory = 2
vm.overcommit_ratio = 80

# 网络优化
net.core.somaxconn = 1024
net.ipv4.tcp_max_syn_backlog = 4096
net.ipv4.tcp_keepalive_time = 600
net.ipv4.tcp_keepalive_intvl = 30
net.ipv4.tcp_keepalive_probes = 10

# 文件系统
fs.file-max = 1000000
fs.aio-max-nr = 1048576
EOF

# 应用内核参数
sudo sysctl -p /etc/sysctl.d/99-postgresql.conf

# 1.6 配置文件描述符限制
sudo tee -a /etc/security/limits.conf > /dev/null <<EOF
* soft nofile 65536
* hard nofile 65536
* soft nproc 65536
* hard nproc 65536
EOF
```

#### 2. 防火墙配置

```bash
# 2.1 安装 UFW（如果没有）
sudo apt install -y ufw

# 2.2 配置防火墙规则
# 仅开放必要端口
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow ssh
sudo ufw allow 80/tcp    # HTTP
sudo ufw allow 443/tcp   # HTTPS

# 内网访问（根据实际情况调整）
# sudo ufw allow from 10.0.0.0/8 to any port 5432  # PostgreSQL
# sudo ufw allow from 10.0.0.0/8 to any port 6379  # Redis

# 启用防火墙
sudo ufw --force enable
sudo ufw status
```

#### 3. SSL 证书配置（Let's Encrypt）

```bash
# 3.1 安装 Certbot（如果手动申请证书）
sudo apt install -y certbot

# 3.2 申请证书（使用 standalone 模式）
# 注意：需要停止 Traefik 或使用 DNS 验证
sudo certbot certonly --standalone \
  -d your-domain.com \
  -d www.your-domain.com \
  --email admin@your-domain.com \
  --agree-tos

# 证书位置：
# 证书: /etc/letsencrypt/live/your-domain.com/fullchain.pem
# 私钥: /etc/letsencrypt/live/your-domain.com/privkey.pem

# 3.3 复制证书到 Traefik 目录
sudo cp /etc/letsencrypt/live/your-domain.com/fullchain.pem \
  infrastructure/podman/traefik/certs/cert.pem
sudo cp /etc/letsencrypt/live/your-domain.com/privkey.pem \
  infrastructure/podman/traefik/certs/key.pem

# 3.4 设置权限
sudo chmod 600 infrastructure/podman/traefik/certs/key.pem
sudo chmod 644 infrastructure/podman/traefik/certs/cert.pem

# 或者使用 Traefik 自动申请（推荐）
# 修改 .env 文件：
# ACME_EMAIL=admin@your-domain.com
# Traefik 会自动申请和续期证书
```

#### 4. 生产环境配置

```bash
# 4.1 修改 .env 文件
cd infrastructure/podman
nano .env

# 必须修改的配置：
# - NODE_ENV=production
# - POSTGRES_PASSWORD=<强密码>
# - POSTGRES_REPLICATION_PASSWORD=<强密码>
# - REDIS_PASSWORD=<强密码>
# - BETTER_AUTH_SECRET=<32位随机字符串>
# - BETTER_AUTH_URL=https://your-domain.com/api/auth
# - MINIO_ROOT_PASSWORD=<强密码>
# - GRAFANA_PASSWORD=<强密码>

# 生成强密码：
openssl rand -base64 32

# 4.2 调整资源限制（根据服务器配置）
# 编辑 .env:
# POSTGRES_SHARED_BUFFERS=4GB
# POSTGRES_EFFECTIVE_CACHE_SIZE=12GB
# POSTGRES_MAX_CONNECTIONS=500
# PGBOUNCER_DEFAULT_POOL_SIZE=50
# REDIS_MAXMEMORY=4gb
```

#### 5. 配置外部备份存储

如果使用 AWS S3 或阿里云 OSS：

```bash
# 5.1 修改 .env 文件
# 替换 MinIO 配置为真实的 S3
AWS_ENDPOINT=https://s3.amazonaws.com  # 或阿里云/腾讯云 endpoint
AWS_ACCESS_KEY_ID=<your-access-key>
AWS_SECRET_ACCESS_KEY=<your-secret-key>
AWS_REGION=us-east-1
WALG_S3_BUCKET=your-backup-bucket

# 5.2 禁用 MinIO 服务
# 编辑 docker-compose.yml，注释掉 minio 服务
```

#### 6. 启动生产环境

```bash
# 按照开发环境的步骤 5-10 启动所有服务
# 唯一区别：使用真实的 SSL 证书和生产配置

# 查看日志确保无错误
podman compose logs -f
```

---

## ✅ 验证与测试

### NX 构建验证

在部署前,必须验证所有服务都已成功构建。

```bash
# 1. 验证所有服务构建成功
ls -la dist/apps/

# 应该看到 6 个服务目录:
# auth-service/
# user-service/
# order-service/
# payment-service/
# message-service/
# gateway/

# 2. 检查每个服务的构建产物
for service in auth-service user-service order-service payment-service message-service gateway; do
  echo "验证 $service..."
  if [ -f "dist/apps/$service/main.js" ]; then
    echo "  ✓ main.js 存在"
    # 检查文件大小
    size=$(du -h "dist/apps/$service/main.js" | cut -f1)
    echo "  📦 大小: $size"
  else
    echo "  ✗ main.js 缺失"
    exit 1
  fi
done

# 3. 验证 NX 缓存状态
nx show cache

# 输出示例:
# Cache size: 1.2 GB
# Hit rate: 87%
# Cached tasks: 156

# 4. 查看最近的构建历史
nx show projects --with-target=build

# 5. 测试运行构建产物
cd dist/apps/auth-service
bun run main.js &
sleep 5
curl http://localhost:3001/health
kill $!
```

### 服务健康检查

验证所有微服务正常运行。

```bash
# 1. 检查所有服务健康端点
services=(
  "gateway:3000"
  "auth-service:3001"
  "user-service:3002"
  "order-service:3003"
  "payment-service:3004"
  "message-service:3005"
)

for service_port in "${services[@]}"; do
  IFS=':' read -r service port <<< "$service_port"
  echo "检查 $service..."

  if curl -sf http://localhost:$port/health > /dev/null; then
    echo "  ✓ $service 健康"
  else
    echo "  ✗ $service 不健康"
  fi
done

# 2. 检查服务响应时间
for service_port in "${services[@]}"; do
  IFS=':' read -r service port <<< "$service_port"
  response_time=$(curl -w "%{time_total}" -sf -o /dev/null http://localhost:$port/health)
  echo "$service: ${response_time}s"
done

# 3. 验证服务间通信
# 通过 Gateway 访问其他服务
curl http://localhost:3000/api/auth/health
curl http://localhost:3000/api/users/health
curl http://localhost:3000/api/orders/health
curl http://localhost:3000/api/payments/health
curl http://localhost:3000/api/messages/health

# 4. 检查服务日志(无错误)
# 如果使用 nx serve 启动,日志会在终端显示
# 如果使用容器,检查容器日志
podman logs auth-service --tail=50 | grep -i error
```

### MinIO 连接测试

验证对象存储服务可用。

```bash
# 1. 检查 MinIO 健康状态
curl -f http://localhost:9000/minio/health/live && echo "✓ MinIO 正常"

# 2. 使用 mc 客户端测试
# 安装 mc (MinIO Client)
# macOS: brew install minio/stable/mc
# Linux: wget https://dl.min.io/client/mc/release/linux-amd64/mc

# 配置 mc
mc alias set local http://localhost:9000 minioadmin minioadmin123

# 列出 buckets
mc ls local/

# 创建测试 bucket
mc mb local/test-bucket

# 上传测试文件
echo "test content" > test.txt
mc cp test.txt local/test-bucket/

# 下载测试文件
mc cp local/test-bucket/test.txt downloaded.txt

# 验证内容
cat downloaded.txt

# 清理
rm test.txt downloaded.txt
mc rb local/test-bucket --force

# 3. 验证数据库备份可以上传到 MinIO
# 这将在 WAL-G 配置中自动测试
```

### BullMQ 队列连接测试

验证消息队列正常工作。

```bash
# 1. 使用 Redis CLI 检查队列
redis-cli -h localhost -p 6379 -a redis123 --no-auth-warning

# 查看所有队列键
KEYS bullmq:*

# 查看特定队列长度
LLEN bullmq:email:wait
LLEN bullmq:notification:wait
LLEN bullmq:export:wait

# 2. 通过 API 测试队列(如果有测试端点)
curl -X POST http://localhost:3005/api/messages/test-queue \
  -H "Content-Type: application/json" \
  -d '{"type":"email","to":"test@example.com","subject":"Test"}'

# 3. 监控队列处理
# 查看 BullMQ Worker 日志
podman logs bullmq-worker -f

# 4. 检查队列监控界面(如果配置了 Bull Board)
curl http://localhost:3005/admin/queues
```

### 数据库集群验证

```bash
# 1. 检查 Patroni 集群状态
podman exec postgres-primary patronictl -c /etc/patroni.yml list

# 预期输出：所有节点 State 都是 running

# 2. 检查主从复制延迟
podman exec postgres-primary psql -U postgres -c "
  SELECT
    application_name,
    client_addr,
    state,
    sync_state,
    pg_wal_lsn_diff(pg_current_wal_lsn(), sent_lsn) AS lag_bytes
  FROM pg_stat_replication;
"

# 预期：lag_bytes 应该为 0 或很小的值（<1MB）

# 3. 测试写入主库，读取从库
# 写入主库
podman exec postgres-primary psql -U postgres -d repair -c "
  CREATE TABLE IF NOT EXISTS test_replication (
    id SERIAL PRIMARY KEY,
    message TEXT,
    created_at TIMESTAMP DEFAULT NOW()
  );
  INSERT INTO test_replication (message) VALUES ('Test from primary');
"

# 读取从库（应该能看到刚才的数据）
sleep 1
podman exec postgres-replica1 psql -U postgres -d repair -c "
  SELECT * FROM test_replication;
"

# 4. 验证从库只读
# 应该失败
podman exec postgres-replica1 psql -U postgres -d repair -c "
  INSERT INTO test_replication (message) VALUES ('Test from replica');
"
# 预期错误: cannot execute INSERT in a read-only transaction
```

### 故障转移测试

```bash
# 1. 模拟主库故障
podman stop postgres-primary

# 2. 观察 Patroni 自动故障转移（30秒内）
watch -n 1 'podman exec postgres-replica1 patronictl -c /etc/patroni.yml list'

# 预期：30秒内，某个 Replica 会变成 Leader

# 3. 恢复原主库
podman start postgres-primary

# 4. 观察原主库变成 Replica
podman exec postgres-replica1 patronictl -c /etc/patroni.yml list

# 5. 清理测试表
podman exec postgres-primary psql -U postgres -d repair -c "
  DROP TABLE IF EXISTS test_replication;
"
```

### 负载均衡测试

```bash
# 1. 查看 HAProxy 统计
curl http://localhost:7000/stats
# 或在浏览器打开查看图形界面

# 2. 测试读负载均衡
# 多次执行以下命令，观察连接到不同的从库
for i in {1..10}; do
  podman exec user-service psql \
    -h haproxy -p 5433 -U postgres -d repair \
    -c "SELECT inet_server_addr(), inet_server_port();"
done

# 预期：轮询连接到不同的从库 IP
```

### 监控系统验证

```bash
# 1. 检查 Prometheus 目标状态
curl http://localhost:9090/api/v1/targets | jq '.data.activeTargets[] | {job:.labels.job, health:.health}'

# 预期：所有目标都是 "up" 状态

# 2. 访问 Grafana
echo "打开 http://localhost:3030"
echo "默认用户名/密码: admin/admin123"

# 3. 导入 PostgreSQL 仪表盘
# Grafana UI: Dashboards -> Import -> 输入 ID: 9628
# 选择 Prometheus 数据源

# 4. 查看关键指标
# - Database Connections
# - Replication Lag
# - Query Performance
# - Cache Hit Ratio
```

### API 功能测试

```bash
# 1. 测试用户注册
curl -k -X POST https://localhost/api/auth/sign-up \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "password": "Test123456",
    "name": "Test User"
  }'

# 2. 测试用户登录
curl -k -X POST https://localhost/api/auth/sign-in \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "password": "Test123456"
  }'

# 3. 测试获取用户列表
curl -k https://localhost/api/users
```

---

## 🔧 故障排查

### NX 相关问题

#### 1. NX 构建缓存问题

**症状**: 构建失败或产生意外结果,缓存可能已损坏

**排查**:
```bash
# 查看 NX 缓存目录
ls -la .nx/cache/

# 检查缓存大小
du -sh .nx/cache/

# 解决: 清理 NX 缓存
nx reset

# 验证缓存已清空
ls -la .nx/cache/

# 重新构建
nx build auth-service
```

#### 2. NX 依赖图错误

**症状**: NX 无法正确检测服务依赖关系

**排查**:
```bash
# 查看依赖图
nx graph

# 检查项目配置
cat nx.json
cat apps/auth-service/project.json

# 常见原因:
# - tsconfig.json 配置错误
# - 项目路径映射错误
# - 循环依赖

# 解决: 重新生成依赖图
rm -rf .nx/cache
nx graph

# 检查是否有循环依赖
nx affected:graph --base=HEAD~1
```

#### 3. NX 构建内存不足

**症状**: 构建时内存耗尽,进程被杀死

**排查**:
```bash
# 查看系统内存
free -h

# 解决方法 1: 减少并行构建数
nx run-many --target=build --all --parallel=2

# 解决方法 2: 增加 Node.js 内存限制
export NODE_OPTIONS="--max-old-space-size=4096"
nx build auth-service

# 解决方法 3: 逐个构建服务
for service in auth-service user-service order-service payment-service message-service gateway; do
  nx build $service
done
```

#### 4. 服务启动失败

**症状**: `nx serve` 启动服务时失败

**排查**:
```bash
# 查看详细错误信息
nx serve auth-service --verbose

# 常见原因:
# - 端口被占用
# - 环境变量未配置
# - 依赖未安装
# - 数据库连接失败

# 检查端口占用
lsof -i :3001

# 杀死占用端口的进程
kill -9 $(lsof -ti:3001)

# 检查环境变量
cat .env

# 重新安装依赖
rm -rf node_modules
bun install

# 检查数据库连接
psql -h localhost -U postgres -d repair -c "SELECT 1;"
```

#### 5. 服务间通信错误

**症状**: 一个服务无法调用另一个服务

**排查**:
```bash
# 检查所有服务是否运行
ps aux | grep "nx serve"

# 测试服务端点
curl http://localhost:3001/health
curl http://localhost:3002/health

# 检查网络连接
netstat -an | grep LISTEN | grep "300[0-5]"

# 检查服务配置
# 确保服务 URL 正确配置
cat apps/gateway/src/config.ts

# 查看服务日志
# 日志会在启动 nx serve 的终端显示
```

#### 6. 构建产物缺失

**症状**: `dist/apps/` 目录中缺少服务

**排查**:
```bash
# 检查构建是否成功
nx build auth-service --verbose

# 查看构建日志中的错误
# 常见原因:
# - TypeScript 编译错误
# - 缺少依赖
# - 配置文件错误

# 检查项目配置
cat apps/auth-service/project.json

# 验证 tsconfig
npx tsc --project apps/auth-service/tsconfig.json --noEmit

# 清理并重新构建
rm -rf dist/apps/auth-service
nx build auth-service
```

### 基础设施问题

#### 1. etcd 集群启动失败

**症状**：etcd 容器不断重启

**排查**：
```bash
# 查看日志
podman logs etcd1

# 常见原因：
# - 端口被占用
# - 数据目录权限问题
# - 集群配置错误

# 解决：
# 清理 etcd 数据并重启
podman compose down
podman volume rm repair_etcd1_data repair_etcd2_data repair_etcd3_data
podman compose up -d etcd1 etcd2 etcd3
```

#### 2. Patroni 无法启动

**症状**：PostgreSQL 容器启动后立即退出

**排查**：
```bash
# 查看 Patroni 日志
podman logs postgres-primary

# 常见原因：
# - etcd 未就绪
# - 配置文件错误
# - 数据目录已初始化但配置不匹配

# 解决：
# 确保 etcd 正常
podman exec etcd1 etcdctl endpoint health

# 重新初始化数据库
podman compose down postgres-primary
podman volume rm repair_postgres_primary_data
podman compose up -d postgres-primary
```

#### 3. 主从复制不同步

**症状**：从库延迟很大或停止同步

**排查**：
```bash
# 主库检查复制状态
podman exec postgres-primary psql -U postgres -c "
  SELECT * FROM pg_stat_replication;
"

# 从库检查复制延迟
podman exec postgres-replica1 psql -U postgres -c "
  SELECT
    CASE WHEN pg_last_wal_receive_lsn() = pg_last_wal_replay_lsn()
      THEN 0
      ELSE EXTRACT(EPOCH FROM now() - pg_last_xact_replay_timestamp())
    END AS lag_seconds;
"

# 解决：
# 如果延迟持续很大，考虑重建从库
podman exec postgres-replica1 patronictl -c /etc/patroni.yml reinit repair-cluster postgres-replica1
```

#### 4. PgBouncer 连接失败

**症状**：应用无法连接到 PgBouncer

**排查**：
```bash
# 测试 PgBouncer
podman exec pgbouncer psql -h localhost -p 6432 -U postgres -d repair -c "SELECT 1;"

# 查看 PgBouncer 日志
podman logs pgbouncer

# 检查用户列表
podman exec pgbouncer cat /etc/pgbouncer/userlist.txt

# 解决：
# 重新生成用户列表
podman exec postgres-primary psql -U postgres -c "
  SELECT concat('\"', usename, '\" \"', passwd, '\"')
  FROM pg_shadow
  WHERE usename = 'postgres';
" > infrastructure/podman/pgbouncer/userlist.txt

# 重启 PgBouncer
podman compose restart pgbouncer
```

#### 5. SSL 证书错误

**症状**：浏览器显示证书不安全

**排查**：
```bash
# 检查证书有效期
openssl x509 -in infrastructure/podman/traefik/certs/cert.pem -noout -dates

# 检查证书域名
openssl x509 -in infrastructure/podman/traefik/certs/cert.pem -noout -text | grep -A 1 "Subject Alternative Name"

# 解决：
# 开发环境：信任自签名证书
# 生产环境：使用 Let's Encrypt 或购买的证书
```

### 日志查看命令

```bash
# 查看所有服务日志
podman compose logs -f

# 查看特定服务日志
podman compose logs -f postgres-primary
podman compose logs -f haproxy
podman compose logs -f auth-service

# 查看最近 100 行日志
podman compose logs --tail=100 postgres-primary

# 搜索错误日志
podman compose logs | grep -i error
```

---

## 📊 部署后检查清单

部署完成后，使用此清单验证系统：

- [ ] 所有容器都在运行（`podman compose ps`）
- [ ] etcd 集群健康（3个节点都是 healthy）
- [ ] Patroni 集群正常（1个 Leader + 2个 Replica）
- [ ] 主从复制延迟 < 1秒
- [ ] HAProxy 健康检查通过
- [ ] PgBouncer 连接池正常
- [ ] Redis 主从复制正常
- [ ] Prometheus 所有目标都是 UP
- [ ] Grafana 可以访问并显示数据
- [ ] API 接口可以正常访问（/health）
- [ ] 可以成功注册和登录用户
- [ ] SSL 证书正常（浏览器无警告）
- [ ] 日志无严重错误（ERROR, FATAL）

---

## 🔄 后续维护

### 日常运维任务

| 任务 | 频率 | 命令 |
|------|------|------|
| 检查集群状态 | 每天 | `patronictl list` |
| 查看备份状态 | 每天 | 检查 MinIO/S3 |
| 查看监控告警 | 每天 | Grafana |
| 数据库备份 | 自动 | WAL-G (cron) |
| 日志清理 | 每周 | `podman system prune` |
| 证书续期 | 自动 | Traefik (Let's Encrypt) |
| 系统更新 | 每月 | `apt update && apt upgrade` |

详见 [运维手册](./12-operations.md)

---

**下一步**: [运维手册](./12-operations.md) →
