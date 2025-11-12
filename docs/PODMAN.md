# 🐳 Podman 完整指南 - Mac M1/M2

完整的 Podman 安装、配置和微服务容器使用指南，专为 Apple Silicon Mac 优化。

## 目录

- [系统要求](#-系统要求)
- [安装步骤](#-安装步骤)
- [初始化和配置](#️-初始化和配置)
- [Podman Compose 安装](#-podman-compose-安装)
- [微服务架构容器](#️-微服务架构容器)
- [快速开始](#-快速开始)
- [PostgreSQL 设置](#-postgresql-设置)
- [Redis 设置](#-redis-设置)
- [MinIO 对象存储](#-minio-对象存储)
- [多容器管理](#-多容器管理)
- [常用管理命令](#️-常用管理命令)
- [资源使用监控](#-资源使用监控)
- [Podman vs Docker 命令对照](#-podman-vs-docker-命令对照)
- [性能优化建议](#-性能优化建议)
- [常见问题排查](#-常见问题排查)
- [Podman 优势总结](#-podman-优势总结)

---

## 📦 系统要求

- **系统**: macOS 11.0 (Big Sur) 或更高版本
- **芯片**: Apple Silicon (M1/M2/M3) 或 Intel
- **内存**: 建议至少 8GB RAM

## 🚀 安装步骤

### 方式 1: 使用官方安装包 (推荐)

#### 1. 下载 Podman 安装器

**最新稳定版 (v5.6.2):**
```bash
# 下载 Universal 安装包 (支持 M1/M2/M3 和 Intel)
curl -LO https://github.com/containers/podman/releases/download/v5.6.2/podman-installer-macos-universal.pkg
```

或直接访问：
- [Podman v5.6.2 - macOS Universal 安装包](https://github.com/containers/podman/releases/download/v5.6.2/podman-installer-macos-universal.pkg)

#### 2. 安装 Podman

```bash
# 双击 .pkg 文件安装
open podman-installer-macos-universal.pkg

# 或使用命令行安装
sudo installer -pkg podman-installer-macos-universal.pkg -target /
```

按照安装向导完成安装。

### 方式 2: 使用 Homebrew

```bash
# 安装 Podman
brew install podman

# 安装 Podman Desktop (可选，提供图形界面)
brew install podman-desktop
```

## ⚙️ 初始化和配置

安装完成后，需要初始化 Podman 虚拟机：

### 1. 初始化 Podman Machine

```bash
# 创建默认的 Podman 虚拟机
podman machine init
```

**输出示例：**
```
Downloading VM image: fedora-coreos-XX.XXXXXXXX.X.X-qemu.aarch64.qcow2.xz
Extracting compressed file: podman-machine-default_fedora-coreos-XX.XXXXXXXX.X.X-qemu.aarch64.qcow2
```

**自定义配置（可选）：**
```bash
# 指定 CPU、内存和磁盘大小
podman machine init \
  --cpus 4 \
  --memory 8192 \
  --disk-size 50
```

### 2. 启动 Podman Machine

```bash
# 启动虚拟机
podman machine start
```

**输出示例：**
```
Starting machine "podman-machine-default"
Waiting for VM ...
Machine "podman-machine-default" started successfully
```

### 3. 验证安装

```bash
# 检查 Podman 信息
podman info
```

**验证要点：**
- ✅ `host.os`: darwin
- ✅ `host.arch`: arm64 (M1/M2/M3) 或 amd64 (Intel)
- ✅ `version`: 5.6.2 或更高
- ✅ `conmon.version`: 已安装
- ✅ `ociRuntime.version`: 已安装

**完整验证命令：**
```bash
# 查看版本
podman --version
podman-compose --version  # 如果安装了

# 查看运行状态
podman machine list

# 测试运行容器
podman run hello-world
```

## 🎯 Podman Compose 安装

Podman Compose 是 Podman 的 Docker Compose 兼容工具：

```bash
# 使用 pip 安装
pip3 install podman-compose

# 或使用 Homebrew
brew install podman-compose

# 验证安装
podman-compose --version
```

**注意**: 从 Podman 4.0+ 开始，`podman compose` 命令内置支持，无需单独安装 podman-compose。

---

## 🏗️ 微服务架构容器

本项目使用以下容器构建微服务架构：

| 容器 | 镜像 | 端口 | 用途 |
|------|------|------|------|
| **postgres** | postgres:18-alpine | 5432 | 主数据库 |
| **redis** | redis:7-alpine | 6379 | 缓存/会话/队列 |
| **minio** | minio/minio | 9000, 9001 | 对象存储（S3兼容） |
| **traefik** | traefik:v3 | 80, 443, 8080 | API Gateway（可选） |

### 完整 docker-compose.yml 配置

```yaml
version: '3.8'

services:
  postgres:
    image: postgres:18-alpine
    container_name: repair-postgres
    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: postgres123
      POSTGRES_DB: repair_db
    ports:
      - "5432:5432"
    volumes:
      - postgres_data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres"]
      interval: 10s
      timeout: 5s
      retries: 5

  redis:
    image: redis:7-alpine
    container_name: repair-redis
    ports:
      - "6379:6379"
    volumes:
      - redis_data:/data
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5

  minio:
    image: minio/minio
    container_name: repair-minio
    command: server /data --console-address ":9001"
    environment:
      MINIO_ROOT_USER: minioadmin
      MINIO_ROOT_PASSWORD: minioadmin
    ports:
      - "9000:9000"
      - "9001:9001"
    volumes:
      - minio_data:/data
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:9000/minio/health/live"]
      interval: 30s
      timeout: 20s
      retries: 3

volumes:
  postgres_data:
  redis_data:
  minio_data:
```

---

## 🚀 快速开始

### 1. 配置环境变量

```bash
# 从示例文件创建配置
cp .env.example .env

# 编辑配置文件
nano .env
```

环境变量说明：

```env
# Application Environment
NODE_ENV=development

# PostgreSQL Configuration
POSTGRES_USER=postgres          # 数据库用户名
POSTGRES_PASSWORD=postgres      # 数据库密码
POSTGRES_DB=repair              # 数据库名称
POSTGRES_PORT=5432              # 端口

# Database URL
DATABASE_URL=postgresql://postgres:postgres@localhost:5432/repair

# Database Connection Pool
DB_POOL_MAX=10                  # 连接池最大连接数
DB_POOL_IDLE_TIMEOUT=30000      # 空闲连接超时 (ms)
DB_POOL_CONNECTION_TIMEOUT=2000 # 连接超时 (ms)

# Redis Configuration
REDIS_URL=redis://localhost:6379

# MinIO Configuration
MINIO_ENDPOINT=localhost
MINIO_PORT=9000
MINIO_ACCESS_KEY=minioadmin
MINIO_SECRET_KEY=minioadmin
MINIO_USE_SSL=false

# Better Auth
BETTER_AUTH_SECRET=your-secret  # 密钥
BETTER_AUTH_URL=http://localhost:3000
```

### 2. 启动所有基础设施

```bash
# 启动所有服务
podman-compose up -d

# 或逐个启动
podman-compose up -d postgres
podman-compose up -d redis
podman-compose up -d minio

# 查看所有容器
podman-compose ps

# 查看日志
podman-compose logs -f
```

### 3. 等待服务就绪

```bash
# 查看启动日志
podman-compose logs postgres
podman-compose logs redis
podman-compose logs minio

# 检查健康状态
podman-compose ps
```

### 4. 运行数据库迁移

```bash
# 生成并推送 Better Auth schema
bun run auth:setup

# 启动应用
bun run dev
```

---

## 🐘 PostgreSQL 设置

### 📦 服务配置

**PostgreSQL 18 Alpine**
- **镜像**: `postgres:18-alpine` (最新最小化镜像，约 240MB)
- **端口**: `5432`
- **特性**: 自动健康检查、数据持久化、UTF-8 编码、性能优化、Rootless 模式

### 快速启动

```bash
# 启动 PostgreSQL
podman-compose up -d postgres

# 查看日志
podman-compose logs -f postgres

# 查看服务状态
podman-compose ps postgres
```

### 验证

```bash
# 等待数据库就绪
podman-compose logs postgres
# 看到 "database system is ready to accept connections" 说明启动成功

# 检查健康状态
podman-compose exec postgres pg_isready -U postgres

# 连接数据库
podman-compose exec postgres psql -U postgres -d repair
```

### 连接数据库

#### 方式 1: psql (命令行)

```bash
# 进入容器
podman-compose exec postgres psql -U postgres -d repair

# 或从主机连接 (需要安装 PostgreSQL 客户端)
psql -h localhost -p 5432 -U postgres -d repair
```

常用 psql 命令：

```sql
\l              -- 列出所有数据库
\dt             -- 列出所有表
\d table_name   -- 查看表结构
\q              -- 退出
```

#### 方式 2: Drizzle Studio (推荐)

```bash
bun run db:studio
```

访问: http://localhost:4983

### 数据管理

#### 备份数据库

```bash
# 备份到文件
podman-compose exec postgres pg_dump -U postgres repair > backup.sql

# 压缩备份
podman-compose exec postgres pg_dump -U postgres repair | gzip > backup.sql.gz
```

#### 恢复数据库

```bash
# 从备份恢复
podman-compose exec -T postgres psql -U postgres repair < backup.sql

# 从压缩文件恢复
gunzip -c backup.sql.gz | podman-compose exec -T postgres psql -U postgres repair
```

#### 清空数据库

```bash
# 删除所有表 (谨慎使用)
podman-compose exec postgres psql -U postgres -d repair \
  -c "DROP SCHEMA public CASCADE; CREATE SCHEMA public;"
```

---

## 🔴 Redis 设置

### 📦 服务配置

**Redis 7 Alpine**
- **镜像**: `redis:7-alpine` (轻量级，约 30MB)
- **端口**: `6379`
- **用途**: 缓存、会话存储、消息队列
- **特性**: 自动健康检查、数据持久化

### 快速启动

```bash
# 启动 Redis
podman-compose up -d redis

# 查看日志
podman-compose logs -f redis

# 查看服务状态
podman-compose ps redis
```

### 验证

```bash
# 连接测试
redis-cli ping
# 应返回: PONG

# 查看信息
redis-cli info

# 查看所有键
redis-cli keys '*'

# 设置和获取值
redis-cli set test "Hello Redis"
redis-cli get test
```

### 进入 Redis CLI

```bash
# 进入容器
podman-compose exec redis redis-cli

# 或从主机连接 (需要安装 redis-cli)
redis-cli -h localhost -p 6379
```

### 常用命令

```bash
# 进入 redis-cli 后
INFO                    # 查看服务器信息
DBSIZE                  # 查看键数量
FLUSHALL                # 清空所有数据 (谨慎使用)
MONITOR                 # 监控实时命令
CLIENT LIST             # 查看客户端连接
CONFIG GET *            # 查看所有配置
```

### 配置

开发环境无密码配置，生产环境建议启用密码：

```yaml
redis:
  image: redis:7-alpine
  command: redis-server --requirepass your-password
  environment:
    REDIS_PASSWORD: your-password
```

---

## 📦 MinIO 对象存储

### 📦 服务配置

**MinIO (S3 兼容)**
- **镜像**: `minio/minio` (约 100MB)
- **端口**:
  - `9000`: S3 API 端点
  - `9001`: Web Console
- **用途**: 文件存储、图片上传、对象存储
- **特性**: S3 兼容 API、Web 管理界面、健康检查

### 快速启动

```bash
# 启动 MinIO
podman-compose up -d minio

# 查看日志
podman-compose logs -f minio

# 查看服务状态
podman-compose ps minio
```

### Web Console

浏览器访问: http://localhost:9001

**默认凭据**:
- Username: `minioadmin`
- Password: `minioadmin`

**功能**:
- 创建和管理 Buckets
- 上传/下载文件
- 设置访问策略
- 查看监控指标

### API 端点

- **S3 API**: http://localhost:9000
- **Console**: http://localhost:9001

### 创建 Bucket

#### 方式 1: 使用 Web Console

1. 访问 http://localhost:9001
2. 登录 (minioadmin/minioadmin)
3. 点击 "Create Bucket"
4. 输入 bucket 名称 (如: `uploads`, `avatars`)
5. 点击 "Create Bucket"

#### 方式 2: 使用 mc (MinIO Client)

```bash
# 安装 mc
brew install minio/stable/mc

# 配置别名
mc alias set local http://localhost:9000 minioadmin minioadmin

# 创建 buckets
mc mb local/uploads
mc mb local/avatars
mc mb local/documents

# 列出 buckets
mc ls local
```

### 设置 Bucket 策略

```bash
# 设置公开读取权限
mc anonymous set download local/uploads

# 设置公开读写权限
mc anonymous set public local/uploads

# 查看策略
mc anonymous get local/uploads
```

### 验证

```bash
# 列出 buckets
mc ls local

# 上传测试文件
echo "test" > test.txt
mc cp test.txt local/uploads/

# 列出文件
mc ls local/uploads/

# 下载文件
mc cp local/uploads/test.txt downloaded.txt

# 删除文件
mc rm local/uploads/test.txt
```

### Node.js 集成示例

```typescript
import { S3Client, PutObjectCommand } from '@aws-sdk/client-s3';

const s3Client = new S3Client({
  endpoint: 'http://localhost:9000',
  region: 'us-east-1',
  credentials: {
    accessKeyId: 'minioadmin',
    secretAccessKey: 'minioadmin',
  },
  forcePathStyle: true,
});

// 上传文件
async function uploadFile(file: Buffer, filename: string) {
  const command = new PutObjectCommand({
    Bucket: 'uploads',
    Key: filename,
    Body: file,
  });

  await s3Client.send(command);
  return `http://localhost:9000/uploads/${filename}`;
}
```

---

## 🔄 多容器管理

### 启动所有服务

```bash
# 启动所有服务
podman-compose up -d

# 启动特定服务
podman-compose up -d postgres redis

# 查看启动顺序
podman-compose config
```

### 查看状态

```bash
# 查看所有容器
podman-compose ps

# 查看详细信息
podman ps --all

# 查看资源使用
podman stats
```

### 查看日志

```bash
# 所有服务
podman-compose logs -f

# 特定服务
podman-compose logs -f postgres
podman-compose logs -f redis
podman-compose logs -f minio

# 查看最近 100 行
podman-compose logs --tail=100 postgres

# 查看多个服务
podman-compose logs -f postgres redis
```

### 停止服务

```bash
# 停止所有服务
podman-compose down

# 停止特定服务
podman-compose stop postgres
podman-compose stop redis
podman-compose stop minio

# 停止但保留容器
podman-compose stop
```

### 重启服务

```bash
# 重启所有服务
podman-compose restart

# 重启特定服务
podman-compose restart postgres
podman-compose restart redis
podman-compose restart minio
```

### 清理数据

```bash
# 停止并删除容器和卷 (会删除所有数据)
podman-compose down -v

# 只删除容器，保留数据
podman-compose down

# 删除特定卷
podman volume rm repair_postgres_data
podman volume rm repair_redis_data
podman volume rm repair_minio_data

# 查看所有卷
podman volume ls
```

### 服务依赖管理

```bash
# 按依赖顺序启动
podman-compose up -d

# 强制重新创建容器
podman-compose up -d --force-recreate

# 更新镜像并重启
podman-compose pull
podman-compose up -d
```

## 🛠️ 常用命令

### Podman Machine 管理

```bash
# 查看所有虚拟机
podman machine list

# 停止虚拟机
podman machine stop

# 重启虚拟机
podman machine restart

# 删除虚拟机
podman machine rm podman-machine-default

# SSH 进入虚拟机
podman machine ssh
```

### 设置开机自启动

```bash
# 设置 Podman Machine 开机自启
podman machine start --now
```

### 检查系统状态

```bash
# 查看 Podman 系统信息
podman system info

# 查看资源使用情况
podman system df

# 清理未使用的资源
podman system prune -a
```

---

## 📊 资源使用监控

### 容器资源占用

```bash
# 查看所有容器资源使用
podman stats

# 查看特定容器
podman stats repair-postgres repair-redis repair-minio

# 查看一次快照 (不持续监控)
podman stats --no-stream
```

**输出信息**:
- **CPU %**: CPU 使用率
- **MEM USAGE / LIMIT**: 内存使用量 / 限制
- **MEM %**: 内存使用百分比
- **NET I/O**: 网络输入/输出
- **BLOCK I/O**: 磁盘读写

### 预估资源需求

#### 开发环境 (最小配置)

| 服务 | CPU | 内存 | 磁盘 |
|------|-----|------|------|
| PostgreSQL | 0.5 核 | 100-200MB | 1-5GB |
| Redis | 0.1 核 | 50-100MB | 100-500MB |
| MinIO | 0.2 核 | 50-100MB | 1-10GB |
| **总计** | **1 核** | **300-500MB** | **3-20GB** |

#### 生产环境 (推荐配置)

| 服务 | CPU | 内存 | 磁盘 |
|------|-----|------|------|
| PostgreSQL | 2-4 核 | 2-4GB | 20-100GB |
| Redis | 1-2 核 | 1-2GB | 5-10GB |
| MinIO | 2-4 核 | 2-4GB | 100GB-1TB |
| **总计** | **5-10 核** | **5-10GB** | **125GB-1.1TB** |

### 磁盘使用情况

```bash
# 查看所有卷
podman volume ls

# 查看卷详细信息
podman volume inspect repair_postgres_data
podman volume inspect repair_redis_data
podman volume inspect repair_minio_data

# 查看卷大小 (需要进入 Podman machine)
podman machine ssh
df -h | grep podman
```

### 网络流量监控

```bash
# 查看网络列表
podman network ls

# 查看网络详细信息
podman network inspect repair_default

# 实时监控网络流量
podman stats --format "table {{.Container}}\t{{.NetIO}}"
```

### 日志大小管理

```bash
# 查看容器日志大小
podman inspect repair-postgres | grep -i logpath
du -sh $(podman inspect repair-postgres | grep -i logpath | awk '{print $2}' | tr -d '",')

# 限制日志大小 (在 docker-compose.yml 中配置)
services:
  postgres:
    logging:
      driver: "json-file"
      options:
        max-size: "10m"
        max-file: "3"
```

### 性能分析

```bash
# PostgreSQL 连接数
podman-compose exec postgres psql -U postgres -d repair \
  -c "SELECT count(*) FROM pg_stat_activity;"

# PostgreSQL 数据库大小
podman-compose exec postgres psql -U postgres -d repair \
  -c "SELECT pg_size_pretty(pg_database_size('repair'));"

# Redis 内存使用
podman-compose exec redis redis-cli info memory

# MinIO 存储统计
mc admin info local
```

## 🆚 Podman vs Docker 命令对照

Podman 设计为 Docker 的替代品，大多数命令完全兼容：

| Docker 命令 | Podman 命令 | 说明 |
|------------|------------|------|
| `docker run` | `podman run` | 运行容器 |
| `docker ps` | `podman ps` | 列出容器 |
| `docker images` | `podman images` | 列出镜像 |
| `docker-compose up` | `podman compose up` | 使用 Compose |
| `docker build` | `podman build` | 构建镜像 |
| `docker pull` | `podman pull` | 拉取镜像 |

**快捷别名设置（可选）：**
```bash
# 添加到 ~/.zshrc 或 ~/.bashrc
alias docker=podman
alias docker-compose='podman compose'
```

## ⚡ 性能优化建议

### 1. 调整虚拟机资源

根据您的 Mac 配置调整 Podman Machine 的资源分配：

```bash
# 停止现有虚拟机
podman machine stop

# 删除并重新创建（会丢失数据）
podman machine rm podman-machine-default

# 创建新虚拟机并分配更多资源
podman machine init \
  --cpus 4 \
  --memory 8192 \
  --disk-size 100

# 启动
podman machine start
```

### 2. PostgreSQL 性能优化

在 `docker-compose.yml` 中添加命令参数：

```yaml
postgres:
  command:
    - "postgres"
    - "-c"
    - "shared_buffers=256MB"
    - "-c"
    - "max_connections=200"
    - "-c"
    - "effective_cache_size=1GB"
```

推荐开发环境配置：

```conf
# postgresql.conf
shared_buffers = 256MB
effective_cache_size = 1GB
maintenance_work_mem = 64MB
work_mem = 5MB
max_connections = 100
```

### 3. 启用 Rootless 模式

Podman 默认支持 rootless 模式（无需 root 权限），这是相比 Docker 的重要优势。

### 4. 网络优化

```bash
# 配置 DNS (如果遇到网络问题)
podman machine ssh
sudo vi /etc/resolv.conf
# 添加: nameserver 8.8.8.8
```

## 🐛 常见问题排查

### 问题 1: `podman machine start` 失败

**症状**: Podman Machine 无法启动或初始化失败

**解决方案：**
```bash
# 删除并重新初始化
podman machine rm podman-machine-default
podman machine init
podman machine start
```

### 问题 2: PostgreSQL 无法启动

**症状**: PostgreSQL 容器启动失败或无法连接

**解决方案：**
```bash
# 查看详细日志
podman-compose logs postgres

# 检查端口占用
lsof -i :5432  # macOS

# 检查健康状态
podman-compose exec postgres pg_isready -U postgres

# 重建容器
podman-compose down -v
podman-compose up -d postgres
```

**常见错误**:
- `port already in use`: 端口被占用，修改端口或停止其他 PostgreSQL 服务
- `permission denied`: 数据卷权限问题，使用 `podman-compose down -v` 重建
- `database system was shut down`: 查看日志了解关闭原因

### 问题 3: Redis 连接问题

**症状**: 应用无法连接 Redis 或 `redis-cli` 无法连接

**解决方案：**
```bash
# 检查 Redis 是否运行
podman ps | grep redis

# 查看日志
podman logs repair-redis

# 测试连接
redis-cli ping

# 重启 Redis
podman-compose restart redis

# 进入容器检查
podman-compose exec redis redis-cli
```

**常见错误**:
- `Could not connect`: 检查端口是否正确 (6379)
- `NOAUTH Authentication required`: 如果设置了密码，使用 `redis-cli -a password`
- `Connection refused`: Redis 可能未启动，检查 `podman-compose ps`

### 问题 4: MinIO 连接问题

**症状**: 无法访问 MinIO Console 或 API 端点

**解决方案：**
```bash
# 检查 MinIO 是否运行
podman ps | grep minio

# 查看日志
podman logs repair-minio

# 测试 API
curl http://localhost:9000/minio/health/live

# 测试 Console
curl http://localhost:9001

# 重启 MinIO
podman-compose restart minio
```

**常见错误**:
- `404 Not Found`: 检查端口是否正确 (API: 9000, Console: 9001)
- `Access Denied`: 检查凭据 (默认: minioadmin/minioadmin)
- `Bucket does not exist`: 需要先创建 bucket
- `Connection timeout`: 检查 MinIO 健康状态

### 问题 5: 端口冲突

**症状**: 服务启动失败，报告端口已被使用

**解决方案：**
```bash
# 检查端口占用
lsof -i :5432  # PostgreSQL
lsof -i :6379  # Redis
lsof -i :9000  # MinIO API
lsof -i :9001  # MinIO Console

# 停止占用端口的进程
kill -9 <PID>

# 或修改 docker-compose.yml 端口映射
services:
  postgres:
    ports:
      - "5433:5432"  # 使用 5433 而不是 5432
  redis:
    ports:
      - "6380:6379"  # 使用 6380 而不是 6379
  minio:
    ports:
      - "9002:9000"  # 使用 9002 而不是 9000
      - "9003:9001"  # 使用 9003 而不是 9001
```

### 问题 6: 网络连接问题

**症状**: 容器之间无法通信或容器无法访问外网

**解决方案：**
```bash
# 重启虚拟机
podman machine restart

# 检查网络配置
podman machine ssh
ping google.com

# 查看网络列表
podman network ls

# 重建网络
podman-compose down
podman network prune
podman-compose up -d
```

### 问题 7: 容器健康检查失败

**症状**: `podman-compose ps` 显示 unhealthy 状态

**解决方案：**
```bash
# 检查容器状态
podman-compose ps

# 查看健康检查日志
podman inspect repair-postgres | grep -A 10 Health
podman inspect repair-redis | grep -A 10 Health
podman inspect repair-minio | grep -A 10 Health

# 手动执行健康检查命令
podman-compose exec postgres pg_isready -U postgres
podman-compose exec redis redis-cli ping
podman-compose exec minio curl -f http://localhost:9000/minio/health/live

# 重启不健康的容器
podman-compose restart <service-name>
```

### 问题 8: 权限错误

**症状**: Permission denied 或 access denied 错误

**解决方案：**
```bash
# Podman 默认是 rootless，无需 sudo
# 如果遇到权限问题，检查虚拟机状态
podman machine list
podman machine start  # 确保虚拟机正在运行

# 检查文件权限
ls -la ~/.local/share/containers/
```

### 问题 9: 数据卷权限问题

**症状**: 容器无法写入数据卷

**解决方案：**
```bash
# 删除数据卷重建 (会丢失数据)
podman-compose down -v
podman-compose up -d

# 查看卷信息
podman volume ls
podman volume inspect repair_postgres_data
podman volume inspect repair_redis_data
podman volume inspect repair_minio_data

# 进入虚拟机检查
podman machine ssh
ls -la /var/lib/containers/storage/volumes/
```

### 问题 10: M1/M2 芯片架构问题

**症状**: 某些 Docker 镜像无法在 ARM64 架构上运行

**解决方案：**
```bash
# 使用 --platform 指定架构
podman run --platform linux/amd64 <image>

# 或使用 ARM64 原生镜像 (推荐)
podman run postgres:18-alpine    # 支持 ARM64
podman run redis:7-alpine        # 支持 ARM64
podman run minio/minio           # 支持 ARM64

# 检查镜像架构
podman inspect <image> | grep Architecture
```

### 问题 11: 容器日志过大

**症状**: 磁盘空间不足，容器日志占用大量空间

**解决方案：**
```bash
# 查看日志大小
podman logs --tail 100 repair-postgres

# 清理日志
podman-compose down
podman system prune --volumes

# 在 docker-compose.yml 中限制日志大小
services:
  postgres:
    logging:
      driver: "json-file"
      options:
        max-size: "10m"
        max-file: "3"
```

### 问题 12: 多容器启动顺序问题

**症状**: 应用启动失败，因为依赖的服务尚未就绪

**解决方案：**
```bash
# 使用 depends_on 和 healthcheck
version: '3.8'
services:
  app:
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
      minio:
        condition: service_healthy

# 或手动按顺序启动
podman-compose up -d postgres
sleep 5
podman-compose up -d redis
sleep 3
podman-compose up -d minio
```

## 📈 数据库监控

### PostgreSQL 监控

#### 查看活动连接

```bash
podman-compose exec postgres psql -U postgres -d repair \
  -c "SELECT * FROM pg_stat_activity;"
```

#### 查看数据库大小

```bash
podman-compose exec postgres psql -U postgres -d repair \
  -c "SELECT pg_size_pretty(pg_database_size('repair'));"
```

#### 查看表大小

```bash
podman-compose exec postgres psql -U postgres -d repair \
  -c "SELECT tablename, pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) AS size
      FROM pg_tables WHERE schemaname = 'public'
      ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC;"
```

#### 查看慢查询

```bash
podman-compose exec postgres psql -U postgres -d repair \
  -c "SELECT pid, now() - query_start AS duration, query
      FROM pg_stat_activity
      WHERE state = 'active' AND now() - query_start > interval '5 seconds'
      ORDER BY duration DESC;"
```

### Redis 监控

#### 查看内存使用

```bash
podman-compose exec redis redis-cli info memory
```

#### 查看键数量

```bash
podman-compose exec redis redis-cli dbsize
```

#### 查看连接数

```bash
podman-compose exec redis redis-cli info clients
```

#### 查看热键

```bash
podman-compose exec redis redis-cli --hotkeys
```

### MinIO 监控

#### 查看服务器信息

```bash
mc admin info local
```

#### 查看存储使用

```bash
mc du local
```

#### 查看 Bucket 大小

```bash
mc du local/uploads
mc du local/avatars
```

## 🔒 安全建议

### 生产环境配置

#### 1. 使用强密码

```bash
# 生成强密码
openssl rand -base64 32

# PostgreSQL
POSTGRES_PASSWORD=$(openssl rand -base64 32)

# Redis
REDIS_PASSWORD=$(openssl rand -base64 32)

# MinIO
MINIO_ROOT_PASSWORD=$(openssl rand -base64 32)
```

#### 2. 限制网络访问

```yaml
# 仅允许本地访问
services:
  postgres:
    ports:
      - "127.0.0.1:5432:5432"

  redis:
    ports:
      - "127.0.0.1:6379:6379"

  minio:
    ports:
      - "127.0.0.1:9000:9000"
      - "127.0.0.1:9001:9001"
```

#### 3. 启用认证和加密

**PostgreSQL**:
```yaml
postgres:
  environment:
    POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}
    POSTGRES_HOST_AUTH_METHOD: scram-sha-256
```

**Redis**:
```yaml
redis:
  command: redis-server --requirepass ${REDIS_PASSWORD}
```

**MinIO**:
```yaml
minio:
  environment:
    MINIO_ROOT_USER: ${MINIO_ROOT_USER}
    MINIO_ROOT_PASSWORD: ${MINIO_ROOT_PASSWORD}
```

#### 4. 定期备份

```bash
# PostgreSQL 自动备份脚本
#!/bin/bash
BACKUP_DIR="/backups"
DATE=$(date +%Y%m%d_%H%M%S)

# PostgreSQL
podman-compose exec -T postgres pg_dump -U postgres repair | \
  gzip > "$BACKUP_DIR/postgres_$DATE.sql.gz"

# Redis
podman-compose exec redis redis-cli --rdb - > "$BACKUP_DIR/redis_$DATE.rdb"

# MinIO (使用 mc mirror)
mc mirror local/uploads "$BACKUP_DIR/minio/uploads"
mc mirror local/avatars "$BACKUP_DIR/minio/avatars"

# 删除 30 天前的备份
find "$BACKUP_DIR" -name "*.gz" -mtime +30 -delete
find "$BACKUP_DIR" -name "*.rdb" -mtime +30 -delete
```

**添加到 cron**:
```bash
# 每天凌晨 2 点备份
0 2 * * * /path/to/backup-script.sh
```

#### 5. 使用环境变量

```bash
# 不要在 docker-compose.yml 中硬编码凭据
# 使用 .env 文件
POSTGRES_PASSWORD=your-secure-password
REDIS_PASSWORD=your-secure-password
MINIO_ROOT_PASSWORD=your-secure-password
```

#### 6. 定期更新镜像

```bash
# 拉取最新镜像
podman-compose pull

# 重启服务
podman-compose up -d
```

## 📊 验证项目设置

确认 Podman 和所有微服务已正确配置：

### 1. 检查 Podman 环境

```bash
# 检查 Podman 版本
podman --version
podman-compose --version

# 检查 Podman Machine 状态
podman machine list

# 查看系统信息
podman info
```

### 2. 启动所有服务

```bash
# 启动所有容器
podman-compose up -d

# 等待服务启动 (约 10-30 秒)
sleep 10
```

### 3. 验证容器状态

```bash
# 查看所有容器状态
podman-compose ps

# 预期输出：
# NAME                STATUS         PORTS
# repair-postgres     Up (healthy)   0.0.0.0:5432->5432/tcp
# repair-redis        Up (healthy)   0.0.0.0:6379->6379/tcp
# repair-minio        Up (healthy)   0.0.0.0:9000-9001->9000-9001/tcp
```

### 4. 验证 PostgreSQL

```bash
# 测试连接
podman-compose exec postgres pg_isready -U postgres

# 预期输出：
# /var/run/postgresql:5432 - accepting connections

# 登录数据库
podman-compose exec postgres psql -U postgres -d repair -c "\l"

# 查看表
podman-compose exec postgres psql -U postgres -d repair -c "\dt"
```

### 5. 验证 Redis

```bash
# 测试连接
redis-cli ping

# 预期输出：
# PONG

# 查看信息
redis-cli info server

# 设置和获取测试值
redis-cli set test "Hello"
redis-cli get test
```

### 6. 验证 MinIO

```bash
# 测试 API
curl http://localhost:9000/minio/health/live

# 预期输出：
# (空输出表示成功)

# 测试 Console (浏览器访问)
open http://localhost:9001

# 使用 mc 测试
mc ls local

# 预期输出：
# (列出所有 buckets)
```

### 7. 查看日志

```bash
# 查看所有服务日志
podman-compose logs

# 查看特定服务日志
podman-compose logs -f postgres
podman-compose logs -f redis
podman-compose logs -f minio
```

### 8. 验证资源使用

```bash
# 查看资源占用
podman stats --no-stream

# 预期输出类似：
# CONTAINER         CPU %   MEM USAGE / LIMIT   MEM %
# repair-postgres   1.5%    150MB / 8GB         2%
# repair-redis      0.5%    50MB / 8GB          0.6%
# repair-minio      0.3%    80MB / 8GB          1%
```

### 9. 完整健康检查脚本

创建一个健康检查脚本 `health-check.sh`:

```bash
#!/bin/bash

echo "=== Podman 健康检查 ==="

# 检查 Podman Machine
echo "1. Podman Machine 状态:"
podman machine list

# 检查容器状态
echo -e "\n2. 容器状态:"
podman-compose ps

# 测试 PostgreSQL
echo -e "\n3. PostgreSQL 健康检查:"
if podman-compose exec -T postgres pg_isready -U postgres > /dev/null 2>&1; then
  echo "✓ PostgreSQL 运行正常"
else
  echo "✗ PostgreSQL 连接失败"
fi

# 测试 Redis
echo -e "\n4. Redis 健康检查:"
if redis-cli ping > /dev/null 2>&1; then
  echo "✓ Redis 运行正常"
else
  echo "✗ Redis 连接失败"
fi

# 测试 MinIO
echo -e "\n5. MinIO 健康检查:"
if curl -s http://localhost:9000/minio/health/live > /dev/null 2>&1; then
  echo "✓ MinIO 运行正常"
else
  echo "✗ MinIO 连接失败"
fi

# 查看资源使用
echo -e "\n6. 资源使用:"
podman stats --no-stream

echo -e "\n=== 健康检查完成 ==="
```

使用脚本：

```bash
# 添加执行权限
chmod +x health-check.sh

# 运行检查
./health-check.sh
```

## 🎯 Podman 优势总结

相比 Docker 的优势：

- ✅ **Rootless 模式** - 无需 root 权限，更安全
- ✅ **无守护进程** - 不需要后台 daemon，资源占用更少
- ✅ **Docker 兼容** - 支持 Docker 镜像和 Compose 语法
- ✅ **Apple Silicon 原生支持** - M1/M2/M3 性能优化
- ✅ **开源免费** - 无需订阅或付费
- ✅ **更好的安全性** - 每个容器独立进程，更好的隔离

## 📚 更多资源

- [Podman 官方文档](https://docs.podman.io/)
- [Podman Desktop](https://podman-desktop.io/)
- [Podman GitHub 仓库](https://github.com/containers/podman)
- [Podman 教程](https://podman.io/getting-started/)
- [从 Docker 迁移到 Podman](https://podman.io/blogs/2022/03/10/podman-vs-docker.html)
- [PostgreSQL 官方文档](https://www.postgresql.org/docs/)
- [Drizzle ORM 文档](https://orm.drizzle.team)

## 🔄 升级 Podman

```bash
# 使用 Homebrew 升级
brew upgrade podman

# 或下载最新版本安装包
# https://github.com/containers/podman/releases/latest

# 升级后重新初始化
podman machine stop
podman machine rm podman-machine-default
podman machine init
podman machine start
```

---

**现在你可以使用 Podman 运行本项目了！** 🎉

执行 `make setup` 开始使用 Podman 搭建完整的开发环境。
