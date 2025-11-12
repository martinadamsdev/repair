# 08 - 监控系统

## 目录
- [Prometheus 架构和原理](#prometheus-架构和原理)
- [Grafana 可视化](#grafana-可视化)
- [Exporter 配置](#exporter-配置)
- [关键指标说明](#关键指标说明)
- [告警规则配置](#告警规则配置)
- [告警通知](#告警通知)
- [Grafana 仪表盘配置](#grafana-仪表盘配置)
- [PromQL 查询语言](#promql-查询语言)
- [日志聚合](#日志聚合)
- [分布式追踪](#分布式追踪)
- [故障诊断流程](#故障诊断流程)
- [性能瓶颈分析](#性能瓶颈分析)

---

## Prometheus 架构和原理

### 什么是 Prometheus

Prometheus 是开源的监控和告警系统，专为云原生环境设计。

**核心特性**:
- 多维数据模型（时间序列 + 标签）
- 灵活的查询语言（PromQL）
- 不依赖分布式存储
- Pull 模型采集数据
- 服务发现支持
- 可视化和告警

### 架构组件

```
┌─────────────────────────────────────────────────────────────┐
│                     Prometheus 生态系统                      │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  ┌───────────┐      ┌───────────┐      ┌──────────┐       │
│  │ Exporters │─────▶│Prometheus │─────▶│ Grafana  │       │
│  │           │      │  Server   │      │          │       │
│  └───────────┘      └─────┬─────┘      └──────────┘       │
│       ▲                   │                                │
│       │                   │                                │
│       │                   ▼                                │
│  ┌────┴─────┐      ┌─────────────┐                        │
│  │ Targets  │      │Alertmanager │                        │
│  │(Services)│      │             │                        │
│  └──────────┘      └─────────────┘                        │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

**组件说明**:

1. **Prometheus Server** - 核心服务器
   - 采集和存储时间序列数据
   - 执行 PromQL 查询
   - 评估告警规则

2. **Exporters** - 指标导出器
   - 暴露应用指标为 Prometheus 格式
   - 常见: node_exporter、postgres_exporter

3. **Alertmanager** - 告警管理器
   - 处理告警
   - 去重、分组、路由
   - 发送通知

4. **Grafana** - 可视化平台
   - 仪表盘展示
   - 图表和面板
   - 支持多种数据源

### 工作原理

#### 数据模型

Prometheus 使用多维时间序列模型:

```
metric_name{label1="value1", label2="value2"} value timestamp
```

**示例**:
```
http_requests_total{method="GET", endpoint="/api/users", status="200"} 1234 1678901234000
```

**组成部分**:
- **metric_name**: 指标名称（如 `http_requests_total`）
- **labels**: 标签键值对（多维度）
- **value**: 指标值（浮点数）
- **timestamp**: Unix 时间戳（毫秒）

#### 指标类型

1. **Counter** - 计数器
   - 只增不减（或重置为 0）
   - 用于累计值
   - 示例: 请求总数、错误总数

```promql
# 查询每秒请求速率
rate(http_requests_total[5m])
```

2. **Gauge** - 仪表盘
   - 可增可减
   - 用于瞬时值
   - 示例: 内存使用量、连接数

```promql
# 当前活跃连接数
pg_stat_activity_count{state="active"}
```

3. **Histogram** - 直方图
   - 观察值分布
   - 自动计算分位数
   - 示例: 请求延迟、响应大小

```promql
# 95 分位延迟
histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m]))
```

4. **Summary** - 摘要
   - 类似 Histogram
   - 客户端计算分位数
   - 示例: 响应时间

#### Pull vs Push

Prometheus 默认使用 **Pull 模型**:

```
┌────────────┐         HTTP GET          ┌──────────┐
│ Prometheus │ ────────────────────────▶ │ Exporter │
│   Server   │ ◀──────────────────────── │ (Target) │
└────────────┘    Metrics (Text Format)  └──────────┘
```

**Pull 模型优势**:
- 服务发现更容易
- 目标健康检查
- 手动触发采集
- 更好的控制

**Push 模型**（通过 Pushgateway）:
- 适用于短期任务
- 批处理作业
- 无法被 Pull 的场景

#### 服务发现

Prometheus 支持多种服务发现机制:

```yaml
# prometheus.yml
scrape_configs:
  # 静态配置
  - job_name: 'postgres'
    static_configs:
      - targets: ['localhost:9187']

  # Docker 服务发现
  - job_name: 'docker'
    docker_sd_configs:
      - host: unix:///var/run/docker.sock

  # Kubernetes 服务发现
  - job_name: 'kubernetes-pods'
    kubernetes_sd_configs:
      - role: pod
```

### 数据存储

#### 本地存储

Prometheus 使用自定义的时间序列数据库（TSDB）:

```
data/
├── 01HXXX/              # 时间块（2小时）
│   ├── chunks/          # 压缩的样本数据
│   │   └── 000001
│   ├── index            # 索引文件
│   └── meta.json        # 元数据
├── 01HYYY/
└── wal/                 # 预写日志
    └── 00000000
```

**特点**:
- 时间块（默认 2 小时）
- 高效压缩（平均 1.3 字节/样本）
- 快速查询
- 自动保留策略

**配置保留时间**:
```yaml
# prometheus.yml
global:
  scrape_interval: 15s
  evaluation_interval: 15s

# 启动参数
# --storage.tsdb.retention.time=15d
# --storage.tsdb.retention.size=50GB
```

#### 远程存储

对于长期存储，可以使用远程存储:

```yaml
# prometheus.yml
remote_write:
  - url: "http://thanos-receive:19291/api/v1/receive"
    queue_config:
      capacity: 10000
      max_shards: 50

remote_read:
  - url: "http://thanos-query:10902/api/v1/read"
    read_recent: true
```

**常见方案**:
- **Thanos** - 长期存储和全局查询
- **Cortex** - 多租户 Prometheus
- **VictoriaMetrics** - 高性能时序数据库
- **InfluxDB** - 时序数据库

### 配置文件结构

```yaml
# prometheus.yml

# 全局配置
global:
  scrape_interval: 15s       # 采集间隔
  evaluation_interval: 15s   # 规则评估间隔
  external_labels:           # 外部标签
    cluster: 'production'
    region: 'us-east-1'

# 告警管理器配置
alerting:
  alertmanagers:
    - static_configs:
        - targets: ['localhost:9093']

# 告警规则文件
rule_files:
  - "alerts/*.yml"
  - "recording_rules/*.yml"

# 采集配置
scrape_configs:
  # PostgreSQL 数据库
  - job_name: 'postgres'
    static_configs:
      - targets: ['localhost:9187']
        labels:
          instance: 'pg-primary'
          role: 'master'

  # Node Exporter (系统指标)
  - job_name: 'node'
    static_configs:
      - targets: ['localhost:9100']

  # Redis
  - job_name: 'redis'
    static_configs:
      - targets: ['localhost:9121']

  # Patroni (HA 指标)
  - job_name: 'patroni'
    static_configs:
      - targets: ['localhost:8008']
```

---

## Grafana 可视化

### 安装和配置

#### Docker Compose 部署

```yaml
# docker-compose.yml
services:
  grafana:
    image: grafana/grafana:10.2.0
    container_name: grafana
    restart: unless-stopped
    ports:
      - "3000:3000"
    environment:
      # 管理员配置
      - GF_SECURITY_ADMIN_USER=admin
      - GF_SECURITY_ADMIN_PASSWORD=secure_password

      # 匿名访问（可选）
      - GF_AUTH_ANONYMOUS_ENABLED=true
      - GF_AUTH_ANONYMOUS_ORG_ROLE=Viewer

      # 数据库配置（使用 PostgreSQL 存储）
      - GF_DATABASE_TYPE=postgres
      - GF_DATABASE_HOST=postgres:5432
      - GF_DATABASE_NAME=grafana
      - GF_DATABASE_USER=grafana
      - GF_DATABASE_PASSWORD=grafana_password

      # SMTP 配置（告警邮件）
      - GF_SMTP_ENABLED=true
      - GF_SMTP_HOST=smtp.gmail.com:587
      - GF_SMTP_USER=alerts@company.com
      - GF_SMTP_PASSWORD=smtp_password
      - GF_SMTP_FROM_ADDRESS=alerts@company.com

    volumes:
      - grafana_data:/var/lib/grafana
      - ./grafana/provisioning:/etc/grafana/provisioning
      - ./grafana/dashboards:/var/lib/grafana/dashboards

    networks:
      - monitoring

    depends_on:
      - prometheus

volumes:
  grafana_data:

networks:
  monitoring:
    driver: bridge
```

#### 配置文件结构

```
grafana/
├── provisioning/
│   ├── datasources/
│   │   └── prometheus.yml          # 数据源配置
│   ├── dashboards/
│   │   └── default.yml             # 仪表盘提供商
│   └── notifiers/
│       └── slack.yml               # 通知渠道
└── dashboards/
    ├── postgres.json               # PostgreSQL 仪表盘
    ├── system.json                 # 系统监控
    └── application.json            # 应用监控
```

### 数据源配置

#### 自动配置 Prometheus 数据源

```yaml
# grafana/provisioning/datasources/prometheus.yml
apiVersion: 1

datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
    editable: false
    jsonData:
      timeInterval: "15s"
      queryTimeout: "60s"
      httpMethod: "POST"
```

#### 手动添加数据源

1. 登录 Grafana (http://localhost:3000)
2. 左侧菜单 → Configuration → Data Sources
3. 点击 "Add data source"
4. 选择 "Prometheus"
5. 配置:
   - URL: `http://prometheus:9090`
   - Access: Server (default)
   - Scrape interval: `15s`
6. 点击 "Save & Test"

### 创建仪表盘

#### 基础面板类型

1. **Graph** - 时间序列图
   - 折线图
   - 面积图
   - 条形图

2. **Stat** - 单一统计值
   - 当前值
   - 趋势指示器
   - 颜色阈值

3. **Gauge** - 仪表盘
   - 百分比显示
   - 阈值范围

4. **Table** - 表格
   - 多列数据
   - 聚合计算

5. **Heatmap** - 热力图
   - 分布可视化
   - 直方图数据

#### 示例: PostgreSQL 连接数面板

```json
{
  "title": "Active Database Connections",
  "type": "graph",
  "targets": [
    {
      "expr": "pg_stat_activity_count{state=\"active\"}",
      "legendFormat": "Active Connections",
      "refId": "A"
    },
    {
      "expr": "pg_settings_max_connections",
      "legendFormat": "Max Connections",
      "refId": "B"
    }
  ],
  "fieldConfig": {
    "defaults": {
      "unit": "short",
      "thresholds": {
        "mode": "absolute",
        "steps": [
          {"value": 0, "color": "green"},
          {"value": 80, "color": "yellow"},
          {"value": 90, "color": "red"}
        ]
      }
    }
  },
  "options": {
    "legend": {
      "displayMode": "list",
      "placement": "bottom"
    },
    "tooltip": {
      "mode": "multi"
    }
  }
}
```

### 变量和模板

#### 定义变量

```json
{
  "templating": {
    "list": [
      {
        "name": "instance",
        "type": "query",
        "datasource": "Prometheus",
        "query": "label_values(pg_up, instance)",
        "refresh": 1,
        "multi": false,
        "includeAll": false
      },
      {
        "name": "database",
        "type": "query",
        "datasource": "Prometheus",
        "query": "label_values(pg_stat_database_numbackends{instance=\"$instance\"}, datname)",
        "refresh": 1,
        "multi": true,
        "includeAll": true
      },
      {
        "name": "interval",
        "type": "interval",
        "query": "1m,5m,10m,30m,1h",
        "auto": true,
        "auto_count": 30,
        "auto_min": "10s"
      }
    ]
  }
}
```

#### 使用变量

```promql
# 查询中使用变量
pg_stat_database_numbackends{instance="$instance", datname="$database"}

# 面板标题使用变量
"title": "Connections - $instance - $database"

# 重复面板（每个数据库一个面板）
"repeat": "database",
"repeatDirection": "h"
```

### 告警配置

#### 面板告警规则

```json
{
  "alert": {
    "name": "High Connection Usage",
    "conditions": [
      {
        "evaluator": {
          "type": "gt",
          "params": [90]
        },
        "operator": {
          "type": "and"
        },
        "query": {
          "params": ["A", "5m", "now"]
        },
        "reducer": {
          "type": "avg"
        },
        "type": "query"
      }
    ],
    "executionErrorState": "alerting",
    "frequency": "1m",
    "handler": 1,
    "message": "Database connection usage is above 90%",
    "name": "High Connection Usage",
    "noDataState": "no_data",
    "notifications": [
      {"uid": "slack-notifications"}
    ]
  }
}
```

---

## Exporter 配置

### postgres_exporter

#### 安装和配置

**Docker Compose**:
```yaml
# docker-compose.yml
services:
  postgres-exporter:
    image: prometheuscommunity/postgres-exporter:v0.15.0
    container_name: postgres-exporter
    restart: unless-stopped
    ports:
      - "9187:9187"
    environment:
      DATA_SOURCE_NAME: "postgresql://exporter:exporter_password@postgres:5432/postgres?sslmode=disable"

      # 自定义查询文件
      PG_EXPORTER_EXTEND_QUERY_PATH: "/etc/postgres_exporter/queries.yaml"

      # 禁用默认指标（可选）
      PG_EXPORTER_DISABLE_DEFAULT_METRICS: "false"

      # 禁用 settings 指标（可选）
      PG_EXPORTER_DISABLE_SETTINGS_METRICS: "false"

      # 自动发现数据库
      PG_EXPORTER_AUTO_DISCOVER_DATABASES: "true"

      # 排除的数据库
      PG_EXPORTER_EXCLUDE_DATABASES: "template0,template1"

    volumes:
      - ./postgres_exporter/queries.yaml:/etc/postgres_exporter/queries.yaml:ro

    networks:
      - monitoring

    depends_on:
      - postgres
```

#### 创建 Exporter 用户

```sql
-- 创建监控用户
CREATE USER exporter WITH PASSWORD 'exporter_password';

-- 授予必要权限
ALTER USER exporter SET SEARCH_PATH TO public, pg_catalog;

-- 授予系统视图访问权限
GRANT pg_monitor TO exporter;

-- 或者手动授予权限
GRANT SELECT ON pg_stat_database TO exporter;
GRANT SELECT ON pg_stat_replication TO exporter;
GRANT SELECT ON pg_stat_activity TO exporter;
GRANT SELECT ON pg_stat_user_tables TO exporter;
GRANT SELECT ON pg_stat_user_indexes TO exporter;
GRANT SELECT ON pg_statio_user_tables TO exporter;
GRANT SELECT ON pg_locks TO exporter;

-- 授予执行函数权限
GRANT EXECUTE ON FUNCTION pg_stat_statements_reset TO exporter;
```

#### 自定义查询配置

```yaml
# postgres_exporter/queries.yaml

# 慢查询统计
pg_slow_queries:
  query: |
    SELECT
      datname,
      usename,
      query,
      calls,
      total_time,
      mean_time,
      max_time
    FROM pg_stat_statements
    JOIN pg_database ON pg_stat_statements.dbid = pg_database.oid
    JOIN pg_user ON pg_stat_statements.userid = pg_user.usesysid
    WHERE mean_time > 1000  -- 平均执行时间 > 1s
    ORDER BY total_time DESC
    LIMIT 10

  metrics:
    - datname:
        usage: "LABEL"
        description: "Database name"
    - usename:
        usage: "LABEL"
        description: "User name"
    - query:
        usage: "LABEL"
        description: "Query text"
    - calls:
        usage: "COUNTER"
        description: "Number of times executed"
    - total_time:
        usage: "COUNTER"
        description: "Total time spent in milliseconds"
    - mean_time:
        usage: "GAUGE"
        description: "Mean time in milliseconds"
    - max_time:
        usage: "GAUGE"
        description: "Maximum time in milliseconds"

# 表膨胀检测
pg_table_bloat:
  query: |
    SELECT
      schemaname,
      tablename,
      pg_total_relation_size(schemaname||'.'||tablename) AS total_bytes,
      pg_relation_size(schemaname||'.'||tablename) AS table_bytes,
      pg_total_relation_size(schemaname||'.'||tablename) - pg_relation_size(schemaname||'.'||tablename) AS bloat_bytes,
      ROUND(100 * (pg_total_relation_size(schemaname||'.'||tablename) - pg_relation_size(schemaname||'.'||tablename))::numeric / NULLIF(pg_total_relation_size(schemaname||'.'||tablename), 0), 2) AS bloat_ratio
    FROM pg_tables
    WHERE schemaname NOT IN ('pg_catalog', 'information_schema')

  metrics:
    - schemaname:
        usage: "LABEL"
        description: "Schema name"
    - tablename:
        usage: "LABEL"
        description: "Table name"
    - total_bytes:
        usage: "GAUGE"
        description: "Total size in bytes"
    - table_bytes:
        usage: "GAUGE"
        description: "Table size in bytes"
    - bloat_bytes:
        usage: "GAUGE"
        description: "Bloat size in bytes"
    - bloat_ratio:
        usage: "GAUGE"
        description: "Bloat ratio in percentage"

# 锁等待统计
pg_lock_waits:
  query: |
    SELECT
      blocked.datname AS blocked_db,
      blocked.usename AS blocked_user,
      blocked.query AS blocked_query,
      blocking.datname AS blocking_db,
      blocking.usename AS blocking_user,
      blocking.query AS blocking_query,
      EXTRACT(EPOCH FROM (NOW() - blocked.query_start)) AS wait_seconds
    FROM pg_stat_activity AS blocked
    JOIN pg_locks AS blocked_locks ON blocked.pid = blocked_locks.pid
    JOIN pg_locks AS blocking_locks ON blocked_locks.locktype = blocking_locks.locktype
      AND blocked_locks.database IS NOT DISTINCT FROM blocking_locks.database
      AND blocked_locks.relation IS NOT DISTINCT FROM blocking_locks.relation
      AND blocked_locks.page IS NOT DISTINCT FROM blocking_locks.page
      AND blocked_locks.tuple IS NOT DISTINCT FROM blocking_locks.tuple
      AND blocked_locks.virtualxid IS NOT DISTINCT FROM blocking_locks.virtualxid
      AND blocked_locks.transactionid IS NOT DISTINCT FROM blocking_locks.transactionid
      AND blocked_locks.classid IS NOT DISTINCT FROM blocking_locks.classid
      AND blocked_locks.objid IS NOT DISTINCT FROM blocking_locks.objid
      AND blocked_locks.objsubid IS NOT DISTINCT FROM blocking_locks.objsubid
      AND blocked_locks.pid != blocking_locks.pid
    JOIN pg_stat_activity AS blocking ON blocking_locks.pid = blocking.pid
    WHERE NOT blocked_locks.granted

  metrics:
    - blocked_db:
        usage: "LABEL"
        description: "Blocked database"
    - blocked_user:
        usage: "LABEL"
        description: "Blocked user"
    - blocking_db:
        usage: "LABEL"
        description: "Blocking database"
    - blocking_user:
        usage: "LABEL"
        description: "Blocking user"
    - wait_seconds:
        usage: "GAUGE"
        description: "Wait time in seconds"

# 复制槽状态
pg_replication_slots:
  query: |
    SELECT
      slot_name,
      slot_type,
      database,
      active,
      pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn) AS lag_bytes
    FROM pg_replication_slots

  metrics:
    - slot_name:
        usage: "LABEL"
        description: "Replication slot name"
    - slot_type:
        usage: "LABEL"
        description: "Slot type (physical/logical)"
    - database:
        usage: "LABEL"
        description: "Database name"
    - active:
        usage: "GAUGE"
        description: "Is slot active (1=yes, 0=no)"
    - lag_bytes:
        usage: "GAUGE"
        description: "Replication lag in bytes"
```

#### Prometheus 采集配置

```yaml
# prometheus.yml
scrape_configs:
  - job_name: 'postgres'
    static_configs:
      - targets: ['postgres-exporter:9187']
        labels:
          cluster: 'production'
          instance: 'pg-primary'
          role: 'master'

    # 采集间隔
    scrape_interval: 15s
    scrape_timeout: 10s

    # 指标重标记
    metric_relabel_configs:
      # 删除不需要的指标
      - source_labels: [__name__]
        regex: 'pg_stat_database_(conflicts|deadlocks)_total'
        action: drop
```

### node_exporter

#### 安装和配置

**Docker Compose**:
```yaml
# docker-compose.yml
services:
  node-exporter:
    image: prom/node-exporter:v1.7.0
    container_name: node-exporter
    restart: unless-stopped
    ports:
      - "9100:9100"
    command:
      - '--path.procfs=/host/proc'
      - '--path.sysfs=/host/sys'
      - '--path.rootfs=/rootfs'
      - '--collector.filesystem.mount-points-exclude=^/(sys|proc|dev|host|etc)($$|/)'
      - '--collector.netclass.ignored-devices=^(veth|br-).*'
      - '--collector.netdev.device-exclude=^(veth|br-).*'
      # 启用额外的收集器
      - '--collector.systemd'
      - '--collector.processes'
      - '--collector.tcpstat'

    volumes:
      - /proc:/host/proc:ro
      - /sys:/host/sys:ro
      - /:/rootfs:ro

    networks:
      - monitoring

    # 主机网络模式（可选）
    # network_mode: host
```

#### 关键收集器

| 收集器 | 描述 | 默认启用 |
|--------|------|----------|
| `cpu` | CPU 使用率 | 是 |
| `meminfo` | 内存统计 | 是 |
| `diskstats` | 磁盘 I/O | 是 |
| `filesystem` | 文件系统使用率 | 是 |
| `netdev` | 网络接口统计 | 是 |
| `netstat` | 网络统计 | 是 |
| `loadavg` | 系统负载 | 是 |
| `systemd` | Systemd 服务状态 | 否 |
| `processes` | 进程统计 | 否 |
| `tcpstat` | TCP 连接状态 | 否 |

#### Prometheus 采集配置

```yaml
# prometheus.yml
scrape_configs:
  - job_name: 'node'
    static_configs:
      - targets: ['node-exporter:9100']
        labels:
          instance: 'db-server-01'
          environment: 'production'
```

### redis_exporter

#### 安装和配置

**Docker Compose**:
```yaml
# docker-compose.yml
services:
  redis-exporter:
    image: oliver006/redis_exporter:v1.55.0
    container_name: redis-exporter
    restart: unless-stopped
    ports:
      - "9121:9121"
    environment:
      # Redis 连接地址
      REDIS_ADDR: "redis://redis:6379"

      # Redis 密码
      REDIS_PASSWORD: "redis_password"

      # 检查键
      REDIS_EXPORTER_CHECK_KEYS: "user:*,session:*"

      # 检查单个键
      REDIS_EXPORTER_CHECK_SINGLE_KEYS: "config:app,stats:global"

      # 脚本
      REDIS_EXPORTER_SCRIPT: "/etc/redis_exporter/script.lua"

    volumes:
      - ./redis_exporter/script.lua:/etc/redis_exporter/script.lua:ro

    networks:
      - monitoring

    depends_on:
      - redis
```

#### 自定义 Lua 脚本

```lua
-- redis_exporter/script.lua

-- 获取数据库大小
return {
  dbsize = redis.call('DBSIZE'),

  -- 获取键空间统计
  keyspace = redis.call('INFO', 'keyspace'),

  -- 获取内存使用
  memory = redis.call('INFO', 'memory'),

  -- 获取复制信息
  replication = redis.call('INFO', 'replication'),

  -- 自定义统计
  custom_keys = redis.call('KEYS', 'user:*')
}
```

#### Prometheus 采集配置

```yaml
# prometheus.yml
scrape_configs:
  - job_name: 'redis'
    static_configs:
      - targets: ['redis-exporter:9121']
        labels:
          instance: 'redis-cache'
          role: 'cache'
```

### patroni metrics

#### Patroni REST API

Patroni 内置 REST API 提供健康检查和指标:

**端点**:
- `GET /health` - 健康检查
- `GET /metrics` - Prometheus 指标
- `GET /patroni` - 集群状态
- `GET /replica` - 副本检查
- `GET /master` - 主节点检查
- `GET /leader` - Leader 检查

#### 配置 Patroni 指标

```yaml
# patroni.yml
restapi:
  listen: 0.0.0.0:8008
  connect_address: patroni:8008

  # 启用 Prometheus 指标
  metrics:
    enabled: true

    # 自定义标签
    labels:
      cluster: 'pg-cluster'
      environment: 'production'
```

#### Prometheus 采集配置

```yaml
# prometheus.yml
scrape_configs:
  - job_name: 'patroni'
    static_configs:
      - targets:
          - 'patroni-1:8008'
          - 'patroni-2:8008'
          - 'patroni-3:8008'
        labels:
          cluster: 'pg-cluster'

    # 指标路径
    metrics_path: '/metrics'

    # 采集间隔
    scrape_interval: 10s
```

#### 关键 Patroni 指标

```promql
# Patroni 状态 (1=running, 0=stopped)
patroni_patroni_info{state="running"}

# 节点角色 (1=master, 0=replica)
patroni_postgres_running{role="master"}

# 复制延迟（字节）
patroni_postgres_streaming{application_name="patroni-2"}

# Timeline
patroni_postgres_timeline

# WAL 位置
patroni_postgres_wal_position

# 锁持有者
patroni_dcs_last_seen

# 故障转移计数
patroni_failover_count
```

---

## 关键指标说明

### 数据库连接数

#### 指标

```promql
# 当前活跃连接数
pg_stat_activity_count{state="active"}

# 总连接数
pg_stat_database_numbackends

# 最大连接数
pg_settings_max_connections

# 连接使用率 (%)
100 * sum(pg_stat_database_numbackends) / pg_settings_max_connections
```

#### 告警阈值

```yaml
# 连接数过高
- alert: HighDatabaseConnections
  expr: |
    100 * sum(pg_stat_database_numbackends) / pg_settings_max_connections > 80
  for: 5m
  labels:
    severity: warning
  annotations:
    summary: "Database connection usage is high"
    description: "Connection usage is {{ $value }}% (threshold: 80%)"

# 连接数接近上限
- alert: CriticalDatabaseConnections
  expr: |
    100 * sum(pg_stat_database_numbackends) / pg_settings_max_connections > 90
  for: 2m
  labels:
    severity: critical
  annotations:
    summary: "Database connection usage is critical"
    description: "Connection usage is {{ $value }}% (threshold: 90%)"
```

### 复制延迟

#### 指标

```promql
# 复制延迟（字节）
pg_stat_replication_pg_wal_lsn_diff

# 复制延迟（秒）
pg_replication_lag_seconds

# Patroni 复制延迟
patroni_postgres_streaming

# 复制槽延迟（字节）
pg_replication_slots_pg_wal_lsn_diff{slot_type="physical"}
```

#### 计算复制延迟

```promql
# 主从复制延迟（秒）
(
  pg_stat_replication_pg_wal_lsn_diff
  /
  1024  # 转换为 KB
  /
  avg(rate(pg_stat_database_xact_commit[5m]) + rate(pg_stat_database_xact_rollback[5m]))
)

# 或使用 pg_stat_replication 视图
EXTRACT(EPOCH FROM (now() - pg_last_xact_replay_timestamp()))
```

#### 告警阈值

```yaml
# 复制延迟过高（字节）
- alert: HighReplicationLagBytes
  expr: pg_stat_replication_pg_wal_lsn_diff > 100000000  # 100MB
  for: 5m
  labels:
    severity: warning
  annotations:
    summary: "Replication lag is high"
    description: "Replication lag is {{ $value | humanize }}B on {{ $labels.application_name }}"

# 复制延迟过高（秒）
- alert: HighReplicationLagSeconds
  expr: pg_replication_lag_seconds > 60  # 60秒
  for: 5m
  labels:
    severity: warning
  annotations:
    summary: "Replication lag is high"
    description: "Replication lag is {{ $value }}s on {{ $labels.application_name }}"

# 复制断开
- alert: ReplicationBroken
  expr: pg_stat_replication_pg_wal_lsn_diff == 0
  for: 1m
  labels:
    severity: critical
  annotations:
    summary: "Replication is broken"
    description: "Replication from {{ $labels.application_name }} is broken"
```

### 查询性能

#### 指标

```promql
# 平均查询时间（毫秒）
pg_stat_statements_mean_time_seconds * 1000

# 最大查询时间（毫秒）
pg_stat_statements_max_time_seconds * 1000

# 查询调用次数
pg_stat_statements_calls_total

# 查询总时间
pg_stat_statements_total_time_seconds

# 每秒查询数（QPS）
rate(pg_stat_database_xact_commit[5m]) + rate(pg_stat_database_xact_rollback[5m])

# 事务回滚率
rate(pg_stat_database_xact_rollback[5m]) / (rate(pg_stat_database_xact_commit[5m]) + rate(pg_stat_database_xact_rollback[5m]))
```

#### 慢查询分析

```promql
# TOP 10 慢查询（按平均时间）
topk(10, pg_stat_statements_mean_time_seconds{datname="mydb"}) * 1000

# TOP 10 慢查询（按总时间）
topk(10, pg_stat_statements_total_time_seconds{datname="mydb"})

# 超过 1 秒的查询
pg_stat_statements_mean_time_seconds > 1
```

#### 告警阈值

```yaml
# 慢查询告警
- alert: SlowQueries
  expr: pg_stat_statements_mean_time_seconds > 5  # 5秒
  for: 10m
  labels:
    severity: warning
  annotations:
    summary: "Slow queries detected"
    description: "Query {{ $labels.query }} average time is {{ $value }}s"

# 高 QPS
- alert: HighQPS
  expr: rate(pg_stat_database_xact_commit[5m]) > 10000
  for: 5m
  labels:
    severity: info
  annotations:
    summary: "High QPS detected"
    description: "QPS is {{ $value }} on {{ $labels.datname }}"

# 高回滚率
- alert: HighRollbackRate
  expr: |
    rate(pg_stat_database_xact_rollback[5m])
    /
    (rate(pg_stat_database_xact_commit[5m]) + rate(pg_stat_database_xact_rollback[5m]))
    > 0.1  # 10%
  for: 5m
  labels:
    severity: warning
  annotations:
    summary: "High transaction rollback rate"
    description: "Rollback rate is {{ $value | humanizePercentage }} on {{ $labels.datname }}"
```

### 缓存命中率

#### 指标

```promql
# PostgreSQL 缓存命中率
pg_stat_database_blks_hit / (pg_stat_database_blks_hit + pg_stat_database_blks_read)

# 表缓存命中率
pg_statio_user_tables_heap_blks_hit / (pg_statio_user_tables_heap_blks_hit + pg_statio_user_tables_heap_blks_read)

# 索引缓存命中率
pg_statio_user_indexes_idx_blks_hit / (pg_statio_user_indexes_idx_blks_hit + pg_statio_user_indexes_idx_blks_read)

# Redis 缓存命中率
redis_keyspace_hits_total / (redis_keyspace_hits_total + redis_keyspace_misses_total)
```

#### 计算缓存命中率

```promql
# PostgreSQL 整体缓存命中率（过去 5 分钟）
sum(rate(pg_stat_database_blks_hit[5m]))
/
(
  sum(rate(pg_stat_database_blks_hit[5m]))
  +
  sum(rate(pg_stat_database_blks_read[5m]))
)

# Redis 缓存命中率（过去 5 分钟）
sum(rate(redis_keyspace_hits_total[5m]))
/
(
  sum(rate(redis_keyspace_hits_total[5m]))
  +
  sum(rate(redis_keyspace_misses_total[5m]))
)
```

#### 告警阈值

```yaml
# PostgreSQL 缓存命中率低
- alert: LowCacheHitRatio
  expr: |
    sum(rate(pg_stat_database_blks_hit[5m]))
    /
    (sum(rate(pg_stat_database_blks_hit[5m])) + sum(rate(pg_stat_database_blks_read[5m])))
    < 0.95  # 95%
  for: 10m
  labels:
    severity: warning
  annotations:
    summary: "PostgreSQL cache hit ratio is low"
    description: "Cache hit ratio is {{ $value | humanizePercentage }} (threshold: 95%)"

# Redis 缓存命中率低
- alert: RedisLowCacheHitRatio
  expr: |
    sum(rate(redis_keyspace_hits_total[5m]))
    /
    (sum(rate(redis_keyspace_hits_total[5m])) + sum(rate(redis_keyspace_misses_total[5m])))
    < 0.80  # 80%
  for: 10m
  labels:
    severity: warning
  annotations:
    summary: "Redis cache hit ratio is low"
    description: "Cache hit ratio is {{ $value | humanizePercentage }} (threshold: 80%)"
```

### 磁盘 I/O

#### 指标

```promql
# 磁盘读取速率（字节/秒）
rate(node_disk_read_bytes_total[5m])

# 磁盘写入速率（字节/秒）
rate(node_disk_written_bytes_total[5m])

# 磁盘 I/O 时间（毫秒）
rate(node_disk_io_time_seconds_total[5m]) * 1000

# 磁盘 I/O 使用率 (%)
rate(node_disk_io_time_seconds_total[5m]) * 100

# PostgreSQL 块读取
rate(pg_stat_database_blks_read[5m])

# PostgreSQL 块写入
rate(pg_stat_bgwriter_buffers_backend[5m])
```

#### IOPS 计算

```promql
# 读 IOPS
rate(node_disk_reads_completed_total[5m])

# 写 IOPS
rate(node_disk_writes_completed_total[5m])

# 总 IOPS
rate(node_disk_reads_completed_total[5m]) + rate(node_disk_writes_completed_total[5m])

# 平均 I/O 延迟（毫秒）
rate(node_disk_read_time_seconds_total[5m]) / rate(node_disk_reads_completed_total[5m]) * 1000
```

#### 告警阈值

```yaml
# 高磁盘 I/O 使用率
- alert: HighDiskIOUsage
  expr: rate(node_disk_io_time_seconds_total[5m]) * 100 > 80
  for: 10m
  labels:
    severity: warning
  annotations:
    summary: "High disk I/O usage"
    description: "Disk I/O usage is {{ $value }}% on {{ $labels.device }}"

# 高 I/O 延迟
- alert: HighIOLatency
  expr: |
    rate(node_disk_read_time_seconds_total[5m]) / rate(node_disk_reads_completed_total[5m]) * 1000 > 100
  for: 10m
  labels:
    severity: warning
  annotations:
    summary: "High I/O latency"
    description: "Average I/O latency is {{ $value }}ms on {{ $labels.device }}"

# 磁盘空间不足
- alert: LowDiskSpace
  expr: |
    (node_filesystem_avail_bytes{mountpoint="/var/lib/postgresql"} / node_filesystem_size_bytes{mountpoint="/var/lib/postgresql"}) * 100 < 20
  for: 5m
  labels:
    severity: warning
  annotations:
    summary: "Low disk space"
    description: "Disk space is {{ $value }}% available on {{ $labels.mountpoint }}"
```

### CPU/内存使用

#### CPU 指标

```promql
# CPU 使用率 (%)
100 - (avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# CPU 核心数
count(node_cpu_seconds_total{mode="idle"}) without (cpu, mode)

# 系统负载（1 分钟）
node_load1

# 系统负载（5 分钟）
node_load5

# 系统负载（15 分钟）
node_load15

# PostgreSQL CPU 使用率（需要 pg_stat_statements）
# 无法直接获取，需要通过系统指标推算
```

#### 内存指标

```promql
# 内存使用率 (%)
100 * (1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes))

# 总内存（字节）
node_memory_MemTotal_bytes

# 可用内存（字节）
node_memory_MemAvailable_bytes

# 已用内存（字节）
node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes

# Swap 使用率 (%)
100 * (1 - (node_memory_SwapFree_bytes / node_memory_SwapTotal_bytes))

# PostgreSQL 共享缓冲区大小
pg_settings_shared_buffers_bytes
```

#### 告警阈值

```yaml
# 高 CPU 使用率
- alert: HighCPUUsage
  expr: 100 - (avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100) > 80
  for: 10m
  labels:
    severity: warning
  annotations:
    summary: "High CPU usage"
    description: "CPU usage is {{ $value }}% on {{ $labels.instance }}"

# 高系统负载
- alert: HighSystemLoad
  expr: node_load5 / count(node_cpu_seconds_total{mode="idle"}) without (cpu, mode) > 0.8
  for: 10m
  labels:
    severity: warning
  annotations:
    summary: "High system load"
    description: "System load is {{ $value }} on {{ $labels.instance }}"

# 高内存使用率
- alert: HighMemoryUsage
  expr: 100 * (1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) > 85
  for: 10m
  labels:
    severity: warning
  annotations:
    summary: "High memory usage"
    description: "Memory usage is {{ $value }}% on {{ $labels.instance }}"

# Swap 使用
- alert: SwapUsage
  expr: 100 * (1 - (node_memory_SwapFree_bytes / node_memory_SwapTotal_bytes)) > 20
  for: 5m
  labels:
    severity: warning
  annotations:
    summary: "Swap is being used"
    description: "Swap usage is {{ $value }}% on {{ $labels.instance }}"
```

---

## 告警规则配置

### 告警规则文件结构

```yaml
# alerts/postgres.yml

groups:
  - name: PostgreSQL
    interval: 30s  # 评估间隔
    rules:
      # 数据库宕机
      - alert: PostgreSQLDown
        expr: pg_up == 0
        for: 1m
        labels:
          severity: critical
          team: database
        annotations:
          summary: "PostgreSQL is down on {{ $labels.instance }}"
          description: "PostgreSQL instance {{ $labels.instance }} has been down for more than 1 minute"
          runbook_url: "https://wiki.company.com/runbooks/postgres-down"

      # 连接数过高
      - alert: HighConnectionCount
        expr: |
          100 * sum(pg_stat_database_numbackends) by (instance)
          /
          pg_settings_max_connections
          > 80
        for: 5m
        labels:
          severity: warning
          team: database
        annotations:
          summary: "High database connection usage on {{ $labels.instance }}"
          description: "Connection usage is {{ $value | humanizePercentage }} (threshold: 80%)"
          runbook_url: "https://wiki.company.com/runbooks/high-connections"

      # 复制延迟
      - alert: ReplicationLag
        expr: pg_replication_lag_seconds > 60
        for: 5m
        labels:
          severity: warning
          team: database
        annotations:
          summary: "Replication lag is high on {{ $labels.application_name }}"
          description: "Replication lag is {{ $value }}s (threshold: 60s)"
          runbook_url: "https://wiki.company.com/runbooks/replication-lag"

      # 死锁
      - alert: Deadlocks
        expr: increase(pg_stat_database_deadlocks[1h]) > 5
        for: 5m
        labels:
          severity: warning
          team: database
        annotations:
          summary: "Deadlocks detected on {{ $labels.datname }}"
          description: "{{ $value }} deadlocks in the last hour on database {{ $labels.datname }}"

      # 表膨胀
      - alert: TableBloat
        expr: pg_table_bloat_ratio > 30
        for: 1h
        labels:
          severity: info
          team: database
        annotations:
          summary: "Table bloat detected"
          description: "Table {{ $labels.schemaname }}.{{ $labels.tablename }} has {{ $value }}% bloat"
          runbook_url: "https://wiki.company.com/runbooks/table-bloat"
```

### 记录规则（Recording Rules）

记录规则用于预计算复杂查询，提高查询性能:

```yaml
# recording_rules/postgres.yml

groups:
  - name: PostgreSQL Recording Rules
    interval: 30s
    rules:
      # 连接使用率
      - record: postgres:connection_usage:percent
        expr: |
          100 * sum(pg_stat_database_numbackends) by (instance)
          /
          pg_settings_max_connections

      # 缓存命中率
      - record: postgres:cache_hit_ratio:rate5m
        expr: |
          sum(rate(pg_stat_database_blks_hit[5m])) by (instance, datname)
          /
          (
            sum(rate(pg_stat_database_blks_hit[5m])) by (instance, datname)
            +
            sum(rate(pg_stat_database_blks_read[5m])) by (instance, datname)
          )

      # QPS
      - record: postgres:queries:rate5m
        expr: |
          sum(rate(pg_stat_database_xact_commit[5m])) by (instance, datname)
          +
          sum(rate(pg_stat_database_xact_rollback[5m])) by (instance, datname)

      # 回滚率
      - record: postgres:rollback_ratio:rate5m
        expr: |
          sum(rate(pg_stat_database_xact_rollback[5m])) by (instance, datname)
          /
          (
            sum(rate(pg_stat_database_xact_commit[5m])) by (instance, datname)
            +
            sum(rate(pg_stat_database_xact_rollback[5m])) by (instance, datname)
          )

      # 平均查询时间
      - record: postgres:query_duration:avg
        expr: |
          avg(pg_stat_statements_mean_time_seconds) by (instance, datname)
```

### 告警分组和抑制

```yaml
# alertmanager.yml

route:
  # 默认接收者
  receiver: 'team-default'

  # 分组（相同标签的告警合并）
  group_by: ['alertname', 'cluster', 'instance']

  # 分组等待时间
  group_wait: 10s

  # 分组间隔
  group_interval: 5m

  # 重复告警间隔
  repeat_interval: 3h

  # 子路由
  routes:
    # 数据库团队
    - match:
        team: database
      receiver: 'team-database'
      group_by: ['alertname', 'instance']
      continue: true

    # 严重告警
    - match:
        severity: critical
      receiver: 'oncall-pager'
      group_wait: 5s
      repeat_interval: 30m

    # 警告级别
    - match:
        severity: warning
      receiver: 'team-slack'
      repeat_interval: 12h

    # 信息级别
    - match:
        severity: info
      receiver: 'team-email'
      repeat_interval: 24h

# 抑制规则（高级别告警抑制低级别）
inhibit_rules:
  # 数据库宕机时，抑制其他所有告警
  - source_match:
      alertname: 'PostgreSQLDown'
    target_match_re:
      alertname: '.+'
    equal: ['instance']

  # Critical 告警抑制 Warning 告警
  - source_match:
      severity: 'critical'
    target_match:
      severity: 'warning'
    equal: ['alertname', 'instance']
```

---

## 告警通知

### Email 通知

```yaml
# alertmanager.yml

receivers:
  - name: 'team-email'
    email_configs:
      - to: 'team@company.com'
        from: 'alerts@company.com'
        smarthost: 'smtp.gmail.com:587'
        auth_username: 'alerts@company.com'
        auth_password: 'smtp_password'

        # HTML 模板
        html: |
          {{ define "email.html" }}
          <h2>{{ .GroupLabels.alertname }}</h2>
          <p><strong>Status:</strong> {{ .Status }}</p>

          {{ range .Alerts }}
          <h3>{{ .Labels.instance }}</h3>
          <p>{{ .Annotations.summary }}</p>
          <p>{{ .Annotations.description }}</p>
          <p><a href="{{ .GeneratorURL }}">View in Prometheus</a></p>
          {{ end }}
          {{ end }}

        # 标题
        subject: '[{{ .Status | toUpper }}] {{ .GroupLabels.alertname }}'

        # 发送已解决的告警
        send_resolved: true
```

### Slack 通知

```yaml
# alertmanager.yml

receivers:
  - name: 'team-slack'
    slack_configs:
      - api_url: 'https://hooks.slack.com/services/XXX/YYY/ZZZ'
        channel: '#alerts'
        username: 'Prometheus'
        icon_emoji: ':warning:'

        # 标题
        title: '[{{ .Status | toUpper }}] {{ .GroupLabels.alertname }}'

        # 消息文本
        text: |
          {{ range .Alerts }}
          *Instance:* {{ .Labels.instance }}
          *Summary:* {{ .Annotations.summary }}
          *Description:* {{ .Annotations.description }}
          {{ end }}

        # 颜色
        color: '{{ if eq .Status "firing" }}danger{{ else }}good{{ end }}'

        # 发送已解决的告警
        send_resolved: true

        # 附加字段
        fields:
          - title: 'Severity'
            value: '{{ .GroupLabels.severity }}'
            short: true
          - title: 'Team'
            value: '{{ .GroupLabels.team }}'
            short: true
```

### 钉钉通知

钉钉需要自定义 Webhook 集成:

```yaml
# alertmanager.yml

receivers:
  - name: 'team-dingtalk'
    webhook_configs:
      - url: 'http://dingtalk-webhook:8060/dingtalk/webhook/send'
        send_resolved: true
```

**钉钉 Webhook 服务**（使用 prometheus-webhook-dingtalk）:

```yaml
# docker-compose.yml
services:
  dingtalk-webhook:
    image: timonwong/prometheus-webhook-dingtalk:v2.1.0
    container_name: dingtalk-webhook
    restart: unless-stopped
    ports:
      - "8060:8060"
    command:
      - '--ding.profile=ops=https://oapi.dingtalk.com/robot/send?access_token=YOUR_TOKEN'
      - '--template.file=/etc/prometheus-webhook-dingtalk/template.tmpl'
    volumes:
      - ./dingtalk/template.tmpl:/etc/prometheus-webhook-dingtalk/template.tmpl:ro
    networks:
      - monitoring
```

**钉钉消息模板**:

```go
// dingtalk/template.tmpl

{{ define "dingtalk.default.message" }}
{{- if gt (len .Alerts.Firing) 0 -}}
**[告警触发]**

{{ range $i, $alert := .Alerts.Firing }}
**告警名称:** {{ $alert.Labels.alertname }}
**告警级别:** {{ $alert.Labels.severity }}
**告警实例:** {{ $alert.Labels.instance }}
**告警摘要:** {{ $alert.Annotations.summary }}
**告警详情:** {{ $alert.Annotations.description }}
**触发时间:** {{ $alert.StartsAt.Format "2006-01-02 15:04:05" }}
---
{{ end }}
{{- end }}

{{- if gt (len .Alerts.Resolved) 0 -}}
**[告警恢复]**

{{ range $i, $alert := .Alerts.Resolved }}
**告警名称:** {{ $alert.Labels.alertname }}
**告警实例:** {{ $alert.Labels.instance }}
**恢复时间:** {{ $alert.EndsAt.Format "2006-01-02 15:04:05" }}
---
{{ end }}
{{- end }}
{{ end }}
```

### PagerDuty 通知

```yaml
# alertmanager.yml

receivers:
  - name: 'oncall-pager'
    pagerduty_configs:
      - service_key: 'YOUR_PAGERDUTY_SERVICE_KEY'
        severity: '{{ .GroupLabels.severity }}'
        description: '{{ .GroupLabels.alertname }}: {{ .Annotations.summary }}'
        details:
          firing: '{{ .Alerts.Firing | len }}'
          resolved: '{{ .Alerts.Resolved | len }}'
          num_firing: '{{ .Alerts.Firing | len }}'
          num_resolved: '{{ .Alerts.Resolved | len }}'
        send_resolved: true
```

### Webhook 通知

自定义 Webhook 接收器:

```yaml
# alertmanager.yml

receivers:
  - name: 'custom-webhook'
    webhook_configs:
      - url: 'http://your-service:8080/alerts'
        send_resolved: true

        # 自定义 HTTP 头
        http_config:
          bearer_token: 'YOUR_AUTH_TOKEN'
```

**Webhook 请求格式**:

```json
{
  "version": "4",
  "groupKey": "{}:{alertname=\"HighConnectionCount\"}",
  "truncatedAlerts": 0,
  "status": "firing",
  "receiver": "custom-webhook",
  "groupLabels": {
    "alertname": "HighConnectionCount"
  },
  "commonLabels": {
    "alertname": "HighConnectionCount",
    "instance": "pg-primary",
    "severity": "warning"
  },
  "commonAnnotations": {
    "summary": "High database connection usage",
    "description": "Connection usage is 85%"
  },
  "externalURL": "http://alertmanager:9093",
  "alerts": [
    {
      "status": "firing",
      "labels": {
        "alertname": "HighConnectionCount",
        "instance": "pg-primary",
        "severity": "warning"
      },
      "annotations": {
        "summary": "High database connection usage",
        "description": "Connection usage is 85%"
      },
      "startsAt": "2025-11-12T10:00:00Z",
      "endsAt": "0001-01-01T00:00:00Z",
      "generatorURL": "http://prometheus:9090/graph?g0.expr=..."
    }
  ]
}
```

---

## Grafana 仪表盘配置

### 自动配置仪表盘

```yaml
# grafana/provisioning/dashboards/default.yml

apiVersion: 1

providers:
  - name: 'Default'
    orgId: 1
    folder: ''
    type: file
    disableDeletion: false
    updateIntervalSeconds: 10
    allowUiUpdates: true
    options:
      path: /var/lib/grafana/dashboards
      foldersFromFilesStructure: true
```

### 导入预制仪表盘

#### PostgreSQL Dashboard (ID: 9628)

**通过 UI 导入**:
1. 登录 Grafana
2. 左侧菜单 → Dashboards → Import
3. 输入 Dashboard ID: `9628`
4. 选择 Prometheus 数据源
5. 点击 "Import"

**通过 API 导入**:

```bash
# 下载仪表盘 JSON
curl -o postgres-dashboard.json \
  https://grafana.com/api/dashboards/9628/revisions/1/download

# 导入到 Grafana
curl -X POST \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d @postgres-dashboard.json \
  http://localhost:3000/api/dashboards/db
```

**通过配置文件导入**:

```bash
# 下载仪表盘
curl -o grafana/dashboards/postgres.json \
  https://grafana.com/api/dashboards/9628/revisions/1/download

# Grafana 会自动加载
```

#### 其他推荐仪表盘

| 仪表盘 | ID | 描述 |
|--------|-----|------|
| Node Exporter Full | 1860 | 完整系统监控 |
| PostgreSQL Database | 9628 | PostgreSQL 详细指标 |
| Redis Dashboard | 763 | Redis 监控 |
| Patroni Dashboard | 11156 | Patroni 高可用监控 |

### 自定义仪表盘

#### 仪表盘 JSON 结构

```json
{
  "dashboard": {
    "id": null,
    "uid": "postgres-overview",
    "title": "PostgreSQL Overview",
    "tags": ["postgres", "database"],
    "timezone": "browser",
    "schemaVersion": 38,
    "version": 1,
    "refresh": "30s",

    "panels": [
      {
        "id": 1,
        "title": "Active Connections",
        "type": "stat",
        "gridPos": {"h": 8, "w": 6, "x": 0, "y": 0},

        "targets": [
          {
            "expr": "pg_stat_activity_count{state=\"active\"}",
            "refId": "A"
          }
        ],

        "fieldConfig": {
          "defaults": {
            "unit": "short",
            "thresholds": {
              "mode": "absolute",
              "steps": [
                {"value": null, "color": "green"},
                {"value": 50, "color": "yellow"},
                {"value": 80, "color": "red"}
              ]
            }
          }
        },

        "options": {
          "colorMode": "background",
          "graphMode": "area",
          "justifyMode": "auto",
          "orientation": "auto",
          "reduceOptions": {
            "values": false,
            "calcs": ["lastNotNull"]
          }
        }
      },

      {
        "id": 2,
        "title": "Queries Per Second",
        "type": "graph",
        "gridPos": {"h": 8, "w": 12, "x": 6, "y": 0},

        "targets": [
          {
            "expr": "rate(pg_stat_database_xact_commit{datname=\"$database\"}[5m]) + rate(pg_stat_database_xact_rollback{datname=\"$database\"}[5m])",
            "legendFormat": "QPS - {{datname}}",
            "refId": "A"
          }
        ],

        "fieldConfig": {
          "defaults": {
            "unit": "ops",
            "custom": {
              "drawStyle": "line",
              "lineInterpolation": "smooth",
              "fillOpacity": 10
            }
          }
        }
      }
    ],

    "templating": {
      "list": [
        {
          "name": "database",
          "type": "query",
          "datasource": "Prometheus",
          "query": "label_values(pg_stat_database_numbackends, datname)",
          "refresh": 1,
          "multi": true,
          "includeAll": true
        }
      ]
    }
  },

  "overwrite": true
}
```

---

## PromQL 查询语言

### 基础查询

#### 即时向量（Instant Vector）

```promql
# 查询当前值
pg_stat_activity_count{state="active"}

# 带标签过滤
pg_stat_database_numbackends{datname="mydb", instance="pg-primary"}

# 标签匹配
pg_stat_database_numbackends{datname=~"prod_.*"}  # 正则匹配
pg_stat_database_numbackends{datname!="template0"}  # 不等于
pg_stat_database_numbackends{datname=~"db1|db2"}  # 多个值
```

#### 区间向量（Range Vector）

```promql
# 过去 5 分钟的数据
pg_stat_database_xact_commit[5m]

# 过去 1 小时的数据
node_cpu_seconds_total[1h]
```

### 聚合函数

```promql
# 求和
sum(pg_stat_database_numbackends)

# 平均值
avg(pg_stat_statements_mean_time_seconds)

# 最大值
max(pg_stat_activity_count)

# 最小值
min(node_memory_MemAvailable_bytes)

# 计数
count(pg_stat_activity_count{state="active"})

# 分组聚合
sum(pg_stat_database_numbackends) by (instance)
avg(pg_stat_statements_mean_time_seconds) by (datname, queryid)

# 不包含特定标签
sum(pg_stat_database_numbackends) without (datid)
```

### 速率函数

```promql
# rate() - 每秒增长率（Counter）
rate(pg_stat_database_xact_commit[5m])

# irate() - 瞬时增长率（更敏感）
irate(pg_stat_database_xact_commit[5m])

# increase() - 增长量
increase(pg_stat_database_deadlocks[1h])

# delta() - 变化量（Gauge）
delta(pg_stat_database_numbackends[5m])
```

### 数学运算

```promql
# 加法
pg_stat_database_xact_commit + pg_stat_database_xact_rollback

# 减法
node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes

# 乘法
rate(pg_stat_database_xact_commit[5m]) * 60

# 除法（计算百分比）
100 * (node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes) / node_memory_MemTotal_bytes

# 模运算
node_cpu_seconds_total % 60
```

### 比较运算

```promql
# 大于
pg_stat_activity_count > 50

# 小于等于
node_memory_MemAvailable_bytes <= 1073741824  # 1GB

# 等于
pg_replication_role == 1  # 1=master

# 不等于
pg_stat_database_numbackends != 0
```

### 时间函数

```promql
# 当前时间戳
time()

# 一天前
time() - 86400

# 小时
hour(time())

# 星期几
day_of_week(time())

# 月份
month(time())
```

### 高级函数

#### topk/bottomk - TOP N

```promql
# TOP 10 最慢的查询
topk(10, pg_stat_statements_mean_time_seconds)

# BOTTOM 5 缓存命中率最低的表
bottomk(5, pg_statio_user_tables_heap_blks_hit / (pg_statio_user_tables_heap_blks_hit + pg_statio_user_tables_heap_blks_read))
```

#### histogram_quantile - 分位数

```promql
# 95 分位延迟
histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m]))

# 50 分位（中位数）
histogram_quantile(0.50, rate(http_request_duration_seconds_bucket[5m]))

# 99 分位
histogram_quantile(0.99, rate(http_request_duration_seconds_bucket[5m]))
```

#### predict_linear - 线性预测

```promql
# 预测 4 小时后磁盘使用量
predict_linear(node_filesystem_avail_bytes[1h], 4*3600)

# 预测磁盘何时用尽（秒）
(node_filesystem_avail_bytes - predict_linear(node_filesystem_avail_bytes[1h], 3600))
/
-deriv(node_filesystem_avail_bytes[1h])
```

#### deriv - 导数（变化率）

```promql
# 内存使用量的变化率（字节/秒）
deriv(node_memory_MemAvailable_bytes[5m])

# 连接数增长速度
deriv(pg_stat_database_numbackends[5m])
```

#### changes - 变化次数

```promql
# 过去 1 小时状态变化次数
changes(pg_stat_activity_count{state="active"}[1h])
```

#### resets - 重置次数

```promql
# Counter 重置次数（如服务重启）
resets(pg_stat_database_xact_commit[1d])
```

### 实用查询示例

#### 数据库性能

```promql
# QPS（每秒查询数）
sum(rate(pg_stat_database_xact_commit[5m]) + rate(pg_stat_database_xact_rollback[5m])) by (datname)

# TPS（每秒事务数）
sum(rate(pg_stat_database_xact_commit[5m])) by (datname)

# 缓存命中率
sum(rate(pg_stat_database_blks_hit[5m])) / (sum(rate(pg_stat_database_blks_hit[5m])) + sum(rate(pg_stat_database_blks_read[5m])))

# 平均查询时间（毫秒）
avg(pg_stat_statements_mean_time_seconds) * 1000

# TOP 5 最慢的查询
topk(5, pg_stat_statements_mean_time_seconds{datname="mydb"}) * 1000

# 活跃连接数趋势
pg_stat_activity_count{state="active"}

# 长时间运行的查询（超过 5 分钟）
count(pg_stat_activity_max_tx_duration > 300)
```

#### 系统资源

```promql
# CPU 使用率
100 - (avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# 内存使用率
100 * (1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes))

# 磁盘使用率
100 * (1 - (node_filesystem_avail_bytes{mountpoint="/var/lib/postgresql"} / node_filesystem_size_bytes{mountpoint="/var/lib/postgresql"}))

# 磁盘 I/O 使用率
rate(node_disk_io_time_seconds_total[5m]) * 100

# 网络流量（接收）
rate(node_network_receive_bytes_total{device!~"lo|veth.*"}[5m])

# 网络流量（发送）
rate(node_network_transmit_bytes_total{device!~"lo|veth.*"}[5m])
```

#### 复制和高可用

```promql
# 复制延迟（字节）
pg_stat_replication_pg_wal_lsn_diff

# 复制延迟（秒）
pg_replication_lag_seconds

# 复制槽数量
count(pg_replication_slots_active == 1)

# Patroni 集群状态
patroni_patroni_info{state="running"}

# Patroni 节点角色
patroni_postgres_running{role="master"}

# 故障转移次数
increase(patroni_failover_count[1d])
```

---

## 日志聚合

### Loki + Promtail

#### 架构

```
┌──────────┐     Push      ┌──────┐     Query     ┌─────────┐
│ Promtail │ ────────────▶ │ Loki │ ◀──────────── │ Grafana │
└──────────┘               └──────┘               └─────────┘
     │                         │
     │                         │
     ▼                         ▼
┌─────────┐               ┌────────┐
│ Logs    │               │ Object │
│ Files   │               │Storage │
└─────────┘               └────────┘
```

#### Docker Compose 配置

```yaml
# docker-compose.yml
services:
  loki:
    image: grafana/loki:2.9.0
    container_name: loki
    restart: unless-stopped
    ports:
      - "3100:3100"
    command: -config.file=/etc/loki/local-config.yaml
    volumes:
      - loki_data:/loki
      - ./loki/config.yaml:/etc/loki/local-config.yaml:ro
    networks:
      - monitoring

  promtail:
    image: grafana/promtail:2.9.0
    container_name: promtail
    restart: unless-stopped
    volumes:
      - /var/log:/var/log:ro
      - /var/lib/docker/containers:/var/lib/docker/containers:ro
      - ./promtail/config.yaml:/etc/promtail/config.yaml:ro
    command: -config.file=/etc/promtail/config.yaml
    networks:
      - monitoring
    depends_on:
      - loki

volumes:
  loki_data:
```

#### Loki 配置

```yaml
# loki/config.yaml

auth_enabled: false

server:
  http_listen_port: 3100
  grpc_listen_port: 9096

common:
  path_prefix: /loki
  storage:
    filesystem:
      chunks_directory: /loki/chunks
      rules_directory: /loki/rules
  replication_factor: 1
  ring:
    instance_addr: 127.0.0.1
    kvstore:
      store: inmemory

schema_config:
  configs:
    - from: 2020-10-24
      store: boltdb-shipper
      object_store: filesystem
      schema: v11
      index:
        prefix: index_
        period: 24h

storage_config:
  boltdb_shipper:
    active_index_directory: /loki/boltdb-shipper-active
    cache_location: /loki/boltdb-shipper-cache
    cache_ttl: 24h
    shared_store: filesystem
  filesystem:
    directory: /loki/chunks

limits_config:
  reject_old_samples: true
  reject_old_samples_max_age: 168h  # 7 days
  ingestion_rate_mb: 16
  ingestion_burst_size_mb: 32

chunk_store_config:
  max_look_back_period: 0s

table_manager:
  retention_deletes_enabled: true
  retention_period: 168h  # 7 days

compactor:
  working_directory: /loki/compactor
  shared_store: filesystem
  compaction_interval: 10m
  retention_enabled: true
  retention_delete_delay: 2h
  retention_delete_worker_count: 150
```

#### Promtail 配置

```yaml
# promtail/config.yaml

server:
  http_listen_port: 9080
  grpc_listen_port: 0

positions:
  filename: /tmp/positions.yaml

clients:
  - url: http://loki:3100/loki/api/v1/push

scrape_configs:
  # PostgreSQL 日志
  - job_name: postgres
    static_configs:
      - targets:
          - localhost
        labels:
          job: postgres
          __path__: /var/log/postgresql/*.log

    pipeline_stages:
      # 解析 PostgreSQL 日志格式
      - regex:
          expression: '^(?P<timestamp>\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d{3} \w+) \[(?P<pid>\d+)\] (?P<level>\w+):  (?P<message>.*)$'

      # 提取标签
      - labels:
          level:
          pid:

      # 时间戳
      - timestamp:
          source: timestamp
          format: '2006-01-02 15:04:05.000 MST'

  # Docker 容器日志
  - job_name: docker
    static_configs:
      - targets:
          - localhost
        labels:
          job: docker
          __path__: /var/lib/docker/containers/*/*.log

    pipeline_stages:
      # 解析 Docker JSON 日志
      - json:
          expressions:
            log: log
            stream: stream
            time: time

      # 提取容器信息
      - regex:
          source: filename
          expression: '/var/lib/docker/containers/(?P<container_id>[a-f0-9]{64})/[a-f0-9]{64}-json.log'

      # 标签
      - labels:
          stream:
          container_id:

      # 输出
      - output:
          source: log

  # Systemd 日志
  - job_name: systemd
    journal:
      json: false
      max_age: 12h
      path: /var/log/journal
      labels:
        job: systemd

    relabel_configs:
      - source_labels: ['__journal__systemd_unit']
        target_label: 'unit'
```

#### Grafana 配置 Loki 数据源

```yaml
# grafana/provisioning/datasources/loki.yml

apiVersion: 1

datasources:
  - name: Loki
    type: loki
    access: proxy
    url: http://loki:3100
    isDefault: false
    editable: false
    jsonData:
      maxLines: 1000
```

---

## 分布式追踪

### Jaeger

#### 架构

```
┌─────────┐     Spans     ┌───────────┐     Query     ┌────────┐
│ Service │ ────────────▶ │  Jaeger   │ ◀──────────── │Jaeger  │
│         │               │ Collector │               │  UI    │
└─────────┘               └─────┬─────┘               └────────┘
                                │
                                ▼
                          ┌──────────┐
                          │ Storage  │
                          │(ES/Cassandra)│
                          └──────────┘
```

#### Docker Compose 配置

```yaml
# docker-compose.yml
services:
  jaeger:
    image: jaegertracing/all-in-one:1.51
    container_name: jaeger
    restart: unless-stopped
    ports:
      - "5775:5775/udp"    # Zipkin compact thrift
      - "6831:6831/udp"    # Jaeger compact thrift
      - "6832:6832/udp"    # Jaeger binary thrift
      - "5778:5778"        # Sampling config
      - "16686:16686"      # Jaeger UI
      - "14268:14268"      # Jaeger collector HTTP
      - "14250:14250"      # Jaeger gRPC
      - "9411:9411"        # Zipkin compatible endpoint
    environment:
      COLLECTOR_ZIPKIN_HOST_PORT: ":9411"
      COLLECTOR_OTLP_ENABLED: true
    networks:
      - monitoring
```

#### 应用集成（Elysia + OpenTelemetry）

```typescript
// src/plugins/tracing.ts

import { Elysia } from 'elysia'
import { NodeTracerProvider } from '@opentelemetry/sdk-trace-node'
import { registerInstrumentations } from '@opentelemetry/instrumentation'
import { HttpInstrumentation } from '@opentelemetry/instrumentation-http'
import { PgInstrumentation } from '@opentelemetry/instrumentation-pg'
import { JaegerExporter } from '@opentelemetry/exporter-jaeger'
import { Resource } from '@opentelemetry/resources'
import { SemanticResourceAttributes } from '@opentelemetry/semantic-conventions'

const provider = new NodeTracerProvider({
  resource: new Resource({
    [SemanticResourceAttributes.SERVICE_NAME]: 'repair-api',
    [SemanticResourceAttributes.SERVICE_VERSION]: '1.0.0',
  }),
})

// Jaeger Exporter
const exporter = new JaegerExporter({
  endpoint: 'http://jaeger:14268/api/traces',
})

provider.addSpanProcessor(
  new BatchSpanProcessor(exporter)
)

// 注册自动化 instrumentation
registerInstrumentations({
  instrumentations: [
    new HttpInstrumentation(),
    new PgInstrumentation(),
  ],
})

provider.register()

export const tracing = new Elysia({ name: 'tracing' })
  .derive(({ request }) => {
    const tracer = trace.getTracer('repair-api')
    const span = tracer.startSpan('http.request', {
      attributes: {
        'http.method': request.method,
        'http.url': request.url,
      },
    })

    return {
      span,
      tracer,
    }
  })
  .onAfterHandle(({ span }) => {
    span.end()
  })
```

---

## 故障诊断流程

### 数据库连接问题

**症状**:
- 应用无法连接数据库
- 连接超时
- "too many clients" 错误

**诊断步骤**:

1. **检查数据库状态**
```promql
# 数据库是否运行
pg_up

# Patroni 状态
patroni_patroni_info{state="running"}
```

2. **检查连接数**
```promql
# 当前连接数
pg_stat_database_numbackends

# 连接使用率
100 * sum(pg_stat_database_numbackends) / pg_settings_max_connections

# 各状态连接数
sum(pg_stat_activity_count) by (state)
```

3. **查看日志**
```logql
# Loki 查询 PostgreSQL 日志
{job="postgres"} |= "connection" | level="error"
```

4. **解决方案**
```sql
-- 查看活跃连接
SELECT pid, usename, application_name, client_addr, state, query_start, query
FROM pg_stat_activity
WHERE state != 'idle'
ORDER BY query_start;

-- 杀死空闲连接
SELECT pg_terminate_backend(pid)
FROM pg_stat_activity
WHERE state = 'idle'
  AND query_start < now() - interval '1 hour';

-- 增加最大连接数（需要重启）
ALTER SYSTEM SET max_connections = 200;
```

### 复制延迟问题

**症状**:
- 主从数据不一致
- 读副本数据延迟
- 复制延迟告警

**诊断步骤**:

1. **检查复制延迟**
```promql
# 复制延迟（字节）
pg_stat_replication_pg_wal_lsn_diff

# 复制延迟（秒）
pg_replication_lag_seconds

# Patroni 复制状态
patroni_postgres_streaming
```

2. **检查复制槽**
```sql
-- 查看复制槽状态
SELECT slot_name, slot_type, database, active,
       pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn) AS lag_bytes
FROM pg_replication_slots;
```

3. **检查网络和磁盘 I/O**
```promql
# 网络流量
rate(node_network_transmit_bytes_total[5m])

# 磁盘 I/O
rate(node_disk_io_time_seconds_total[5m])
```

4. **解决方案**
```sql
-- 删除不活跃的复制槽
SELECT pg_drop_replication_slot('slot_name');

-- 增加 WAL 保留
ALTER SYSTEM SET wal_keep_size = '10GB';

-- 增加 max_wal_senders
ALTER SYSTEM SET max_wal_senders = 10;

-- 重新配置 Patroni
# patroni.yml
patroni:
  synchronous_mode: true
  synchronous_node_count: 1
```

### 查询性能问题

**症状**:
- 查询响应缓慢
- 高 CPU 使用率
- 慢查询日志增多

**诊断步骤**:

1. **查看慢查询**
```promql
# TOP 10 慢查询
topk(10, pg_stat_statements_mean_time_seconds{datname="mydb"})

# 查询调用次数
pg_stat_statements_calls_total
```

2. **检查锁等待**
```sql
-- 查看锁等待
SELECT blocked.pid AS blocked_pid,
       blocked.query AS blocked_query,
       blocking.pid AS blocking_pid,
       blocking.query AS blocking_query
FROM pg_stat_activity AS blocked
JOIN pg_locks AS blocked_locks ON blocked.pid = blocked_locks.pid
JOIN pg_locks AS blocking_locks ON blocked_locks.locktype = blocking_locks.locktype
JOIN pg_stat_activity AS blocking ON blocking_locks.pid = blocking.pid
WHERE NOT blocked_locks.granted AND blocking_locks.granted;
```

3. **检查索引使用**
```sql
-- 查看未使用的索引
SELECT schemaname, tablename, indexname, idx_scan
FROM pg_stat_user_indexes
WHERE idx_scan = 0
  AND indexname NOT LIKE '%_pkey';

-- 查看表扫描
SELECT schemaname, tablename, seq_scan, seq_tup_read, idx_scan, idx_tup_fetch
FROM pg_stat_user_tables
ORDER BY seq_scan DESC
LIMIT 10;
```

4. **解决方案**
```sql
-- EXPLAIN ANALYZE 查询
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM users WHERE email = 'user@example.com';

-- 创建索引
CREATE INDEX CONCURRENTLY idx_users_email ON users(email);

-- 更新统计信息
ANALYZE users;

-- 调整配置
ALTER SYSTEM SET work_mem = '256MB';
ALTER SYSTEM SET shared_buffers = '4GB';
```

---

## 性能瓶颈分析

### CPU 瓶颈

**诊断**:

```promql
# CPU 使用率
100 - (avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# 系统负载
node_load5 / count(node_cpu_seconds_total{mode="idle"}) without (cpu, mode)

# CPU 等待 I/O 时间
rate(node_cpu_seconds_total{mode="iowait"}[5m]) * 100
```

**优化**:
1. 优化查询（使用索引）
2. 减少全表扫描
3. 使用连接池
4. 垂直扩展（增加 CPU 核心）
5. 水平扩展（读写分离）

### 内存瓶颈

**诊断**:

```promql
# 内存使用率
100 * (1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes))

# Swap 使用
node_memory_SwapTotal_bytes - node_memory_SwapFree_bytes

# PostgreSQL 缓存命中率
sum(rate(pg_stat_database_blks_hit[5m])) / (sum(rate(pg_stat_database_blks_hit[5m])) + sum(rate(pg_stat_database_blks_read[5m])))
```

**优化**:
1. 增加 `shared_buffers`
2. 调整 `effective_cache_size`
3. 优化 `work_mem`
4. 垂直扩展（增加内存）

### 磁盘 I/O 瓶颈

**诊断**:

```promql
# 磁盘 I/O 使用率
rate(node_disk_io_time_seconds_total[5m]) * 100

# 磁盘读写速率
rate(node_disk_read_bytes_total[5m])
rate(node_disk_written_bytes_total[5m])

# 平均 I/O 延迟
rate(node_disk_read_time_seconds_total[5m]) / rate(node_disk_reads_completed_total[5m]) * 1000

# PostgreSQL WAL 写入
rate(pg_stat_bgwriter_buffers_backend[5m])
```

**优化**:
1. 使用 SSD
2. RAID 配置
3. 分离 WAL 和数据目录
4. 增加 `wal_buffers`
5. 调整 `checkpoint_timeout` 和 `max_wal_size`

### 网络瓶颈

**诊断**:

```promql
# 网络流量（接收）
rate(node_network_receive_bytes_total[5m])

# 网络流量（发送）
rate(node_network_transmit_bytes_total[5m])

# 网络错误
rate(node_network_receive_errs_total[5m])
rate(node_network_transmit_errs_total[5m])
```

**优化**:
1. 减少查询返回的数据量
2. 使用分页
3. 压缩数据传输
4. 使用本地缓存
5. 升级网络带宽

---

## 总结

本文档涵盖了完整的监控系统配置，包括:

1. **Prometheus** - 指标采集和存储
2. **Grafana** - 可视化仪表盘
3. **Exporters** - PostgreSQL、Node、Redis、Patroni
4. **告警** - 规则配置和多渠道通知
5. **日志聚合** - Loki + Promtail
6. **分布式追踪** - Jaeger + OpenTelemetry
7. **故障诊断** - 常见问题排查流程
8. **性能分析** - 瓶颈定位和优化

**下一步**:
- 参考 `09-backup-recovery.md` 了解备份和恢复策略
- 参考 `10-security.md` 了解安全加固措施
