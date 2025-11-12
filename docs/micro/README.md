# 🏗️ Repair 生产级微服务架构文档

> **版本**: 2.0.0
> **架构**: 一主两从 PostgreSQL + Patroni + HAProxy + PgBouncer + WAL-G + Redis + Prometheus + Grafana
> **最后更新**: 2025-11-12

---

## 📋 目录

1. [架构总览](#架构总览)
2. [快速开始](#快速开始)
3. [文档导航](#文档导航)
4. [技术栈](#技术栈)
5. [系统要求](#系统要求)

---

## 🎯 架构总览

### 核心特性

- ✅ **NX Monorepo** - 智能增量构建、依赖管理、任务编排
- ✅ **一主两从数据库集群** - PostgreSQL 18 + 流复制
- ✅ **自动故障转移** - Patroni + etcd 集群
- ✅ **智能负载均衡** - HAProxy 读写分离
- ✅ **高性能连接池** - PgBouncer 事务级池化
- ✅ **连续备份恢复** - WAL-G + MinIO (S3)
- ✅ **SSL/TLS 加密** - 生产级安全通信
- ✅ **微服务架构** - 5 个微服务 (Auth/User/Order/Payment/Message) + Traefik API Gateway
- ✅ **全栈监控** - Prometheus + Grafana 可视化
- ✅ **高可用缓存** - Redis 主从复制 + Sentinel
- ✅ **对象存储** - MinIO S3 兼容存储
- ✅ **异步任务** - BullMQ 消息队列

### 架构图

```
                        ┌─────────────┐
                        │   Traefik   │ (HTTPS/TLS)
                        │   Gateway   │
                        └──────┬──────┘
                               │
        ┌──────────────────────┼──────────────────────────────────┐
        │                      │                      │            │
   ┌────▼────┐          ┌──────▼──────┐       ┌─────▼─────┐  ┌───▼────┐
   │  Auth   │          │    User     │       │   Order   │  │Payment │
   │ Service │          │   Service   │       │  Service  │  │Service │
   └────┬────┘          └──────┬──────┘       └─────┬─────┘  └───┬────┘
        │                      │                     │            │
        │               ┌──────▼──────┐       ┌─────▼─────┐  ┌───▼────┐
        │               │   Message   │       │   MinIO   │  │ BullMQ │
        │               │   Service   │       │  (S3)     │  │(Queues)│
        │               └──────┬──────┘       └───────────┘  └────────┘
        │                      │
        └──────────────────────┼─────────────────────┘
                               │
                        ┌──────▼──────┐
                        │  PgBouncer  │ (Connection Pool)
                        └──────┬──────┘
                               │
                        ┌──────▼──────┐
                        │   HAProxy   │ (Load Balancer)
                        └──────┬──────┘
                               │
                ┌──────────────┼──────────────┐
                │              │              │
         ┌──────▼──────┐  ┌───▼───┐   ┌─────▼─────┐
         │ PostgreSQL  │  │ PG    │   │    PG     │
         │  Primary    │  │Replica│   │ Replica-2 │
         │ + Patroni   │◄─┤   1   │◄──┤ + Patroni │
         └──────┬──────┘  └───────┘   └───────────┘
                │
         ┌──────▼──────┐
         │etcd Cluster │ (Distributed Consensus)
         │  3 Nodes    │
         └─────────────┘

         ┌─────────────┐
         │   Redis     │ (Cache + Session + BullMQ)
         │ Master+Slave│
         └─────────────┘

         ┌─────────────┐
         │  Prometheus │ ──► Grafana (Monitoring)
         └─────────────┘

         ┌─────────────────────────────────────┐
         │  NX Monorepo (智能构建、依赖管理)    │
         │  apps/: 5 个微服务                  │
         │  libs/: 7 个共享库                  │
         └─────────────────────────────────────┘
```

---

## 🚀 快速开始

### 1. 前置条件

```bash
# 检查系统要求
- Podman 4.0+ 或 Docker 20.0+
- Bun 1.0+
- 至少 8GB RAM (推荐 16GB)
- 50GB 可用磁盘空间
```

### 2. 克隆项目并切换分支

```bash
# 备份当前工作
git stash

# 切换到微服务分支
git switch -c feature/micro

# 创建必要目录
mkdir -p infrastructure/podman
```

### 3. 配置环境变量

```bash
# 复制环境变量模板
cd infrastructure/podman
cp ../../docs/micro/configs/.env.example .env

# 编辑 .env 文件，修改以下关键配置：
# - POSTGRES_PASSWORD (强密码)
# - POSTGRES_REPLICATION_PASSWORD (强密码)
# - REDIS_PASSWORD (强密码)
# - BETTER_AUTH_SECRET (32位随机字符串)
# - MINIO_ROOT_PASSWORD (强密码)

# 生成随机密码示例：
openssl rand -base64 32
```

### 4. 生成 SSL 证书（生产环境）

```bash
# 开发环境：使用自签名证书
bash ../../docs/micro/configs/scripts/generate-ssl-dev.sh

# 生产环境：使用 Let's Encrypt（需要域名）
# Traefik 会自动申请和续期证书
```

### 5. 启动所有服务

```bash
# 复制所有配置文件到 infrastructure/podman
cp -r ../../docs/micro/configs/* ./

# 启动基础设施（etcd + MinIO）
podman compose up -d etcd1 etcd2 etcd3 minio

# 等待 etcd 集群就绪（约30秒）
sleep 30

# 启动数据库集群
podman compose up -d postgres-primary postgres-replica1 postgres-replica2

# 等待数据库初始化（约60秒）
sleep 60

# 启动负载均衡和连接池
podman compose up -d haproxy pgbouncer

# 启动缓存和监控
podman compose up -d redis-master redis-replica1 redis-replica2
podman compose up -d prometheus grafana postgres-exporter node-exporter redis-exporter

# 启动微服务
podman compose up -d traefik auth-service user-service order-service

# 查看所有服务状态
podman compose ps
```

### 6. 使用 NX 启动微服务

```bash
# 安装依赖
bun install

# 启动所有微服务（并行）
nx run-many --target=serve --all --parallel=6

# 或启动单个服务
nx serve auth-service
nx serve user-service
nx serve order-service
nx serve payment-service
nx serve message-service

# 查看项目依赖图
nx graph

# 构建所有服务
nx run-many --target=build --all
```

### 7. 验证部署

```bash
# 1. 检查 etcd 集群
podman exec etcd1 etcdctl --endpoints=http://etcd1:2379,http://etcd2:2379,http://etcd3:2379 endpoint health

# 2. 检查 Patroni 集群状态
podman exec postgres-primary patronictl -c /etc/patroni.yml list

# 3. 检查数据库主从复制
podman exec postgres-primary psql -U postgres -c "SELECT * FROM pg_stat_replication;"

# 4. 检查 HAProxy 状态
curl http://localhost:7000/stats
# 用户名/密码: admin/admin (在 haproxy.cfg 中配置)

# 5. 检查 PgBouncer
podman exec pgbouncer psql -h localhost -p 6432 -U postgres -d pgbouncer -c "SHOW POOLS;"

# 6. 访问监控面板
open http://localhost:3030  # Grafana (admin/admin123)
open http://localhost:9090  # Prometheus
open http://localhost:8080  # Traefik Dashboard

# 7. 测试 API
curl https://localhost/health  # Traefik (routed to service health checks)
curl https://localhost/api/auth/health  # Auth Service
curl https://localhost/api/users/health  # User Service
curl https://localhost/api/orders/health  # Order Service
curl https://localhost/api/payments/health  # Payment Service
curl https://localhost/api/messages/health  # Message Service
```

---

## 📚 文档导航

### 基础篇

| 文档 | 说明 | 阅读时间 |
|------|------|---------|
| [架构设计详解](./01-architecture.md) | 完整架构说明、技术选型 | 15分钟 |
| [基础设施配置](./02-infrastructure.md) | Podman Compose 配置详解 | 20分钟 |
| [系统要求与准备](./11-deployment.md#系统要求) | 硬件、软件要求 | 5分钟 |

### 数据库篇

| 文档 | 说明 | 阅读时间 |
|------|------|---------|
| [数据库集群配置](./03-database.md) | PostgreSQL 一主两从配置 | 25分钟 |
| [高可用配置](./04-high-availability.md) | Patroni + etcd 自动故障转移 | 30分钟 |
| [负载均衡](./05-load-balancing.md) | HAProxy 读写分离 | 20分钟 |
| [连接池配置](./06-connection-pool.md) | PgBouncer 优化 | 15分钟 |
| [备份与恢复](./07-backup-recovery.md) | WAL-G 连续归档 | 25分钟 |

### 微服务篇

| 文档 | 说明 | 阅读时间 |
|------|------|---------|
| [微服务开发指南](./10-microservices.md) | 5 个服务详细设计、NX Monorepo 集成 | 30分钟 |
| [NX Monorepo 完整指南](./15-nx-monorepo.md) | NX 架构、配置、最佳实践 | 25分钟 |
| [NX 自定义生成器](./16-nx-generators.md) | 代码生成器、开发效率提升 | 15分钟 |
| [SSL/TLS 配置](./09-ssl-tls.md) | HTTPS 证书配置 | 15分钟 |

### 监控运维篇

| 文档 | 说明 | 阅读时间 |
|------|------|---------|
| [监控系统](./08-monitoring.md) | Prometheus + Grafana | 25分钟 |
| [部署流程](./11-deployment.md) | 完整部署步骤 | 30分钟 |
| [运维手册](./12-operations.md) | 日常运维、故障处理 | 40分钟 |

---

## 🛠️ 技术栈

### Monorepo 架构

| 层级 | 组件 | 版本 | 职责 |
|------|------|------|------|
| **Monorepo** | NX | Latest | 增量构建、依赖管理、任务编排 |

### 应用层

| 技术 | 版本 | 用途 |
|------|------|------|
| **Bun** | 1.0+ | JavaScript 运行时 |
| **Elysia** | Latest | Web 框架 |
| **Better Auth** | 1.3+ | 认证系统 |
| **Drizzle ORM** | 0.44+ | 数据库 ORM |
| **TypeScript** | 5.3+ | 类型系统 |

### 数据库层

| 技术 | 版本 | 用途 |
|------|------|------|
| **PostgreSQL** | 18-alpine | 关系型数据库 |
| **Patroni** | 3.3+ | 自动故障转移 |
| **etcd** | 3.5+ | 分布式协调 |
| **HAProxy** | 2.9+ | 负载均衡 |
| **PgBouncer** | 1.22+ | 连接池 |
| **WAL-G** | 3.0+ | 备份工具 |

### 缓存层

| 技术 | 版本 | 用途 |
|------|------|------|
| **Redis** | 7-alpine | 缓存 + Session |

### 基础设施

| 技术 | 版本 | 用途 |
|------|------|------|
| **Traefik** | 3.0 | API 网关 |
| **MinIO** | Latest | S3 对象存储 |
| **BullMQ** | Latest | 异步任务（基于 Redis） |
| **Podman** | 4.0+ | 容器运行时 |

### 监控系统

| 技术 | 版本 | 用途 |
|------|------|------|
| **Prometheus** | Latest | 指标收集 |
| **Grafana** | Latest | 可视化 |
| **postgres_exporter** | Latest | PG 指标导出 |
| **node_exporter** | Latest | 系统指标 |
| **redis_exporter** | Latest | Redis 指标 |

---

## 💻 系统要求

### 开发环境（最低配置）

- **CPU**: 4 核心
- **内存**: 8GB RAM
- **磁盘**: 50GB 可用空间
- **OS**: macOS 12+, Linux (Ubuntu 20.04+), Windows 11 + WSL2

### 生产环境（推荐配置）

- **CPU**: 8 核心+
- **内存**: 16GB RAM+ (32GB 推荐)
- **磁盘**: 200GB+ SSD (NVMe 推荐)
- **网络**: 1Gbps+
- **OS**: Linux (Ubuntu 22.04 LTS / RHEL 9)

### 软件依赖

```bash
# 必需
- Podman 4.0+ 或 Docker 20.0+
- Podman Compose 1.0+ 或 Docker Compose 2.0+
- Bun 1.0+
- Git 2.30+

# 可选（用于管理）
- psql (PostgreSQL Client)
- redis-cli (Redis Client)
```

---

## 🚀 NX Monorepo 优势

### 核心优势

✅ **智能增量构建** - 只构建受影响的项目，节省 70%+ 构建时间
✅ **代码复用** - 7 个共享库（utils/types/config/database/auth/queue/storage）
✅ **依赖图可视化** - `nx graph` 实时查看项目依赖关系
✅ **影响分析** - 自动检测变更影响，只测试相关项目
✅ **统一工具链** - 统一的 lint、test、build 配置
✅ **类型安全** - TypeScript 路径映射，跨项目类型共享
✅ **并行执行** - 智能任务调度，最大化 CPU 利用率
✅ **本地缓存** - 构建结果缓存，避免重复工作
✅ **模块边界** - ESLint 规则强制执行架构约束

### NX 性能提升

| 操作 | 传统方式 | NX Monorepo | 提升 |
|------|---------|------------|------|
| **全量构建** | 3-5 分钟 | 30-60 秒 | 5x |
| **增量构建** | 1-2 分钟 | <10 秒 | 12x+ |
| **测试执行** | 全量测试 | 只测试受影响项目 | 3-8x |
| **依赖分析** | 手动梳理 | `nx graph` 即时可视化 | ∞ |
| **代码生成** | 手动编写 | `nx generate` 自动生成 | 10x+ |

## 📊 性能指标

### 预期性能

| 指标 | 单机 | 集群（6 服务分布式） | 提升 |
|------|------|------|------|
| **并发处理能力** | ~2000 req/s | 8000-10000 req/s | 4-5x |
| **数据库连接数** | 100 | 1000+ | 10x |
| **读操作 QPS** | ~1000 | ~3000 | 3x |
| **写操作 QPS** | ~1000 | ~1000 | 1x |
| **复制延迟** | N/A | <100ms | - |
| **故障恢复时间** | 手动 | <30s | 自动 |
| **备份恢复时间** | 小时级 | 分钟级 | 60x+ |
| **构建速度** | 3-5 分钟 | <30 秒（NX 缓存） | 6-10x |
| **服务实例数** | 3 个 | 12-14 个（水平扩展） | 4x |

### 资源使用（空载）

| 服务 | CPU | 内存 | 磁盘 |
|------|-----|------|------|
| **PostgreSQL x3** | ~5% | ~600MB | 2GB |
| **etcd x3** | ~1% | ~150MB | 500MB |
| **Redis x3** | ~1% | ~150MB | 100MB |
| **HAProxy** | <1% | ~20MB | - |
| **PgBouncer** | <1% | ~10MB | - |
| **Patroni** | ~1% | ~50MB | - |
| **监控栈** | ~5% | ~500MB | 5GB |
| **微服务 x6** | ~5% | ~600MB | - |
| **MinIO** | ~2% | ~200MB | 1GB |
| **BullMQ** | <1% | ~50MB | - |
| **总计** | ~21% | ~2.3GB | ~9GB |

---

## 🔗 快速链接

### 管理界面

- **Traefik Dashboard**: http://localhost:8080
- **Grafana**: http://localhost:3030 (admin/admin123)
- **Prometheus**: http://localhost:9090
- **HAProxy Stats**: http://localhost:7000/stats (admin/admin)
- **MinIO Console**: http://localhost:9001 (minioadmin/minioadmin123)

### API 端点

- **Traefik (API Gateway)**: https://localhost/
- **Auth Service**: https://localhost/api/auth
- **User Service**: https://localhost/api/users
- **Order Service**: https://localhost/api/orders
- **Payment Service**: https://localhost/api/payments
- **Message Service**: https://localhost/api/messages
- **Health Check**: https://localhost/health

### 数据库连接

```bash
# 主库（写操作） - 通过 PgBouncer
postgresql://postgres:password@localhost:6432/repair

# 从库（读操作） - 通过 HAProxy
postgresql://postgres:password@localhost:7433/repair

# 直连主库（调试用）
postgresql://postgres:password@localhost:5432/repair
```

---

## 📖 学习路径

### 新手入门（3天）

1. **Day 1**:
   - 阅读 [架构设计](./01-architecture.md)
   - 完成 [快速部署](./11-deployment.md)
   - 验证所有服务运行正常

2. **Day 2**:
   - 学习 [数据库集群](./03-database.md)
   - 理解 [Patroni 高可用](./04-high-availability.md)
   - 实践故障转移

3. **Day 3**:
   - 学习 [微服务开发](./10-microservices.md)
   - 配置 [监控系统](./08-monitoring.md)
   - 阅读 [运维手册](./12-operations.md)

### 进阶提升（1周）

1. **性能优化**:
   - [连接池调优](./06-connection-pool.md)
   - [负载均衡策略](./05-load-balancing.md)
   - [数据库性能优化](./03-database.md#性能优化)

2. **安全加固**:
   - [SSL/TLS 配置](./09-ssl-tls.md)
   - [备份策略](./07-backup-recovery.md)
   - [访问控制](./12-operations.md#安全管理)

3. **生产部署**:
   - [生产环境检查清单](./11-deployment.md#生产环境)
   - [容量规划](./01-architecture.md#容量规划)
   - [灾难恢复预案](./12-operations.md#灾难恢复)

---

## 🆘 常见问题

### Q: 为什么选择 Patroni 而不是手动配置主从？

**A**: Patroni 提供自动故障转移（failover），当主库宕机时，在 30 秒内自动提升从库为主库，无需人工干预。

### Q: 可以在生产环境直接使用吗？

**A**: 可以，但需要：
1. 修改所有默认密码
2. 配置真实的 SSL 证书
3. 调整资源限制（根据负载）
4. 配置外部备份存储
5. 设置监控告警

### Q: 单机部署需要多少资源？

**A**: 最低 8GB RAM + 4 核 CPU，推荐 16GB RAM + 8 核。

### Q: 如何扩展到多台服务器？

**A**: 参考 [部署流程](./11-deployment.md#多节点部署)，将不同服务分布到不同机器。

### Q: 备份策略是什么？

**A**: WAL-G 提供：
- 连续 WAL 归档（实时）
- 每日全量备份
- 支持时间点恢复（PITR）
- 详见 [备份与恢复](./07-backup-recovery.md)

---

## 🤝 贡献

欢迎提交 Issue 和 Pull Request！

---

## 📄 许可证

MIT License

---

## 📞 联系方式

- **项目主页**: https://github.com/your-org/repair
- **问题反馈**: https://github.com/your-org/repair/issues
- **邮件**: support@repair.com

---

**接下来阅读**: [架构设计详解](./01-architecture.md) →
