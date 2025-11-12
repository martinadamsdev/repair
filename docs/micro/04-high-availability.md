# PostgreSQL 高可用架构：Patroni + etcd 完整指南

## 目录

- [1. Patroni 架构概述](#1-patroni-架构概述)
- [2. etcd 集群配置](#2-etcd-集群配置)
- [3. Patroni 配置详解](#3-patroni-配置详解)
- [4. 自动故障转移机制](#4-自动故障转移机制)
- [5. Leader 选举算法](#5-leader-选举算法)
- [6. 故障场景演练](#6-故障场景演练)
- [7. 手动切换操作](#7-手动切换操作)
- [8. Patroni REST API](#8-patroni-rest-api)
- [9. patronictl 命令详解](#9-patronictl-命令详解)
- [10. 监控与告警](#10-监控与告警)
- [11. 故障排查指南](#11-故障排查指南)

---

## 1. Patroni 架构概述

### 1.1 什么是 Patroni

Patroni 是一个用 Python 编写的 PostgreSQL 高可用解决方案，它通过分布式配置存储（etcd/Consul/ZooKeeper）实现自动故障转移和集群管理。

**核心特性**：
- **自动故障检测**：持续监控 PostgreSQL 实例健康状态
- **自动故障转移**：主库故障时自动提升从库为新主库
- **配置管理**：集中式配置存储，动态更新无需重启
- **REST API**：提供 HTTP 接口进行集群管理和监控
- **Split-brain 预防**：通过 DCS 锁机制防止脑裂
- **同步复制支持**：可配置同步从库保证数据零丢失

### 1.2 架构组件

```
┌─────────────────────────────────────────────────────────────┐
│                    etcd Cluster (DCS)                       │
│  ┌──────────┐      ┌──────────┐      ┌──────────┐         │
│  │ etcd-1   │◄────►│ etcd-2   │◄────►│ etcd-3   │         │
│  │ :2379    │      │ :2379    │      │ :2379    │         │
│  └──────────┘      └──────────┘      └──────────┘         │
│         ▲                ▲                ▲                 │
└─────────┼────────────────┼────────────────┼─────────────────┘
          │                │                │
          │  Lease/Watch   │                │
          │                │                │
┌─────────┼────────────────┼────────────────┼─────────────────┐
│         ▼                ▼                ▼                 │
│  ┌──────────────┐ ┌──────────────┐ ┌──────────────┐       │
│  │  Patroni-1   │ │  Patroni-2   │ │  Patroni-3   │       │
│  │  (Leader)    │ │  (Replica)   │ │  (Replica)   │       │
│  │  :8008       │ │  :8008       │ │  :8008       │       │
│  └──────┬───────┘ └──────┬───────┘ └──────┬───────┘       │
│         │                │                │                 │
│         ▼                ▼                ▼                 │
│  ┌──────────────┐ ┌──────────────┐ ┌──────────────┐       │
│  │ PostgreSQL-1 │ │ PostgreSQL-2 │ │ PostgreSQL-3 │       │
│  │   (Primary)  │ │  (Standby)   │ │  (Standby)   │       │
│  │    :5432     │ │    :5432     │ │    :5432     │       │
│  └──────────────┘ └──────────────┘ └──────────────┘       │
│         │                ▲                ▲                 │
│         └────Streaming───┴────Replication─┘                │
└─────────────────────────────────────────────────────────────┘
```

### 1.3 工作原理

#### 1.3.1 心跳与健康检查

Patroni 通过以下机制维护集群状态：

```python
# Patroni 核心循环（伪代码）
while True:
    # 1. 更新本地 PostgreSQL 状态
    postgres_state = check_postgres_health()

    # 2. 刷新 etcd 中的 TTL lease
    if is_leader:
        update_leader_key(ttl=30)  # 默认 30 秒

    # 3. 读取集群配置和其他节点状态
    cluster_state = read_from_etcd()

    # 4. 决策：是否需要执行操作
    action = decide_action(postgres_state, cluster_state)

    # 5. 执行操作（启动/停止/提升/降级）
    execute_action(action)

    # 6. 等待下一个周期
    sleep(loop_wait)  # 默认 10 秒
```

#### 1.3.2 Leader Key 管理

在 etcd 中，Patroni 使用以下键结构：

```
/service/postgres-cluster/
├── leader              # 当前 Leader 信息（带 TTL）
├── members/
│   ├── pg-node1       # 节点 1 的状态
│   ├── pg-node2       # 节点 2 的状态
│   └── pg-node3       # 节点 3 的状态
├── config             # 集群配置
├── initialize         # 初始化标记
└── sync               # 同步复制状态
```

**Leader Key 示例**：
```json
{
  "conn_url": "postgres://replicator@10.0.1.10:5432/postgres",
  "api_url": "http://10.0.1.10:8008/patroni",
  "xlog_location": 67108952,
  "timeline": 1,
  "role": "master"
}
```

### 1.4 关键参数说明

| 参数 | 默认值 | 说明 |
|------|--------|------|
| `ttl` | 30s | Leader key 在 etcd 中的生存时间 |
| `loop_wait` | 10s | Patroni 主循环等待时间 |
| `retry_timeout` | 30s | PostgreSQL 操作重试超时 |
| `maximum_lag_on_failover` | 1MB | 故障转移时允许的最大 WAL 滞后 |
| `master_start_timeout` | 300s | 主库启动超时时间 |
| `synchronous_mode` | false | 是否启用同步复制 |
| `synchronous_node_count` | 1 | 同步从库数量 |

---

## 2. etcd 集群配置

### 2.1 etcd 集群搭建

#### 2.1.1 环境规划

| 节点 | IP | 角色 | 端口 |
|------|-----|------|------|
| etcd-1 | 10.0.1.11 | etcd member | 2379(client), 2380(peer) |
| etcd-2 | 10.0.1.12 | etcd member | 2379(client), 2380(peer) |
| etcd-3 | 10.0.1.13 | etcd member | 2379(client), 2380(peer) |

#### 2.1.2 Docker Compose 配置

**etcd-cluster.yml**：
```yaml
version: '3.8'

services:
  etcd-1:
    image: quay.io/coreos/etcd:v3.5.11
    container_name: etcd-1
    hostname: etcd-1
    networks:
      patroni-net:
        ipv4_address: 10.0.1.11
    environment:
      - ETCD_NAME=etcd-1
      - ETCD_DATA_DIR=/etcd-data
      - ETCD_LISTEN_CLIENT_URLS=http://0.0.0.0:2379
      - ETCD_ADVERTISE_CLIENT_URLS=http://10.0.1.11:2379
      - ETCD_LISTEN_PEER_URLS=http://0.0.0.0:2380
      - ETCD_INITIAL_ADVERTISE_PEER_URLS=http://10.0.1.11:2380
      - ETCD_INITIAL_CLUSTER=etcd-1=http://10.0.1.11:2380,etcd-2=http://10.0.1.12:2380,etcd-3=http://10.0.1.13:2380
      - ETCD_INITIAL_CLUSTER_STATE=new
      - ETCD_INITIAL_CLUSTER_TOKEN=patroni-etcd-cluster
      - ETCD_HEARTBEAT_INTERVAL=200
      - ETCD_ELECTION_TIMEOUT=1000
    volumes:
      - etcd-1-data:/etcd-data
    ports:
      - "2379:2379"
      - "2380:2380"
    restart: unless-stopped

  etcd-2:
    image: quay.io/coreos/etcd:v3.5.11
    container_name: etcd-2
    hostname: etcd-2
    networks:
      patroni-net:
        ipv4_address: 10.0.1.12
    environment:
      - ETCD_NAME=etcd-2
      - ETCD_DATA_DIR=/etcd-data
      - ETCD_LISTEN_CLIENT_URLS=http://0.0.0.0:2379
      - ETCD_ADVERTISE_CLIENT_URLS=http://10.0.1.12:2379
      - ETCD_LISTEN_PEER_URLS=http://0.0.0.0:2380
      - ETCD_INITIAL_ADVERTISE_PEER_URLS=http://10.0.1.12:2380
      - ETCD_INITIAL_CLUSTER=etcd-1=http://10.0.1.11:2380,etcd-2=http://10.0.1.12:2380,etcd-3=http://10.0.1.13:2380
      - ETCD_INITIAL_CLUSTER_STATE=new
      - ETCD_INITIAL_CLUSTER_TOKEN=patroni-etcd-cluster
      - ETCD_HEARTBEAT_INTERVAL=200
      - ETCD_ELECTION_TIMEOUT=1000
    volumes:
      - etcd-2-data:/etcd-data
    restart: unless-stopped

  etcd-3:
    image: quay.io/coreos/etcd:v3.5.11
    container_name: etcd-3
    hostname: etcd-3
    networks:
      patroni-net:
        ipv4_address: 10.0.1.13
    environment:
      - ETCD_NAME=etcd-3
      - ETCD_DATA_DIR=/etcd-data
      - ETCD_LISTEN_CLIENT_URLS=http://0.0.0.0:2379
      - ETCD_ADVERTISE_CLIENT_URLS=http://10.0.1.13:2379
      - ETCD_LISTEN_PEER_URLS=http://0.0.0.0:2380
      - ETCD_INITIAL_ADVERTISE_PEER_URLS=http://10.0.1.13:2380
      - ETCD_INITIAL_CLUSTER=etcd-1=http://10.0.1.11:2380,etcd-2=http://10.0.1.12:2380,etcd-3=http://10.0.1.13:2380
      - ETCD_INITIAL_CLUSTER_STATE=new
      - ETCD_INITIAL_CLUSTER_TOKEN=patroni-etcd-cluster
      - ETCD_HEARTBEAT_INTERVAL=200
      - ETCD_ELECTION_TIMEOUT=1000
    volumes:
      - etcd-3-data:/etcd-data
    restart: unless-stopped

volumes:
  etcd-1-data:
  etcd-2-data:
  etcd-3-data:

networks:
  patroni-net:
    driver: bridge
    ipam:
      config:
        - subnet: 10.0.1.0/24
```

#### 2.1.3 启动 etcd 集群

```bash
# 启动集群
docker compose -f etcd-cluster.yml up -d

# 等待集群就绪
sleep 10

# 验证集群健康
docker exec etcd-1 etcdctl endpoint health \
  --endpoints=http://10.0.1.11:2379,http://10.0.1.12:2379,http://10.0.1.13:2379

# 预期输出：
# http://10.0.1.11:2379 is healthy: successfully committed proposal: took = 2.345ms
# http://10.0.1.12:2379 is healthy: successfully committed proposal: took = 1.987ms
# http://10.0.1.13:2379 is healthy: successfully committed proposal: took = 2.123ms
```

### 2.2 etcd 集群管理

#### 2.2.1 查看集群成员

```bash
# 列出所有成员
docker exec etcd-1 etcdctl member list \
  --write-out=table

# 输出示例：
# +------------------+---------+--------+---------------------------+---------------------------+------------+
# |        ID        | STATUS  |  NAME  |        PEER ADDRS         |       CLIENT ADDRS        | IS LEARNER |
# +------------------+---------+--------+---------------------------+---------------------------+------------+
# | 8e9e05c52164694d | started | etcd-1 | http://10.0.1.11:2380     | http://10.0.1.11:2379     |      false |
# | fd422379fda50e48 | started | etcd-2 | http://10.0.1.12:2380     | http://10.0.1.12:2379     |      false |
# | b429007f3e10f240 | started | etcd-3 | http://10.0.1.13:2380     | http://10.0.1.13:2379     |      false |
# +------------------+---------+--------+---------------------------+---------------------------+------------+
```

#### 2.2.2 查看 Leader 状态

```bash
# 查看端点状态（包含 Leader 信息）
docker exec etcd-1 etcdctl endpoint status \
  --endpoints=http://10.0.1.11:2379,http://10.0.1.12:2379,http://10.0.1.13:2379 \
  --write-out=table

# 输出示例：
# +----------------------+------------------+---------+---------+-----------+------------+-----------+------------+--------------------+--------+
# |      ENDPOINT        |        ID        | VERSION | DB SIZE | IS LEADER | IS LEARNER | RAFT TERM | RAFT INDEX | RAFT APPLIED INDEX | ERRORS |
# +----------------------+------------------+---------+---------+-----------+------------+-----------+------------+--------------------+--------+
# | http://10.0.1.11:2379| 8e9e05c52164694d |  3.5.11 |   20 kB |      true |      false |         2 |         10 |                 10 |        |
# | http://10.0.1.12:2379| fd422379fda50e48 |  3.5.11 |   20 kB |     false |      false |         2 |         10 |                 10 |        |
# | http://10.0.1.13:2379| b429007f3e10f240 |  3.5.11 |   20 kB |     false |      false |         2 |         10 |                 10 |        |
# +----------------------+------------------+---------+---------+-----------+------------+-----------+------------+--------------------+--------+
```

#### 2.2.3 读写测试

```bash
# 写入数据
docker exec etcd-1 etcdctl put /test-key "test-value"

# 读取数据
docker exec etcd-1 etcdctl get /test-key

# 带前缀读取
docker exec etcd-1 etcdctl get /test --prefix

# 监听键变化（新终端窗口运行）
docker exec etcd-1 etcdctl watch /test --prefix
```

### 2.3 etcd 性能调优

#### 2.3.1 关键参数

```yaml
# etcd 性能相关参数
environment:
  # Raft 协议参数
  - ETCD_HEARTBEAT_INTERVAL=200          # 心跳间隔（毫秒）
  - ETCD_ELECTION_TIMEOUT=1000           # 选举超时（毫秒）

  # 存储参数
  - ETCD_QUOTA_BACKEND_BYTES=8589934592  # 8GB 存储配额
  - ETCD_AUTO_COMPACTION_MODE=revision   # 自动压缩模式
  - ETCD_AUTO_COMPACTION_RETENTION=1000  # 保留最近 1000 个版本

  # 性能参数
  - ETCD_MAX_REQUEST_BYTES=1572864       # 最大请求大小（1.5MB）
  - ETCD_GRPC_KEEPALIVE_MIN_TIME=5s      # gRPC keepalive 最小时间
  - ETCD_GRPC_KEEPALIVE_INTERVAL=2h      # gRPC keepalive 间隔
  - ETCD_GRPC_KEEPALIVE_TIMEOUT=20s      # gRPC keepalive 超时
```

#### 2.3.2 监控指标

```bash
# 查看 etcd metrics（Prometheus 格式）
curl http://10.0.1.11:2379/metrics

# 关键指标：
# - etcd_server_has_leader: 是否有 Leader（1=有, 0=无）
# - etcd_server_leader_changes_seen_total: Leader 变更次数
# - etcd_disk_wal_fsync_duration_seconds: WAL fsync 延迟
# - etcd_network_peer_round_trip_time_seconds: 节点间 RTT
# - etcd_mvcc_db_total_size_in_bytes: 数据库大小
```

---

## 3. Patroni 配置详解

### 3.1 完整配置示例

**patroni.yml（节点 1 - 主库）**：
```yaml
scope: postgres-cluster
namespace: /service/
name: pg-node1

restapi:
  listen: 0.0.0.0:8008
  connect_address: 10.0.1.10:8008
  # 基本认证（可选）
  authentication:
    username: patroni
    password: patroni_password

etcd:
  hosts:
    - 10.0.1.11:2379
    - 10.0.1.12:2379
    - 10.0.1.13:2379
  protocol: http

bootstrap:
  dcs:
    ttl: 30
    loop_wait: 10
    retry_timeout: 30
    maximum_lag_on_failover: 1048576  # 1MB
    master_start_timeout: 300
    synchronous_mode: false
    synchronous_mode_strict: false

    postgresql:
      use_pg_rewind: true
      use_slots: true

      parameters:
        # 连接参数
        max_connections: 200
        superuser_reserved_connections: 5

        # 内存参数
        shared_buffers: 2GB
        effective_cache_size: 6GB
        maintenance_work_mem: 512MB
        work_mem: 32MB

        # WAL 参数
        wal_level: replica
        max_wal_senders: 10
        max_replication_slots: 10
        wal_keep_size: 1GB
        hot_standby: on

        # 检查点参数
        checkpoint_timeout: 15min
        checkpoint_completion_target: 0.9
        max_wal_size: 4GB
        min_wal_size: 1GB

        # 日志参数
        logging_collector: on
        log_directory: /var/log/postgresql
        log_filename: postgresql-%Y-%m-%d.log
        log_rotation_age: 1d
        log_truncate_on_rotation: on
        log_line_prefix: '%t [%p]: [%l-1] user=%u,db=%d,app=%a,client=%h '
        log_checkpoints: on
        log_connections: on
        log_disconnections: on
        log_lock_waits: on
        log_temp_files: 0
        log_autovacuum_min_duration: 0
        log_error_verbosity: default

        # 查询参数
        track_activities: on
        track_counts: on
        track_io_timing: on
        track_functions: all

        # 自动清理参数
        autovacuum: on
        autovacuum_max_workers: 4
        autovacuum_naptime: 30s

  initdb:
    - encoding: UTF8
    - locale: en_US.UTF-8
    - data-checksums

  pg_hba:
    - host replication replicator 10.0.1.0/24 md5
    - host all all 10.0.1.0/24 md5
    - host all all 0.0.0.0/0 md5

  users:
    admin:
      password: admin_password
      options:
        - createrole
        - createdb
    replicator:
      password: replicator_password
      options:
        - replication

postgresql:
  listen: 0.0.0.0:5432
  connect_address: 10.0.1.10:5432
  data_dir: /var/lib/postgresql/data
  bin_dir: /usr/lib/postgresql/16/bin

  authentication:
    replication:
      username: replicator
      password: replicator_password
    superuser:
      username: postgres
      password: postgres_password
    rewind:
      username: replicator
      password: replicator_password

  parameters:
    unix_socket_directories: /var/run/postgresql

  # 自定义脚本
  callbacks:
    on_start: /scripts/on_start.sh
    on_stop: /scripts/on_stop.sh
    on_restart: /scripts/on_restart.sh
    on_role_change: /scripts/on_role_change.sh

  create_replica_methods:
    - basebackup
  basebackup:
    - checkpoint: fast
    - max-rate: 100M
    - waldir: /var/lib/postgresql/wal

  # pg_rewind 配置
  pg_rewind:
    - checkpoint: fast

  # 移除 data_dir
  remove_data_directory_on_rewind_failure: true
  remove_data_directory_on_diverged_timelines: true

tags:
  nofailover: false
  noloadbalance: false
  clonefrom: false
  nosync: false

watchdog:
  mode: automatic
  device: /dev/watchdog
  safety_margin: 5

log:
  level: INFO
  format: '%(asctime)s %(levelname)s: %(message)s'
  dateformat: '%Y-%m-%d %H:%M:%S'
  max_queue_size: 1000
  dir: /var/log/patroni
  file_num: 10
  file_size: 25000000  # 25MB
```

### 3.2 配置参数详解

#### 3.2.1 DCS 参数（分布式配置存储）

```yaml
bootstrap:
  dcs:
    # TTL: Leader key 在 etcd 中的生存时间
    # 如果 Patroni 无法在 TTL 内刷新，Leader 会被释放
    ttl: 30

    # Loop Wait: Patroni 主循环的等待时间
    # 较小的值可以更快检测到故障，但会增加 etcd 负载
    loop_wait: 10

    # Retry Timeout: PostgreSQL 操作重试的超时时间
    retry_timeout: 30

    # Maximum Lag on Failover: 故障转移时允许的最大 WAL 滞后（字节）
    # 滞后超过此值的从库不会被提升为主库
    maximum_lag_on_failover: 1048576  # 1MB

    # Master Start Timeout: 启动主库的超时时间
    master_start_timeout: 300

    # Synchronous Mode: 是否启用同步复制
    synchronous_mode: false

    # Synchronous Mode Strict: 严格同步模式
    # true: 没有同步从库时，主库拒绝写入
    # false: 没有同步从库时，主库退化为异步模式
    synchronous_mode_strict: false
```

#### 3.2.2 同步复制配置

```yaml
bootstrap:
  dcs:
    synchronous_mode: true
    synchronous_mode_strict: false
    synchronous_node_count: 1  # 至少 1 个同步从库

    postgresql:
      parameters:
        synchronous_commit: on
        # Patroni 会自动管理 synchronous_standby_names
```

**同步复制的影响**：
- **数据安全**：保证至少 1 个从库已接收并写入 WAL
- **性能影响**：主库事务需等待从库确认，延迟增加
- **可用性**：`synchronous_mode_strict=true` 时，无同步从库会导致主库只读

#### 3.2.3 Replication Slots

```yaml
bootstrap:
  dcs:
    postgresql:
      use_slots: true  # 启用复制槽

      parameters:
        max_replication_slots: 10
```

**优势**：
- 防止主库删除从库尚未接收的 WAL
- 避免从库因 WAL 缺失而无法恢复

**风险**：
- 从库长时间断开会导致主库 WAL 堆积
- 需监控磁盘空间

### 3.3 多节点配置

**patroni-node2.yml（从库 1）**：
```yaml
scope: postgres-cluster
namespace: /service/
name: pg-node2  # 修改节点名称

restapi:
  listen: 0.0.0.0:8008
  connect_address: 10.0.1.20:8008  # 修改 IP

etcd:
  hosts:
    - 10.0.1.11:2379
    - 10.0.1.12:2379
    - 10.0.1.13:2379

postgresql:
  listen: 0.0.0.0:5432
  connect_address: 10.0.1.20:5432  # 修改 IP
  data_dir: /var/lib/postgresql/data
  # ... 其他配置与 node1 相同

tags:
  nofailover: false  # false = 可以被提升为主库
  noloadbalance: false
```

**patroni-node3.yml（从库 2）**：
```yaml
scope: postgres-cluster
namespace: /service/
name: pg-node3  # 修改节点名称

restapi:
  listen: 0.0.0.0:8008
  connect_address: 10.0.1.30:8008  # 修改 IP

etcd:
  hosts:
    - 10.0.1.11:2379
    - 10.0.1.12:2379
    - 10.0.1.13:2379

postgresql:
  listen: 0.0.0.0:5432
  connect_address: 10.0.1.30:5432  # 修改 IP
  data_dir: /var/lib/postgresql/data

tags:
  nofailover: false
  noloadbalance: false
```

---

## 4. 自动故障转移机制

### 4.1 故障检测流程

```
┌─────────────────────────────────────────────────────────┐
│  1. Patroni Leader 更新心跳失败                         │
│     - 无法连接 etcd                                      │
│     - PostgreSQL 进程崩溃                               │
│     - 网络分区                                          │
└────────────────────┬────────────────────────────────────┘
                     │
                     ▼
┌─────────────────────────────────────────────────────────┐
│  2. Leader Key 在 etcd 中过期（TTL 超时）               │
│     - 默认 30 秒 TTL                                     │
│     - etcd 自动删除 Leader key                          │
└────────────────────┬────────────────────────────────────┘
                     │
                     ▼
┌─────────────────────────────────────────────────────────┐
│  3. Follower 节点检测到 Leader 消失                     │
│     - 读取 etcd 发现 Leader key 不存在                  │
│     - 进入 Leader 选举状态                              │
└────────────────────┬────────────────────────────────────┘
                     │
                     ▼
┌─────────────────────────────────────────────────────────┐
│  4. 候选节点评估（Scoring）                             │
│     - WAL 位置最新                                       │
│     - 没有 nofailover 标签                              │
│     - 复制延迟 < maximum_lag_on_failover               │
│     - 节点健康状态正常                                  │
└────────────────────┬────────────────────────────────────┘
                     │
                     ▼
┌─────────────────────────────────────────────────────────┐
│  5. 竞争 Leader Key（CAS 操作）                         │
│     - 使用 etcd 的 CAS 原子操作                         │
│     - 只有一个节点能成功获取 Leader key                 │
└────────────────────┬────────────────────────────────────┘
                     │
                     ▼
┌─────────────────────────────────────────────────────────┐
│  6. 新 Leader 提升为主库                                │
│     - 执行 pg_ctl promote                                │
│     - 更新 etcd 中的 Leader 信息                        │
│     - 其他节点重新配置复制源                            │
└─────────────────────────────────────────────────────────┘
```

### 4.2 故障转移时间线

```
Time     Event
─────────────────────────────────────────────────────────
T0       主库故障（进程崩溃/网络中断）
│
│ 0-10s  Patroni 尝试重启 PostgreSQL（如果可能）
│
T1       Patroni 无法更新心跳到 etcd
│
│ 0-30s  等待 Leader key TTL 过期
│
T2       Leader key 在 etcd 中过期
│
│ 0-10s  从库检测到 Leader 消失（loop_wait 间隔）
│
T3       从库开始 Leader 选举
│
│ 1-5s   - 评估候选节点
│        - 竞争 Leader key
│        - 提升新主库
│
T4       新主库上线，接受写入
│
│ 0-10s  其他从库重新配置复制源
│
T5       集群恢复正常
─────────────────────────────────────────────────────────

总 RTO: 约 30-60 秒（取决于配置）
```

### 4.3 故障转移条件

Patroni 只有在满足以下条件时才会执行自动故障转移：

#### 4.3.1 必要条件

```yaml
# 1. Leader key 必须已过期
# 检查：etcdctl get /service/postgres-cluster/leader

# 2. 候选节点必须健康
# 检查：patronictl list

# 3. 候选节点的 nofailover 标签必须为 false
tags:
  nofailover: false  # true 则永远不会被提升

# 4. 候选节点的复制延迟必须小于阈值
bootstrap:
  dcs:
    maximum_lag_on_failover: 1048576  # 1MB
```

#### 4.3.2 候选节点评分规则

```python
# Patroni 候选节点评分算法（简化版）
def calculate_score(node):
    score = 0

    # 1. WAL 位置（最重要）
    score += node.wal_position * 1000

    # 2. 时间线（Timeline）
    score += node.timeline * 100

    # 3. 节点标签
    if node.tags.get('nofailover'):
        score = -1  # 不参与选举

    if node.tags.get('prefer_leader'):
        score += 10

    # 4. 复制延迟
    if node.replication_lag > maximum_lag_on_failover:
        score = -1  # 延迟过大

    return score

# 选择得分最高的节点
new_leader = max(nodes, key=calculate_score)
```

### 4.4 防止脑裂机制

#### 4.4.1 Fencing 机制

Patroni 通过 etcd 的原子操作和 TTL 机制防止脑裂：

```
场景：网络分区导致主库无法访问 etcd

┌─────────────────────────────────────────────────────┐
│  分区 A：主库 + 应用服务器                          │
│                                                     │
│  1. 主库无法更新 Leader key                         │
│  2. TTL 超时后，主库自动降级为只读                  │
│  3. PostgreSQL 进入 recovery mode                   │
│                                                     │
│  实现方式：                                         │
│  - Patroni 检测到 Leader key 丢失                   │
│  - 执行 pg_ctl demote（停止接受写入）               │
│  - 进入 standby 模式等待网络恢复                    │
└─────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────┐
│  分区 B：从库 + etcd 集群                           │
│                                                     │
│  1. 检测到 Leader key 过期                          │
│  2. 选举新 Leader（从库提升为主库）                 │
│  3. 更新 Leader key 到 etcd                         │
│                                                     │
│  结果：                                             │
│  - 新主库开始接受写入                               │
│  - 旧主库因无法访问 etcd 而自动降级                 │
└─────────────────────────────────────────────────────┘
```

#### 4.4.2 Watchdog 机制

对于更严格的数据一致性要求，可启用硬件 Watchdog：

```yaml
watchdog:
  mode: automatic  # 自动配置 watchdog
  device: /dev/watchdog
  safety_margin: 5  # 安全边际（秒）
```

**工作原理**：
1. Patroni 定期（每 `loop_wait` 秒）喂狗（写入 `/dev/watchdog`）
2. 如果 Patroni 无法更新 Leader key，停止喂狗
3. Watchdog 超时后会强制重启服务器
4. 防止旧主库继续接受写入（最激进的 fencing）

**启用 Watchdog（Linux）**：
```bash
# 加载 watchdog 模块
modprobe softdog soft_margin=60

# 验证设备
ls -l /dev/watchdog

# 设置权限（允许 Patroni 访问）
chown postgres:postgres /dev/watchdog
```

---

## 5. Leader 选举算法

### 5.1 Raft-Based 选举

Patroni 借鉴 Raft 算法思想，通过 etcd 实现 Leader 选举：

```
┌──────────────────────────────────────────────────────────┐
│  Phase 1: Candidate Election                             │
│                                                          │
│  所有从库检测到 Leader 消失后：                          │
│  1. 进入 Candidate 状态                                  │
│  2. 读取 etcd 中所有节点的状态                           │
│  3. 计算自己的候选分数                                   │
│                                                          │
│  评分因素（按优先级）：                                   │
│  ┌────────────────────────────────────────────────┐     │
│  │ 1. Timeline（时间线）- 最高优先级              │     │
│  │ 2. WAL Position（WAL 位置）- 数据完整性       │     │
│  │ 3. Tags（标签）- nofailover, prefer_leader    │     │
│  │ 4. Health Status（健康状态）                  │     │
│  └────────────────────────────────────────────────┘     │
└──────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────┐
│  Phase 2: Leader Lock Acquisition                        │
│                                                          │
│  候选节点尝试获取 Leader key：                           │
│                                                          │
│  etcdctl txn <<EOF                                       │
│    compare: /service/postgres-cluster/leader NOT_EXISTS │
│    success: put /service/postgres-cluster/leader $DATA  │
│    failure: get /service/postgres-cluster/leader        │
│  EOF                                                     │
│                                                          │
│  结果：                                                  │
│  - 只有一个节点能成功获取 Leader key（原子操作）         │
│  - 其他节点收到 failure，保持 Follower 状态             │
└──────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────┐
│  Phase 3: Promotion                                      │
│                                                          │
│  获胜节点执行提升操作：                                  │
│  1. 执行 pg_ctl promote 或触发 promote trigger          │
│  2. 等待 PostgreSQL 完成提升（退出 recovery 模式）      │
│  3. 更新 etcd 中的 Leader 信息（WAL 位置、timeline）    │
│  4. 开始定期更新 Leader key TTL（心跳）                 │
└──────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────┐
│  Phase 4: Follower Reconfiguration                       │
│                                                          │
│  其他节点检测到新 Leader：                               │
│  1. 读取 etcd 中的新 Leader 信息                         │
│  2. 更新 recovery.conf/standby.signal                    │
│  3. 修改 primary_conninfo 指向新主库                     │
│  4. 重启 PostgreSQL 开始跟随新主库                       │
└──────────────────────────────────────────────────────────┘
```

### 5.2 etcd 事务保证

```bash
# Patroni 使用 etcd 的事务操作获取 Leader key
docker exec etcd-1 etcdctl txn <<EOF
compare: /service/postgres-cluster/leader NOT_EXISTS
success: put /service/postgres-cluster/leader '{"conn_url":"postgres://replicator@10.0.1.20:5432/postgres","api_url":"http://10.0.1.20:8008/patroni","timeline":2,"xlog_location":67109000}'
failure: get /service/postgres-cluster/leader
EOF

# 输出（成功）：
# SUCCESS
#
# OK

# 输出（失败 - 其他节点已获取）：
# FAILURE
#
# /service/postgres-cluster/leader
# {"conn_url":"postgres://replicator@10.0.1.30:5432/postgres",...}
```

### 5.3 Timeline 的作用

Timeline（时间线）是 PostgreSQL 的重要概念，在故障转移中起关键作用：

```
初始状态：所有节点 Timeline = 1

主库故障前：
┌────────────────────────────────────────┐
│ Timeline 1                             │
│                                        │
│ WAL: 0/0 ───> 0/3000000 ───> 0/4000000│
│      ↑              ↑             ↑    │
│    主库          从库1         从库2   │
└────────────────────────────────────────┘

主库故障，从库2 提升为主库：
┌────────────────────────────────────────┐
│ Timeline 1                             │
│ WAL: 0/0 ───> 0/3000000 ───> 0/4000000│
│                                   ↓    │
│                            提升为主库  │
│                                   ↓    │
│ Timeline 2                        ↓    │
│ WAL: 0/4000000 ───> 0/5000000 ─────>  │
└────────────────────────────────────────┘

旧主库恢复后：
┌────────────────────────────────────────┐
│ 旧主库（Timeline 1, WAL 0/4500000）    │
│ - WAL 位置更新，但 Timeline 更旧       │
│ - 不能直接成为主库                     │
│ - 需要 pg_rewind 重新对齐到 Timeline 2 │
│                                        │
│ 新主库（Timeline 2, WAL 0/5000000）    │
│ - Timeline 更新，优先级更高            │
└────────────────────────────────────────┘
```

**Timeline 选举规则**：
```python
# 候选节点比较顺序
if node1.timeline > node2.timeline:
    return node1  # Timeline 高的优先
elif node1.timeline == node2.timeline:
    if node1.wal_position > node2.wal_position:
        return node1  # 同 Timeline 时，WAL 位置高的优先
```

---

## 6. 故障场景演练

### 6.1 场景 1：主库进程崩溃

#### 6.1.1 模拟故障

```bash
# 1. 查看初始状态
patronictl -c /etc/patroni/patroni.yml list

# 输出：
# + Cluster: postgres-cluster (7441690752876879460) ------+----+-----------+
# | Member    | Host       | Role    | State   | TL | Lag in MB |
# +-----------+------------+---------+---------+----+-----------+
# | pg-node1  | 10.0.1.10  | Leader  | running |  1 |           |
# | pg-node2  | 10.0.1.20  | Replica | running |  1 |         0 |
# | pg-node3  | 10.0.1.30  | Replica | running |  1 |         0 |
# +-----------+------------+---------+---------+----+-----------+

# 2. 在主库上强制终止 PostgreSQL 进程
docker exec pg-node1 pkill -9 postgres

# 3. 观察 Patroni 日志（新终端）
docker logs -f pg-node1-patroni

# 预期日志：
# 2025-01-12 10:15:30 INFO: Restarting PostgreSQL because it is not running
# 2025-01-12 10:15:35 ERROR: Failed to start PostgreSQL
# 2025-01-12 10:15:40 INFO: Unable to acquire leader key, demoting

# 4. 实时监控集群状态
watch -n 1 'patronictl -c /etc/patroni/patroni.yml list'

# 约 30-40 秒后，输出：
# + Cluster: postgres-cluster (7441690752876879460) ------+----+-----------+
# | Member    | Host       | Role    | State     | TL | Lag in MB |
# +-----------+------------+---------+-----------+----+-----------+
# | pg-node1  | 10.0.1.10  | Replica | stopped   |  1 |   unknown |
# | pg-node2  | 10.0.1.20  | Leader  | running   |  2 |           |
# | pg-node3  | 10.0.1.30  | Replica | running   |  2 |         0 |
# +-----------+------------+---------+-----------+----+-----------+
```

#### 6.1.2 验证数据一致性

```bash
# 1. 连接新主库（pg-node2）
docker exec -it pg-node2 psql -U postgres

# 2. 插入测试数据
CREATE TABLE IF NOT EXISTS failover_test (
    id SERIAL PRIMARY KEY,
    event_type VARCHAR(50),
    event_time TIMESTAMP DEFAULT NOW()
);

INSERT INTO failover_test (event_type)
VALUES ('After failover to pg-node2');

SELECT * FROM failover_test;

# 输出：
#  id |        event_type          |        event_time
# ----+---------------------------+---------------------------
#   1 | After failover to pg-node2| 2025-01-12 10:16:00.123456

# 3. 检查从库（pg-node3）是否同步
docker exec -it pg-node3 psql -U postgres -c \
  "SELECT * FROM failover_test;"

# 应该看到相同的数据
```

#### 6.1.3 恢复原主库

```bash
# 1. 启动 Patroni（会自动决定恢复策略）
docker restart pg-node1-patroni

# 2. 观察 Patroni 日志
docker logs -f pg-node1-patroni

# 预期日志（pg_rewind 场景）：
# 2025-01-12 10:20:00 INFO: Lock owner: pg-node2
# 2025-01-12 10:20:01 INFO: timeline 2 != 1, running pg_rewind
# 2025-01-12 10:20:05 INFO: running pg_rewind from pg-node2
# 2025-01-12 10:20:10 INFO: pg_rewind successful
# 2025-01-12 10:20:15 INFO: Starting PostgreSQL as replica

# 3. 验证集群状态
patronictl -c /etc/patroni/patroni.yml list

# 输出：
# + Cluster: postgres-cluster (7441690752876879460) ------+----+-----------+
# | Member    | Host       | Role    | State   | TL | Lag in MB |
# +-----------+------------+---------+---------+----+-----------+
# | pg-node1  | 10.0.1.10  | Replica | running |  2 |         0 |
# | pg-node2  | 10.0.1.20  | Leader  | running |  2 |           |
# | pg-node3  | 10.0.1.30  | Replica | running |  2 |         0 |
# +-----------+------------+---------+---------+----+-----------+

# 注意：所有节点的 Timeline 都变成 2
```

### 6.2 场景 2：网络分区（Split-brain 测试）

#### 6.2.1 模拟网络分区

```bash
# 1. 使用 iptables 隔离主库与 etcd
docker exec pg-node1 iptables -A OUTPUT -d 10.0.1.11 -j DROP
docker exec pg-node1 iptables -A OUTPUT -d 10.0.1.12 -j DROP
docker exec pg-node1 iptables -A OUTPUT -d 10.0.1.13 -j DROP

# 2. 观察主库日志
docker logs -f pg-node1-patroni

# 预期日志：
# 2025-01-12 11:00:00 WARNING: Request to etcd failed: connection timeout
# 2025-01-12 11:00:10 WARNING: Unable to update leader key
# 2025-01-12 11:00:30 ERROR: Lost leader key, demoting to replica
# 2025-01-12 11:00:31 INFO: Stopping PostgreSQL to prevent split-brain

# 3. 观察从库日志
docker logs -f pg-node2-patroni

# 预期日志：
# 2025-01-12 11:00:35 INFO: Leader key disappeared
# 2025-01-12 11:00:36 INFO: Attempting to acquire leader lock
# 2025-01-12 11:00:37 INFO: Successfully acquired leader lock
# 2025-01-12 11:00:38 INFO: Promoting PostgreSQL to master
```

#### 6.2.2 验证脑裂预防

```bash
# 1. 尝试连接旧主库（应该拒绝写入）
docker exec -it pg-node1 psql -U postgres -c \
  "INSERT INTO failover_test (event_type) VALUES ('Should fail');"

# 预期错误：
# ERROR:  cannot execute INSERT in a read-only transaction

# 2. 连接新主库（应该可以写入）
docker exec -it pg-node2 psql -U postgres -c \
  "INSERT INTO failover_test (event_type) VALUES ('Split-brain test');"

# 输出：
# INSERT 0 1
```

#### 6.2.3 恢复网络

```bash
# 1. 移除 iptables 规则
docker exec pg-node1 iptables -F OUTPUT

# 2. 观察旧主库自动重新加入集群
docker logs -f pg-node1-patroni

# 预期日志：
# 2025-01-12 11:05:00 INFO: Connected to etcd
# 2025-01-12 11:05:01 INFO: Detected new leader: pg-node2
# 2025-01-12 11:05:02 INFO: Starting PostgreSQL as replica

# 3. 验证数据同步
docker exec -it pg-node1 psql -U postgres -c \
  "SELECT * FROM failover_test ORDER BY id;"

# 应该包含在网络分区期间新主库写入的数据
```

### 6.3 场景 3：从库宕机

```bash
# 1. 停止一个从库
docker stop pg-node3

# 2. 观察集群状态
patronictl -c /etc/patroni/patroni.yml list

# 输出：
# + Cluster: postgres-cluster (7441690752876879460) ------+----+-----------+
# | Member    | Host       | Role    | State   | TL | Lag in MB |
# +-----------+------------+---------+---------+----+-----------+
# | pg-node1  | 10.0.1.10  | Replica | running |  2 |         0 |
# | pg-node2  | 10.0.1.20  | Leader  | running |  2 |           |
# | pg-node3  | 10.0.1.30  | Replica | stopped |  2 |   unknown |
# +-----------+------------+---------+---------+----+-----------+

# 3. 验证主库和其他从库不受影响
docker exec -it pg-node2 psql -U postgres -c \
  "INSERT INTO failover_test (event_type) VALUES ('pg-node3 down');"

# 输出：
# INSERT 0 1

# 4. 恢复从库
docker start pg-node3

# 5. 从库会自动追上主库
docker logs -f pg-node3-patroni

# 预期日志：
# 2025-01-12 11:15:00 INFO: Starting PostgreSQL
# 2025-01-12 11:15:05 INFO: Replication lag: 5 MB
# 2025-01-12 11:15:10 INFO: Replication lag: 2 MB
# 2025-01-12 11:15:15 INFO: Replication lag: 0 MB
```

### 6.4 场景 4：etcd 集群故障

#### 6.4.1 停止 etcd 单节点

```bash
# 1. 停止一个 etcd 节点
docker stop etcd-3

# 2. 验证 Patroni 集群不受影响（etcd 仍有 quorum）
patronictl -c /etc/patroni/patroni.yml list

# 输出正常（因为 etcd 3 节点中有 2 个健康）

# 3. 恢复 etcd 节点
docker start etcd-3
```

#### 6.4.2 停止 etcd 多数节点（失去 quorum）

```bash
# 1. 停止 2 个 etcd 节点
docker stop etcd-2 etcd-3

# 2. 观察 Patroni 日志
docker logs -f pg-node2-patroni

# 预期日志：
# 2025-01-12 11:30:00 ERROR: Request to etcd failed: no leader
# 2025-01-12 11:30:10 WARNING: Unable to update leader key
# 2025-01-12 11:30:30 WARNING: Lost leader key, but PostgreSQL is still running
# 2025-01-12 11:30:31 INFO: Entering read-only mode

# 3. 验证主库进入只读模式（保护数据）
docker exec -it pg-node2 psql -U postgres -c \
  "INSERT INTO failover_test (event_type) VALUES ('Should fail');"

# 预期错误：
# ERROR:  cannot execute INSERT in a read-only transaction

# 4. 恢复 etcd 集群
docker start etcd-2 etcd-3

# 5. Patroni 自动恢复
docker logs -f pg-node2-patroni

# 预期日志：
# 2025-01-12 11:32:00 INFO: Connected to etcd
# 2025-01-12 11:32:01 INFO: Reacquired leader key
# 2025-01-12 11:32:02 INFO: Exiting read-only mode
```

---

## 7. 手动切换操作

### 7.1 Switchover（计划内切换）

Switchover 是在不丢失数据的情况下，将主库角色转移到从库。

#### 7.1.1 基本 Switchover

```bash
# 1. 查看当前集群状态
patronictl -c /etc/patroni/patroni.yml list

# 输出：
# + Cluster: postgres-cluster -------+----+-----------+
# | Member    | Host       | Role    | State   | TL | Lag in MB |
# +-----------+------------+---------+---------+----+-----------+
# | pg-node1  | 10.0.1.10  | Leader  | running |  2 |           |
# | pg-node2  | 10.0.1.20  | Replica | running |  2 |         0 |
# | pg-node3  | 10.0.1.30  | Replica | running |  2 |         0 |
# +-----------+------------+---------+---------+----+-----------+

# 2. 执行 Switchover（交互式）
patronictl -c /etc/patroni/patroni.yml switchover

# 交互提示：
# Master [pg-node1]:
# Candidate ['pg-node2', 'pg-node3'] []: pg-node2
# When should the switchover take place (e.g. 2025-01-12T12:00 )  [now]: now
# Current cluster topology
# + Cluster: postgres-cluster -------+----+-----------+
# | Member    | Host       | Role    | State   | TL | Lag in MB |
# +-----------+------------+---------+---------+----+-----------+
# | pg-node1  | 10.0.1.10  | Leader  | running |  2 |           |
# | pg-node2  | 10.0.1.20  | Replica | running |  2 |         0 |
# | pg-node3  | 10.0.1.30  | Replica | running |  2 |         0 |
# +-----------+------------+---------+---------+----+-----------+
# Are you sure you want to switchover cluster postgres-cluster, demoting current master pg-node1? [y/N]: y

# 预期输出：
# 2025-01-12 12:00:00.12345 Successfully switched over to "pg-node2"

# 3. 验证结果
patronictl -c /etc/patroni/patroni.yml list

# 输出：
# + Cluster: postgres-cluster -------+----+-----------+
# | Member    | Host       | Role    | State   | TL | Lag in MB |
# +-----------+------------+---------+---------+----+-----------+
# | pg-node1  | 10.0.1.10  | Replica | running |  3 |         0 |
# | pg-node2  | 10.0.1.20  | Leader  | running |  3 |           |
# | pg-node3  | 10.0.1.30  | Replica | running |  3 |         0 |
# +-----------+------------+---------+---------+----+-----------+
```

#### 7.1.2 非交互式 Switchover

```bash
# 指定目标节点和当前主库
patronictl -c /etc/patroni/patroni.yml switchover \
  --master pg-node2 \
  --candidate pg-node1 \
  --force

# 输出：
# Successfully switched over to "pg-node1"
```

#### 7.1.3 定时 Switchover

```bash
# 计划在未来某个时间执行 Switchover
patronictl -c /etc/patroni/patroni.yml switchover \
  --master pg-node1 \
  --candidate pg-node2 \
  --scheduled '2025-01-12T14:00+00:00'

# 输出：
# Switchover scheduled at 2025-01-12T14:00+00:00

# 查看计划的 Switchover
patronictl -c /etc/patroni/patroni.yml show-config

# 取消计划的 Switchover
patronictl -c /etc/patroni/patroni.yml edit-config

# 删除以下配置：
# scheduled_switchover:
#   at: 2025-01-12T14:00+00:00
#   from: pg-node1
#   to: pg-node2
```

### 7.2 Failover（手动触发故障转移）

```bash
# 手动触发故障转移（不指定目标节点，自动选择最佳候选）
patronictl -c /etc/patroni/patroni.yml failover \
  --master pg-node1 \
  --force

# 输出：
# Successfully failed over to "pg-node2" (automatically selected)

# 手动触发故障转移（指定目标节点）
patronictl -c /etc/patroni/patroni.yml failover \
  --master pg-node1 \
  --candidate pg-node3 \
  --force
```

### 7.3 Reinit（重新初始化节点）

当节点数据损坏或严重滞后时，可以重新初始化：

```bash
# 1. 查看节点状态
patronictl -c /etc/patroni/patroni.yml list

# 输出：
# + Cluster: postgres-cluster -------+----+-----------+
# | Member    | Host       | Role    | State    | TL | Lag in MB |
# +-----------+------------+---------+----------+----+-----------+
# | pg-node1  | 10.0.1.10  | Leader  | running  |  3 |           |
# | pg-node2  | 10.0.1.20  | Replica | running  |  3 |         0 |
# | pg-node3  | 10.0.1.30  | Replica | crashed  |  2 |   unknown |
# +-----------+------------+---------+----------+----+-----------+

# 2. 重新初始化 pg-node3（从主库重新同步）
patronictl -c /etc/patroni/patroni.yml reinit postgres-cluster pg-node3

# 交互提示：
# + Cluster: postgres-cluster (7441690752876879460) -------+
# | Member   | Host       | Role    | State    | TL | Lag in MB |
# +----------+------------+---------+----------+----+-----------+
# | pg-node3 | 10.0.1.30  | Replica | crashed  |  2 |   unknown |
# +----------+------------+---------+----------+----+-----------+
# Are you sure you want to reinitialize members pg-node3? [y/N]: y

# 预期输出：
# Success: reinitialize for member pg-node3

# 3. 观察重新初始化过程
docker logs -f pg-node3-patroni

# 预期日志：
# 2025-01-12 13:00:00 INFO: Reinitializing requested
# 2025-01-12 13:00:01 INFO: Removing data directory
# 2025-01-12 13:00:02 INFO: Running pg_basebackup from pg-node1
# 2025-01-12 13:05:00 INFO: Basebackup completed (5 minutes)
# 2025-01-12 13:05:05 INFO: Starting PostgreSQL as replica

# 4. 验证结果
patronictl -c /etc/patroni/patroni.yml list

# 输出：
# + Cluster: postgres-cluster -------+----+-----------+
# | Member    | Host       | Role    | State   | TL | Lag in MB |
# +-----------+------------+---------+---------+----+-----------+
# | pg-node1  | 10.0.1.10  | Leader  | running |  3 |           |
# | pg-node2  | 10.0.1.20  | Replica | running |  3 |         0 |
# | pg-node3  | 10.0.1.30  | Replica | running |  3 |         0 |
# +-----------+------------+---------+---------+----+-----------+
```

### 7.4 Restart（重启节点）

```bash
# 1. 重启单个节点
patronictl -c /etc/patroni/patroni.yml restart postgres-cluster pg-node2

# 交互提示：
# + Cluster: postgres-cluster (7441690752876879460) -------+
# | Member   | Host       | Role    | State   | TL | Lag in MB |
# +----------+------------+---------+---------+----+-----------+
# | pg-node2 | 10.0.1.20  | Replica | running |  3 |         0 |
# +----------+------------+---------+---------+----+-----------+
# When should the restart take place (e.g. 2025-01-12T13:30)  [now]: now
# Are you sure you want to restart members pg-node2? [y/N]: y

# 预期输出：
# Success: restart on member pg-node2

# 2. 重启主库（会触发 Switchover）
patronictl -c /etc/patroni/patroni.yml restart postgres-cluster pg-node1

# 交互提示：
# When should the restart take place (e.g. 2025-01-12T13:30)  [now]: now
# Are you sure you want to restart members pg-node1? [y/N]: y
# Success: restart on member pg-node1

# Patroni 会先执行 Switchover，然后重启 pg-node1

# 3. 滚动重启整个集群（用于配置更改）
patronictl -c /etc/patroni/patroni.yml restart postgres-cluster --force

# 注意：滚动重启会先重启从库，最后重启主库（触发 Switchover）
```

---

## 8. Patroni REST API

### 8.1 API 端点

Patroni 在每个节点上暴露 REST API（默认端口 8008）：

| 端点 | 方法 | 说明 |
|------|------|------|
| `/` | GET | 节点状态 |
| `/patroni` | GET | 详细的集群信息 |
| `/leader` | GET | Leader 节点信息 |
| `/replica` | GET | Replica 节点信息（返回 503 如果是 Leader）|
| `/read-only` | GET | 只读端点（Leader 也返回 200）|
| `/health` | GET | 健康检查 |
| `/config` | GET/PATCH | 集群配置 |
| `/restart` | POST | 重启节点 |
| `/reinitialize` | POST | 重新初始化节点 |

### 8.2 常用 API 示例

#### 8.2.1 查看节点状态

```bash
# 查看主库状态
curl -s http://10.0.1.10:8008/ | jq

# 输出：
{
  "state": "running",
  "postmaster_start_time": "2025-01-12 10:00:00.123456+00:00",
  "role": "master",
  "server_version": 160001,
  "cluster_unlocked": false,
  "xlog": {
    "location": 67109000
  },
  "timeline": 3,
  "database_system_identifier": "7441690752876879460",
  "patroni": {
    "version": "3.2.2",
    "scope": "postgres-cluster"
  }
}

# 查看从库状态
curl -s http://10.0.1.20:8008/ | jq

# 输出：
{
  "state": "running",
  "postmaster_start_time": "2025-01-12 10:05:00.654321+00:00",
  "role": "replica",
  "server_version": 160001,
  "xlog": {
    "received_location": 67109000,
    "replayed_location": 67109000,
    "replayed_timestamp": null,
    "paused": false
  },
  "timeline": 3,
  "replication": [
    {
      "usename": "replicator",
      "application_name": "pg-node2",
      "client_addr": "10.0.1.20",
      "state": "streaming",
      "sync_state": "async",
      "sync_priority": 0
    }
  ]
}
```

#### 8.2.2 健康检查端点

```bash
# 健康检查（用于负载均衡器）
curl -s http://10.0.1.10:8008/health

# 输出（健康）：
HTTP/1.1 200 OK
Content-Type: application/json

# 输出（不健康）：
HTTP/1.1 503 Service Unavailable
Content-Type: application/json

# Leader 检查（只有主库返回 200）
curl -s http://10.0.1.10:8008/leader

# 主库输出：
HTTP/1.1 200 OK

# 从库输出：
HTTP/1.1 503 Service Unavailable

# Replica 检查（只有从库返回 200）
curl -s http://10.0.1.20:8008/replica

# 从库输出：
HTTP/1.1 200 OK

# 主库输出：
HTTP/1.1 503 Service Unavailable

# 只读检查（所有节点都返回 200）
curl -s http://10.0.1.10:8008/read-only
curl -s http://10.0.1.20:8008/read-only
curl -s http://10.0.1.30:8008/read-only

# 所有输出：
HTTP/1.1 200 OK
```

#### 8.2.3 查看集群配置

```bash
# 查看集群配置
curl -s http://10.0.1.10:8008/config | jq

# 输出：
{
  "ttl": 30,
  "loop_wait": 10,
  "retry_timeout": 30,
  "maximum_lag_on_failover": 1048576,
  "postgresql": {
    "use_pg_rewind": true,
    "use_slots": true,
    "parameters": {
      "max_connections": 200,
      "shared_buffers": "2GB",
      "wal_level": "replica",
      ...
    }
  }
}
```

#### 8.2.4 动态修改配置

```bash
# 修改 loop_wait 参数（无需重启）
curl -s -X PATCH \
  -H "Content-Type: application/json" \
  -d '{"loop_wait": 15}' \
  http://10.0.1.10:8008/config | jq

# 输出：
{
  "loop_wait": 15
}

# 修改 PostgreSQL 参数（可能需要重启）
curl -s -X PATCH \
  -H "Content-Type: application/json" \
  -d '{
    "postgresql": {
      "parameters": {
        "max_connections": 300
      }
    }
  }' \
  http://10.0.1.10:8008/config | jq

# 注意：某些参数需要重启 PostgreSQL 才能生效
```

#### 8.2.5 触发重启

```bash
# 重启节点
curl -s -X POST http://10.0.1.20:8008/restart | jq

# 输出（成功）：
{
  "status": "restarting"
}

# 输出（失败 - 节点正在重启）：
{
  "status": "failed",
  "reason": "restart already in progress"
}
```

### 8.3 负载均衡器集成

#### 8.3.1 HAProxy 配置示例

```haproxy
# /etc/haproxy/haproxy.cfg

global
    log /dev/log local0
    log /dev/log local1 notice
    chroot /var/lib/haproxy
    stats socket /run/haproxy/admin.sock mode 660 level admin
    stats timeout 30s
    user haproxy
    group haproxy
    daemon

defaults
    log     global
    mode    tcp
    option  tcplog
    option  dontlognull
    timeout connect 5000
    timeout client  50000
    timeout server  50000

# PostgreSQL 主库端口（读写）
frontend postgres_write
    bind *:5000
    default_backend postgres_master

backend postgres_master
    option httpchk GET /leader
    http-check expect status 200
    server pg-node1 10.0.1.10:5432 check port 8008 inter 2000 rise 2 fall 3
    server pg-node2 10.0.1.20:5432 check port 8008 inter 2000 rise 2 fall 3
    server pg-node3 10.0.1.30:5432 check port 8008 inter 2000 rise 2 fall 3

# PostgreSQL 从库端口（只读）
frontend postgres_read
    bind *:5001
    default_backend postgres_replicas

backend postgres_replicas
    option httpchk GET /replica
    http-check expect status 200
    balance roundrobin
    server pg-node1 10.0.1.10:5432 check port 8008 inter 2000 rise 2 fall 3
    server pg-node2 10.0.1.20:5432 check port 8008 inter 2000 rise 2 fall 3
    server pg-node3 10.0.1.30:5432 check port 8008 inter 2000 rise 2 fall 3

# 统计页面
listen stats
    bind *:8404
    stats enable
    stats uri /stats
    stats refresh 30s
    stats show-legends
```

#### 8.3.2 测试负载均衡

```bash
# 启动 HAProxy
docker run -d \
  --name haproxy \
  --network patroni-net \
  -p 5000:5000 \
  -p 5001:5001 \
  -p 8404:8404 \
  -v $(pwd)/haproxy.cfg:/usr/local/etc/haproxy/haproxy.cfg:ro \
  haproxy:2.9

# 连接到写端口（自动路由到主库）
psql -h localhost -p 5000 -U postgres -c \
  "SELECT pg_is_in_recovery(), inet_server_addr();"

# 输出：
#  pg_is_in_recovery | inet_server_addr
# -------------------+------------------
#  f                 | 10.0.1.10
# (1 row)

# 连接到读端口（轮询到从库）
for i in {1..6}; do
  psql -h localhost -p 5001 -U postgres -t -A -c \
    "SELECT pg_is_in_recovery(), inet_server_addr();"
done

# 输出（轮询结果）：
# t|10.0.1.20
# t|10.0.1.30
# t|10.0.1.20
# t|10.0.1.30
# t|10.0.1.20
# t|10.0.1.30

# 查看 HAProxy 统计页面
open http://localhost:8404/stats
```

---

## 9. patronictl 命令详解

### 9.1 基本命令

```bash
# 查看帮助
patronictl --help

# 查看集群列表（多集群环境）
patronictl -c /etc/patroni/patroni.yml list

# 查看集群详细状态
patronictl -c /etc/patroni/patroni.yml show-config

# 查看历史记录
patronictl -c /etc/patroni/patroni.yml history
```

### 9.2 配置管理

```bash
# 编辑集群配置（交互式）
patronictl -c /etc/patroni/patroni.yml edit-config

# 输出：
# ---
# loop_wait: 10
# maximum_lag_on_failover: 1048576
# postgresql:
#   parameters:
#     max_connections: 200
#   use_pg_rewind: true
#   use_slots: true
# retry_timeout: 30
# ttl: 30

# 修改后保存，Patroni 会自动应用配置

# 查看配置更改历史
patronictl -c /etc/patroni/patroni.yml show-config --history

# 输出：
# 2025-01-12 10:00:00.123456 | {"loop_wait": 10, "ttl": 30}
# 2025-01-12 12:00:00.654321 | {"loop_wait": 15, "ttl": 30}
```

### 9.3 集群操作

```bash
# 暂停集群自动故障转移（维护模式）
patronictl -c /etc/patroni/patroni.yml pause

# 输出：
# Success: cluster management is paused

# 验证（集群进入维护模式）
patronictl -c /etc/patroni/patroni.yml list

# 输出：
# + Cluster: postgres-cluster (PAUSED) -------+----+-----------+
# | Member    | Host       | Role    | State   | TL | Lag in MB |
# +-----------+------------+---------+---------+----+-----------+
# | pg-node1  | 10.0.1.10  | Leader  | running |  3 |           |
# | pg-node2  | 10.0.1.20  | Replica | running |  3 |         0 |
# | pg-node3  | 10.0.1.30  | Replica | running |  3 |         0 |
# +-----------+------------+---------+---------+----+-----------+

# 恢复集群自动故障转移
patronictl -c /etc/patroni/patroni.yml resume

# 输出：
# Success: cluster management is resumed
```

### 9.4 节点管理

```bash
# 查看单个节点信息
patronictl -c /etc/patroni/patroni.yml show postgres-cluster pg-node1

# 重新加载配置（不重启）
patronictl -c /etc/patroni/patroni.yml reload postgres-cluster pg-node1

# 标记节点为不可故障转移
patronictl -c /etc/patroni/patroni.yml edit-config

# 添加：
# tags:
#   pg-node3:
#     nofailover: true

# 验证
patronictl -c /etc/patroni/patroni.yml list

# 输出：
# + Cluster: postgres-cluster -------+----+-----------+------------+
# | Member    | Host       | Role    | State   | TL | Lag in MB | Tags       |
# +-----------+------------+---------+---------+----+-----------+------------+
# | pg-node1  | 10.0.1.10  | Leader  | running |  3 |           |            |
# | pg-node2  | 10.0.1.20  | Replica | running |  3 |         0 |            |
# | pg-node3  | 10.0.1.30  | Replica | running |  3 |         0 | nofailover |
# +-----------+------------+---------+---------+----+-----------+------------+
```

### 9.5 DSC 交互

```bash
# 查看 etcd 中存储的数据
patronictl -c /etc/patroni/patroni.yml dscs

# 输出：
# /service/postgres-cluster/config
# /service/postgres-cluster/initialize
# /service/postgres-cluster/leader
# /service/postgres-cluster/members/pg-node1
# /service/postgres-cluster/members/pg-node2
# /service/postgres-cluster/members/pg-node3

# 删除特定键（危险操作）
# patronictl -c /etc/patroni/patroni.yml remove /service/postgres-cluster/leader
```

---

## 10. 监控与告警

### 10.1 关键监控指标

#### 10.1.1 Patroni 指标

```bash
# 查看 Patroni 指标（Prometheus 格式）
curl -s http://10.0.1.10:8008/metrics

# 关键指标：
# patroni_postgres_running: PostgreSQL 是否运行（1=运行, 0=停止）
# patroni_master: 是否为 Leader（1=主库, 0=从库）
# patroni_xlog_location: WAL 位置
# patroni_xlog_received_location: WAL 接收位置（从库）
# patroni_xlog_replayed_location: WAL 重放位置（从库）
# patroni_replication_lag: 复制延迟（字节）
```

#### 10.1.2 PostgreSQL 指标

```sql
-- 查看复制状态
SELECT
    application_name,
    client_addr,
    state,
    sync_state,
    pg_wal_lsn_diff(pg_current_wal_lsn(), sent_lsn) AS send_lag_bytes,
    pg_wal_lsn_diff(pg_current_wal_lsn(), write_lsn) AS write_lag_bytes,
    pg_wal_lsn_diff(pg_current_wal_lsn(), flush_lsn) AS flush_lag_bytes,
    pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn) AS replay_lag_bytes
FROM pg_stat_replication;

-- 输出示例：
--  application_name | client_addr | state     | sync_state | send_lag_bytes | write_lag_bytes | flush_lag_bytes | replay_lag_bytes
-- ------------------+-------------+-----------+------------+----------------+-----------------+-----------------+------------------
--  pg-node2         | 10.0.1.20   | streaming | async      |              0 |               0 |               0 |                0
--  pg-node3         | 10.0.1.30   | streaming | async      |              0 |               0 |               0 |                0

-- 查看复制槽状态
SELECT
    slot_name,
    slot_type,
    active,
    pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn) AS retained_bytes
FROM pg_replication_slots;

-- 输出示例：
--  slot_name | slot_type | active | retained_bytes
-- -----------+-----------+--------+----------------
--  pg-node2  | physical  | t      |              0
--  pg-node3  | physical  | t      |              0
```

### 10.2 Prometheus + Grafana 监控

#### 10.2.1 Prometheus 配置

**prometheus.yml**：
```yaml
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  # Patroni 指标
  - job_name: 'patroni'
    static_configs:
      - targets:
          - '10.0.1.10:8008'
          - '10.0.1.20:8008'
          - '10.0.1.30:8008'
        labels:
          cluster: 'postgres-cluster'

  # PostgreSQL Exporter
  - job_name: 'postgres'
    static_configs:
      - targets:
          - '10.0.1.10:9187'
          - '10.0.1.20:9187'
          - '10.0.1.30:9187'
        labels:
          cluster: 'postgres-cluster'

  # etcd 指标
  - job_name: 'etcd'
    static_configs:
      - targets:
          - '10.0.1.11:2379'
          - '10.0.1.12:2379'
          - '10.0.1.13:2379'
        labels:
          cluster: 'etcd-cluster'
```

#### 10.2.2 关键告警规则

**patroni-alerts.yml**：
```yaml
groups:
  - name: patroni
    interval: 30s
    rules:
      # PostgreSQL 宕机
      - alert: PostgreSQLDown
        expr: patroni_postgres_running == 0
        for: 1m
        labels:
          severity: critical
        annotations:
          summary: "PostgreSQL is down on {{ $labels.instance }}"
          description: "PostgreSQL has been down for more than 1 minute."

      # 无 Leader
      - alert: NoLeader
        expr: sum(patroni_master) == 0
        for: 30s
        labels:
          severity: critical
        annotations:
          summary: "No leader in cluster {{ $labels.cluster }}"
          description: "The cluster has no master node."

      # 多 Leader（脑裂）
      - alert: MultipleMasters
        expr: sum(patroni_master) > 1
        for: 10s
        labels:
          severity: critical
        annotations:
          summary: "Multiple masters detected in cluster {{ $labels.cluster }}"
          description: "Split-brain detected! Multiple nodes are claiming to be master."

      # 复制延迟过高
      - alert: HighReplicationLag
        expr: patroni_replication_lag > 10485760  # 10MB
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "High replication lag on {{ $labels.instance }}"
          description: "Replication lag is {{ humanize $value }} bytes."

      # 复制断开
      - alert: ReplicationBroken
        expr: |
          patroni_postgres_running == 1 and patroni_master == 0 and
          (patroni_xlog_received_location == 0 or patroni_xlog_replayed_location == 0)
        for: 2m
        labels:
          severity: critical
        annotations:
          summary: "Replication broken on {{ $labels.instance }}"
          description: "Replica is not receiving or replaying WAL."

      # etcd 不健康
      - alert: EtcdUnhealthy
        expr: up{job="etcd"} == 0
        for: 2m
        labels:
          severity: warning
        annotations:
          summary: "etcd member {{ $labels.instance }} is down"
          description: "etcd member has been unreachable for 2 minutes."

      # etcd 无 Leader
      - alert: EtcdNoLeader
        expr: etcd_server_has_leader == 0
        for: 1m
        labels:
          severity: critical
        annotations:
          summary: "etcd cluster has no leader"
          description: "etcd cluster cannot reach consensus."
```

### 10.3 日志监控

#### 10.3.1 Patroni 关键日志

```bash
# 实时监控 Patroni 日志
docker logs -f pg-node1-patroni

# 关键日志模式（grep 过滤）：
docker logs pg-node1-patroni 2>&1 | grep -E "(ERROR|FATAL|WARNING)"

# 常见日志消息：
# - "Lock owner: ..." - Leader 选举
# - "running pg_rewind" - 执行 pg_rewind
# - "Replication lag: ..." - 复制延迟
# - "Unable to acquire leader key" - Leader key 竞争失败
# - "Successfully switched over" - Switchover 成功
```

#### 10.3.2 PostgreSQL 关键日志

```bash
# 实时监控 PostgreSQL 日志
docker exec pg-node1 tail -f /var/log/postgresql/postgresql-*.log

# 关键日志模式：
# - "FATAL" - 致命错误
# - "PANIC" - 严重错误，导致数据库崩溃
# - "ERROR" - 错误（可能影响查询）
# - "database system was shut down at" - 干净关闭
# - "database system was interrupted" - 意外关闭
# - "redo starts at" - 恢复开始
# - "selected new timeline ID" - 新 Timeline
```

### 10.4 故障恢复时间（RTO/RPO）

#### 10.4.1 RTO（Recovery Time Objective）

**自动故障转移 RTO 组成**：
```
RTO = TTL + Loop Wait + Promotion Time + DNS/Proxy Update

典型值：
- TTL: 30 秒（Leader key 过期时间）
- Loop Wait: 10 秒（从库检测周期）
- Promotion Time: 5-10 秒（提升新主库）
- DNS/Proxy Update: 0-5 秒（取决于架构）

总计: 45-55 秒
```

**优化 RTO**：
```yaml
# 缩短 TTL 和 Loop Wait（增加 etcd 负载）
bootstrap:
  dcs:
    ttl: 20           # 默认 30
    loop_wait: 5      # 默认 10

# 预期 RTO: 25-35 秒
```

#### 10.4.2 RPO（Recovery Point Objective）

**异步复制 RPO**：
```
RPO = 主库在故障前未发送到从库的 WAL 数据量

最坏情况:
- 主库故障前写入但未发送 WAL
- RPO = wal_writer_delay * 写入速率
- 典型值: 几百 KB 到几 MB

监控 RPO:
SELECT pg_wal_lsn_diff(pg_current_wal_lsn(), sent_lsn) AS unsent_bytes
FROM pg_stat_replication;
```

**同步复制 RPO**：
```yaml
# 启用同步复制（RPO = 0）
bootstrap:
  dcs:
    synchronous_mode: true
    synchronous_mode_strict: false
    synchronous_node_count: 1

    postgresql:
      parameters:
        synchronous_commit: on

# 代价：
# - 写入延迟增加（需等待从库确认）
# - 性能下降 20-40%
```

---

## 11. 故障排查指南

### 11.1 常见问题

#### 11.1.1 问题：Patroni 无法连接 etcd

**症状**：
```bash
docker logs pg-node1-patroni

# 日志：
# ERROR: Request to etcd failed: Connection refused
# WARNING: Unable to update leader key
```

**排查步骤**：
```bash
# 1. 验证 etcd 是否运行
docker ps | grep etcd

# 2. 测试网络连通性
docker exec pg-node1-patroni ping -c 3 10.0.1.11

# 3. 测试 etcd API
docker exec pg-node1-patroni curl -s http://10.0.1.11:2379/health

# 4. 检查 Patroni 配置
docker exec pg-node1-patroni cat /etc/patroni/patroni.yml | grep -A 5 "etcd:"

# 解决方案：
# - 确保 etcd 集群运行正常
# - 检查 Patroni 配置中的 etcd 地址
# - 检查防火墙规则
```

#### 11.1.2 问题：PostgreSQL 无法启动

**症状**：
```bash
patronictl -c /etc/patroni/patroni.yml list

# 输出：
# | pg-node1  | 10.0.1.10  | Replica | start failed |  2 |   unknown |
```

**排查步骤**：
```bash
# 1. 查看 Patroni 日志
docker logs pg-node1-patroni | tail -100

# 常见错误：
# - "FATAL:  lock file "postmaster.pid" already exists"
# - "FATAL:  database files are incompatible with server"
# - "FATAL:  could not create shared memory segment"

# 2. 查看 PostgreSQL 日志
docker exec pg-node1 tail -100 /var/log/postgresql/postgresql-*.log

# 3. 检查数据目录权限
docker exec pg-node1 ls -la /var/lib/postgresql/data

# 4. 手动启动 PostgreSQL（调试）
docker exec -it pg-node1 su - postgres -c \
  "/usr/lib/postgresql/16/bin/postgres -D /var/lib/postgresql/data"

# 解决方案：
# - 清理锁文件: rm /var/lib/postgresql/data/postmaster.pid
# - 修复权限: chown -R postgres:postgres /var/lib/postgresql/data
# - 重新初始化: patronictl reinit postgres-cluster pg-node1
```

#### 11.1.3 问题：复制断开

**症状**：
```sql
-- 主库上查询
SELECT * FROM pg_stat_replication;

-- 输出为空（没有从库连接）
```

**排查步骤**：
```bash
# 1. 检查从库 PostgreSQL 日志
docker exec pg-node2 tail -100 /var/log/postgresql/postgresql-*.log

# 常见错误：
# - "FATAL:  no pg_hba.conf entry for replication connection"
# - "FATAL:  password authentication failed for user "replicator""
# - "FATAL:  requested WAL segment ... has already been removed"

# 2. 验证网络连通性
docker exec pg-node2 psql -h 10.0.1.10 -U replicator -d postgres -c "SELECT 1;"

# 3. 检查复制槽
docker exec pg-node1 psql -U postgres -c \
  "SELECT * FROM pg_replication_slots;"

# 4. 检查 WAL 保留
docker exec pg-node1 psql -U postgres -c \
  "SHOW wal_keep_size;"

# 解决方案：
# - 修复 pg_hba.conf（Patroni 自动管理）
# - 重置密码: ALTER USER replicator PASSWORD 'new_password';
# - WAL 丢失: patronictl reinit postgres-cluster pg-node2
```

#### 11.1.4 问题：脑裂（Split-brain）

**症状**：
```bash
patronictl -c /etc/patroni/patroni.yml list

# 输出（多个 Leader）：
# | pg-node1  | 10.0.1.10  | Leader  | running |  3 |           |
# | pg-node2  | 10.0.1.20  | Leader  | running |  3 |           |
```

**排查步骤**：
```bash
# 1. 检查 etcd 状态
docker exec etcd-1 etcdctl member list

# 2. 查看 etcd 中的 Leader key
docker exec etcd-1 etcdctl get /service/postgres-cluster/leader

# 3. 检查网络分区
docker exec pg-node1 ping -c 3 10.0.1.11
docker exec pg-node2 ping -c 3 10.0.1.11

# 4. 立即采取行动（防止数据分歧）
# 手动停止一个"伪" Leader
docker exec pg-node2 su - postgres -c \
  "/usr/lib/postgresql/16/bin/pg_ctl -D /var/lib/postgresql/data stop -m fast"

# 5. 重新初始化被停止的节点
patronictl -c /etc/patroni/patroni.yml reinit postgres-cluster pg-node2

# 预防措施：
# - 启用 Watchdog（硬件级别 fencing）
# - 确保 etcd 集群高可用
# - 监控告警（检测多 Leader 情况）
```

### 11.2 性能调优

#### 11.2.1 复制延迟优化

```yaml
# PostgreSQL 参数调优
bootstrap:
  dcs:
    postgresql:
      parameters:
        # 增加 WAL 发送器并发
        max_wal_senders: 10

        # 减少 WAL 发送延迟
        wal_sender_timeout: 5s

        # 增加复制缓冲区
        max_wal_size: 4GB

        # 热备配置
        hot_standby: on
        hot_standby_feedback: on  # 防止从库查询被 vacuum 中断

        # 启用异步提交（降低主库延迟）
        synchronous_commit: local  # 仅等待本地 WAL 写入
```

#### 11.2.2 etcd 性能优化

```bash
# 增加 etcd 快照频率（减少 WAL 大小）
docker exec etcd-1 etcdctl put /0 0  # 触发压缩

docker exec etcd-1 etcdctl compact 1000  # 压缩历史版本

# 监控 etcd 性能
watch -n 1 'docker exec etcd-1 etcdctl endpoint status --write-out=table'
```

### 11.3 备份与恢复

#### 11.3.1 逻辑备份（pg_dump）

```bash
# 从主库备份
docker exec pg-node1 pg_dump -U postgres -F c -f /tmp/backup.dump postgres

# 从从库备份（不影响主库）
docker exec pg-node2 pg_dump -U postgres -F c -f /tmp/backup.dump postgres

# 恢复
docker exec pg-node1 pg_restore -U postgres -d postgres_new /tmp/backup.dump
```

#### 11.3.2 物理备份（pg_basebackup）

```bash
# 执行 basebackup
docker exec pg-node1 pg_basebackup \
  -h 10.0.1.10 \
  -U replicator \
  -D /tmp/basebackup \
  -Ft \
  -z \
  -P

# 输出：
# 23456789/23456789 kB (100%), 1/1 tablespace

# 恢复（用于搭建新从库）
tar -xzf /tmp/basebackup/base.tar.gz -C /var/lib/postgresql/data_new
```

---

## 总结

### 关键配置参数

| 参数 | 推荐值 | 说明 |
|------|--------|------|
| `ttl` | 30s | Leader key TTL（影响故障检测时间）|
| `loop_wait` | 10s | Patroni 主循环间隔 |
| `maximum_lag_on_failover` | 1MB | 故障转移时允许的最大 WAL 滞后 |
| `use_pg_rewind` | true | 启用 pg_rewind（快速重新同步）|
| `use_slots` | true | 使用复制槽（防止 WAL 删除）|
| `synchronous_mode` | false | 是否启用同步复制（RPO=0）|

### 故障恢复流程

```
1. 故障检测（TTL 超时）
   ↓
2. Leader 选举（评分 + CAS）
   ↓
3. 提升新主库（pg_ctl promote）
   ↓
4. 更新 Leader key
   ↓
5. 从库重新配置（跟随新主库）
   ↓
6. 恢复旧主库（pg_rewind）
```

### 监控要点

- **集群健康**：Leader 存在性、节点数量
- **复制延迟**：WAL 位置差异、延迟字节数
- **etcd 健康**：Leader 存在、响应时间
- **告警阈值**：
  - 无 Leader > 30s → Critical
  - 复制延迟 > 10MB → Warning
  - 复制断开 > 2min → Critical

---

**文档版本**: v1.0
**最后更新**: 2025-01-12
**作者**: DevOps Team
