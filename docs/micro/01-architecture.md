# 01 - 生产级微服务架构设计详解

> **版本**: 2.0.0
> **架构**: 一主两从 PostgreSQL + Patroni + HAProxy + PgBouncer + Redis + Traefik
> **最后更新**: 2025-11-12

---

## 📋 目录

1. [架构总览](#架构总览)
2. [技术选型理由](#技术选型理由)
3. [详细架构设计](#详细架构设计)
4. [容量规划](#容量规划)
5. [扩展性设计](#扩展性设计)
6. [架构演进路径](#架构演进路径)
7. [性能优化策略](#性能优化策略)
8. [安全架构设计](#安全架构设计)
9. [网络拓扑设计](#网络拓扑设计)
10. [数据流分析](#数据流分析)
11. [故障域分析](#故障域分析)
12. [成本分析](#成本分析)

---

## 🎯 架构总览

### 设计目标

本架构旨在构建一个**生产级、高可用、可扩展**的微服务系统，满足以下核心需求：

| 目标 | 指标 | 实现方式 |
|------|------|---------|
| **高可用性** | 99.9%+ 可用性 | Patroni 自动故障转移 + 主从复制 |
| **高性能** | <100ms 响应时间 | 读写分离 + 连接池 + Redis 缓存 |
| **可扩展性** | 水平扩展至 10+ 节点 | 无状态服务 + 分布式数据库 |
| **容错性** | <30s 故障恢复 | 自动健康检查 + 快速故障转移 |
| **数据安全** | 零数据丢失 | 同步复制 + WAL 归档 + 时间点恢复 |
| **可观测性** | 全链路监控 | Prometheus + Grafana + 日志聚合 |

### 核心特性

✅ **自动化运维**
- Patroni 自动故障检测与恢复
- HAProxy 自动剔除故障节点
- 零停机滚动更新

✅ **性能优化**
- PgBouncer 连接池复用（100 → 1000+ 连接）
- Redis 缓存热数据（减少 70%+ 数据库查询）
- HAProxy 智能读写分离（读操作分散到 3 个节点）

✅ **数据保护**
- 同步流复制（零数据丢失）
- WAL-G 连续归档（支持 PITR）
- 每日自动备份（保留 30 天）

✅ **安全加固**
- TLS/SSL 全链路加密
- 最小权限原则
- 敏感数据加密存储

---

## 🔍 技术选型理由

### 为什么选择这些技术？

#### 1️⃣ PostgreSQL 18 (数据库)

**选择理由**:
- ✅ **成熟稳定**: 30+ 年历史，金融级可靠性
- ✅ **ACID 保证**: 完整的事务支持，适合复杂业务逻辑
- ✅ **丰富生态**: 支持 JSON、全文搜索、地理信息等
- ✅ **高性能**: 并行查询、索引优化、查询计划器
- ✅ **开源免费**: 无厂商锁定风险

**对比 MySQL**:
| 特性 | PostgreSQL | MySQL |
|------|-----------|-------|
| **复杂查询** | 优秀 | 一般 |
| **并发控制** | MVCC (无锁读) | 表锁/行锁 |
| **JSON 支持** | 原生 JSONB | JSON (性能较差) |
| **扩展性** | 极强 (PostGIS, TimescaleDB) | 有限 |
| **事务隔离** | 严格 ACID | 部分引擎支持 |

**对比 MongoDB**:
| 特性 | PostgreSQL | MongoDB |
|------|-----------|---------|
| **数据一致性** | 强一致性 | 最终一致性 |
| **事务支持** | 完整 ACID | 有限 |
| **查询能力** | SQL (标准化) | NoSQL (灵活但复杂) |
| **关联查询** | JOIN (高效) | 手动聚合 |
| **适用场景** | 复杂业务 | 日志、文档存储 |

**版本 18 新特性**:
- ✨ 增量备份支持
- ✨ 逻辑复制性能提升 2x
- ✨ 更好的并行查询
- ✨ 改进的 VACUUM 性能
- ✨ 更快的 I/O 性能

---

#### 2️⃣ Patroni (高可用管理)

**选择理由**:
- ✅ **自动故障转移**: 无需人工干预，<30s 完成切换
- ✅ **分布式共识**: 基于 etcd/Consul/ZooKeeper
- ✅ **灵活配置**: 支持同步/异步复制策略
- ✅ **RESTful API**: 易于集成监控和自动化工具
- ✅ **活跃社区**: PostgreSQL 官方推荐

**对比 repmgr**:
| 特性 | Patroni | repmgr |
|------|---------|--------|
| **自动故障转移** | ✅ 自动 | ⚠️ 需配置 daemon |
| **分布式锁** | ✅ etcd/Consul | ❌ 无 |
| **配置管理** | ✅ 动态更新 | ⚠️ 需重启 |
| **社区活跃度** | ✅ 高 | ⚠️ 中 |
| **学习曲线** | ⚠️ 陡峭 | ✅ 简单 |

**对比 Stolon**:
| 特性 | Patroni | Stolon |
|------|---------|--------|
| **成熟度** | ✅ 生产就绪 | ⚠️ 较新 |
| **文档质量** | ✅ 完善 | ⚠️ 一般 |
| **生态集成** | ✅ 广泛 | ⚠️ 有限 |

**架构优势**:
```
传统主从复制:
  故障检测: 手动监控
  故障转移: 手动提升从库 (5-30分钟)
  数据一致性: 依赖人工检查
  风险: 脑裂、数据丢失

Patroni 集群:
  故障检测: 自动健康检查 (1秒间隔)
  故障转移: 自动提升最新从库 (<30秒)
  数据一致性: etcd 分布式锁保证
  风险: 零脑裂风险
```

---

#### 3️⃣ etcd (分布式协调)

**选择理由**:
- ✅ **强一致性**: Raft 协议保证数据一致性
- ✅ **高可用**: 集群容错（3节点可容忍1个故障）
- ✅ **快速响应**: 毫秒级读写延迟
- ✅ **可靠性**: Kubernetes 核心组件
- ✅ **简单运维**: 无需复杂配置

**对比 Consul**:
| 特性 | etcd | Consul |
|------|------|--------|
| **一致性协议** | Raft | Raft |
| **性能** | ✅ 优秀 | ✅ 优秀 |
| **功能** | KV 存储 + Watch | KV + 服务发现 + DNS |
| **复杂度** | ✅ 简单 | ⚠️ 功能多但复杂 |
| **资源占用** | ✅ 低 | ⚠️ 中 |
| **生态** | Kubernetes | HashiCorp 全家桶 |

**对比 ZooKeeper**:
| 特性 | etcd | ZooKeeper |
|------|------|-----------|
| **语言** | Go | Java |
| **内存占用** | ✅ ~50MB | ⚠️ ~500MB (JVM) |
| **配置复杂度** | ✅ 简单 | ⚠️ 复杂 |
| **现代化** | ✅ RESTful API | ⚠️ 自定义协议 |
| **社区** | ✅ 活跃 | ⚠️ 较老 |

**集群拓扑**:
```
3 节点 etcd 集群:
  - 可容忍 1 个节点故障
  - 需要 2/3 节点达成共识
  - 推荐奇数节点 (3/5/7)

故障场景:
  1 节点故障 → 集群正常 (2/3 存活)
  2 节点故障 → 集群只读 (无法达成共识)
  3 节点故障 → 集群不可用
```

---

#### 4️⃣ HAProxy (负载均衡)

**选择理由**:
- ✅ **高性能**: 单实例支持 10w+ 并发
- ✅ **智能路由**: 支持读写分离、权重分配
- ✅ **健康检查**: 自动剔除故障节点
- ✅ **零配置变更**: 动态后端发现
- ✅ **统计面板**: 实时监控连接状态

**对比 Nginx**:
| 特性 | HAProxy | Nginx |
|------|---------|-------|
| **TCP 负载均衡** | ✅ 专业 | ⚠️ Plus 版本 |
| **健康检查** | ✅ 丰富 | ⚠️ 基础 |
| **统计面板** | ✅ 内置 | ❌ 需第三方 |
| **配置复杂度** | ✅ 简单 | ⚠️ 较复杂 |
| **HTTP 功能** | ⚠️ 基础 | ✅ 强大 |
| **适用场景** | 数据库、TCP | Web 服务器、反向代理 |

**对比 PgPool-II**:
| 特性 | HAProxy | PgPool-II |
|------|---------|-----------|
| **负载均衡** | ✅ 高性能 | ⚠️ 中等 |
| **连接池** | ❌ 无 (需 PgBouncer) | ✅ 内置 |
| **复杂度** | ✅ 简单 | ⚠️ 复杂 |
| **读写分离** | ✅ 灵活 | ✅ 内置 |
| **单点故障** | ✅ 可高可用 | ⚠️ 单点 |
| **性能开销** | ✅ 极低 | ⚠️ 有解析开销 |

**读写分离策略**:
```
写操作 (Primary):
  - INSERT / UPDATE / DELETE
  - DDL (CREATE / ALTER / DROP)
  - BEGIN TRANSACTION

读操作 (Replicas):
  - SELECT (只读查询)
  - 分散到 2 个从库 (轮询)
  - 自动剔除滞后从库

健康检查:
  - TCP 连接检查 (2秒间隔)
  - PostgreSQL 查询检查 (SELECT 1)
  - 2 次失败 → 标记为 DOWN
```

---

#### 5️⃣ PgBouncer (连接池)

**选择理由**:
- ✅ **轻量级**: C 语言实现，内存占用 <10MB
- ✅ **高性能**: 单实例支持 10000+ 连接
- ✅ **灵活模式**: 支持 session / transaction / statement 级别
- ✅ **零停机重载**: 修改配置无需重启
- ✅ **透明代理**: 应用无需修改代码

**对比直连数据库**:
| 指标 | 直连 | PgBouncer |
|------|------|-----------|
| **连接数限制** | ~100-200 | 10000+ |
| **连接建立延迟** | ~10ms/次 | 复用连接 (0ms) |
| **内存占用** | 10MB/连接 | ~1MB/100连接 |
| **资源利用率** | 低 (闲置连接多) | 高 (连接复用) |
| **故障恢复** | 慢 (需重连) | 快 (连接池保持) |

**对比 pgpool-II**:
| 特性 | PgBouncer | pgpool-II |
|------|-----------|-----------|
| **功能** | 纯连接池 | 连接池 + 负载均衡 |
| **复杂度** | ✅ 简单 | ⚠️ 复杂 |
| **性能** | ✅ 极高 | ⚠️ 中等 |
| **内存占用** | ✅ 极低 | ⚠️ 较高 |
| **学习曲线** | ✅ 简单 | ⚠️ 陡峭 |

**连接池模式**:
```
1. Session Mode (默认):
   - 客户端连接时分配一个后端连接
   - 连接断开时释放
   - 适用场景: 大多数应用

2. Transaction Mode (推荐):
   - 事务结束时释放连接
   - 连接复用率最高
   - 限制: 不支持 PREPARE / LISTEN

3. Statement Mode (高级):
   - 每个 SQL 语句后释放
   - 最激进的复用策略
   - 限制: 不支持事务
```

**配置示例**:
```ini
[databases]
repair = host=haproxy port=5000 dbname=repair

[pgbouncer]
pool_mode = transaction          # 事务级复用
max_client_conn = 1000           # 客户端最大连接数
default_pool_size = 20           # 每个数据库的连接池大小
reserve_pool_size = 5            # 预留连接池
server_idle_timeout = 600        # 空闲连接超时 (10分钟)
```

---

#### 6️⃣ Redis (缓存 + Session)

**选择理由**:
- ✅ **极高性能**: 内存存储，<1ms 响应
- ✅ **丰富数据结构**: String/Hash/List/Set/ZSet
- ✅ **持久化**: RDB + AOF 双重保障
- ✅ **主从复制**: 高可用架构
- ✅ **成熟生态**: 广泛应用于生产环境

**对比 Memcached**:
| 特性 | Redis | Memcached |
|------|-------|-----------|
| **数据结构** | ✅ 丰富 | ❌ 仅 KV |
| **持久化** | ✅ RDB/AOF | ❌ 无 |
| **主从复制** | ✅ 内置 | ❌ 无 |
| **事务支持** | ✅ 有 | ❌ 无 |
| **过期策略** | ✅ 灵活 | ⚠️ 基础 |
| **性能** | ✅ 极高 | ✅ 极高 |

**缓存策略**:
```
1. Cache-Aside (旁路缓存):
   读: 先查 Redis → Miss 则查 DB → 写回 Redis
   写: 更新 DB → 删除 Redis 缓存

2. Write-Through (写穿):
   写: 同时更新 DB + Redis
   读: 仅查 Redis

3. Write-Behind (异步写):
   写: 先更新 Redis → 异步写 DB
   读: 仅查 Redis
   风险: 可能数据丢失

本项目采用: Cache-Aside (最安全)
```

**主从复制**:
```
架构:
  1 Master (写) + 2 Replicas (读)

复制模式:
  - 异步复制 (高性能)
  - 自动重连
  - 部分同步 (PSYNC)

故障转移:
  - Redis Sentinel (可选)
  - Keepalived (VIP 漂移)
```

---

#### 7️⃣ Traefik (API 网关)

**选择理由**:
- ✅ **云原生**: 原生支持容器动态发现
- ✅ **自动 HTTPS**: Let's Encrypt 自动申请续期
- ✅ **热重载**: 配置变更无需重启
- ✅ **丰富中间件**: 限流、熔断、认证、追踪
- ✅ **可视化面板**: 实时监控路由状态

**对比 Nginx**:
| 特性 | Traefik | Nginx |
|------|---------|-------|
| **动态配置** | ✅ 自动发现 | ⚠️ 需重载 |
| **HTTPS 自动化** | ✅ 内置 | ❌ 需 Certbot |
| **容器集成** | ✅ 原生 | ⚠️ 需第三方 |
| **配置复杂度** | ✅ 简单 | ⚠️ 较复杂 |
| **性能** | ⚠️ 较低 | ✅ 极高 |
| **适用场景** | 微服务、容器 | 高并发、静态文件 |

**对比 Kong**:
| 特性 | Traefik | Kong |
|------|---------|------|
| **开源版本功能** | ✅ 完整 | ⚠️ 部分 |
| **资源占用** | ✅ 低 | ⚠️ 高 (需 PostgreSQL) |
| **插件生态** | ⚠️ 中等 | ✅ 丰富 |
| **学习曲线** | ✅ 简单 | ⚠️ 陡峭 |

**中间件能力**:
```yaml
- 限流 (Rate Limiting)
- 熔断 (Circuit Breaker)
- 重试 (Retry)
- 超时 (Timeout)
- 认证 (Basic Auth / JWT)
- CORS 跨域
- 请求/响应修改
- 链路追踪 (Jaeger)
```

---

#### 8️⃣ WAL-G (备份工具)

**选择理由**:
- ✅ **增量备份**: 仅传输变化的 WAL 文件
- ✅ **并行传输**: 多线程上传/下载
- ✅ **压缩存储**: 减少 80%+ 存储空间
- ✅ **时间点恢复**: PITR (Point-In-Time Recovery)
- ✅ **S3 兼容**: 支持 MinIO / AWS S3 / GCS

**对比 pg_basebackup**:
| 特性 | WAL-G | pg_basebackup |
|------|-------|---------------|
| **增量备份** | ✅ 支持 | ❌ 仅全量 |
| **压缩** | ✅ 内置 | ⚠️ 需手动 |
| **并行** | ✅ 多线程 | ⚠️ 单线程 |
| **云存储** | ✅ S3/GCS | ❌ 仅本地 |
| **PITR** | ✅ 便捷 | ⚠️ 需手动配置 |

**对比 Barman**:
| 特性 | WAL-G | Barman |
|------|-------|--------|
| **语言** | Go | Python |
| **资源占用** | ✅ 低 | ⚠️ 较高 |
| **配置复杂度** | ✅ 简单 | ⚠️ 复杂 |
| **增量备份** | ✅ 原生 | ✅ 支持 |
| **云集成** | ✅ 原生 | ⚠️ 需插件 |

**备份策略**:
```
全量备份:
  - 频率: 每天 02:00 AM
  - 保留: 30 天
  - 存储: MinIO (S3)

增量备份 (WAL):
  - 频率: 实时归档
  - 保留: 7 天
  - 存储: MinIO (S3)

恢复能力:
  - PITR: 恢复到任意时间点 (7天内)
  - RTO: <30 分钟
  - RPO: <1 分钟 (最多丢失1个事务)
```

---

#### 9️⃣ Prometheus + Grafana (监控)

**选择理由**:
- ✅ **云原生标准**: CNCF 毕业项目
- ✅ **多维度指标**: Labels 灵活查询
- ✅ **告警系统**: Alertmanager 集成
- ✅ **丰富生态**: 大量 Exporter
- ✅ **可视化**: Grafana 强大的仪表盘

**对比 ELK Stack**:
| 特性 | Prometheus + Grafana | ELK |
|------|---------------------|-----|
| **数据类型** | 指标 (Metrics) | 日志 (Logs) |
| **存储模型** | 时序数据库 | 全文索引 |
| **查询语言** | PromQL | Lucene |
| **资源占用** | ✅ 低 | ⚠️ 高 |
| **适用场景** | 监控告警 | 日志分析 |

**监控指标**:
```
PostgreSQL:
  - 连接数 / QPS / TPS
  - 复制延迟 / 锁等待
  - 缓存命中率 / 磁盘 I/O

Redis:
  - 内存使用 / 键数量
  - 命中率 / 驱逐率
  - 主从延迟

HAProxy:
  - 后端健康状态
  - 连接数 / 请求速率
  - 响应时间分布

系统:
  - CPU / 内存 / 磁盘
  - 网络流量 / 错误率
  - 文件描述符
```

---

## 🏗️ 详细架构设计

### 三层架构模型

```
┌─────────────────────────────────────────────────────────────┐
│                      接入层 (Gateway)                        │
│  ┌──────────┐   ┌──────────┐   ┌──────────┐                │
│  │ Traefik  │   │  HTTPS   │   │   CORS   │                │
│  │  (网关)  │   │ (TLS 1.3)│   │  限流    │                │
│  └──────────┘   └──────────┘   └──────────┘                │
└────────────────────────┬────────────────────────────────────┘
                         │
┌────────────────────────┴────────────────────────────────────┐
│                      应用层 (Services)                       │
│  ┌──────────┐   ┌──────────┐   ┌──────────┐                │
│  │ Gateway  │   │   Auth   │   │   User   │                │
│  │ Service  │   │ Service  │   │ Service  │                │
│  └──────────┘   └──────────┘   └──────────┘                │
└────────────────────────┬────────────────────────────────────┘
                         │
┌────────────────────────┴────────────────────────────────────┐
│                   数据访问层 (Data Access)                   │
│  ┌──────────┐   ┌──────────┐   ┌──────────┐                │
│  │PgBouncer │   │ HAProxy  │   │  Redis   │                │
│  │ (连接池) │   │(负载均衡)│   │  (缓存)  │                │
│  └──────────┘   └──────────┘   └──────────┘                │
└────────────────────────┬────────────────────────────────────┘
                         │
┌────────────────────────┴────────────────────────────────────┐
│                      存储层 (Storage)                        │
│  ┌──────────┐   ┌──────────┐   ┌──────────┐                │
│  │PostgreSQL│   │PostgreSQL│   │PostgreSQL│                │
│  │ Primary  │──►│ Replica1 │   │ Replica2 │                │
│  │ (Master) │   │ (Slave)  │   │ (Slave)  │                │
│  └──────────┘   └──────────┘   └──────────┘                │
│                                                              │
│  ┌──────────────────────────────────────┐                  │
│  │      etcd 集群 (Consensus)            │                  │
│  │  etcd1    etcd2    etcd3              │                  │
│  └──────────────────────────────────────┘                  │
└─────────────────────────────────────────────────────────────┘
```

### 完整网络拓扑图

```
                    ┌─────────────────────────────────┐
                    │       外部客户端 (HTTPS)         │
                    └────────────┬────────────────────┘
                                 │ :443
                                 ▼
                    ┌─────────────────────────────────┐
                    │      Traefik API Gateway         │
                    │  - TLS 终止 (证书管理)           │
                    │  - 路由规则 (域名/路径)          │
                    │  - 限流/熔断                    │
                    │  - 健康检查                      │
                    └────────────┬────────────────────┘
                                 │
         ┌───────────────────────┼───────────────────────┐
         │                       │                       │
         ▼                       ▼                       ▼
┌─────────────────┐   ┌─────────────────┐   ┌─────────────────┐
│ Gateway Service │   │  Auth Service   │   │  User Service   │
│   (端口: 3000)  │   │  (端口: 3001)   │   │  (端口: 3002)   │
│                 │   │                 │   │                 │
│ - 路由聚合      │   │ - Better Auth   │   │ - 用户 CRUD     │
│ - API 编排      │   │ - JWT 签发      │   │ - 权限管理      │
│ - 日志聚合      │   │ - Session 管理  │   │ - 资料修改      │
└────────┬────────┘   └────────┬────────┘   └────────┬────────┘
         │                     │                     │
         │                     │                     │
         └─────────────────────┼─────────────────────┘
                               │
                   ┌───────────┴────────────┐
                   │                        │
                   ▼                        ▼
      ┌─────────────────────┐   ┌──────────────────────┐
      │   PgBouncer (6432)  │   │  Redis Cluster       │
      │  - 连接池复用        │   │  - Session 存储      │
      │  - 事务级池化        │   │  - 热数据缓存        │
      │  - 1000+ 连接        │   │  - 1 Master + 2 Slave│
      └──────────┬──────────┘   └──────────────────────┘
                 │
                 ▼
      ┌─────────────────────┐
      │  HAProxy (5000)      │
      │  - 读写分离          │
      │  - 健康检查          │
      │  - 自动故障转移      │
      └──────────┬──────────┘
                 │
    ┌────────────┼────────────┐
    │            │            │
    ▼            ▼            ▼
┌────────┐  ┌────────┐  ┌────────┐
│  PG    │  │  PG    │  │  PG    │
│Primary │─▶│Replica1│  │Replica2│
│ (5432) │  │ (5433) │  │ (5434) │
│        │  │        │  │        │
│ Patroni│  │ Patroni│  │ Patroni│
└───┬────┘  └────────┘  └────────┘
    │
    │ 心跳检测 + Leader 选举
    ▼
┌─────────────────────────────────┐
│      etcd 集群 (2379/2380)       │
│  ┌──────┐  ┌──────┐  ┌──────┐  │
│  │etcd1 │◄─┤etcd2 │◄─┤etcd3 │  │
│  └──────┘  └──────┘  └──────┘  │
│  Raft 共识 (Quorum: 2/3)        │
└─────────────────────────────────┘

┌─────────────────────────────────┐
│  MinIO (S3) - WAL 归档存储       │
│  - 全量备份 (每天)               │
│  - WAL 增量 (实时)               │
│  - PITR 支持                    │
└─────────────────────────────────┘

┌─────────────────────────────────┐
│  监控栈 (Prometheus + Grafana)   │
│  ┌────────────┐  ┌────────────┐ │
│  │Prometheus  │  │  Grafana   │ │
│  │  (9090)    │  │  (3030)    │ │
│  └────────────┘  └────────────┘ │
│                                 │
│  Exporters:                     │
│  - postgres_exporter (9187)     │
│  - redis_exporter (9121)        │
│  - node_exporter (9100)         │
└─────────────────────────────────┘
```

---

## 📊 容量规划

### 不同规模的资源配置建议

#### 1️⃣ 小型环境 (< 1000 用户)

**适用场景**: 初创团队、MVP 产品、开发/测试环境

| 组件 | CPU | 内存 | 磁盘 | 数量 |
|------|-----|------|------|------|
| **PostgreSQL** | 2 核 | 4GB | 50GB SSD | 1 主 + 1 从 |
| **etcd** | 1 核 | 1GB | 10GB | 3 节点 |
| **Redis** | 1 核 | 2GB | 10GB | 1 主 + 1 从 |
| **HAProxy** | 1 核 | 512MB | - | 1 实例 |
| **PgBouncer** | 1 核 | 512MB | - | 1 实例 |
| **Traefik** | 1 核 | 512MB | - | 1 实例 |
| **微服务** | 1 核 | 512MB | - | 3 实例 |
| **监控栈** | 2 核 | 4GB | 20GB | 1 套 |
| **总计** | 12 核 | 16GB | 100GB | - |

**性能预估**:
- 并发连接: ~500
- QPS: ~1000
- 存储增长: ~1GB/月
- 成本: ~$100-200/月 (云服务器)

**配置示例**:
```yaml
# PostgreSQL
shared_buffers = 1GB
effective_cache_size = 3GB
max_connections = 100

# PgBouncer
max_client_conn = 200
default_pool_size = 10

# Redis
maxmemory = 1GB
maxmemory-policy = allkeys-lru
```

---

#### 2️⃣ 中型环境 (1000-10000 用户)

**适用场景**: 成长期产品、中小企业应用

| 组件 | CPU | 内存 | 磁盘 | 数量 |
|------|-----|------|------|------|
| **PostgreSQL** | 4 核 | 16GB | 200GB SSD | 1 主 + 2 从 |
| **etcd** | 2 核 | 2GB | 20GB | 3 节点 |
| **Redis** | 2 核 | 8GB | 20GB | 1 主 + 2 从 |
| **HAProxy** | 2 核 | 2GB | - | 2 实例 (HA) |
| **PgBouncer** | 2 核 | 2GB | - | 2 实例 (HA) |
| **Traefik** | 2 核 | 2GB | - | 2 实例 (HA) |
| **微服务** | 2 核 | 2GB | - | 6 实例 (2x3) |
| **监控栈** | 4 核 | 8GB | 100GB | 1 套 |
| **总计** | 36 核 | 64GB | 400GB | - |

**性能预估**:
- 并发连接: ~5000
- QPS: ~10000
- 存储增长: ~10GB/月
- 成本: ~$500-800/月

**配置示例**:
```yaml
# PostgreSQL
shared_buffers = 4GB
effective_cache_size = 12GB
max_connections = 200
work_mem = 16MB

# PgBouncer
max_client_conn = 1000
default_pool_size = 20
reserve_pool_size = 5

# Redis
maxmemory = 6GB
maxmemory-policy = volatile-lru
```

---

#### 3️⃣ 大型环境 (10000-100000 用户)

**适用场景**: 成熟产品、大型企业应用

| 组件 | CPU | 内存 | 磁盘 | 数量 |
|------|-----|------|------|------|
| **PostgreSQL** | 16 核 | 64GB | 1TB NVMe | 1 主 + 3 从 |
| **etcd** | 4 核 | 8GB | 100GB | 5 节点 |
| **Redis** | 8 核 | 32GB | 100GB | 3 主 + 6 从 (集群) |
| **HAProxy** | 4 核 | 8GB | - | 3 实例 (HA) |
| **PgBouncer** | 4 核 | 8GB | - | 3 实例 (HA) |
| **Traefik** | 4 核 | 8GB | - | 3 实例 (HA) |
| **微服务** | 4 核 | 8GB | - | 12 实例 (4x3) |
| **监控栈** | 8 核 | 32GB | 500GB | 1 套 |
| **总计** | 104 核 | 256GB | 2TB | - |

**性能预估**:
- 并发连接: ~50000
- QPS: ~100000
- 存储增长: ~100GB/月
- 成本: ~$3000-5000/月

**配置示例**:
```yaml
# PostgreSQL
shared_buffers = 16GB
effective_cache_size = 48GB
max_connections = 500
work_mem = 32MB
maintenance_work_mem = 2GB
wal_buffers = 16MB

# PgBouncer
max_client_conn = 10000
default_pool_size = 50
reserve_pool_size = 10
max_db_connections = 200

# Redis Cluster
cluster-enabled = yes
maxmemory = 28GB
maxmemory-policy = allkeys-lru
```

---

#### 4️⃣ 超大型环境 (100000+ 用户)

**适用场景**: 超大规模互联网应用

| 组件 | CPU | 内存 | 磁盘 | 数量 |
|------|-----|------|------|------|
| **PostgreSQL** | 32 核 | 256GB | 4TB NVMe | 1 主 + 5 从 + 分库分表 |
| **etcd** | 8 核 | 16GB | 200GB | 7 节点 (多数据中心) |
| **Redis** | 16 核 | 128GB | 500GB | 6 分片 + 12 从 |
| **HAProxy** | 8 核 | 16GB | - | 5 实例 (多 AZ) |
| **PgBouncer** | 8 核 | 16GB | - | 5 实例 (多 AZ) |
| **Traefik** | 8 核 | 16GB | - | 5 实例 (多 AZ) |
| **微服务** | 8 核 | 16GB | - | 30 实例 (10x3) |
| **监控栈** | 16 核 | 64GB | 2TB | 集群部署 |
| **总计** | 256+ 核 | 1TB+ | 10TB+ | - |

**性能预估**:
- 并发连接: ~500000+
- QPS: ~1000000+
- 存储增长: ~1TB/月
- 成本: ~$20000+/月

**架构升级**:
- 引入读写分离中间件 (Citus / Sharding-Sphere)
- 分库分表 (水平分片)
- 多数据中心部署
- CDN 加速静态资源
- 消息队列 (Kafka / RabbitMQ)

---

### 存储增长预估

| 数据类型 | 每用户 | 1000 用户 | 10000 用户 | 100000 用户 |
|---------|--------|----------|-----------|------------|
| **用户表** | 1KB | 1MB | 10MB | 100MB |
| **认证表** | 2KB | 2MB | 20MB | 200MB |
| **会话表** | 5KB | 5MB | 50MB | 500MB |
| **日志表** | 100KB/月 | 100MB/月 | 1GB/月 | 10GB/月 |
| **WAL 归档** | - | 500MB/月 | 5GB/月 | 50GB/月 |
| **总计** | - | ~600MB/月 | ~6GB/月 | ~60GB/月 |

**磁盘容量规划**:
```
建议容量 = 当前数据 × 3 (预留增长空间) + 备份空间

示例 (10000 用户):
  当前数据: 80MB
  预留空间: 240MB
  备份空间: 30GB (全量) + 5GB/月 (WAL)
  总计: ~50GB

推荐磁盘: 200GB SSD
```

---

## 🚀 扩展性设计

### 水平扩展 (Scale Out)

#### 1️⃣ 应用层扩展

**无状态服务**:
```yaml
# 所有微服务设计为无状态
# Session 存储在 Redis
# 可任意增减实例数量

扩展步骤:
  1. 增加服务实例
  2. Traefik 自动发现
  3. 负载均衡自动分流

示例 (User Service):
  初始: 1 实例 (处理 1000 QPS)
  扩展: 5 实例 (处理 5000 QPS)
  限制: 受数据库连接数限制
```

**连接数计算**:
```
单个服务实例连接数 = default_pool_size (PgBouncer)
总连接数 = 服务实例数 × default_pool_size

示例:
  10 个微服务实例 × 20 连接 = 200 个数据库连接
  PostgreSQL max_connections = 300 (预留 100 给管理)
```

---

#### 2️⃣ 数据库读扩展

**增加从库数量**:
```yaml
# 当前架构: 1 主 + 2 从
# 扩展方案: 1 主 + N 从 (N ≤ 10)

步骤:
  1. 启动新的 Replica 节点
  2. Patroni 自动加入集群
  3. HAProxy 自动添加到读负载池

性能提升:
  2 从库 → 读 QPS ~6000
  5 从库 → 读 QPS ~15000
  10 从库 → 读 QPS ~30000

限制:
  - 主库写入性能成为瓶颈
  - 复制延迟增加
  - 网络带宽消耗
```

**复制延迟优化**:
```sql
-- 监控复制延迟
SELECT
  client_addr,
  state,
  sync_state,
  replay_lag
FROM pg_stat_replication;

-- 优化参数
wal_compression = on          # 减少网络传输
max_wal_senders = 10          # 支持更多从库
max_replication_slots = 10    # 复制槽
```

---

#### 3️⃣ Redis 集群扩展

**Redis Cluster (分片)**:
```yaml
# 当前: 1 主 + 2 从 (单实例)
# 扩展: 3 分片 × 2 副本 = 6 节点

架构:
  Master1 (slot 0-5460)    + Replica1
  Master2 (slot 5461-10922) + Replica2
  Master3 (slot 10923-16383) + Replica3

优势:
  - 内存扩展: 3 × 单机容量
  - 读写扩展: 3 倍性能
  - 高可用: 任意 Master 故障自动切换

配置:
  cluster-enabled yes
  cluster-node-timeout 5000
  cluster-replica-validity-factor 0
```

---

#### 4️⃣ 分库分表 (Sharding)

**垂直分库**:
```
# 按业务模块拆分数据库
┌─────────────┐  ┌─────────────┐  ┌─────────────┐
│   User DB   │  │   Auth DB   │  │  Order DB   │
│ (用户数据)  │  │ (认证数据)  │  │ (订单数据)  │
└─────────────┘  └─────────────┘  └─────────────┘

优势:
  - 业务隔离
  - 降低单库压力
  - 独立扩展

实施:
  1. 修改 Drizzle 配置支持多数据源
  2. 服务层按业务路由数据库
  3. 分布式事务处理 (Saga / 2PC)
```

**水平分表**:
```sql
-- 示例: 按用户 ID 分表
user_0  (id % 4 = 0)
user_1  (id % 4 = 1)
user_2  (id % 4 = 2)
user_3  (id % 4 = 3)

-- 路由逻辑
function getTableName(userId) {
  return `user_${userId % 4}`;
}

优势:
  - 单表数据量减小
  - 查询性能提升
  - 索引大小可控

挑战:
  - 跨分片查询
  - 全局唯一 ID
  - 数据迁移
```

---

### 垂直扩展 (Scale Up)

#### 1️⃣ PostgreSQL 性能提升

**硬件升级路径**:
```
Stage 1 (初始):
  4 核 CPU + 16GB RAM + 200GB SSD
  → 处理 ~5000 QPS

Stage 2 (升级):
  8 核 CPU + 32GB RAM + 500GB NVMe
  → 处理 ~15000 QPS
  → 调整参数:
     shared_buffers = 8GB
     effective_cache_size = 24GB

Stage 3 (高级):
  16 核 CPU + 64GB RAM + 1TB NVMe
  → 处理 ~30000 QPS
  → 启用并行查询:
     max_parallel_workers = 8
     max_parallel_workers_per_gather = 4

Stage 4 (极致):
  32 核 CPU + 128GB RAM + 2TB NVMe RAID10
  → 处理 ~50000+ QPS
  → 启用 JIT 编译:
     jit = on
```

**参数调优**:
```ini
# 基础配置 (16GB RAM)
shared_buffers = 4GB              # 25% RAM
effective_cache_size = 12GB       # 75% RAM
work_mem = 16MB                   # shared_buffers / max_connections
maintenance_work_mem = 1GB        # 用于 VACUUM, CREATE INDEX

# 写入优化
wal_buffers = 16MB
checkpoint_completion_target = 0.9
max_wal_size = 4GB
min_wal_size = 1GB

# 并行查询 (8 核)
max_parallel_workers = 8
max_parallel_workers_per_gather = 4
max_worker_processes = 8

# JIT 编译 (加速复杂查询)
jit = on
jit_above_cost = 100000
```

---

#### 2️⃣ Redis 内存优化

**内存使用监控**:
```bash
# 查看内存使用
redis-cli INFO memory

# 关键指标
used_memory_human: 2.5G          # 实际使用
maxmemory_human: 4G              # 最大限制
mem_fragmentation_ratio: 1.2    # 碎片率 (理想 <1.5)
```

**优化策略**:
```ini
# 驱逐策略
maxmemory-policy = allkeys-lru   # LRU 算法驱逐

# 内存优化
hash-max-ziplist-entries = 512   # 哈希压缩
hash-max-ziplist-value = 64
list-max-ziplist-size = -2       # 列表压缩
set-max-intset-entries = 512     # 整数集合

# 持久化优化 (减少内存 fork 开销)
save ""                          # 禁用 RDB (仅依赖 AOF)
appendonly yes
appendfsync everysec
```

---

## 📈 架构演进路径

### Phase 1: 单体应用 (MVP 阶段)

```
┌─────────────────┐
│  Elysia App     │  ← 当前状态
│  ├─ Auth        │
│  ├─ User        │
│  └─ Business    │
└────────┬────────┘
         │
┌────────▼────────┐
│  PostgreSQL     │
│  (单实例)       │
└─────────────────┘

特点:
  ✅ 部署简单
  ✅ 开发快速
  ❌ 无高可用
  ❌ 扩展受限
```

**适用场景**:
- 用户 < 100
- 开发/测试环境
- 快速验证想法

---

### Phase 2: 主从复制 (当前架构)

```
                ┌─────────────────┐
                │  Elysia App     │
                └────────┬────────┘
                         │
        ┌────────────────┼────────────────┐
        │                │                │
┌───────▼──────┐  ┌──────▼──────┐  ┌──────▼──────┐
│ PostgreSQL   │  │ PostgreSQL  │  │ PostgreSQL  │
│  Primary     │─►│  Replica1   │  │  Replica2   │
└──────────────┘  └─────────────┘  └─────────────┘
        │
┌───────▼──────┐
│   Patroni    │
│   + etcd     │
└──────────────┘

新增:
  ✅ 自动故障转移
  ✅ 读写分离
  ✅ 数据冗余
  ⚠️ 仍为单体应用
```

**适用场景**:
- 用户 1000-10000
- 生产环境初期
- 需要高可用

---

### Phase 3: 微服务拆分 (目标架构)

```
        ┌─────────────┐
        │   Traefik   │
        └──────┬──────┘
               │
    ┌──────────┼──────────┐
    ▼          ▼          ▼
┌────────┐ ┌────────┐ ┌────────┐
│Gateway │ │  Auth  │ │  User  │
└───┬────┘ └───┬────┘ └───┬────┘
    │          │          │
    └──────────┼──────────┘
               │
    ┌──────────┼──────────┐
    ▼          ▼          ▼
┌─────────┐ ┌─────────┐ ┌─────────┐
│ PgBouncer│ │ Redis   │ │ MinIO   │
└─────────┘ └─────────┘ └─────────┘

新增:
  ✅ 服务隔离
  ✅ 独立扩展
  ✅ 故障隔离
  ✅ 技术栈灵活
```

**适用场景**:
- 用户 10000-100000
- 多团队协作
- 快速迭代

---

### Phase 4: 分库分表 (大规模)

```
        ┌─────────────┐
        │   Traefik   │
        └──────┬──────┘
               │
    ┌──────────┼──────────┐
    ▼          ▼          ▼
┌────────┐ ┌────────┐ ┌────────┐
│Gateway │ │  Auth  │ │  User  │
└───┬────┘ └───┬────┘ └───┬────┘
    │          │          │
    └──────────┼──────────┘
               │
    ┌──────────┴──────────┐
    │ Sharding Middleware │  ← 新增分片中间件
    └──────────┬──────────┘
               │
    ┌──────────┼──────────┐
    ▼          ▼          ▼
┌─────────┐ ┌─────────┐ ┌─────────┐
│  DB-1   │ │  DB-2   │ │  DB-3   │  ← 水平分片
└─────────┘ └─────────┘ └─────────┘

新增:
  ✅ 突破单库瓶颈
  ✅ 线性扩展
  ⚠️ 复杂度增加
  ⚠️ 跨分片查询困难
```

**适用场景**:
- 用户 100000+
- 数据量 TB 级
- 超高并发

---

### Phase 5: 多区域部署 (全球化)

```
┌──────────────────────────────────────────────────────────┐
│                    全球负载均衡 (DNS)                     │
└────────────┬────────────────────────┬────────────────────┘
             │                        │
    ┌────────▼────────┐      ┌────────▼────────┐
    │  US-WEST 区域   │      │  ASIA 区域      │
    │  - 微服务集群   │      │  - 微服务集群   │
    │  - PG 主库      │      │  - PG 只读副本  │
    │  - Redis 集群   │      │  - Redis 集群   │
    └─────────────────┘      └─────────────────┘

新增:
  ✅ 全球低延迟
  ✅ 地理冗余
  ✅ 合规性 (数据本地化)
  ⚠️ 跨区域复制延迟
  ⚠️ 复杂度极高
```

**适用场景**:
- 全球用户
- 低延迟要求
- 监管合规

---

## ⚡ 性能优化策略

### 数据库层优化

#### 1️⃣ 索引优化

```sql
-- 1. 分析慢查询
SELECT
  calls,
  total_exec_time,
  mean_exec_time,
  query
FROM pg_stat_statements
ORDER BY mean_exec_time DESC
LIMIT 10;

-- 2. 查看索引使用率
SELECT
  schemaname,
  tablename,
  indexname,
  idx_scan,
  idx_tup_read,
  idx_tup_fetch
FROM pg_stat_user_indexes
ORDER BY idx_scan ASC;

-- 3. 创建合适的索引
-- 单列索引
CREATE INDEX idx_user_email ON users(email);

-- 复合索引 (注意顺序)
CREATE INDEX idx_user_status_created ON users(status, created_at);

-- 部分索引 (节省空间)
CREATE INDEX idx_user_active ON users(id) WHERE status = 'active';

-- 表达式索引
CREATE INDEX idx_user_lower_email ON users(LOWER(email));
```

**索引策略**:
```
高频查询字段:
  ✅ WHERE 条件
  ✅ JOIN 条件
  ✅ ORDER BY 字段
  ⚠️ 频繁更新的字段 (索引维护成本高)

索引类型选择:
  - B-Tree (默认): 范围查询、排序
  - Hash: 等值查询 (=)
  - GIN: 全文搜索、JSONB
  - GiST: 地理信息、范围类型
```

---

#### 2️⃣ 查询优化

```sql
-- 1. 使用 EXPLAIN ANALYZE 分析查询计划
EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
SELECT u.*, p.name as profile_name
FROM users u
LEFT JOIN profiles p ON u.id = p.user_id
WHERE u.status = 'active'
ORDER BY u.created_at DESC
LIMIT 10;

-- 2. 避免 SELECT *
-- ❌ 不推荐
SELECT * FROM users;

-- ✅ 推荐
SELECT id, email, name FROM users;

-- 3. 批量操作
-- ❌ 不推荐 (N+1 查询)
for user in users:
  profile = db.query("SELECT * FROM profiles WHERE user_id = ?", user.id)

-- ✅ 推荐 (一次查询)
profiles = db.query("SELECT * FROM profiles WHERE user_id IN (?)", user_ids)

-- 4. 使用 JOIN 替代子查询
-- ❌ 不推荐
SELECT * FROM users
WHERE id IN (SELECT user_id FROM orders WHERE total > 100);

-- ✅ 推荐
SELECT DISTINCT u.*
FROM users u
INNER JOIN orders o ON u.id = o.user_id
WHERE o.total > 100;
```

---

#### 3️⃣ 连接池调优

```ini
# PgBouncer 配置
[pgbouncer]
# 连接池模式 (推荐 transaction)
pool_mode = transaction

# 连接数计算
# max_client_conn = 预期并发客户端数
# default_pool_size = PostgreSQL max_connections / 数据库数量
# reserve_pool_size = default_pool_size * 0.2

max_client_conn = 1000
default_pool_size = 20
reserve_pool_size = 5

# 超时配置
server_idle_timeout = 600        # 空闲连接超时 (10分钟)
server_lifetime = 3600           # 连接最大生命周期 (1小时)
server_connect_timeout = 15      # 连接超时
query_timeout = 60               # 查询超时

# 日志
log_connections = 1
log_disconnections = 1
log_pooler_errors = 1
```

**连接数监控**:
```sql
-- 查看当前连接数
SELECT
  count(*),
  state,
  application_name
FROM pg_stat_activity
GROUP BY state, application_name;

-- 查看连接池状态
psql -h localhost -p 6432 -U postgres -d pgbouncer -c "SHOW POOLS;"
```

---

### 缓存层优化

#### 1️⃣ Redis 缓存策略

```typescript
// 1. Cache-Aside 模式
async function getUser(userId: string) {
  // 先查缓存
  const cached = await redis.get(`user:${userId}`);
  if (cached) {
    return JSON.parse(cached);
  }

  // 缓存 Miss, 查数据库
  const user = await db.query("SELECT * FROM users WHERE id = ?", userId);

  // 写回缓存 (TTL 1小时)
  await redis.setex(`user:${userId}`, 3600, JSON.stringify(user));

  return user;
}

// 2. Write-Through 模式
async function updateUser(userId: string, data: any) {
  // 同时更新 DB + Cache
  await db.query("UPDATE users SET ? WHERE id = ?", [data, userId]);
  await redis.setex(`user:${userId}`, 3600, JSON.stringify(data));
}

// 3. 缓存失效
async function deleteUser(userId: string) {
  await db.query("DELETE FROM users WHERE id = ?", userId);
  await redis.del(`user:${userId}`);  // 删除缓存
}
```

**缓存 TTL 策略**:
```
热数据 (高频访问):
  - 用户信息: 1 小时
  - Session: 24 小时
  - 配置: 1 天

温数据 (中频访问):
  - 统计数据: 10 分钟
  - 列表页: 5 分钟

冷数据 (低频访问):
  - 历史记录: 不缓存
  - 实时数据: 不缓存
```

---

#### 2️⃣ 避免缓存穿透/击穿/雪崩

```typescript
// 1. 缓存穿透 (查询不存在的数据)
// 解决: 布隆过滤器 + 缓存空值
async function getUserSafe(userId: string) {
  // 布隆过滤器检查
  if (!bloomFilter.contains(userId)) {
    return null;  // 不存在
  }

  const cached = await redis.get(`user:${userId}`);
  if (cached === "null") {
    return null;  // 缓存的空值
  }
  if (cached) {
    return JSON.parse(cached);
  }

  const user = await db.query("SELECT * FROM users WHERE id = ?", userId);
  if (!user) {
    // 缓存空值 (TTL 5分钟)
    await redis.setex(`user:${userId}`, 300, "null");
    return null;
  }

  await redis.setex(`user:${userId}`, 3600, JSON.stringify(user));
  return user;
}

// 2. 缓存击穿 (热 key 过期瞬间大量请求)
// 解决: 互斥锁
async function getUserWithLock(userId: string) {
  const cached = await redis.get(`user:${userId}`);
  if (cached) return JSON.parse(cached);

  // 尝试获取锁
  const lockKey = `lock:user:${userId}`;
  const locked = await redis.set(lockKey, "1", "EX", 10, "NX");

  if (locked) {
    try {
      // 加锁成功, 查询数据库
      const user = await db.query("SELECT * FROM users WHERE id = ?", userId);
      await redis.setex(`user:${userId}`, 3600, JSON.stringify(user));
      return user;
    } finally {
      await redis.del(lockKey);
    }
  } else {
    // 加锁失败, 等待重试
    await sleep(50);
    return getUserWithLock(userId);
  }
}

// 3. 缓存雪崩 (大量 key 同时过期)
// 解决: TTL 加随机值
async function setUserCache(userId: string, user: any) {
  const ttl = 3600 + Math.floor(Math.random() * 300);  // 3600-3900秒
  await redis.setex(`user:${userId}`, ttl, JSON.stringify(user));
}
```

---

### 应用层优化

#### 1️⃣ 异步处理

```typescript
// 1. 使用消息队列处理耗时任务
import { BullMQ } from 'bullmq';

const emailQueue = new BullMQ('email', {
  connection: { host: 'redis', port: 6379 }
});

// 发送欢迎邮件 (异步)
app.post('/register', async (req) => {
  const user = await createUser(req.body);

  // 加入队列 (立即返回)
  await emailQueue.add('welcome', {
    email: user.email,
    name: user.name
  });

  return { success: true, userId: user.id };
});

// 2. 批量操作
// ❌ 不推荐
for (const userId of userIds) {
  await sendEmail(userId);  // N 次网络调用
}

// ✅ 推荐
await Promise.all(userIds.map(id => sendEmail(id)));  // 并行
```

---

#### 2️⃣ 分页优化

```typescript
// ❌ 不推荐 (OFFSET 性能差)
app.get('/users', async (req) => {
  const page = req.query.page || 1;
  const limit = 20;
  const offset = (page - 1) * limit;

  const users = await db.query(
    "SELECT * FROM users ORDER BY id OFFSET ? LIMIT ?",
    [offset, limit]
  );
  // 当 offset 很大时 (如 10000), 需要扫描 10000 行

  return users;
});

// ✅ 推荐 (游标分页)
app.get('/users', async (req) => {
  const lastId = req.query.lastId || 0;
  const limit = 20;

  const users = await db.query(
    "SELECT * FROM users WHERE id > ? ORDER BY id LIMIT ?",
    [lastId, limit]
  );
  // 使用索引, 性能稳定

  return {
    users,
    nextCursor: users[users.length - 1]?.id
  };
});
```

---

## 🔒 安全架构设计

### 网络安全

#### 1️⃣ TLS/SSL 加密

```yaml
# Traefik 配置
entryPoints:
  web:
    address: ":80"
    http:
      redirections:
        entryPoint:
          to: websecure        # 强制 HTTPS
          scheme: https

  websecure:
    address: ":443"
    http:
      tls:
        certResolver: letsencrypt
        domains:
          - main: example.com
            sans:
              - "*.example.com"

certificatesResolvers:
  letsencrypt:
    acme:
      email: admin@example.com
      storage: /letsencrypt/acme.json
      httpChallenge:
        entryPoint: web
```

**TLS 最佳实践**:
```
✅ 使用 TLS 1.3 (禁用 1.0/1.1)
✅ 强加密套件 (AES-256-GCM)
✅ HSTS (强制 HTTPS)
✅ 证书自动续期
✅ OCSP Stapling (性能优化)
```

---

#### 2️⃣ 数据库安全

```yaml
# PostgreSQL 安全配置
# pg_hba.conf
hostssl  all  all  0.0.0.0/0  scram-sha-256  # 仅允许 SSL 连接

# postgresql.conf
ssl = on
ssl_cert_file = '/etc/ssl/certs/server.crt'
ssl_key_file = '/etc/ssl/private/server.key'
ssl_ca_file = '/etc/ssl/certs/ca.crt'

# 密码策略
password_encryption = scram-sha-256  # SHA-256 加密
```

**访问控制**:
```sql
-- 1. 最小权限原则
-- 应用用户 (仅数据操作)
CREATE USER app_user WITH PASSWORD 'strong_password';
GRANT CONNECT ON DATABASE repair TO app_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_user;

-- 只读用户 (分析查询)
CREATE USER readonly_user WITH PASSWORD 'strong_password';
GRANT CONNECT ON DATABASE repair TO readonly_user;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO readonly_user;

-- 2. 行级安全 (RLS)
ALTER TABLE users ENABLE ROW LEVEL SECURITY;

CREATE POLICY user_isolation ON users
  FOR ALL
  USING (id = current_user_id());  -- 用户只能访问自己的数据
```

---

#### 3️⃣ 应用安全

```typescript
// 1. 输入验证
import { t } from 'elysia';

app.post('/users', {
  body: t.Object({
    email: t.String({ format: 'email' }),
    password: t.String({ minLength: 8, maxLength: 128 }),
    name: t.String({ minLength: 1, maxLength: 100 })
  })
}, async ({ body }) => {
  // TypeBox 自动验证
  const user = await createUser(body);
  return user;
});

// 2. SQL 注入防护 (使用参数化查询)
// ❌ 危险
const userId = req.params.id;
const user = await db.query(`SELECT * FROM users WHERE id = ${userId}`);

// ✅ 安全
const user = await db.query("SELECT * FROM users WHERE id = ?", [userId]);

// 3. XSS 防护
app.use((req, res, next) => {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('X-XSS-Protection', '1; mode=block');
  res.setHeader('Content-Security-Policy', "default-src 'self'");
  next();
});

// 4. 限流
import rateLimit from 'elysia-rate-limit';

app.use(rateLimit({
  duration: 60000,    // 1 分钟
  max: 100,           // 最多 100 次请求
  errorResponse: {
    error: 'Too many requests'
  }
}));
```

---

### 敏感数据保护

```typescript
// 1. 密码加密
import { hash, verify } from '@node-rs/argon2';

async function hashPassword(password: string) {
  return await hash(password, {
    memoryCost: 19456,
    timeCost: 2,
    parallelism: 1
  });
}

async function verifyPassword(hash: string, password: string) {
  return await verify(hash, password);
}

// 2. 数据脱敏
function maskEmail(email: string) {
  const [name, domain] = email.split('@');
  return `${name[0]}***@${domain}`;
}

function maskPhone(phone: string) {
  return phone.replace(/(\d{3})\d{4}(\d{4})/, '$1****$2');
}

// 3. 字段加密 (PII 数据)
import crypto from 'crypto';

const algorithm = 'aes-256-gcm';
const secretKey = process.env.ENCRYPTION_KEY; // 32 字节

function encrypt(text: string) {
  const iv = crypto.randomBytes(16);
  const cipher = crypto.createCipheriv(algorithm, secretKey, iv);
  const encrypted = Buffer.concat([cipher.update(text, 'utf8'), cipher.final()]);
  const authTag = cipher.getAuthTag();

  return {
    iv: iv.toString('hex'),
    data: encrypted.toString('hex'),
    authTag: authTag.toString('hex')
  };
}

function decrypt(encrypted: any) {
  const decipher = crypto.createDecipheriv(
    algorithm,
    secretKey,
    Buffer.from(encrypted.iv, 'hex')
  );
  decipher.setAuthTag(Buffer.from(encrypted.authTag, 'hex'));

  const decrypted = Buffer.concat([
    decipher.update(Buffer.from(encrypted.data, 'hex')),
    decipher.final()
  ]);

  return decrypted.toString('utf8');
}
```

---

## 🌐 网络拓扑设计

### 端口分配表

| 服务 | 内部端口 | 外部端口 | 协议 | 说明 |
|------|---------|---------|------|------|
| **Traefik** | 80, 443 | 80, 443 | HTTP/HTTPS | API 网关 |
| **Traefik Dashboard** | 8080 | 8080 | HTTP | 管理面板 |
| **Gateway Service** | 3000 | - | HTTP | 内部服务 |
| **Auth Service** | 3001 | - | HTTP | 内部服务 |
| **User Service** | 3002 | - | HTTP | 内部服务 |
| **PostgreSQL Primary** | 5432 | 5432 | TCP | 主库 (直连) |
| **PostgreSQL Replica1** | 5432 | 5433 | TCP | 从库1 |
| **PostgreSQL Replica2** | 5432 | 5434 | TCP | 从库2 |
| **HAProxy** | 5000, 7433 | 5000, 7433 | TCP | 负载均衡 |
| **HAProxy Stats** | 7000 | 7000 | HTTP | 统计面板 |
| **PgBouncer** | 6432 | 6432 | TCP | 连接池 |
| **etcd (Client)** | 2379 | 2379 | HTTP | KV 访问 |
| **etcd (Peer)** | 2380 | - | HTTP | 集群通信 |
| **Redis Master** | 6379 | 6379 | TCP | 主缓存 |
| **Redis Replica** | 6379 | 6380, 6381 | TCP | 从缓存 |
| **MinIO** | 9000 | 9000 | HTTP | S3 API |
| **MinIO Console** | 9001 | 9001 | HTTP | Web UI |
| **Prometheus** | 9090 | 9090 | HTTP | 指标采集 |
| **Grafana** | 3000 | 3030 | HTTP | 可视化 |
| **postgres_exporter** | 9187 | - | HTTP | PG 指标 |
| **redis_exporter** | 9121 | - | HTTP | Redis 指标 |
| **node_exporter** | 9100 | - | HTTP | 系统指标 |

---

### 防火墙规则

```bash
# 1. 仅开放必要端口
sudo ufw allow 80/tcp      # HTTP
sudo ufw allow 443/tcp     # HTTPS
sudo ufw allow 22/tcp      # SSH (管理)

# 2. 内部服务仅本地访问
sudo ufw deny 5432/tcp     # PostgreSQL (仅内网)
sudo ufw deny 6379/tcp     # Redis (仅内网)
sudo ufw deny 2379/tcp     # etcd (仅内网)

# 3. 监控面板仅特定 IP
sudo ufw allow from 10.0.0.0/8 to any port 3030  # Grafana
sudo ufw allow from 10.0.0.0/8 to any port 9090  # Prometheus

# 4. 启用防火墙
sudo ufw enable
```

---

## 📊 数据流分析

### 读请求流程

```
1. 客户端请求
   │
   ▼
2. Traefik (HTTPS 终止, 路由匹配)
   │
   ▼
3. 微服务 (User Service)
   │
   ├─► Redis (缓存查询)
   │   └─► Cache Hit → 返回
   │
   └─► Cache Miss
       │
       ▼
4. PgBouncer (连接池复用)
   │
   ▼
5. HAProxy (读负载均衡)
   │
   ├─► Replica1 (50% 流量)
   └─► Replica2 (50% 流量)
   │
   ▼
6. PostgreSQL (执行查询)
   │
   ▼
7. 返回数据
   │
   ├─► 写入 Redis 缓存
   └─► 返回客户端

延迟分析:
  - Traefik: ~1ms
  - 服务处理: ~5ms
  - Redis 查询: ~1ms (Hit)
  - PgBouncer: ~0.1ms
  - HAProxy: ~0.5ms
  - PostgreSQL: ~10ms
  - 总计: ~17.6ms (Cache Miss)
  - 总计: ~7ms (Cache Hit)
```

---

### 写请求流程

```
1. 客户端请求
   │
   ▼
2. Traefik (HTTPS 终止, 路由匹配)
   │
   ▼
3. 微服务 (User Service)
   │
   ▼
4. PgBouncer (连接池复用)
   │
   ▼
5. HAProxy (写路由 → Primary)
   │
   ▼
6. PostgreSQL Primary (执行写入)
   │
   ├─► WAL 日志写入
   ├─► 同步复制到 Replica1 (可选)
   └─► 异步复制到 Replica2
   │
   ▼
7. 删除 Redis 缓存 (Cache Invalidation)
   │
   ▼
8. 返回客户端

延迟分析:
  - Traefik: ~1ms
  - 服务处理: ~5ms
  - PgBouncer: ~0.1ms
  - HAProxy: ~0.5ms
  - PostgreSQL: ~15ms (写入 + 同步复制)
  - Redis 删除: ~1ms
  - 总计: ~22.6ms
```

---

### 故障转移流程

```
1. Patroni 健康检查失败 (Primary 节点)
   │
   ▼
2. Patroni 更新 etcd (标记 Primary 为 DOWN)
   │
   ▼
3. Leader 选举
   │
   ├─ 检查 Replica1 (最新 LSN)
   ├─ 检查 Replica2 (较旧 LSN)
   └─ 选择 Replica1 为新 Primary
   │
   ▼
4. Patroni 提升 Replica1
   │
   ├─ 执行 pg_promote()
   ├─ 更新 etcd (新 Primary 信息)
   └─ 通知其他节点
   │
   ▼
5. HAProxy 检测到后端变化
   │
   ├─ 移除旧 Primary
   └─ 添加新 Primary
   │
   ▼
6. 服务恢复 (写入路由到新 Primary)

时间线:
  - 健康检查失败: T+0s
  - etcd 更新: T+1s
  - Leader 选举: T+5s
  - 提升新 Primary: T+10s
  - HAProxy 更新: T+15s
  - 服务完全恢复: T+20s

数据丢失:
  - 同步复制: 零丢失
  - 异步复制: 最多 1-2 个事务
```

---

## ⚠️ 故障域分析

### 单点故障 (SPOF) 识别

| 组件 | 是否 SPOF | 影响范围 | 缓解措施 |
|------|----------|---------|---------|
| **Traefik** | ❌ 是 | 全部服务不可用 | 多实例 + Keepalived (VIP) |
| **PgBouncer** | ❌ 是 | 数据库连接失败 | 多实例 + HAProxy 前置 |
| **HAProxy** | ❌ 是 | 数据库不可用 | 多实例 + Keepalived |
| **PostgreSQL Primary** | ✅ 否 | Patroni 自动故障转移 | 1 主 + 2 从 |
| **etcd 单节点** | ✅ 否 | 3 节点集群 (Quorum) | 5 节点 (生产环境) |
| **Redis Master** | ⚠️ 部分 | 缓存不可用 | Redis Sentinel (自动切换) |
| **MinIO** | ❌ 是 | 备份不可用 | MinIO 集群模式 (4+ 节点) |

---

### 故障场景分析

#### 场景 1: PostgreSQL Primary 宕机

```
初始状态:
  Primary (正常) ← 所有写入
  Replica1 (正常)
  Replica2 (正常)

故障发生:
  Primary (DOWN) ✗

故障检测:
  T+0s  Patroni 健康检查失败
  T+1s  etcd 标记 Primary = DOWN

自动恢复:
  T+5s  Patroni 选举 Replica1 为新 Primary
  T+10s Replica1 提升完成
  T+15s HAProxy 更新后端
  T+20s 服务恢复正常

影响:
  - 写入阻塞: 20 秒
  - 读取正常: 无影响 (从库继续服务)
  - 数据丢失: 0 (同步复制)

业务影响:
  - 用户感知: 部分写操作失败
  - 自动重试: 成功
  - SLA: 99.9% (20s / 86400s = 0.023%)
```

---

#### 场景 2: etcd 集群故障

```
初始状态:
  etcd1 (正常)
  etcd2 (正常)
  etcd3 (正常)

故障发生:
  etcd1 (DOWN) ✗

影响:
  - Quorum: 2/3 (仍可达成共识)
  - Patroni: 正常工作
  - 服务: 无影响

故障发生 (多节点):
  etcd1 (DOWN) ✗
  etcd2 (DOWN) ✗

影响:
  - Quorum: 1/3 (无法达成共识)
  - etcd: 只读模式
  - Patroni: 无法故障转移 (但当前 Primary 继续服务)
  - 服务: 正常 (但无高可用)

恢复:
  - 重启任意 1 个 etcd 节点
  - Quorum 恢复 (2/3)
  - 高可用恢复
```

---

#### 场景 3: 网络分区 (Split-Brain)

```
初始状态:
  Primary (AZ-1)
  Replica1 (AZ-1)
  Replica2 (AZ-2)  ← 网络隔离

故障发生:
  AZ-1 ↔ AZ-2 网络中断

Patroni 处理:
  1. Replica2 失去与 etcd 连接
  2. Replica2 无法获取分布式锁
  3. Replica2 自动降级 (不会自提升)
  4. Primary 继续服务 (持有锁)

结果:
  - 无脑裂风险 (etcd 分布式锁保证)
  - AZ-1 正常服务
  - AZ-2 只读模式

恢复:
  - 网络恢复
  - Replica2 重新同步 WAL
  - 集群恢复正常
```

---

#### 场景 4: Redis 主节点宕机

```
初始状态:
  Redis Master (正常)
  Redis Replica1 (正常)
  Redis Replica2 (正常)

故障发生:
  Redis Master (DOWN) ✗

无 Sentinel 情况:
  - 缓存不可用
  - 所有请求回源数据库
  - 数据库压力激增
  - 性能下降 70%+

有 Sentinel 情况:
  T+0s  Sentinel 检测 Master 宕机
  T+5s  Sentinel 投票选举 Replica1
  T+10s Replica1 提升为 Master
  T+15s 应用重新连接新 Master

影响:
  - 缓存中断: 15 秒
  - 数据丢失: 最后 1 秒的写入 (AOF)
  - 业务影响: 轻微性能抖动
```

---

## 💰 成本分析

### 云服务器成本 (AWS/阿里云)

#### 小型环境 (1000 用户)

| 资源 | 配置 | 单价 (月) | 数量 | 小计 |
|------|------|----------|------|------|
| EC2/ECS | 2C4G | $30 | 3 | $90 |
| RDS PostgreSQL | 2C8G | $50 | 3 | $150 |
| ElastiCache Redis | 2C4G | $40 | 2 | $80 |
| ELB | - | $20 | 1 | $20 |
| S3 存储 | 100GB | $2.3/100GB | 1 | $2.3 |
| 流量费 | 1TB | $90/TB | 1 | $90 |
| **总计** | - | - | - | **$432.3** |

**优化方案**:
- 使用预留实例 (省 30%)
- 关闭开发环境夜间实例
- 使用 S3 生命周期策略

---

#### 中型环境 (10000 用户)

| 资源 | 配置 | 单价 (月) | 数量 | 小计 |
|------|------|----------|------|------|
| EC2/ECS | 4C16G | $120 | 6 | $720 |
| RDS PostgreSQL | 8C32G | $300 | 3 | $900 |
| ElastiCache Redis | 4C16G | $150 | 3 | $450 |
| ELB | - | $20 | 2 | $40 |
| S3 存储 | 1TB | $23/TB | 1 | $23 |
| 流量费 | 10TB | $90/TB | 10 | $900 |
| **总计** | - | - | - | **$3033** |

---

### 自建服务器成本

#### 小型环境 (一次性投入)

| 硬件 | 配置 | 单价 | 数量 | 小计 |
|------|------|------|------|------|
| 服务器 | 8C32G 1TB SSD | $2000 | 3 | $6000 |
| 交换机 | 千兆 24 口 | $300 | 1 | $300 |
| UPS | 1500VA | $200 | 1 | $200 |
| **总计** | - | - | - | **$6500** |

**运营成本 (月)**:
- 电费: ~$100
- 带宽: $50 (100Mbps)
- 维护: $200
- **月成本**: $350

**ROI 分析**:
- 云服务: $432/月 × 12 = $5184/年
- 自建: $6500 + $350 × 12 = $10700 (第一年)
- 自建: $350 × 12 = $4200 (第二年起)
- **回本周期**: ~18 个月

---

## 📚 参考资源

### 官方文档

- [PostgreSQL 18 文档](https://www.postgresql.org/docs/18/)
- [Patroni GitHub](https://github.com/zalando/patroni)
- [etcd 文档](https://etcd.io/docs/)
- [HAProxy 配置指南](https://www.haproxy.org/download/2.9/doc/configuration.txt)
- [PgBouncer 文档](https://www.pgbouncer.org/)
- [Redis 文档](https://redis.io/docs/)
- [Traefik 文档](https://doc.traefik.io/traefik/)
- [WAL-G GitHub](https://github.com/wal-g/wal-g)

### 推荐阅读

- [《高性能 MySQL》](https://www.oreilly.com/library/view/high-performance-mysql/9781492080503/)
- [《数据密集型应用系统设计》](https://dataintensive.net/)
- [PostgreSQL 内核分析](https://postgresql.org/docs/16/internals.html)
- [微服务架构设计模式](https://microservices.io/patterns/)

---

## 🔚 总结

本架构设计文档详细阐述了 Repair 项目的生产级微服务架构，包括:

✅ **完整技术栈**: PostgreSQL + Patroni + etcd + HAProxy + PgBouncer + Redis + Traefik
✅ **高可用保障**: 自动故障转移 + 数据冗余 + 零单点故障
✅ **性能优化**: 读写分离 + 连接池 + 缓存 + 索引优化
✅ **安全加固**: TLS 加密 + 最小权限 + 数据脱敏 + 审计日志
✅ **可观测性**: Prometheus + Grafana + 日志聚合 + 链路追踪
✅ **扩展能力**: 水平扩展 + 垂直扩展 + 分库分表 + 多区域部署

**下一步**:
- 阅读 [基础设施配置](./02-infrastructure.md) 了解 Podman Compose 配置
- 阅读 [数据库集群配置](./03-database.md) 深入理解 PostgreSQL 设置
- 阅读 [部署流程](./11-deployment.md) 开始实际部署

---

**文档版本**: 2.0.0
**最后更新**: 2025-11-12
**维护者**: Repair 团队
