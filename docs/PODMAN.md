# 🐳 Podman 完整指南 - Mac M1/M2

完整的 Podman 安装、配置和 PostgreSQL 使用指南，专为 Apple Silicon Mac 优化。

## 目录

- [系统要求](#-系统要求)
- [安装步骤](#-安装步骤)
- [初始化和配置](#️-初始化和配置)
- [Podman Compose 安装](#-podman-compose-安装)
- [PostgreSQL 快速开始](#-postgresql-快速开始)
- [常用管理命令](#️-常用管理命令)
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

## 🚀 PostgreSQL 快速开始

### 📦 服务配置

**PostgreSQL 18 Alpine**
- **镜像**: `postgres:18-alpine` (最新最小化镜像，约 240MB)
- **端口**: `5432`
- **特性**: 自动健康检查、数据持久化、UTF-8 编码、性能优化、Rootless 模式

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

# Better Auth
BETTER_AUTH_SECRET=your-secret  # 密钥
BETTER_AUTH_URL=http://localhost:3000
```

### 2. 启动服务

```bash
# 启动 PostgreSQL
podman compose up -d

# 查看日志
podman compose logs -f postgres

# 查看服务状态
podman compose ps
```

### 3. 等待数据库就绪

```bash
# 查看启动日志
podman compose logs postgres

# 检查健康状态
podman compose ps postgres
```

看到 `database system is ready to accept connections` 说明启动成功。

### 4. 运行数据库迁移

```bash
# 生成并推送 Better Auth schema
bun run auth:setup

# 启动应用
bun run dev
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

### 服务管理

```bash
# 启动
podman compose up -d

# 停止
podman compose stop

# 停止并删除容器
podman compose down

# 停止并删除数据卷 (⚠️ 会删除所有数据)
podman compose down -v

# 重启
podman compose restart
```

### 设置开机自启动

```bash
# 设置 Podman Machine 开机自启
podman machine start --now
```

### 日志查看

```bash
# 查看日志
podman compose logs postgres

# 实时跟踪日志
podman compose logs -f postgres

# 查看最近 100 行
podman compose logs --tail=100 postgres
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

## 🔍 连接数据库

### 方式 1: psql (命令行)

```bash
# 进入容器
podman compose exec postgres psql -U postgres -d repair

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

### 方式 2: Drizzle Studio (推荐)

```bash
bun run db:studio
```

访问: http://localhost:4983

## 📊 数据管理

### 备份数据库

```bash
# 备份到文件
podman compose exec postgres pg_dump -U postgres repair > backup.sql

# 压缩备份
podman compose exec postgres pg_dump -U postgres repair | gzip > backup.sql.gz
```

### 恢复数据库

```bash
# 从备份恢复
podman compose exec -T postgres psql -U postgres repair < backup.sql

# 从压缩文件恢复
gunzip -c backup.sql.gz | podman compose exec -T postgres psql -U postgres repair
```

### 清空数据库

```bash
# 删除所有表 (谨慎使用)
podman compose exec postgres psql -U postgres -d repair \
  -c "DROP SCHEMA public CASCADE; CREATE SCHEMA public;"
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

**解决方案：**
```bash
# 删除并重新初始化
podman machine rm podman-machine-default
podman machine init
podman machine start
```

### 问题 2: PostgreSQL 无法启动

**解决方案：**
```bash
# 查看详细日志
podman compose logs postgres

# 检查端口占用
lsof -i :5432  # macOS

# 重建容器
podman compose down -v
podman compose up -d
```

### 问题 3: 网络连接问题

**解决方案：**
```bash
# 重启虚拟机
podman machine restart

# 检查网络配置
podman machine ssh
ping google.com
```

### 问题 4: 连接被拒绝

**解决方案：**
```bash
# 检查服务状态
podman compose ps

# 检查健康状态
podman inspect postgres | grep Health

# 进入容器检查
podman compose exec postgres pg_isready -U postgres
```

### 问题 5: 权限错误

**解决方案：**
```bash
# Podman 默认是 rootless，无需 sudo
# 如果遇到权限问题，检查虚拟机状态
podman machine list
podman machine start  # 确保虚拟机正在运行
```

### 问题 6: 数据卷权限问题 (Podman Rootless 特性)

Podman 支持 rootless 模式，不需要 root 权限：

```bash
# 删除数据卷重建 (会丢失数据)
podman compose down -v
podman compose up -d

# 查看卷信息
podman volume ls
podman volume inspect repair_postgres_data
```

### 问题 7: M1/M2 芯片架构问题

某些 Docker 镜像可能不支持 ARM64 架构：

**解决方案：**
```bash
# 使用 --platform 指定架构
podman run --platform linux/amd64 <image>

# 或使用 ARM64 原生镜像
podman run postgres:18-alpine  # PostgreSQL 支持 ARM64
```

## 📈 数据库监控

### 查看活动连接

```bash
podman compose exec postgres psql -U postgres -d repair \
  -c "SELECT * FROM pg_stat_activity;"
```

### 查看数据库大小

```bash
podman compose exec postgres psql -U postgres -d repair \
  -c "SELECT pg_size_pretty(pg_database_size('repair'));"
```

### 查看表大小

```bash
podman compose exec postgres psql -U postgres -d repair \
  -c "SELECT tablename, pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) AS size
      FROM pg_tables WHERE schemaname = 'public'
      ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC;"
```

## 🔒 安全建议

### 生产环境配置

1. **使用强密码**
   ```bash
   openssl rand -base64 32
   ```

2. **限制网络访问**
   ```yaml
   ports:
     - "127.0.0.1:5432:5432"  # 仅本地访问
   ```

3. **启用 SSL**
   ```yaml
   environment:
     POSTGRES_HOST_AUTH_METHOD: scram-sha-256
   ```

4. **定期备份**
   ```bash
   # 添加到 cron 定时任务
   0 2 * * * cd /path/to/project && podman compose exec postgres pg_dump -U postgres repair | gzip > backup_$(date +\%Y\%m\%d).sql.gz
   ```

## 📊 验证项目设置

确认 Podman 已正确配置用于本项目：

```bash
# 1. 检查 Podman 状态
podman info

# 2. 启动项目容器
podman compose up -d

# 3. 查看容器状态
podman compose ps

# 4. 查看日志
podman compose logs -f postgres

# 5. 测试数据库连接
podman compose exec postgres pg_isready -U postgres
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
