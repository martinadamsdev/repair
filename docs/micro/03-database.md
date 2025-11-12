# 03 - Database Configuration

> **PostgreSQL 数据库集群完整指南**
> 涵盖单机配置、一主两从架构、流复制、读写分离、性能优化、监控告警

---

## 目录

1. [PostgreSQL 概述](#1-postgresql-概述)
2. [单机配置详解](#2-单机配置详解)
3. [一主两从架构](#3-一主两从架构)
4. [流复制配置](#4-流复制配置)
5. [读写分离实现](#5-读写分离实现)
6. [性能优化](#6-性能优化)
7. [访问控制](#7-访问控制)
8. [参数调优](#8-参数调优)
9. [监控告警](#9-监控告警)
10. [备份恢复](#10-备份恢复)
11. [故障排查](#11-故障排查)
12. [最佳实践](#12-最佳实践)

---

## 1. PostgreSQL 概述

### 1.1 为什么选择 PostgreSQL

**核心优势**:

| 特性 | PostgreSQL | MySQL | MongoDB |
|------|------------|-------|---------|
| **ACID 事务** | 完整支持 | 支持 (InnoDB) | 有限支持 |
| **并发控制** | MVCC (无锁读) | MVCC + 表锁 | 文档锁 |
| **JSON 支持** | JSONB (索引+查询) | JSON (文本) | 原生 BSON |
| **全文搜索** | 内置 | 基础支持 | 文本索引 |
| **扩展性** | 丰富 (PostGIS, TimescaleDB) | 有限 | 有限 |
| **复杂查询** | 强大 (CTE, 窗口函数) | 支持 | 有限 |
| **开源协议** | PostgreSQL License | GPL | SSPL |

**适用场景**:
- OLTP (事务处理系统)
- 复杂查询和分析
- 地理空间数据 (PostGIS)
- 时序数据 (TimescaleDB)
- 多租户 SaaS 应用

### 1.2 版本选择

**当前配置**: PostgreSQL 18 Alpine

```yaml
services:
  postgres:
    image: postgres:18-alpine  # 最新稳定版
```

**版本对比**:

| 版本 | 发布时间 | 主要特性 | 生产推荐 |
|------|----------|----------|----------|
| **18** | 2024-09 | 性能优化, JSON 增强 | ✅ 最新稳定 |
| **17** | 2024-09 | 增量备份, 逻辑复制增强 | ✅ 长期支持 |
| **16** | 2023-09 | 逻辑复制改进, 并行查询优化 | ✅ 成熟稳定 |
| **15** | 2022-10 | MERGE 语句, 性能改进 | ⚠️ 即将过期 |

**Alpine vs Debian**:

```bash
# Alpine: 最小化镜像
postgres:18-alpine  # ~80MB

# Debian: 完整工具
postgres:18         # ~350MB

# 推荐: Alpine (生产环境), Debian (开发调试)
```

---

## 2. 单机配置详解

### 2.1 当前 Docker Compose 配置

```yaml
services:
  postgres:
    image: postgres:18-alpine
    container_name: postgres
    restart: unless-stopped

    environment:
      # 基础配置
      POSTGRES_USER: ${POSTGRES_USER:-postgres}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-postgres}
      POSTGRES_DB: ${POSTGRES_DB:-repair}

      # 初始化参数
      POSTGRES_INITDB_ARGS: "-E UTF8 --locale=C"

      # 时区
      TZ: Asia/Shanghai

    ports:
      - "${POSTGRES_PORT:-5432}:5432"

    volumes:
      - postgres_data:/var/lib/postgresql/data

    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${POSTGRES_USER:-postgres} -d ${POSTGRES_DB:-repair}"]
      interval: 10s
      timeout: 5s
      retries: 5
      start_period: 10s

    networks:
      - repair_network
```

### 2.2 环境变量详解

**核心变量**:

```bash
# .env
# ====================================
# PostgreSQL 配置
# ====================================

# 超级用户 (默认: postgres)
POSTGRES_USER=postgres

# 超级用户密码 (生产环境必须修改!)
POSTGRES_PASSWORD=your_secure_password_here

# 默认数据库名称
POSTGRES_DB=repair

# 端口映射
POSTGRES_PORT=5432

# ====================================
# 初始化参数
# ====================================

# 字符编码 UTF8, 语言环境 C (性能最佳)
POSTGRES_INITDB_ARGS="-E UTF8 --locale=C --data-checksums"
# --data-checksums: 启用数据校验和 (检测数据损坏)

# ====================================
# 性能参数 (通过 -c 传递)
# ====================================

# 共享缓冲区 (25% 系统内存)
POSTGRES_SHARED_BUFFERS=2GB

# 有效缓存大小 (50-75% 系统内存)
POSTGRES_EFFECTIVE_CACHE_SIZE=6GB

# 单次操作内存 (根据并发调整)
POSTGRES_WORK_MEM=64MB

# 维护操作内存 (VACUUM, CREATE INDEX)
POSTGRES_MAINTENANCE_WORK_MEM=512MB

# 最大连接数
POSTGRES_MAX_CONNECTIONS=200

# WAL 缓冲区
POSTGRES_WAL_BUFFERS=16MB

# ====================================
# 日志配置
# ====================================

# 日志目的地 (stderr, csvlog, syslog)
POSTGRES_LOGGING_COLLECTOR=on
POSTGRES_LOG_DESTINATION=stderr

# 慢查询日志 (单位: ms)
POSTGRES_LOG_MIN_DURATION_STATEMENT=1000

# 日志行前缀
POSTGRES_LOG_LINE_PREFIX=%t [%p]: [%l-1] user=%u,db=%d,app=%a,client=%h
```

**应用连接字符串**:

```bash
# 标准格式
DATABASE_URL=postgresql://${POSTGRES_USER}:${POSTGRES_PASSWORD}@postgres:5432/${POSTGRES_DB}

# 带连接池参数
DATABASE_URL=postgresql://postgres:password@postgres:5432/repair?pool_size=20&connect_timeout=10

# SSL 模式 (生产环境)
DATABASE_URL=postgresql://postgres:password@postgres:5432/repair?sslmode=require
```

### 2.3 目录结构

**数据目录 (/var/lib/postgresql/data)**:

```
data/
├── PG_VERSION              # 版本号文件 (18)
├── postgresql.conf         # 主配置文件
├── pg_hba.conf             # 访问控制配置
├── pg_ident.conf           # 用户映射配置
├── postmaster.pid          # 主进程 PID (运行时)
├── postmaster.opts         # 启动参数
├── base/                   # 数据库文件
│   ├── 1/                  # template1
│   ├── 5/                  # template0
│   └── 16384/              # repair 数据库
├── global/                 # 全局表 (pg_database, pg_authid)
├── pg_wal/                 # WAL 日志 (16MB 文件)
├── pg_stat/                # 统计信息
├── pg_stat_tmp/            # 临时统计文件
├── pg_tblspc/              # 表空间符号链接
├── pg_replslot/            # 复制槽
├── pg_logical/             # 逻辑复制
└── pg_snapshots/           # 快照文件
```

### 2.4 配置文件管理

**方式 1: 环境变量 (简单场景)**:

```yaml
services:
  postgres:
    environment:
      POSTGRES_SHARED_BUFFERS: 2GB
      POSTGRES_WORK_MEM: 64MB
```

**方式 2: 命令行参数**:

```yaml
services:
  postgres:
    command:
      - postgres
      - -c
      - shared_buffers=2GB
      - -c
      - work_mem=64MB
      - -c
      - max_connections=200
```

**方式 3: 挂载配置文件 (推荐)**:

```yaml
services:
  postgres:
    volumes:
      - ./config/postgresql.conf:/etc/postgresql/postgresql.conf:ro
      - ./config/pg_hba.conf:/etc/postgresql/pg_hba.conf:ro
    command: postgres -c config_file=/etc/postgresql/postgresql.conf
```

**生成默认配置**:

```bash
# 启动临时容器生成默认配置
podman run --rm postgres:18-alpine cat /usr/share/postgresql/postgresql.conf.sample > postgresql.conf

# 编辑后挂载
vim postgresql.conf
```

---

## 3. 一主两从架构

### 3.1 架构设计

**拓扑图**:

```
                    ┌─────────────────┐
                    │   Application   │
                    └────────┬────────┘
                             │
                ┌────────────┴────────────┐
                │                         │
         ┌──────▼──────┐          ┌──────▼──────┐
         │  Write      │          │  Read       │
         │  (Master)   │          │  (Standby)  │
         └──────┬──────┘          └─────────────┘
                │
        ┌───────┴───────┐
        │               │
┌───────▼──────┐ ┌──────▼───────┐
│   Standby 1  │ │  Standby 2   │
│  (Async)     │ │  (Sync)      │
└──────────────┘ └──────────────┘
```

**角色说明**:

| 角色 | 功能 | 读写 | 数据延迟 |
|------|------|------|----------|
| **Master** | 主节点 | 读写 | - |
| **Sync Standby** | 同步从库 | 只读 | 0 (同步) |
| **Async Standby** | 异步从库 | 只读 | < 1s |

### 3.2 Docker Compose 配置

```yaml
name: repair

services:
  # ====================================
  # 主节点 (Master)
  # ====================================
  postgres-master:
    image: postgres:18-alpine
    container_name: postgres-master
    restart: unless-stopped

    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}
      POSTGRES_DB: repair

      # 复制用户
      POSTGRES_REPLICATION_USER: replicator
      POSTGRES_REPLICATION_PASSWORD: ${REPLICATION_PASSWORD}

    ports:
      - "5432:5432"

    volumes:
      - postgres_master_data:/var/lib/postgresql/data
      - ./config/master/postgresql.conf:/etc/postgresql/postgresql.conf:ro
      - ./config/master/pg_hba.conf:/etc/postgresql/pg_hba.conf:ro
      - ./scripts/master-init.sh:/docker-entrypoint-initdb.d/master-init.sh:ro

    command: postgres -c config_file=/etc/postgresql/postgresql.conf

    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres"]
      interval: 10s
      timeout: 5s
      retries: 5

    networks:
      repair_db_network:
        ipv4_address: 172.21.0.10

  # ====================================
  # 从节点 1 (同步)
  # ====================================
  postgres-standby1:
    image: postgres:18-alpine
    container_name: postgres-standby1
    restart: unless-stopped

    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}
      PGDATA: /var/lib/postgresql/data

    ports:
      - "5433:5432"

    volumes:
      - postgres_standby1_data:/var/lib/postgresql/data
      - ./scripts/standby-init.sh:/docker-entrypoint-initdb.d/standby-init.sh:ro

    depends_on:
      postgres-master:
        condition: service_healthy

    networks:
      repair_db_network:
        ipv4_address: 172.21.0.11

  # ====================================
  # 从节点 2 (异步)
  # ====================================
  postgres-standby2:
    image: postgres:18-alpine
    container_name: postgres-standby2
    restart: unless-stopped

    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}
      PGDATA: /var/lib/postgresql/data

    ports:
      - "5434:5432"

    volumes:
      - postgres_standby2_data:/var/lib/postgresql/data
      - ./scripts/standby-init.sh:/docker-entrypoint-initdb.d/standby-init.sh:ro

    depends_on:
      postgres-master:
        condition: service_healthy

    networks:
      repair_db_network:
        ipv4_address: 172.21.0.12

volumes:
  postgres_master_data:
  postgres_standby1_data:
  postgres_standby2_data:

networks:
  repair_db_network:
    driver: bridge
    internal: true
    ipam:
      config:
        - subnet: 172.21.0.0/16
          gateway: 172.21.0.1
```

### 3.3 主节点初始化脚本

**scripts/master-init.sh**:

```bash
#!/bin/bash
set -e

# 等待 PostgreSQL 启动
until pg_isready -U postgres; do
  echo "Waiting for PostgreSQL to start..."
  sleep 1
done

# 创建复制用户
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
  -- 创建复制角色
  DO \$\$
  BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'replicator') THEN
      CREATE ROLE replicator WITH REPLICATION LOGIN PASSWORD '${POSTGRES_REPLICATION_PASSWORD}';
    END IF;
  END
  \$\$;

  -- 授予权限
  GRANT pg_read_all_data TO replicator;

  -- 创建复制槽 (同步从库)
  SELECT pg_create_physical_replication_slot('standby1_slot');

  -- 创建复制槽 (异步从库)
  SELECT pg_create_physical_replication_slot('standby2_slot');
EOSQL

echo "✅ Master node initialized successfully"
```

### 3.4 从节点初始化脚本

**scripts/standby-init.sh**:

```bash
#!/bin/bash
set -e

MASTER_HOST=${MASTER_HOST:-172.21.0.10}
MASTER_PORT=${MASTER_PORT:-5432}
REPLICATION_USER=${POSTGRES_REPLICATION_USER:-replicator}
REPLICATION_PASSWORD=${POSTGRES_REPLICATION_PASSWORD}

# 清空数据目录
rm -rf ${PGDATA}/*

# 使用 pg_basebackup 初始化从库
echo "Starting base backup from master..."
PGPASSWORD=${REPLICATION_PASSWORD} pg_basebackup \
  -h ${MASTER_HOST} \
  -p ${MASTER_PORT} \
  -U ${REPLICATION_USER} \
  -D ${PGDATA} \
  -Fp \
  -Xs \
  -P \
  -R

# 配置 standby.signal (自动生成)
echo "✅ Standby node initialized successfully"
```

---

## 4. 流复制配置

### 4.1 主节点配置

**config/master/postgresql.conf**:

```conf
# ====================================
# 连接配置
# ====================================
listen_addresses = '*'
port = 5432
max_connections = 200

# ====================================
# WAL 配置 (Write-Ahead Logging)
# ====================================

# WAL 级别 (logical > replica > minimal)
wal_level = replica

# WAL 段文件大小 (默认 16MB)
# wal_segment_size = 16MB

# WAL 保留策略
wal_keep_size = 1GB            # 保留至少 1GB WAL (防止从库落后)
max_wal_size = 4GB             # 最大 WAL 大小 (超过触发 checkpoint)
min_wal_size = 512MB           # 最小 WAL 大小

# ====================================
# 复制配置
# ====================================

# 最大 WAL 发送进程数 (>= 从库数量)
max_wal_senders = 10

# 最大复制槽数量
max_replication_slots = 10

# 同步复制配置
synchronous_commit = on                           # 启用同步提交
synchronous_standby_names = 'FIRST 1 (standby1_slot, standby2_slot)'
# FIRST 1: 至少 1 个从库确认才返回
# ANY 2: 任意 2 个从库确认
# standby1,standby2: 所有指定从库都确认

# ====================================
# 归档配置 (可选)
# ====================================
archive_mode = on
archive_command = 'test ! -f /archive/%f && cp %p /archive/%f'
archive_timeout = 300          # 5 分钟强制切换 WAL
```

### 4.2 主节点访问控制

**config/master/pg_hba.conf**:

```conf
# TYPE  DATABASE        USER            ADDRESS                 METHOD

# 本地连接
local   all             all                                     trust
host    all             all             127.0.0.1/32            scram-sha-256
host    all             all             ::1/128                 scram-sha-256

# 应用连接 (repair_network)
host    all             postgres        172.20.0.0/16           scram-sha-256

# 从库复制连接 (repair_db_network)
host    replication     replicator      172.21.0.11/32          scram-sha-256
host    replication     replicator      172.21.0.12/32          scram-sha-256

# 拒绝其他所有连接
host    all             all             0.0.0.0/0               reject
```

### 4.3 从节点配置

**从库自动生成的 standby.signal**:

```bash
# 文件位置: /var/lib/postgresql/data/standby.signal
# 存在此文件即启用 Standby 模式
```

**从库连接配置 (postgresql.auto.conf)**:

```conf
# 由 pg_basebackup -R 自动生成

primary_conninfo = 'host=172.21.0.10 port=5432 user=replicator password=xxx application_name=standby1'
primary_slot_name = 'standby1_slot'

# 热备模式 (允许只读查询)
hot_standby = on

# 反馈配置
hot_standby_feedback = on      # 向主库反馈查询状态 (避免冲突)

# 恢复配置
restore_command = ''           # 归档恢复命令 (可选)
```

### 4.4 复制模式对比

**同步复制 vs 异步复制**:

| 特性 | 同步复制 | 异步复制 |
|------|----------|----------|
| **数据一致性** | 强一致 (0 延迟) | 最终一致 (秒级延迟) |
| **性能** | 较慢 (等待从库确认) | 快速 (不等待) |
| **可用性** | 从库故障影响写入 | 从库故障不影响 |
| **适用场景** | 核心数据 (金融、支付) | 日志、分析 |

**混合模式配置**:

```conf
# Master 配置
synchronous_standby_names = 'FIRST 1 (standby1_slot, standby2_slot)'

# standby1 同步 + standby2 异步
# 至少 1 个从库 (standby1 优先) 确认后事务提交
```

---

## 5. 读写分离实现

### 5.1 Drizzle ORM 读写分离

**src/database/index.ts**:

```typescript
import { drizzle } from 'drizzle-orm/node-postgres';
import { Pool } from 'pg';
import * as schema from './schema';

// ====================================
// 主库连接池 (写入)
// ====================================
const masterPool = new Pool({
  host: process.env.DB_MASTER_HOST || 'postgres-master',
  port: parseInt(process.env.DB_MASTER_PORT || '5432'),
  user: process.env.POSTGRES_USER || 'postgres',
  password: process.env.POSTGRES_PASSWORD,
  database: process.env.POSTGRES_DB || 'repair',
  max: parseInt(process.env.DB_POOL_MAX || '20'),
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 2000,
});

// ====================================
// 从库连接池 (读取)
// ====================================
const standbyPools = [
  // Standby 1 (同步)
  new Pool({
    host: process.env.DB_STANDBY1_HOST || 'postgres-standby1',
    port: parseInt(process.env.DB_STANDBY1_PORT || '5432'),
    user: process.env.POSTGRES_USER || 'postgres',
    password: process.env.POSTGRES_PASSWORD,
    database: process.env.POSTGRES_DB || 'repair',
    max: parseInt(process.env.DB_POOL_MAX || '20'),
    idleTimeoutMillis: 30000,
    connectionTimeoutMillis: 2000,
  }),
  // Standby 2 (异步)
  new Pool({
    host: process.env.DB_STANDBY2_HOST || 'postgres-standby2',
    port: parseInt(process.env.DB_STANDBY2_PORT || '5432'),
    user: process.env.POSTGRES_USER || 'postgres',
    password: process.env.POSTGRES_PASSWORD,
    database: process.env.POSTGRES_DB || 'repair',
    max: parseInt(process.env.DB_POOL_MAX || '20'),
    idleTimeoutMillis: 30000,
    connectionTimeoutMillis: 2000,
  }),
];

// 轮询选择从库
let standbyIndex = 0;
function getStandbyPool() {
  const pool = standbyPools[standbyIndex];
  standbyIndex = (standbyIndex + 1) % standbyPools.length;
  return pool;
}

// ====================================
// Drizzle 实例
// ====================================

// 主库 (写入)
export const dbWrite = drizzle(masterPool, { schema });

// 从库 (读取)
export const dbRead = drizzle(getStandbyPool(), { schema });

// 默认导出 (写入)
export const db = dbWrite;

// ====================================
// 连接测试
// ====================================
export async function testConnection() {
  try {
    // 测试主库
    const masterClient = await masterPool.connect();
    console.log('✅ Master database connected');
    masterClient.release();

    // 测试所有从库
    for (let i = 0; i < standbyPools.length; i++) {
      const standbyClient = await standbyPools[i].connect();
      console.log(`✅ Standby ${i + 1} database connected`);
      standbyClient.release();
    }

    return true;
  } catch (error) {
    console.error('❌ Database connection failed:', error);
    return false;
  }
}

// ====================================
// 优雅关闭
// ====================================
export async function closeDatabase() {
  await masterPool.end();
  for (const pool of standbyPools) {
    await pool.end();
  }
  console.log('Database pools closed');
}
```

### 5.2 使用示例

**用户服务 (src/modules/user/service.ts)**:

```typescript
import { dbWrite, dbRead } from '@/database';
import { user } from '@/database/schema';
import { eq } from 'drizzle-orm';

export class UserService {
  // ====================================
  // 写操作 (使用主库)
  // ====================================

  async createUser(data: { email: string; name: string }) {
    const [newUser] = await dbWrite
      .insert(user)
      .values(data)
      .returning();
    return newUser;
  }

  async updateUser(id: string, data: Partial<{ name: string; email: string }>) {
    const [updatedUser] = await dbWrite
      .update(user)
      .set(data)
      .where(eq(user.id, id))
      .returning();
    return updatedUser;
  }

  async deleteUser(id: string) {
    await dbWrite.delete(user).where(eq(user.id, id));
  }

  // ====================================
  // 读操作 (使用从库)
  // ====================================

  async getUserById(id: string) {
    const [foundUser] = await dbRead
      .select()
      .from(user)
      .where(eq(user.id, id))
      .limit(1);
    return foundUser;
  }

  async listUsers(limit = 10, offset = 0) {
    return await dbRead
      .select()
      .from(user)
      .limit(limit)
      .offset(offset);
  }

  // ====================================
  // 事务 (必须使用主库)
  // ====================================

  async transferCredits(fromId: string, toId: string, amount: number) {
    return await dbWrite.transaction(async (tx) => {
      // 扣减 fromId 余额
      await tx
        .update(user)
        .set({ credits: sql`credits - ${amount}` })
        .where(eq(user.id, fromId));

      // 增加 toId 余额
      await tx
        .update(user)
        .set({ credits: sql`credits + ${amount}` })
        .where(eq(user.id, toId));
    });
  }
}
```

### 5.3 环境变量配置

**.env**:

```bash
# ====================================
# 主库连接
# ====================================
DB_MASTER_HOST=postgres-master
DB_MASTER_PORT=5432

# ====================================
# 从库连接
# ====================================
DB_STANDBY1_HOST=postgres-standby1
DB_STANDBY1_PORT=5432

DB_STANDBY2_HOST=postgres-standby2
DB_STANDBY2_PORT=5432

# ====================================
# 连接池配置
# ====================================
DB_POOL_MAX=20                # 最大连接数
DB_POOL_IDLE_TIMEOUT=30000    # 空闲超时 30s
DB_POOL_CONNECTION_TIMEOUT=2000  # 连接超时 2s
```

### 5.4 负载均衡策略

**轮询 (Round Robin)**:

```typescript
// 简单轮询
let standbyIndex = 0;
function getStandbyPool() {
  const pool = standbyPools[standbyIndex];
  standbyIndex = (standbyIndex + 1) % standbyPools.length;
  return pool;
}
```

**随机选择**:

```typescript
function getStandbyPool() {
  const randomIndex = Math.floor(Math.random() * standbyPools.length);
  return standbyPools[randomIndex];
}
```

**加权轮询 (优先同步从库)**:

```typescript
const standbyWeights = [3, 1]; // standby1 权重 3, standby2 权重 1
let weightIndex = 0;

function getStandbyPool() {
  const totalWeight = standbyWeights.reduce((a, b) => a + b, 0);
  weightIndex = (weightIndex + 1) % totalWeight;

  let sum = 0;
  for (let i = 0; i < standbyWeights.length; i++) {
    sum += standbyWeights[i];
    if (weightIndex < sum) {
      return standbyPools[i];
    }
  }
  return standbyPools[0];
}
```

**健康检查 (自动剔除故障节点)**:

```typescript
const healthyStandbys = new Set(standbyPools.keys());

async function checkStandbyHealth() {
  for (let i = 0; i < standbyPools.length; i++) {
    try {
      const client = await standbyPools[i].connect();
      await client.query('SELECT 1');
      client.release();
      healthyStandbys.add(i);
    } catch (error) {
      console.error(`Standby ${i} is unhealthy:`, error);
      healthyStandbys.delete(i);
    }
  }
}

// 每 10 秒检查一次
setInterval(checkStandbyHealth, 10000);

function getStandbyPool() {
  const healthyIndexes = Array.from(healthyStandbys);
  if (healthyIndexes.length === 0) {
    throw new Error('No healthy standby available');
  }
  const randomIndex = healthyIndexes[Math.floor(Math.random() * healthyIndexes.length)];
  return standbyPools[randomIndex];
}
```

---

## 6. 性能优化

### 6.1 内存配置

**核心参数**:

```conf
# ====================================
# 共享缓冲区 (Shared Buffers)
# ====================================
# 建议: 25% 系统内存 (专用数据库服务器)
# 范围: 128MB - 8GB (超过 8GB 提升有限)
shared_buffers = 2GB

# ====================================
# 有效缓存大小 (Effective Cache Size)
# ====================================
# 建议: 50-75% 系统内存 (包含操作系统缓存)
# 用于查询优化器估算可用内存
effective_cache_size = 6GB

# ====================================
# 工作内存 (Work Mem)
# ====================================
# 单个查询操作 (排序、哈希、JOIN) 可用内存
# 建议: (总内存 - shared_buffers) / max_connections / 2
# 例: (8GB - 2GB) / 200 / 2 = 15MB
work_mem = 64MB

# ====================================
# 维护工作内存 (Maintenance Work Mem)
# ====================================
# VACUUM, CREATE INDEX, ALTER TABLE 操作可用内存
# 建议: 5-10% 系统内存
maintenance_work_mem = 512MB

# ====================================
# 自动 VACUUM 工作内存
# ====================================
# 自动 VACUUM 进程可用内存
# 默认 = maintenance_work_mem
autovacuum_work_mem = 512MB

# ====================================
# WAL 缓冲区 (WAL Buffers)
# ====================================
# 建议: shared_buffers 的 3% (自动设置)
# 范围: 32kB - 16MB
wal_buffers = 16MB

# ====================================
# 临时缓冲区 (Temp Buffers)
# ====================================
# 临时表缓存大小
temp_buffers = 32MB
```

**内存配置计算器 (8GB 系统)**:

```bash
总内存: 8GB
操作系统: 1GB
PostgreSQL: 7GB

shared_buffers = 2GB          # 25% * 8GB
effective_cache_size = 6GB    # 75% * 8GB
work_mem = 64MB               # (7GB - 2GB) / 200 / 2 ≈ 12MB (设为 64MB)
maintenance_work_mem = 512MB  # 6% * 8GB
```

### 6.2 连接配置

```conf
# ====================================
# 连接数
# ====================================
# 最大连接数 (包含超级用户预留)
max_connections = 200

# 超级用户预留连接
superuser_reserved_connections = 3

# ====================================
# 连接池 (应用层)
# ====================================
# 推荐使用 PgBouncer 或应用层连接池
# 避免超过 max_connections
```

### 6.3 查询优化

```conf
# ====================================
# 查询计划缓存
# ====================================
# 缓存查询计划大小
shared_preload_libraries = 'pg_stat_statements'
pg_stat_statements.max = 10000
pg_stat_statements.track = all

# ====================================
# 并行查询
# ====================================
# 最大并行 worker 数 (每个查询)
max_parallel_workers_per_gather = 4

# 总并行 worker 数 (所有查询)
max_parallel_workers = 8

# 并行维护 worker 数 (CREATE INDEX)
max_parallel_maintenance_workers = 4

# ====================================
# 代价估算
# ====================================
# 随机页面访问代价 (SSD: 1.1, HDD: 4.0)
random_page_cost = 1.1

# 顺序页面访问代价 (基准值)
seq_page_cost = 1.0

# CPU 元组处理代价
cpu_tuple_cost = 0.01

# CPU 索引元组代价
cpu_index_tuple_cost = 0.005

# CPU 操作符代价
cpu_operator_cost = 0.0025

# ====================================
# JIT 编译 (PostgreSQL 11+)
# ====================================
jit = on
jit_above_cost = 100000
jit_inline_above_cost = 500000
jit_optimize_above_cost = 500000
```

### 6.4 检查点优化

```conf
# ====================================
# Checkpoint (检查点)
# ====================================
# 检查点间隔时间 (默认 5 分钟)
checkpoint_timeout = 10min

# 检查点完成目标 (0.0 - 1.0)
# 0.9 表示在 90% 时间内平滑完成
checkpoint_completion_target = 0.9

# WAL 段数量触发 checkpoint
max_wal_size = 4GB
min_wal_size = 512MB

# 检查点警告 (慢于此值输出警告)
checkpoint_warning = 30s
```

### 6.5 统计信息

```conf
# ====================================
# 统计收集
# ====================================
track_activities = on
track_counts = on
track_io_timing = on
track_functions = all

# 自动 VACUUM
autovacuum = on
autovacuum_max_workers = 3
autovacuum_naptime = 1min

# VACUUM 阈值
autovacuum_vacuum_threshold = 50
autovacuum_vacuum_scale_factor = 0.1

# ANALYZE 阈值
autovacuum_analyze_threshold = 50
autovacuum_analyze_scale_factor = 0.05
```

---

## 7. 访问控制

### 7.1 pg_hba.conf 详解

**格式**:

```conf
# TYPE  DATABASE  USER  ADDRESS  METHOD  [OPTIONS]
```

**TYPE (连接类型)**:

| 类型 | 说明 | 示例 |
|------|------|------|
| **local** | Unix socket | `local all all trust` |
| **host** | TCP/IP (明文) | `host all all 0.0.0.0/0 md5` |
| **hostssl** | TCP/IP (SSL) | `hostssl all all 0.0.0.0/0 cert` |
| **hostnossl** | TCP/IP (禁止 SSL) | `hostnossl all all 127.0.0.1/32 reject` |

**METHOD (认证方法)**:

| 方法 | 安全性 | 说明 |
|------|--------|------|
| **trust** | ⚠️ 低 | 无需密码 (仅本地开发) |
| **reject** | - | 拒绝连接 |
| **md5** | ⚠️ 中 | MD5 加密密码 (已弃用) |
| **scram-sha-256** | ✅ 高 | SHA-256 加密 (推荐) |
| **peer** | ✅ 高 | 操作系统用户匹配 |
| **cert** | ✅ 高 | SSL 客户端证书 |

### 7.2 生产环境配置

**config/master/pg_hba.conf**:

```conf
# ====================================
# PostgreSQL 访问控制
# ====================================

# TYPE  DATABASE        USER            ADDRESS                 METHOD

# ====================================
# 本地连接 (Unix Socket)
# ====================================
local   all             postgres                                peer
local   all             all                                     scram-sha-256

# ====================================
# IPv4 本地连接
# ====================================
host    all             all             127.0.0.1/32            scram-sha-256

# ====================================
# IPv6 本地连接
# ====================================
host    all             all             ::1/128                 scram-sha-256

# ====================================
# 应用连接 (repair_network: 172.20.0.0/16)
# ====================================
hostssl all             postgres        172.20.0.0/16           scram-sha-256
hostssl all             repair_user     172.20.0.0/16           scram-sha-256

# ====================================
# 复制连接 (repair_db_network: 172.21.0.0/16)
# ====================================
host    replication     replicator      172.21.0.11/32          scram-sha-256
host    replication     replicator      172.21.0.12/32          scram-sha-256

# ====================================
# 监控连接 (Prometheus Exporter)
# ====================================
host    all             exporter        172.20.0.100/32         scram-sha-256

# ====================================
# 拒绝其他所有连接
# ====================================
host    all             all             0.0.0.0/0               reject
host    all             all             ::/0                    reject
```

### 7.3 用户权限管理

**创建应用用户**:

```sql
-- 创建应用用户
CREATE USER repair_user WITH PASSWORD 'secure_password';

-- 授予数据库访问权限
GRANT CONNECT ON DATABASE repair TO repair_user;

-- 授予 Schema 权限
GRANT USAGE ON SCHEMA public TO repair_user;

-- 授予表权限
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO repair_user;
GRANT SELECT, UPDATE ON ALL SEQUENCES IN SCHEMA public TO repair_user;

-- 自动授权未来创建的表
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO repair_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  GRANT SELECT, UPDATE ON SEQUENCES TO repair_user;
```

**只读用户 (报表/分析)**:

```sql
-- 创建只读用户
CREATE USER readonly_user WITH PASSWORD 'readonly_password';

GRANT CONNECT ON DATABASE repair TO readonly_user;
GRANT USAGE ON SCHEMA public TO readonly_user;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO readonly_user;

-- 禁止写入
REVOKE INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public FROM readonly_user;
```

---

## 8. 参数调优

### 8.1 完整 postgresql.conf

**config/master/postgresql.conf**:

```conf
# ====================================
# PostgreSQL 18 配置文件
# ====================================

# ====================================
# 连接配置
# ====================================
listen_addresses = '*'
port = 5432
max_connections = 200
superuser_reserved_connections = 3

# ====================================
# 内存配置
# ====================================
shared_buffers = 2GB
effective_cache_size = 6GB
work_mem = 64MB
maintenance_work_mem = 512MB
autovacuum_work_mem = 512MB
wal_buffers = 16MB
temp_buffers = 32MB

# ====================================
# WAL 配置
# ====================================
wal_level = replica
wal_keep_size = 1GB
max_wal_size = 4GB
min_wal_size = 512MB
wal_compression = on
wal_log_hints = on

# ====================================
# 检查点配置
# ====================================
checkpoint_timeout = 10min
checkpoint_completion_target = 0.9
checkpoint_warning = 30s

# ====================================
# 复制配置
# ====================================
max_wal_senders = 10
max_replication_slots = 10
synchronous_commit = on
synchronous_standby_names = 'FIRST 1 (standby1_slot, standby2_slot)'
hot_standby = on
hot_standby_feedback = on

# ====================================
# 归档配置
# ====================================
archive_mode = on
archive_command = 'test ! -f /archive/%f && cp %p /archive/%f'
archive_timeout = 300

# ====================================
# 查询优化
# ====================================
random_page_cost = 1.1
seq_page_cost = 1.0
cpu_tuple_cost = 0.01
cpu_index_tuple_cost = 0.005
cpu_operator_cost = 0.0025

effective_io_concurrency = 200
max_parallel_workers_per_gather = 4
max_parallel_workers = 8
max_parallel_maintenance_workers = 4

# ====================================
# JIT 编译
# ====================================
jit = on
jit_above_cost = 100000
jit_inline_above_cost = 500000
jit_optimize_above_cost = 500000

# ====================================
# 统计信息
# ====================================
shared_preload_libraries = 'pg_stat_statements'
track_activities = on
track_counts = on
track_io_timing = on
track_functions = all
track_activity_query_size = 2048

pg_stat_statements.max = 10000
pg_stat_statements.track = all

# ====================================
# 自动 VACUUM
# ====================================
autovacuum = on
autovacuum_max_workers = 3
autovacuum_naptime = 1min
autovacuum_vacuum_threshold = 50
autovacuum_vacuum_scale_factor = 0.1
autovacuum_analyze_threshold = 50
autovacuum_analyze_scale_factor = 0.05

# ====================================
# 日志配置
# ====================================
logging_collector = on
log_destination = 'stderr'
log_directory = 'log'
log_filename = 'postgresql-%Y-%m-%d_%H%M%S.log'
log_truncate_on_rotation = off
log_rotation_age = 1d
log_rotation_size = 100MB

log_min_duration_statement = 1000
log_line_prefix = '%t [%p]: [%l-1] user=%u,db=%d,app=%a,client=%h '
log_checkpoints = on
log_connections = on
log_disconnections = on
log_lock_waits = on
log_temp_files = 0

# ====================================
# 本地化
# ====================================
lc_messages = 'C'
lc_monetary = 'C'
lc_numeric = 'C'
lc_time = 'C'
default_text_search_config = 'pg_catalog.english'
timezone = 'Asia/Shanghai'

# ====================================
# 安全配置
# ====================================
ssl = on
ssl_cert_file = '/etc/ssl/certs/server.crt'
ssl_key_file = '/etc/ssl/private/server.key'
ssl_ca_file = '/etc/ssl/certs/ca.crt'
password_encryption = scram-sha-256
```

### 8.2 不同场景优化

**OLTP (事务处理)**:

```conf
# 高并发事务
max_connections = 500
work_mem = 16MB                  # 小内存避免 OOM
shared_buffers = 4GB             # 大缓冲区
random_page_cost = 1.1           # SSD 优化
synchronous_commit = on          # 保证事务一致性
```

**OLAP (分析查询)**:

```conf
# 大查询分析
max_connections = 50
work_mem = 256MB                 # 大内存支持复杂查询
shared_buffers = 8GB
max_parallel_workers_per_gather = 8  # 并行查询
jit = on                         # 启用 JIT 编译
```

**混合负载**:

```conf
# 平衡配置
max_connections = 200
work_mem = 64MB
shared_buffers = 4GB
max_parallel_workers_per_gather = 4
synchronous_commit = on
```

---

## 9. 监控告警

### 9.1 关键指标

**数据库健康指标**:

| 指标 | 查询 | 正常范围 | 告警阈值 |
|------|------|----------|----------|
| **连接数** | `SELECT count(*) FROM pg_stat_activity` | < 80% max_connections | > 90% |
| **复制延迟** | `SELECT pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn) FROM pg_stat_replication` | < 100MB | > 1GB |
| **缓存命中率** | `SELECT sum(blks_hit) / sum(blks_hit + blks_read) FROM pg_stat_database` | > 95% | < 90% |
| **事务回滚率** | `SELECT xact_rollback / (xact_commit + xact_rollback) FROM pg_stat_database` | < 5% | > 10% |
| **慢查询数** | `SELECT count(*) FROM pg_stat_statements WHERE mean_exec_time > 1000` | < 10 | > 50 |
| **死锁次数** | `SELECT deadlocks FROM pg_stat_database` | 0 | > 0 |

### 9.2 监控查询

**复制状态**:

```sql
-- 主库查看复制状态
SELECT
  application_name,
  client_addr,
  state,
  sync_state,
  pg_wal_lsn_diff(pg_current_wal_lsn(), sent_lsn) AS send_lag,
  pg_wal_lsn_diff(sent_lsn, write_lsn) AS write_lag,
  pg_wal_lsn_diff(write_lsn, flush_lsn) AS flush_lag,
  pg_wal_lsn_diff(flush_lsn, replay_lsn) AS replay_lag
FROM pg_stat_replication;
```

**数据库大小**:

```sql
SELECT
  pg_database.datname,
  pg_size_pretty(pg_database_size(pg_database.datname)) AS size
FROM pg_database
ORDER BY pg_database_size(pg_database.datname) DESC;
```

**表大小**:

```sql
SELECT
  schemaname,
  tablename,
  pg_size_pretty(pg_total_relation_size(schemaname || '.' || tablename)) AS size
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY pg_total_relation_size(schemaname || '.' || tablename) DESC
LIMIT 10;
```

**慢查询 TOP 10**:

```sql
SELECT
  query,
  calls,
  total_exec_time,
  mean_exec_time,
  max_exec_time,
  stddev_exec_time,
  rows
FROM pg_stat_statements
ORDER BY mean_exec_time DESC
LIMIT 10;
```

### 9.3 Prometheus Exporter

**docker-compose.yml**:

```yaml
services:
  postgres-exporter:
    image: prometheuscommunity/postgres-exporter:latest
    container_name: postgres-exporter
    restart: unless-stopped

    environment:
      DATA_SOURCE_NAME: "postgresql://exporter:password@postgres-master:5432/repair?sslmode=disable"

    ports:
      - "9187:9187"

    networks:
      - repair_db_network
```

**Grafana Dashboard**: ID `9628` (PostgreSQL Database)

---

## 10. 备份恢复

### 10.1 逻辑备份 (pg_dump)

**完整备份**:

```bash
#!/bin/bash
# backup-logical.sh

BACKUP_DIR="/backups/logical"
DATE=$(date +%Y%m%d_%H%M%S)

# 单个数据库
podman exec postgres-master pg_dump -U postgres repair \
  > $BACKUP_DIR/repair_$DATE.sql

# 所有数据库 (包含角色)
podman exec postgres-master pg_dumpall -U postgres \
  > $BACKUP_DIR/all_$DATE.sql

# 压缩备份
podman exec postgres-master pg_dump -U postgres -Fc repair \
  > $BACKUP_DIR/repair_$DATE.dump
```

**恢复**:

```bash
# 恢复 SQL 备份
podman exec -i postgres-master psql -U postgres repair < repair_20250112.sql

# 恢复压缩备份
podman exec postgres-master pg_restore -U postgres -d repair /backup/repair_20250112.dump
```

### 10.2 物理备份 (pg_basebackup)

**完整备份**:

```bash
#!/bin/bash
# backup-physical.sh

BACKUP_DIR="/backups/physical"
DATE=$(date +%Y%m%d_%H%M%S)

pg_basebackup \
  -h postgres-master \
  -U replicator \
  -D $BACKUP_DIR/base_$DATE \
  -Ft \
  -z \
  -P \
  -X stream
```

**恢复**:

```bash
# 停止数据库
podman stop postgres-master

# 清空数据目录
rm -rf /var/lib/postgresql/data/*

# 解压备份
tar -xzf base_20250112.tar.gz -C /var/lib/postgresql/data

# 启动数据库
podman start postgres-master
```

### 10.3 PITR (时间点恢复)

**配置归档**:

```conf
# postgresql.conf
archive_mode = on
archive_command = 'test ! -f /archive/%f && cp %p /archive/%f'
archive_timeout = 300
```

**恢复到指定时间**:

```bash
# 1. 停止数据库
podman stop postgres-master

# 2. 恢复基础备份
tar -xzf base_20250112.tar.gz -C /var/lib/postgresql/data

# 3. 创建 recovery.signal
touch /var/lib/postgresql/data/recovery.signal

# 4. 配置恢复参数
cat >> /var/lib/postgresql/data/postgresql.auto.conf <<EOF
restore_command = 'cp /archive/%f %p'
recovery_target_time = '2025-01-12 12:00:00'
recovery_target_action = 'promote'
EOF

# 5. 启动数据库 (自动恢复)
podman start postgres-master
```

---

## 11. 故障排查

### 11.1 常见问题

**问题 1: 复制延迟**

```sql
-- 检查延迟
SELECT pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn) AS lag_bytes
FROM pg_stat_replication;

-- 原因:
-- 1. 从库性能不足
-- 2. 网络带宽瓶颈
-- 3. 大事务阻塞

-- 解决:
-- 1. 调整 max_wal_senders
-- 2. 优化从库硬件
-- 3. 拆分大事务
```

**问题 2: 连接数耗尽**

```sql
-- 查看当前连接
SELECT count(*), state FROM pg_stat_activity GROUP BY state;

-- 解决:
-- 1. 增加 max_connections
-- 2. 使用连接池 (PgBouncer)
-- 3. 排查连接泄漏
```

**问题 3: 慢查询**

```sql
-- 查看正在执行的慢查询
SELECT pid, now() - query_start AS duration, query
FROM pg_stat_activity
WHERE state = 'active'
ORDER BY duration DESC;

-- 解决:
-- 1. 创建索引
-- 2. 优化查询语句
-- 3. 增加 work_mem
```

### 11.2 调试命令

```bash
# 查看配置
podman exec postgres-master psql -U postgres -c "SHOW all"

# 查看 WAL 位置
podman exec postgres-master psql -U postgres -c "SELECT pg_current_wal_lsn()"

# 查看表膨胀
podman exec postgres-master psql -U postgres -d repair -c "
SELECT
  schemaname,
  tablename,
  pg_size_pretty(pg_total_relation_size(schemaname || '.' || tablename)) AS size
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY pg_total_relation_size(schemaname || '.' || tablename) DESC;
"

# 手动 VACUUM
podman exec postgres-master psql -U postgres -d repair -c "VACUUM VERBOSE ANALYZE"
```

---

## 12. 最佳实践

### 12.1 安全清单

- ✅ 使用 `scram-sha-256` 认证
- ✅ 禁用 `trust` 方法 (生产环境)
- ✅ 启用 SSL 连接
- ✅ 限制 `pg_hba.conf` IP 范围
- ✅ 定期更新 PostgreSQL 版本
- ✅ 监控异常连接尝试
- ✅ 使用独立的应用用户 (非 postgres)
- ✅ 定期备份密码和配置文件

### 12.2 性能清单

- ✅ 合理配置 `shared_buffers` (25% 内存)
- ✅ 启用 `pg_stat_statements`
- ✅ 定期 `VACUUM` 和 `ANALYZE`
- ✅ 监控慢查询 (> 1s)
- ✅ 使用连接池
- ✅ 优化索引策略
- ✅ 调整 `work_mem` 避免 OOM
- ✅ 启用 `checkpoint_completion_target`

### 12.3 高可用清单

- ✅ 配置主从复制 (至少 1 个同步从库)
- ✅ 实现读写分离
- ✅ 监控复制延迟 (< 100MB)
- ✅ 定期测试故障切换
- ✅ 配置自动故障转移 (Patroni/repmgr)
- ✅ 定期备份 (逻辑 + 物理)
- ✅ 测试恢复流程

---

## 总结

本文档涵盖了 PostgreSQL 数据库配置的所有核心方面:

1. **单机配置**: 环境变量、目录结构、配置文件管理
2. **一主两从**: 架构设计、Docker Compose 配置、初始化脚本
3. **流复制**: 主从配置、同步/异步复制、复制槽
4. **读写分离**: Drizzle ORM 实现、负载均衡策略
5. **性能优化**: 内存配置、查询优化、检查点调优
6. **访问控制**: pg_hba.conf、用户权限管理
7. **参数调优**: 完整 postgresql.conf、场景优化
8. **监控告警**: 关键指标、Prometheus Exporter
9. **备份恢复**: 逻辑备份、物理备份、PITR
10. **故障排查**: 常见问题、调试命令
11. **最佳实践**: 安全、性能、高可用清单

**下一步**: 查看 [04-api-design.md](./04-api-design.md) 了解 Elysia API 设计最佳实践。
