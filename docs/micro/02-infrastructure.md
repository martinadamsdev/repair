# 02 - Infrastructure Configuration

> **基础设施配置完整指南**
> 涵盖 Podman Compose 编排、网络架构、卷管理、资源限制、健康检查等核心配置

---

## 目录

1. [Podman Compose 概述](#1-podman-compose-概述)
2. [核心配置文件](#2-核心配置文件)
3. [网络配置](#3-网络配置)
4. [卷管理](#4-卷管理)
5. [资源限制](#5-资源限制)
6. [容器编排策略](#6-容器编排策略)
7. [健康检查配置](#7-健康检查配置)
8. [依赖关系管理](#8-依赖关系管理)
9. [环境变量管理](#9-环境变量管理)
10. [安全配置](#10-安全配置)
11. [监控与日志](#11-监控与日志)
12. [故障排查](#12-故障排查)

---

## 1. Podman Compose 概述

### 1.1 为什么选择 Podman

**Podman vs Docker 对比**:

| 特性 | Podman | Docker |
|------|--------|--------|
| **架构** | Daemonless (无守护进程) | Client-Server (有 dockerd) |
| **Root 权限** | Rootless 模式原生支持 | 需要 root 或加入 docker 组 |
| **安全性** | 更安全 (无特权守护进程) | 存在守护进程攻击面 |
| **兼容性** | 兼容 Docker CLI 和 Compose | 标准 Docker 生态 |
| **Pod 支持** | 原生支持 Pod 概念 (K8s) | 不支持 |
| **systemd 集成** | 原生支持 systemd | 需要额外配置 |

**核心优势**:
- **安全**: 无需 root 权限运行容器
- **轻量**: 无守护进程,资源占用更小
- **兼容**: 完全兼容 Docker 命令和镜像
- **云原生**: 更贴近 Kubernetes 架构

### 1.2 Podman Compose 基础

**安装**:
```bash
# macOS
brew install podman podman-compose

# Linux (Ubuntu/Debian)
sudo apt install podman podman-compose

# 验证安装
podman --version
podman-compose --version
```

**基础命令**:
```bash
# 启动服务
podman-compose up -d

# 停止服务
podman-compose down

# 查看日志
podman-compose logs -f [service_name]

# 重启服务
podman-compose restart [service_name]

# 查看运行状态
podman-compose ps

# 进入容器
podman exec -it [container_name] /bin/sh
```

---

## 2. 核心配置文件

### 2.1 完整 docker-compose.yml

```yaml
name: repair

services:
  # PostgreSQL 数据库 (最小化 Alpine 镜像)
  postgres:
    image: postgres:18-alpine
    container_name: postgres
    restart: unless-stopped

    # 环境变量
    environment:
      POSTGRES_USER: ${POSTGRES_USER:-postgres}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-postgres}
      POSTGRES_DB: ${POSTGRES_DB:-repair}
      # 性能优化
      POSTGRES_INITDB_ARGS: "-E UTF8 --locale=C"
      # 时区设置
      TZ: Asia/Shanghai

    # 端口映射
    ports:
      - "${POSTGRES_PORT:-5432}:5432"

    # 数据持久化
    volumes:
      - postgres_data:/var/lib/postgresql/data
      # 可选: 挂载初始化脚本
      # - ./init.sql:/docker-entrypoint-initdb.d/init.sql

    # 健康检查
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${POSTGRES_USER:-postgres} -d ${POSTGRES_DB:-repair}"]
      interval: 10s
      timeout: 5s
      retries: 5
      start_period: 10s

    # 网络配置
    networks:
      - repair_network

# 数据卷
volumes:
  postgres_data:
    driver: local
    name: repair_postgres_data

# 网络
networks:
  repair_network:
    driver: bridge
    name: repair_network
```

### 2.2 配置文件结构解析

**顶层配置**:
```yaml
name: repair  # Compose 项目名称 (用于命名空间隔离)

services:     # 服务定义
volumes:      # 数据卷定义
networks:     # 网络定义
```

**服务配置层级**:
```yaml
services:
  <service_name>:
    image:          # 镜像
    container_name: # 容器名
    restart:        # 重启策略
    environment:    # 环境变量
    ports:          # 端口映射
    volumes:        # 卷挂载
    healthcheck:    # 健康检查
    networks:       # 网络连接
    depends_on:     # 依赖关系
    deploy:         # 资源限制
```

---

## 3. 网络配置

### 3.1 网络架构设计

**当前网络配置**:
```yaml
networks:
  repair_network:
    driver: bridge      # 桥接模式
    name: repair_network
```

**网络驱动类型**:

| 驱动 | 用途 | 特点 |
|------|------|------|
| **bridge** | 默认网络 (单机) | 容器间通信, 适合开发环境 |
| **host** | 主机网络 | 直接使用宿主机网络, 性能最高 |
| **overlay** | 跨主机通信 | 分布式集群, 需要 Swarm/K8s |
| **macvlan** | 容器独立 MAC | 容器拥有独立 IP, 像物理机 |

**推荐架构 (生产环境)**:
```yaml
networks:
  # 前端网络 (API Gateway + 应用)
  repair_network:
    driver: bridge
    name: repair_network
    ipam:
      config:
        - subnet: 172.20.0.0/16
          gateway: 172.20.0.1

  # 后端数据库网络 (隔离数据库)
  repair_db_network:
    driver: bridge
    name: repair_db_network
    internal: true  # 仅容器内部访问
    ipam:
      config:
        - subnet: 172.21.0.0/16
          gateway: 172.21.0.1
```

### 3.2 网络隔离策略

**多网络隔离示例**:
```yaml
services:
  # API 服务 (双网络)
  api:
    image: repair-api:latest
    networks:
      - repair_network      # 对外暴露
      - repair_db_network   # 访问数据库

  # PostgreSQL (仅内部网络)
  postgres:
    image: postgres:18-alpine
    networks:
      - repair_db_network   # 仅内部访问
    # 不映射端口到宿主机
```

**网络配置参数详解**:
```yaml
networks:
  repair_network:
    driver: bridge
    driver_opts:
      com.docker.network.bridge.name: repair_br0  # 自定义网桥名
      com.docker.network.driver.mtu: 1500          # MTU 大小
    ipam:
      driver: default
      config:
        - subnet: 172.20.0.0/16
          ip_range: 172.20.240.0/20  # 可分配 IP 范围
          gateway: 172.20.0.1
    labels:
      com.repair.description: "Main application network"
```

### 3.3 容器间通信

**DNS 自动解析**:
```bash
# 在 api 容器中可以直接通过服务名访问
ping postgres  # 自动解析到容器 IP

# 数据库连接字符串
DATABASE_URL=postgresql://user:pass@postgres:5432/repair
```

**固定 IP 配置**:
```yaml
services:
  postgres:
    networks:
      repair_db_network:
        ipv4_address: 172.21.0.10  # 固定 IP
```

---

## 4. 卷管理

### 4.1 卷类型对比

**三种卷类型**:

| 类型 | 路径 | 管理方式 | 用途 |
|------|------|----------|------|
| **Named Volume** | 由 Docker 管理 | `volumes: postgres_data` | 数据持久化 (推荐) |
| **Bind Mount** | 宿主机路径 | `./data:/var/lib/postgresql` | 配置文件/开发调试 |
| **tmpfs** | 内存临时文件 | `tmpfs: /tmp` | 临时数据/缓存 |

### 4.2 Named Volume 配置

**当前配置**:
```yaml
volumes:
  postgres_data:
    driver: local
    name: repair_postgres_data
```

**高级配置**:
```yaml
volumes:
  postgres_data:
    driver: local
    driver_opts:
      type: none
      o: bind
      device: /data/postgres  # 指定宿主机目录
    labels:
      com.repair.description: "PostgreSQL data volume"
      com.repair.backup: "true"
```

**卷操作命令**:
```bash
# 列出所有卷
podman volume ls

# 查看卷详情
podman volume inspect repair_postgres_data

# 备份卷数据
podman run --rm \
  -v repair_postgres_data:/data \
  -v $(pwd):/backup \
  alpine tar czf /backup/postgres-$(date +%Y%m%d).tar.gz /data

# 恢复卷数据
podman run --rm \
  -v repair_postgres_data:/data \
  -v $(pwd):/backup \
  alpine tar xzf /backup/postgres-20250112.tar.gz -C /

# 删除未使用的卷
podman volume prune
```

### 4.3 Bind Mount 最佳实践

**配置文件挂载**:
```yaml
services:
  postgres:
    volumes:
      # 数据持久化 (Named Volume)
      - postgres_data:/var/lib/postgresql/data

      # 配置文件 (Bind Mount)
      - ./config/postgresql.conf:/etc/postgresql/postgresql.conf:ro
      - ./config/pg_hba.conf:/etc/postgresql/pg_hba.conf:ro

      # 初始化脚本 (Bind Mount)
      - ./init-scripts:/docker-entrypoint-initdb.d:ro

      # 日志挂载 (Bind Mount)
      - ./logs:/var/log/postgresql
```

**权限控制**:
```yaml
volumes:
  - ./config:/config:ro        # 只读
  - ./data:/data:rw            # 读写 (默认)
  - ./cache:/cache:z           # SELinux 共享标签
  - ./private:/private:Z       # SELinux 私有标签
```

### 4.4 数据持久化策略

**PostgreSQL 数据目录结构**:
```
postgres_data/
├── base/              # 数据库文件
├── global/            # 全局表
├── pg_wal/            # WAL 日志
├── pg_stat/           # 统计信息
├── pg_tblspc/         # 表空间
└── postgresql.conf    # 配置文件
```

**备份策略**:
```bash
#!/bin/bash
# backup-postgres.sh

BACKUP_DIR="/backups/postgres"
CONTAINER="postgres"
DATE=$(date +%Y%m%d_%H%M%S)

# 创建备份目录
mkdir -p $BACKUP_DIR

# 逻辑备份 (pg_dump)
podman exec $CONTAINER pg_dump -U postgres repair \
  > $BACKUP_DIR/repair_$DATE.sql

# 物理备份 (tar)
podman run --rm \
  -v repair_postgres_data:/data \
  -v $BACKUP_DIR:/backup \
  alpine tar czf /backup/postgres_data_$DATE.tar.gz /data

# 保留最近 7 天备份
find $BACKUP_DIR -name "*.sql" -mtime +7 -delete
find $BACKUP_DIR -name "*.tar.gz" -mtime +7 -delete
```

---

## 5. 资源限制

### 5.1 为什么需要资源限制

**风险**:
- 单个容器占用过多 CPU/内存
- 数据库 OOM 导致宿主机崩溃
- 资源竞争影响其他服务

**解决方案**:
```yaml
services:
  postgres:
    deploy:
      resources:
        limits:
          cpus: '2.0'        # 最大 2 核
          memory: 4G         # 最大 4GB 内存
        reservations:
          cpus: '0.5'        # 预留 0.5 核
          memory: 1G         # 预留 1GB 内存
```

### 5.2 CPU 限制

**配置方式**:
```yaml
deploy:
  resources:
    limits:
      cpus: '2.0'          # 限制最大 2 核
    reservations:
      cpus: '1.0'          # 保证最少 1 核

# 或使用百分比
cpu_shares: 1024           # 默认值, 相对权重
cpu_quota: 50000           # 50% CPU (50000/100000)
cpu_period: 100000         # 调度周期 100ms
cpuset: "0,1"              # 绑定到 CPU 0 和 1
```

**实际示例**:
```yaml
services:
  postgres:
    deploy:
      resources:
        limits:
          cpus: '4.0'      # 最大 4 核 (高负载查询)
        reservations:
          cpus: '1.0'      # 至少 1 核 (保证基础性能)

  redis:
    deploy:
      resources:
        limits:
          cpus: '1.0'      # 限制 1 核 (单线程)
```

### 5.3 内存限制

**配置方式**:
```yaml
deploy:
  resources:
    limits:
      memory: 4G           # 硬限制 (超过触发 OOM)
    reservations:
      memory: 2G           # 软限制 (保证可用)

# 或传统方式
mem_limit: 4g
mem_reservation: 2g
memswap_limit: 8g          # 内存 + Swap 总限制
oom_kill_disable: false    # 允许 OOM Killer
```

**PostgreSQL 内存配置**:
```yaml
services:
  postgres:
    deploy:
      resources:
        limits:
          memory: 8G       # 硬限制 8GB
        reservations:
          memory: 4G       # 预留 4GB

    environment:
      # PostgreSQL 内存参数 (应小于容器限制)
      POSTGRES_SHARED_BUFFERS: 2GB      # 共享缓冲区 (25% 内存)
      POSTGRES_EFFECTIVE_CACHE_SIZE: 6GB # 有效缓存 (75% 内存)
      POSTGRES_WORK_MEM: 64MB            # 单次操作内存
      POSTGRES_MAINTENANCE_WORK_MEM: 512MB # 维护操作内存
```

**OOM 保护**:
```yaml
services:
  postgres:
    deploy:
      resources:
        limits:
          memory: 8G
    # 禁用 OOM Killer (需谨慎使用)
    oom_score_adj: -1000   # 降低被 kill 优先级 (-1000 到 1000)
```

### 5.4 磁盘 I/O 限制

**限流配置**:
```yaml
services:
  postgres:
    deploy:
      resources:
        limits:
          # 磁盘限流
          blkio_config:
            weight: 500                    # I/O 权重 (10-1000)
            device_read_bps:
              - path: /dev/sda
                rate: '100mb'              # 读取限制 100MB/s
            device_write_bps:
              - path: /dev/sda
                rate: '50mb'               # 写入限制 50MB/s
            device_read_iops:
              - path: /dev/sda
                rate: 1000                 # 读 IOPS 限制
            device_write_iops:
              - path: /dev/sda
                rate: 500                  # 写 IOPS 限制
```

### 5.5 完整资源配置示例

**生产环境推荐**:
```yaml
services:
  postgres:
    image: postgres:18-alpine
    deploy:
      resources:
        limits:
          cpus: '4.0'
          memory: 8G
        reservations:
          cpus: '2.0'
          memory: 4G
      restart_policy:
        condition: on-failure
        delay: 5s
        max_attempts: 3
        window: 120s

    environment:
      # PostgreSQL 内存配置 (匹配容器限制)
      POSTGRES_SHARED_BUFFERS: 2GB
      POSTGRES_EFFECTIVE_CACHE_SIZE: 6GB
      POSTGRES_WORK_MEM: 64MB
      POSTGRES_MAINTENANCE_WORK_MEM: 512MB
      POSTGRES_MAX_CONNECTIONS: 200

    # 监控资源使用
    labels:
      com.repair.metrics.cpu: "true"
      com.repair.metrics.memory: "true"
```

---

## 6. 容器编排策略

### 6.1 重启策略

**restart 配置详解**:

| 策略 | 行为 | 用途 |
|------|------|------|
| **no** | 不自动重启 | 临时测试容器 |
| **always** | 总是重启 | 核心服务 (需持续运行) |
| **on-failure** | 失败时重启 | 可能失败的任务 |
| **unless-stopped** | 除非手动停止 | 数据库等持久化服务 (推荐) |

**当前配置**:
```yaml
services:
  postgres:
    restart: unless-stopped  # 除非手动停止, 否则总是重启
```

**高级重启策略**:
```yaml
services:
  postgres:
    deploy:
      restart_policy:
        condition: on-failure    # 失败时重启
        delay: 5s                # 重启延迟 5 秒
        max_attempts: 3          # 最多重启 3 次
        window: 120s             # 120 秒内失败 3 次则放弃
```

### 6.2 启动顺序控制

**depends_on 配置**:
```yaml
services:
  postgres:
    # ...

  api:
    depends_on:
      - postgres  # 简单依赖 (仅等待容器启动)

  # 高级依赖 (等待服务健康)
  app:
    depends_on:
      postgres:
        condition: service_healthy    # 等待健康检查通过
      redis:
        condition: service_started    # 等待容器启动
```

**完整启动编排**:
```yaml
services:
  # 1. 数据库 (最先启动)
  postgres:
    healthcheck:
      test: ["CMD-SHELL", "pg_isready"]
      interval: 5s

  # 2. 缓存 (数据库之后)
  redis:
    depends_on:
      postgres:
        condition: service_healthy

  # 3. API 服务 (等待所有依赖)
  api:
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_started

  # 4. 前端 (最后启动)
  frontend:
    depends_on:
      api:
        condition: service_started
```

### 6.3 优雅停止

**stop_signal 和 stop_grace_period**:
```yaml
services:
  postgres:
    stop_signal: SIGTERM         # 停止信号 (默认)
    stop_grace_period: 30s       # 等待 30 秒后强制 SIGKILL

  api:
    stop_signal: SIGINT          # 自定义停止信号
    stop_grace_period: 60s       # 等待更长时间处理请求
```

**PostgreSQL 优雅关闭**:
```bash
# PostgreSQL 收到 SIGTERM 后:
# 1. 停止接受新连接
# 2. 等待现有事务完成
# 3. 刷新缓冲区到磁盘
# 4. 关闭 WAL 日志
# 5. 退出进程
```

---

## 7. 健康检查配置

### 7.1 健康检查原理

**为什么需要健康检查**:
- 容器启动 ≠ 服务就绪 (PostgreSQL 需要初始化)
- 及时发现服务异常并重启
- 配合负载均衡摘除不健康节点

**当前配置**:
```yaml
healthcheck:
  test: ["CMD-SHELL", "pg_isready -U ${POSTGRES_USER:-postgres} -d ${POSTGRES_DB:-repair}"]
  interval: 10s       # 每 10 秒检查一次
  timeout: 5s         # 单次检查超时 5 秒
  retries: 5          # 连续失败 5 次标记为 unhealthy
  start_period: 10s   # 启动后 10 秒才开始检查 (给初始化时间)
```

### 7.2 健康检查命令详解

**PostgreSQL 检查方式**:

```yaml
# 方式 1: pg_isready (推荐)
healthcheck:
  test: ["CMD-SHELL", "pg_isready -U postgres -d repair"]
  # 优点: 轻量快速, PostgreSQL 官方工具
  # 缺点: 仅检查连接, 不验证实际查询

# 方式 2: psql 查询
healthcheck:
  test: ["CMD-SHELL", "psql -U postgres -d repair -c 'SELECT 1'"]
  # 优点: 验证实际查询能力
  # 缺点: 开销较大

# 方式 3: TCP 连接
healthcheck:
  test: ["CMD-SHELL", "nc -z localhost 5432"]
  # 优点: 极度轻量
  # 缺点: 仅检查端口, 不验证服务

# 方式 4: HTTP 端点 (需要 pg_exporter)
healthcheck:
  test: ["CMD-SHELL", "wget --spider http://localhost:9187/health"]
```

**多条件检查**:
```yaml
healthcheck:
  test: >
    CMD-SHELL
    pg_isready -U postgres &&
    psql -U postgres -d repair -c 'SELECT 1' &&
    [ -f /var/lib/postgresql/data/postmaster.pid ]
  interval: 15s
  timeout: 10s
  retries: 3
```

### 7.3 健康检查状态

**三种状态**:
- **starting**: 启动中 (start_period 期间)
- **healthy**: 健康 (连续成功 1 次)
- **unhealthy**: 不健康 (连续失败 retries 次)

**查看健康状态**:
```bash
# 查看所有容器健康状态
podman ps --format "table {{.Names}}\t{{.Status}}\t{{.Health}}"

# 查看健康检查日志
podman inspect postgres | grep -A 20 "Health"

# 输出示例:
"Health": {
  "Status": "healthy",
  "FailingStreak": 0,
  "Log": [
    {
      "Start": "2025-01-12T10:00:00Z",
      "End": "2025-01-12T10:00:01Z",
      "ExitCode": 0,
      "Output": "/var/run/postgresql:5432 - accepting connections"
    }
  ]
}
```

### 7.4 健康检查最佳实践

**参数调优**:

```yaml
# 数据库 (启动慢, 需要容错)
postgres:
  healthcheck:
    interval: 10s       # 较长间隔 (避免频繁检查)
    timeout: 5s         # 足够的超时时间
    retries: 5          # 较多重试 (避免误判)
    start_period: 30s   # 充足的启动时间

# API 服务 (启动快, 要求高可用)
api:
  healthcheck:
    interval: 5s        # 短间隔快速发现问题
    timeout: 3s
    retries: 3
    start_period: 10s

# Redis (极快启动)
redis:
  healthcheck:
    interval: 5s
    timeout: 2s
    retries: 3
    start_period: 5s
```

**避免误报**:
```yaml
healthcheck:
  # 避免在启动期间误报
  start_period: 40s     # PostgreSQL 首次启动可能需要 30s+

  # 避免网络抖动误报
  retries: 5            # 连续失败 5 次才标记 unhealthy

  # 避免超时误报
  timeout: 10s          # 大查询可能需要 >5s
```

---

## 8. 依赖关系管理

### 8.1 depends_on 的局限性

**简单依赖 (不推荐)**:
```yaml
services:
  api:
    depends_on:
      - postgres  # 仅等待容器启动, 不保证服务就绪
```

**问题**:
- PostgreSQL 容器启动 ≠ 数据库就绪
- API 可能在数据库初始化前连接失败

### 8.2 健康检查依赖 (推荐)

**正确配置**:
```yaml
services:
  postgres:
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres"]
      interval: 5s
      retries: 5

  api:
    depends_on:
      postgres:
        condition: service_healthy  # 等待健康检查通过
```

**完整依赖链**:
```yaml
services:
  # 1. PostgreSQL (基础设施)
  postgres:
    healthcheck:
      test: ["CMD-SHELL", "pg_isready"]

  # 2. Redis (缓存层)
  redis:
    depends_on:
      postgres:
        condition: service_healthy
    healthcheck:
      test: ["CMD-SHELL", "redis-cli ping"]

  # 3. API (应用层)
  api:
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
    healthcheck:
      test: ["CMD", "wget", "-q", "--spider", "http://localhost:3000/health"]

  # 4. Nginx (反向代理)
  nginx:
    depends_on:
      api:
        condition: service_healthy
```

### 8.3 应用层重试机制

**Drizzle ORM 连接重试**:
```typescript
// src/database/index.ts
import { drizzle } from 'drizzle-orm/node-postgres';
import { Pool } from 'pg';

async function createPoolWithRetry(maxRetries = 5, delay = 5000) {
  for (let i = 0; i < maxRetries; i++) {
    try {
      const pool = new Pool({
        connectionString: process.env.DATABASE_URL,
        max: 10,
      });

      // 测试连接
      const client = await pool.connect();
      client.release();

      console.log('✅ Database connected');
      return pool;
    } catch (error) {
      console.error(`❌ Connection attempt ${i + 1}/${maxRetries} failed:`, error);
      if (i < maxRetries - 1) {
        await new Promise(resolve => setTimeout(resolve, delay));
      } else {
        throw error;
      }
    }
  }
}

const pool = await createPoolWithRetry();
export const db = drizzle(pool);
```

---

## 9. 环境变量管理

### 9.1 环境变量来源

**三种方式**:

```yaml
services:
  postgres:
    # 1. 直接定义
    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: secretpass

    # 2. .env 文件引用
    environment:
      POSTGRES_USER: ${POSTGRES_USER:-postgres}  # 默认值 postgres

    # 3. env_file 文件
    env_file:
      - .env
      - .env.local
```

### 9.2 .env 文件管理

**.env 示例**:
```bash
# .env
POSTGRES_USER=postgres
POSTGRES_PASSWORD=your_secure_password
POSTGRES_DB=repair
POSTGRES_PORT=5432

# 应用配置
DATABASE_URL=postgresql://${POSTGRES_USER}:${POSTGRES_PASSWORD}@postgres:5432/${POSTGRES_DB}
BETTER_AUTH_SECRET=your_auth_secret
BETTER_AUTH_URL=http://localhost:3000

# 资源限制
POSTGRES_MAX_CONNECTIONS=200
POSTGRES_SHARED_BUFFERS=2GB
```

**.env.example 模板**:
```bash
# .env.example (提交到 Git)
POSTGRES_USER=postgres
POSTGRES_PASSWORD=change_me_in_production
POSTGRES_DB=repair
DATABASE_URL=postgresql://postgres:password@postgres:5432/repair
```

**.gitignore 配置**:
```gitignore
# 环境变量
.env
.env.local
.env.*.local

# 保留模板
!.env.example
```

### 9.3 默认值处理

**语法**:
```yaml
environment:
  # 使用环境变量或默认值
  POSTGRES_USER: ${POSTGRES_USER:-postgres}

  # 仅使用环境变量 (未设置则报错)
  POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}

  # 使用空值作为默认
  OPTIONAL_VAR: ${OPTIONAL_VAR:-}
```

**复杂变量拼接**:
```yaml
environment:
  DATABASE_URL: postgresql://${POSTGRES_USER:-postgres}:${POSTGRES_PASSWORD:-postgres}@postgres:5432/${POSTGRES_DB:-repair}
```

### 9.4 安全最佳实践

**敏感信息处理**:

```yaml
services:
  postgres:
    # 方式 1: Docker Secrets (Swarm 模式)
    secrets:
      - postgres_password
    environment:
      POSTGRES_PASSWORD_FILE: /run/secrets/postgres_password

secrets:
  postgres_password:
    file: ./secrets/postgres_password.txt

# 方式 2: 外部密钥管理 (HashiCorp Vault, AWS Secrets Manager)
# 启动前注入环境变量
```

**权限控制**:
```bash
# .env 文件权限
chmod 600 .env

# 仅所有者可读写
-rw------- 1 user user 256 Jan 12 10:00 .env
```

---

## 10. 安全配置

### 10.1 最小权限原则

**非 root 用户运行**:
```yaml
services:
  postgres:
    user: "999:999"  # postgres 用户 UID:GID

  api:
    user: "1000:1000"  # 应用用户
```

**只读文件系统**:
```yaml
services:
  nginx:
    read_only: true  # 只读根文件系统
    tmpfs:
      - /tmp         # 临时目录挂载为 tmpfs
      - /var/run
```

### 10.2 网络隔离

**internal 网络**:
```yaml
networks:
  repair_db_network:
    internal: true  # 仅容器内部通信, 无法访问外网
```

**端口限制**:
```yaml
services:
  postgres:
    # 不推荐: 暴露到所有网络接口
    # ports:
    #   - "5432:5432"

    # 推荐: 仅本机访问
    ports:
      - "127.0.0.1:5432:5432"
```

### 10.3 镜像安全

**使用官方镜像**:
```yaml
services:
  postgres:
    image: postgres:18-alpine  # 官方 Alpine 镜像 (最小化)
    # 避免使用 :latest 标签
```

**镜像扫描**:
```bash
# 使用 Trivy 扫描漏洞
trivy image postgres:18-alpine

# 使用 Grype
grype postgres:18-alpine
```

### 10.4 资源限制 (安全角度)

**防止资源耗尽攻击**:
```yaml
services:
  postgres:
    deploy:
      resources:
        limits:
          cpus: '4.0'
          memory: 8G
          pids: 200  # 限制进程数
```

---

## 11. 监控与日志

### 11.1 日志配置

**日志驱动**:
```yaml
services:
  postgres:
    logging:
      driver: json-file
      options:
        max-size: "10m"      # 单文件最大 10MB
        max-file: "3"        # 保留 3 个文件
        compress: "true"     # 压缩旧日志
```

**查看日志**:
```bash
# 实时日志
podman-compose logs -f postgres

# 最近 100 行
podman-compose logs --tail 100 postgres

# 时间范围
podman logs --since 2025-01-12T10:00:00 postgres
podman logs --until 2025-01-12T12:00:00 postgres
```

### 11.2 监控指标

**Prometheus + cAdvisor**:
```yaml
services:
  cadvisor:
    image: gcr.io/cadvisor/cadvisor:latest
    container_name: cadvisor
    ports:
      - "8080:8080"
    volumes:
      - /:/rootfs:ro
      - /var/run:/var/run:ro
      - /sys:/sys:ro
      - /var/lib/containers:/var/lib/containers:ro
```

**关键指标**:
- **CPU**: 使用率, 节流次数
- **内存**: 使用率, OOM 次数
- **网络**: 流量, 丢包率
- **磁盘**: I/O, 空间使用

---

## 12. 故障排查

### 12.1 常见问题

**容器无法启动**:
```bash
# 查看详细日志
podman-compose logs postgres

# 检查容器状态
podman inspect postgres

# 检查健康检查
podman inspect postgres | grep -A 10 "Health"
```

**网络连接问题**:
```bash
# 进入容器调试
podman exec -it postgres /bin/sh

# 测试网络连接
ping api
nc -zv postgres 5432

# 查看网络配置
podman network inspect repair_network
```

**卷权限问题**:
```bash
# 查看卷权限
podman volume inspect repair_postgres_data

# 修复权限
podman run --rm -v repair_postgres_data:/data alpine chmod -R 777 /data
```

### 12.2 调试命令

```bash
# 查看所有容器
podman ps -a

# 查看资源使用
podman stats

# 导出容器文件系统
podman export postgres > postgres.tar

# 查看容器变更
podman diff postgres
```

---

## 总结

本文档涵盖了 Podman Compose 基础设施配置的所有核心方面:

1. **网络配置**: 桥接网络、网络隔离、DNS 解析
2. **卷管理**: Named Volume、Bind Mount、备份策略
3. **资源限制**: CPU、内存、磁盘 I/O 限制
4. **容器编排**: 重启策略、启动顺序、优雅停止
5. **健康检查**: 多种检查方式、状态管理、最佳实践
6. **依赖管理**: depends_on、健康检查依赖、应用重试
7. **环境变量**: .env 文件、默认值、安全管理
8. **安全配置**: 最小权限、网络隔离、镜像扫描
9. **监控日志**: 日志驱动、监控指标、调试工具
10. **故障排查**: 常见问题解决方案

**下一步**: 查看 [03-database.md](./03-database.md) 了解 PostgreSQL 集群配置详解。
