# HAProxy 负载均衡配置指南

## 目录

1. [HAProxy 简介](#haproxy-简介)
2. [架构设计](#架构设计)
3. [安装与配置](#安装与配置)
4. [负载均衡算法](#负载均衡算法)
5. [健康检查](#健康检查)
6. [读写分离](#读写分离)
7. [后端服务器管理](#后端服务器管理)
8. [统计页面](#统计页面)
9. [ACL 规则](#acl-规则)
10. [日志配置](#日志配置)
11. [性能调优](#性能调优)
12. [高可用配置](#高可用配置)
13. [监控 HAProxy](#监控-haproxy)
14. [故障排查](#故障排查)
15. [最佳实践](#最佳实践)

---

## HAProxy 简介

### 什么是 HAProxy

HAProxy (High Availability Proxy) 是一个免费、快速且可靠的解决方案，提供高可用性、负载均衡和基于 TCP 和 HTTP 的应用程序代理。

**核心特性**:
- **高性能**: 单进程事件驱动模型，支持数万并发连接
- **负载均衡**: 多种算法支持（roundrobin、leastconn、source 等）
- **健康检查**: 主动探测后端服务状态
- **会话保持**: 支持多种会话持久化方式
- **SSL/TLS**: 支持 SSL 卸载和加密
- **统计页面**: 实时监控和管理界面
- **ACL 规则**: 灵活的请求路由和过滤

### 为什么需要 HAProxy

在 PostgreSQL 高可用架构中，HAProxy 扮演以下角色：

1. **流量分发**: 将客户端请求分发到多个数据库实例
2. **读写分离**: 将写请求路由到主库，读请求路由到从库
3. **故障转移**: 自动检测故障节点并移除
4. **负载均衡**: 平衡多个从库的读取负载
5. **单一入口**: 为应用提供统一的数据库访问地址
6. **连接管理**: 控制并发连接数，防止数据库过载

---

## 架构设计

### 典型部署架构

```
                    ┌──────────────────┐
                    │  Application     │
                    └────────┬─────────┘
                             │
                    ┌────────▼─────────┐
                    │  HAProxy VIP     │
                    │  192.168.1.100   │
                    └────────┬─────────┘
                             │
            ┌────────────────┼────────────────┐
            │                │                │
    ┌───────▼───────┐ ┌─────▼──────┐ ┌──────▼───────┐
    │  HAProxy-1    │ │ HAProxy-2  │ │  HAProxy-3   │
    │  (Master)     │ │  (Backup)  │ │  (Backup)    │
    └───────┬───────┘ └─────┬──────┘ └──────┬───────┘
            │               │               │
            └───────┬───────┴───────┬───────┘
                    │               │
        ┌───────────┼───────────────┼───────────┐
        │           │               │           │
┌───────▼────┐ ┌───▼─────┐ ┌──────▼─────┐ ┌───▼──────┐
│ PostgreSQL │ │PostgreSQL│ │ PostgreSQL│ │PostgreSQL│
│  Primary   │ │ Standby-1│ │ Standby-2 │ │ Standby-3│
│  (写)      │ │  (读)    │ │   (读)    │ │   (读)   │
└────────────┘ └──────────┘ └───────────┘ └──────────┘
```

### 端口规划

| 服务      | 端口  | 说明                    |
|-----------|-------|-------------------------|
| HAProxy   | 5432  | PostgreSQL 写入端口     |
| HAProxy   | 5433  | PostgreSQL 读取端口     |
| HAProxy   | 7000  | 统计页面                |
| Keepalived| -     | VIP 管理（VRRP 协议）   |

### 流量路径

**写请求流程**:
```
App → HAProxy:5432 → Primary PostgreSQL → 同步复制 → Standby
```

**读请求流程**:
```
App → HAProxy:5433 → Standby (roundrobin) → 返回数据
```

---

## 安装与配置

### 安装 HAProxy

```bash
# CentOS/RHEL
sudo yum install -y haproxy

# Ubuntu/Debian
sudo apt-get update
sudo apt-get install -y haproxy

# 查看版本
haproxy -v
```

### 基础配置文件

创建 `/etc/haproxy/haproxy.cfg`:

```haproxy
#---------------------------------------------------------------------
# Global settings
#---------------------------------------------------------------------
global
    log         127.0.0.1 local2
    chroot      /var/lib/haproxy
    pidfile     /var/run/haproxy.pid
    maxconn     4000
    user        haproxy
    group       haproxy
    daemon

    # turn on stats unix socket
    stats socket /var/lib/haproxy/stats level admin

    # SSL settings
    tune.ssl.default-dh-param 2048

#---------------------------------------------------------------------
# Default settings
#---------------------------------------------------------------------
defaults
    mode                    tcp
    log                     global
    option                  tcplog
    option                  dontlognull
    option                  redispatch
    retries                 3
    timeout connect         5s
    timeout client          50s
    timeout server          50s
    timeout check           5s
    maxconn                 3000

#---------------------------------------------------------------------
# Statistics page
#---------------------------------------------------------------------
listen stats
    bind *:7000
    mode http
    stats enable
    stats uri /stats
    stats realm HAProxy\ Statistics
    stats auth admin:StrongPassword123
    stats refresh 5s
    stats show-legends
    stats show-node

#---------------------------------------------------------------------
# PostgreSQL Write (Primary)
#---------------------------------------------------------------------
listen pgsql_write
    bind *:5432
    mode tcp
    option tcplog
    option pgsql-check user haproxy
    balance roundrobin

    # Primary server
    server pg-primary 192.168.1.11:5432 check inter 3s fall 3 rise 2

    # Backup servers (only used if primary fails)
    server pg-standby1 192.168.1.12:5432 check inter 3s fall 3 rise 2 backup
    server pg-standby2 192.168.1.13:5432 check inter 3s fall 3 rise 2 backup

#---------------------------------------------------------------------
# PostgreSQL Read (Standby replicas)
#---------------------------------------------------------------------
listen pgsql_read
    bind *:5433
    mode tcp
    option tcplog
    option pgsql-check user haproxy
    balance roundrobin

    # Standby servers for read operations
    server pg-standby1 192.168.1.12:5432 check inter 3s fall 3 rise 2
    server pg-standby2 192.168.1.13:5432 check inter 3s fall 3 rise 2
    server pg-standby3 192.168.1.14:5432 check inter 3s fall 3 rise 2
```

### 配置参数详解

#### Global 配置

```haproxy
global
    # 日志配置
    log 127.0.0.1 local2 info

    # 运行环境
    chroot /var/lib/haproxy          # chroot 目录
    pidfile /var/run/haproxy.pid     # PID 文件
    user haproxy                      # 运行用户
    group haproxy                     # 运行组
    daemon                            # 后台运行

    # 性能配置
    maxconn 4000                      # 最大并发连接数
    nbproc 4                          # 进程数（已废弃，使用 nbthread）
    nbthread 4                        # 线程数

    # 统计 socket
    stats socket /var/lib/haproxy/stats level admin mode 660
    stats timeout 30s

    # SSL 配置
    tune.ssl.default-dh-param 2048
    ssl-default-bind-ciphers ECDHE-RSA-AES128-GCM-SHA256:ECDHE-RSA-AES256-GCM-SHA384
    ssl-default-bind-options no-sslv3 no-tlsv10 no-tlsv11
```

#### Defaults 配置

```haproxy
defaults
    # 工作模式
    mode tcp                          # tcp 或 http

    # 日志
    log global
    option tcplog                     # TCP 日志格式
    option dontlognull                # 不记录空连接

    # 重试和超时
    retries 3                         # 连接重试次数
    timeout connect 5s                # 连接超时
    timeout client 50s                # 客户端超时
    timeout server 50s                # 服务器超时
    timeout check 5s                  # 健康检查超时

    # 故障处理
    option redispatch                 # 重新分发请求

    # 连接数
    maxconn 3000                      # 默认最大连接数
```

### 启动 HAProxy

```bash
# 检查配置文件语法
haproxy -c -f /etc/haproxy/haproxy.cfg

# 启动服务
sudo systemctl start haproxy
sudo systemctl enable haproxy

# 查看状态
sudo systemctl status haproxy

# 查看日志
sudo journalctl -u haproxy -f
```

---

## 负载均衡算法

### 算法类型

#### 1. roundrobin (轮询)

**原理**: 按顺序依次分配请求到每个服务器

**特点**:
- 简单公平
- 适合服务器性能相近的场景
- 支持动态权重调整

```haproxy
listen pgsql_read
    balance roundrobin
    server pg-standby1 192.168.1.12:5432 check weight 100
    server pg-standby2 192.168.1.13:5432 check weight 100
    server pg-standby3 192.168.1.14:5432 check weight 50  # 权重减半
```

#### 2. leastconn (最少连接)

**原理**: 将请求分配到活动连接数最少的服务器

**特点**:
- 适合长连接场景
- 自动平衡负载
- 考虑服务器当前负载

```haproxy
listen pgsql_read
    balance leastconn
    server pg-standby1 192.168.1.12:5432 check
    server pg-standby2 192.168.1.13:5432 check
    server pg-standby3 192.168.1.14:5432 check
```

#### 3. source (源地址哈希)

**原理**: 根据客户端 IP 哈希，相同 IP 总是分配到同一服务器

**特点**:
- 会话保持
- 适合需要状态保持的场景
- 可能导致负载不均

```haproxy
listen pgsql_read
    balance source
    hash-type consistent              # 使用一致性哈希
    server pg-standby1 192.168.1.12:5432 check
    server pg-standby2 192.168.1.13:5432 check
    server pg-standby3 192.168.1.14:5432 check
```

#### 4. uri (URI 哈希)

**原理**: 根据 URI 哈希分配（仅 HTTP 模式）

```haproxy
listen web
    mode http
    balance uri
    hash-type consistent
    server web1 192.168.1.21:80 check
    server web2 192.168.1.22:80 check
```

#### 5. static-rr (静态轮询)

**原理**: 静态轮询，不支持动态权重调整

**特点**:
- 性能更好
- 配置后不可动态调整
- 适合固定环境

```haproxy
listen pgsql_read
    balance static-rr
    server pg-standby1 192.168.1.12:5432 check
    server pg-standby2 192.168.1.13:5432 check
```

### 算法选择建议

| 场景              | 推荐算法     | 原因                        |
|-------------------|--------------|----------------------------|
| PostgreSQL 读取   | leastconn    | 考虑长连接和查询复杂度     |
| PostgreSQL 写入   | roundrobin   | 通常只有一个主库           |
| Web 应用          | roundrobin   | 短连接，简单公平           |
| 会话保持          | source       | 相同客户端路由到同一服务器 |
| 性能差异大        | leastconn    | 自动平衡负载               |

### 权重配置

```haproxy
listen pgsql_read
    balance roundrobin

    # 高性能服务器，权重 200
    server pg-standby1 192.168.1.12:5432 check weight 200

    # 中等性能服务器，权重 100
    server pg-standby2 192.168.1.13:5432 check weight 100

    # 低性能服务器，权重 50
    server pg-standby3 192.168.1.14:5432 check weight 50
```

**权重说明**:
- 权重范围: 0-256
- 权重为 0: 不接收新连接，但保持已有连接
- 权重越高: 接收的请求越多

---

## 健康检查

### pgsql-check

HAProxy 提供专门的 PostgreSQL 健康检查：

```haproxy
listen pgsql_write
    option pgsql-check user haproxy
    server pg-primary 192.168.1.11:5432 check
```

**工作原理**:
1. HAProxy 尝试连接 PostgreSQL
2. 发送用户名（不需要密码）
3. 检查返回的认证请求
4. 判断服务器是否可用

### 创建健康检查用户

```sql
-- 在 PostgreSQL 中创建专用健康检查用户
CREATE USER haproxy WITH PASSWORD NULL;

-- 或者使用现有用户
GRANT CONNECT ON DATABASE postgres TO haproxy;
```

### 配置 PostgreSQL 认证

编辑 `pg_hba.conf`:

```conf
# TYPE  DATABASE        USER            ADDRESS                 METHOD
host    all             haproxy         192.168.1.0/24          trust
```

重载配置:

```bash
psql -U postgres -c "SELECT pg_reload_conf();"
```

### 健康检查参数

```haproxy
server pg-primary 192.168.1.11:5432 check \
    inter 3s \          # 检查间隔（默认 2s）
    fall 3 \            # 连续失败 3 次标记为 DOWN
    rise 2 \            # 连续成功 2 次标记为 UP
    timeout check 5s \  # 检查超时
    port 5432           # 检查端口
```

### 自定义健康检查

使用 TCP 检查:

```haproxy
listen pgsql_write
    option tcp-check
    tcp-check connect
    tcp-check expect string PostgreSQL
    server pg-primary 192.168.1.11:5432 check
```

使用 HTTP 检查（通过 pg_exporter）:

```haproxy
listen pgsql_write
    option httpchk GET /health
    http-check expect status 200
    server pg-primary 192.168.1.11:9187 check
```

### 高级健康检查脚本

创建自定义检查脚本 `/usr/local/bin/pg_health_check.sh`:

```bash
#!/bin/bash
# PostgreSQL 主从角色检查

HOST=$1
PORT=$2
ROLE=$3  # primary 或 standby

# 检查是否为主库
IS_PRIMARY=$(psql -h $HOST -p $PORT -U haproxy -t -c "SELECT NOT pg_is_in_recovery();" 2>/dev/null | xargs)

if [ "$ROLE" == "primary" ] && [ "$IS_PRIMARY" == "t" ]; then
    exit 0  # 主库正常
elif [ "$ROLE" == "standby" ] && [ "$IS_PRIMARY" == "f" ]; then
    exit 0  # 从库正常
else
    exit 1  # 角色不匹配
fi
```

在 HAProxy 中使用:

```haproxy
listen pgsql_write
    option external-check
    external-check command /usr/local/bin/pg_health_check.sh
    server pg-primary 192.168.1.11:5432 check
```

---

## 读写分离

### 基本配置

```haproxy
#---------------------------------------------------------------------
# Frontend: 接收所有 PostgreSQL 连接
#---------------------------------------------------------------------
frontend pgsql_frontend
    bind *:5432
    mode tcp
    option tcplog

    # 默认路由到读后端（如果没有匹配到写规则）
    default_backend pgsql_read_backend

    # ACL: 检测写操作
    acl is_write req.payload(0,10) -m sub -i INSERT
    acl is_write req.payload(0,10) -m sub -i UPDATE
    acl is_write req.payload(0,10) -m sub -i DELETE
    acl is_write req.payload(0,10) -m sub -i CREATE
    acl is_write req.payload(0,10) -m sub -i ALTER
    acl is_write req.payload(0,10) -m sub -i DROP

    # 写操作路由到主库
    use_backend pgsql_write_backend if is_write

#---------------------------------------------------------------------
# Backend: 写操作 (Primary)
#---------------------------------------------------------------------
backend pgsql_write_backend
    mode tcp
    balance roundrobin
    option pgsql-check user haproxy
    server pg-primary 192.168.1.11:5432 check inter 3s fall 3 rise 2

#---------------------------------------------------------------------
# Backend: 读操作 (Standby replicas)
#---------------------------------------------------------------------
backend pgsql_read_backend
    mode tcp
    balance leastconn
    option pgsql-check user haproxy
    server pg-standby1 192.168.1.12:5432 check inter 3s fall 3 rise 2
    server pg-standby2 192.168.1.13:5432 check inter 3s fall 3 rise 2
    server pg-standby3 192.168.1.14:5432 check inter 3s fall 3 rise 2
```

### 基于端口的读写分离（推荐）

更简单且可靠的方式是使用不同端口:

```haproxy
# 写端口: 5432
listen pgsql_write
    bind *:5432
    mode tcp
    option pgsql-check user haproxy
    balance roundrobin
    server pg-primary 192.168.1.11:5432 check

# 读端口: 5433
listen pgsql_read
    bind *:5433
    mode tcp
    option pgsql-check user haproxy
    balance leastconn
    server pg-standby1 192.168.1.12:5432 check
    server pg-standby2 192.168.1.13:5432 check
    server pg-standby3 192.168.1.14:5432 check
```

### 应用层配置

```typescript
// src/database/index.ts
import { Pool } from 'pg'

// 写连接池（主库）
export const writePool = new Pool({
  host: 'haproxy.example.com',
  port: 5432,  // 写端口
  database: 'mydb',
  user: 'app_user',
  password: process.env.DB_PASSWORD,
  max: 20,
  idleTimeoutMillis: 30000,
})

// 读连接池（从库）
export const readPool = new Pool({
  host: 'haproxy.example.com',
  port: 5433,  // 读端口
  database: 'mydb',
  user: 'app_user',
  password: process.env.DB_PASSWORD,
  max: 50,
  idleTimeoutMillis: 30000,
})

// 使用示例
export async function insertUser(data: any) {
  return writePool.query('INSERT INTO users ...', [data])
}

export async function getUsers() {
  return readPool.query('SELECT * FROM users')
}
```

### 验证读写分离

```bash
# 连接写端口
psql -h haproxy.example.com -p 5432 -U app_user -d mydb

# 查看连接到的服务器
SELECT inet_server_addr(), inet_server_port();

# 连接读端口
psql -h haproxy.example.com -p 5433 -U app_user -d mydb

# 再次查看连接到的服务器（应该不同）
SELECT inet_server_addr(), inet_server_port();
```

---

## 后端服务器管理

### 服务器状态

```haproxy
server pg-standby1 192.168.1.12:5432 check \
    # 状态控制
    disabled \              # 初始禁用
    backup \                # 备份服务器

    # 权重
    weight 100 \            # 权重
    minconn 10 \            # 最小连接数
    maxconn 200 \           # 最大连接数
    maxqueue 50 \           # 最大队列

    # 健康检查
    check \                 # 启用健康检查
    inter 3s \              # 检查间隔
    fall 3 \                # 失败阈值
    rise 2 \                # 恢复阈值

    # 连接控制
    slowstart 60s \         # 慢启动时间
    on-marked-down shutdown-sessions  # DOWN 时断开连接
```

### 动态管理服务器

通过 stats socket 管理:

```bash
# 连接到 stats socket
echo "show servers state" | socat /var/lib/haproxy/stats stdio

# 禁用服务器
echo "disable server pgsql_read/pg-standby1" | \
  socat /var/lib/haproxy/stats stdio

# 启用服务器
echo "enable server pgsql_read/pg-standby1" | \
  socat /var/lib/haproxy/stats stdio

# 设置服务器为维护模式
echo "set server pgsql_read/pg-standby1 state maint" | \
  socat /var/lib/haproxy/stats stdio

# 从维护模式恢复
echo "set server pgsql_read/pg-standby1 state ready" | \
  socat /var/lib/haproxy/stats stdio

# 修改权重
echo "set weight pgsql_read/pg-standby1 50%" | \
  socat /var/lib/haproxy/stats stdio

# 查看服务器状态
echo "show stat" | socat /var/lib/haproxy/stats stdio | \
  grep pg-standby1
```

### 管理脚本

创建 `/usr/local/bin/haproxy-server.sh`:

```bash
#!/bin/bash
# HAProxy 服务器管理工具

SOCKET="/var/lib/haproxy/stats"

function show_servers() {
    echo "show servers state" | socat $SOCKET stdio
}

function disable_server() {
    local backend=$1
    local server=$2
    echo "disable server $backend/$server" | socat $SOCKET stdio
    echo "Server $backend/$server disabled"
}

function enable_server() {
    local backend=$1
    local server=$2
    echo "enable server $backend/$server" | socat $SOCKET stdio
    echo "Server $backend/$server enabled"
}

function set_weight() {
    local backend=$1
    local server=$2
    local weight=$3
    echo "set weight $backend/$server $weight" | socat $SOCKET stdio
    echo "Server $backend/$server weight set to $weight"
}

case "$1" in
    list)
        show_servers
        ;;
    disable)
        disable_server "$2" "$3"
        ;;
    enable)
        enable_server "$2" "$3"
        ;;
    weight)
        set_weight "$2" "$3" "$4"
        ;;
    *)
        echo "Usage: $0 {list|disable|enable|weight} [backend] [server] [weight]"
        exit 1
        ;;
esac
```

使用示例:

```bash
chmod +x /usr/local/bin/haproxy-server.sh

# 列出所有服务器
haproxy-server.sh list

# 禁用服务器
haproxy-server.sh disable pgsql_read pg-standby1

# 启用服务器
haproxy-server.sh enable pgsql_read pg-standby1

# 设置权重
haproxy-server.sh weight pgsql_read pg-standby1 50%
```

---

## 统计页面

### 基本配置

```haproxy
listen stats
    bind *:7000
    mode http
    stats enable
    stats uri /stats
    stats realm HAProxy\ Statistics
    stats auth admin:StrongPassword123
    stats refresh 5s
    stats show-legends
    stats show-node
    stats admin if TRUE
```

### 访问统计页面

浏览器访问: `http://haproxy-server:7000/stats`

用户名: `admin`
密码: `StrongPassword123`

### 统计信息说明

**主要指标**:
- **Session rate**: 每秒会话数
- **Session total**: 总会话数
- **Bytes in/out**: 流入/流出字节数
- **Denied req/resp**: 拒绝的请求/响应
- **Errors**: 错误数
- **Warnings**: 警告数
- **Server status**: 服务器状态（UP/DOWN/MAINT）

**服务器状态颜色**:
- 🟢 绿色: UP（健康）
- 🔴 红色: DOWN（故障）
- 🟠 橙色: MAINT（维护）
- 🟡 黄色: DRAIN（排空）

### CSV 格式统计

```bash
# 获取 CSV 格式统计数据
curl -u admin:StrongPassword123 \
  'http://haproxy-server:7000/stats;csv' > haproxy-stats.csv

# 获取特定后端的统计
curl -u admin:StrongPassword123 \
  'http://haproxy-server:7000/stats;csv' | grep pgsql_read
```

### JSON 格式统计（HAProxy 2.0+）

```bash
# 安装 jq 用于 JSON 处理
yum install -y jq

# 获取 JSON 格式统计
echo "show stat json" | socat /var/lib/haproxy/stats stdio | jq .

# 获取特定后端的统计
echo "show stat json" | socat /var/lib/haproxy/stats stdio | \
  jq '.[] | select(.objName == "pgsql_read")'
```

### Prometheus 监控

安装 HAProxy Exporter:

```bash
# 下载 HAProxy Exporter
wget https://github.com/prometheus/haproxy_exporter/releases/download/v0.15.0/haproxy_exporter-0.15.0.linux-amd64.tar.gz
tar xvf haproxy_exporter-0.15.0.linux-amd64.tar.gz
sudo mv haproxy_exporter-0.15.0.linux-amd64/haproxy_exporter /usr/local/bin/

# 创建 systemd 服务
sudo tee /etc/systemd/system/haproxy_exporter.service > /dev/null <<EOF
[Unit]
Description=HAProxy Exporter
After=network.target

[Service]
Type=simple
User=haproxy
ExecStart=/usr/local/bin/haproxy_exporter \
  --haproxy.scrape-uri=unix:/var/lib/haproxy/stats \
  --web.listen-address=:9101
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

# 启动服务
sudo systemctl daemon-reload
sudo systemctl start haproxy_exporter
sudo systemctl enable haproxy_exporter

# 验证
curl http://localhost:9101/metrics | grep haproxy
```

---

## ACL 规则

### 基本语法

```haproxy
# 定义 ACL
acl <name> <criterion> [flags] <value>

# 使用 ACL
use_backend <backend> if <acl_name>
use_backend <backend> if !<acl_name>
use_backend <backend> if <acl1> <acl2>  # AND
use_backend <backend> if <acl1> || <acl2>  # OR
```

### 常用 ACL 示例

```haproxy
frontend pgsql_frontend
    bind *:5432
    mode tcp

    # 源 IP 地址
    acl network_internal src 192.168.1.0/24
    acl network_dmz src 10.0.1.0/24

    # 源端口
    acl privileged_port src_port 1024:65535

    # 连接数限制
    acl too_many_conn fe_conn_rate(5432) gt 1000

    # 时间限制
    acl is_business_hours time 08:00-18:00
    acl is_weekend date_is_weekend

    # 负载限制
    acl backend_full queue(pgsql_write) gt 50

    # 使用 ACL
    tcp-request connection reject if !network_internal
    use_backend pgsql_write if network_internal
    use_backend pgsql_read if network_dmz
```

### PostgreSQL 特定 ACL

```haproxy
frontend pgsql_frontend
    bind *:5432
    mode tcp
    option tcplog

    # 检测 SQL 语句类型
    acl is_select req.payload(0,20) -m sub -i SELECT
    acl is_insert req.payload(0,20) -m sub -i INSERT
    acl is_update req.payload(0,20) -m sub -i UPDATE
    acl is_delete req.payload(0,20) -m sub -i DELETE

    # 只读操作
    acl is_readonly is_select

    # 写操作
    acl is_write is_insert or is_update or is_delete

    # DDL 操作
    acl is_ddl req.payload(0,20) -m sub -i CREATE
    acl is_ddl req.payload(0,20) -m sub -i ALTER
    acl is_ddl req.payload(0,20) -m sub -i DROP

    # 路由规则
    use_backend pgsql_write if is_write
    use_backend pgsql_write if is_ddl
    default_backend pgsql_read
```

### 安全 ACL

```haproxy
frontend pgsql_frontend
    bind *:5432
    mode tcp

    # IP 白名单
    acl allowed_ips src -f /etc/haproxy/allowed_ips.txt

    # IP 黑名单
    acl blocked_ips src -f /etc/haproxy/blocked_ips.txt

    # 连接速率限制
    stick-table type ip size 100k expire 30s store conn_rate(3s)
    tcp-request connection track-sc0 src
    acl conn_rate_abuse sc0_conn_rate gt 10

    # 拒绝规则
    tcp-request connection reject if blocked_ips
    tcp-request connection reject if !allowed_ips
    tcp-request connection reject if conn_rate_abuse

    default_backend pgsql_read
```

### 维护模式 ACL

```haproxy
frontend pgsql_frontend
    bind *:5432
    mode tcp

    # 维护模式开关（通过文件控制）
    acl maintenance_mode path_exists /etc/haproxy/maintenance

    # 管理员 IP（维护期间允许访问）
    acl admin_ip src 192.168.1.100

    # 拒绝非管理员访问
    tcp-request connection reject if maintenance_mode !admin_ip

    default_backend pgsql_read
```

启用/禁用维护模式:

```bash
# 启用维护模式
sudo touch /etc/haproxy/maintenance

# 禁用维护模式
sudo rm -f /etc/haproxy/maintenance
```

---

## 日志配置

### Rsyslog 配置

编辑 `/etc/rsyslog.conf`:

```conf
# 启用 UDP 日志接收
$ModLoad imudp
$UDPServerRun 514

# HAProxy 日志配置
local2.* /var/log/haproxy.log

# 分离不同级别的日志
local2.info /var/log/haproxy-info.log
local2.notice /var/log/haproxy-notice.log
local2.warning /var/log/haproxy-warning.log
local2.err /var/log/haproxy-error.log
```

重启 rsyslog:

```bash
sudo systemctl restart rsyslog
```

### HAProxy 日志配置

```haproxy
global
    log 127.0.0.1 local2 info
    log 127.0.0.1 local2 notice

defaults
    log global
    option tcplog
    log-format "%ci:%cp [%t] %ft %b/%s %Tw/%Tc/%Tt %B %ts %ac/%fc/%bc/%sc/%rc %sq/%bq"
```

### 日志格式说明

**TCP 日志格式** (`option tcplog`):
```
%ci:%cp     - 客户端 IP:端口
%t          - 接收时间
%ft         - frontend 名称
%b/%s       - backend 名称/服务器名称
%Tw         - 队列等待时间
%Tc         - 连接时间
%Tt         - 总时间
%B          - 传输字节数
%ts         - 终止状态
%ac/%fc     - actconn/feconn
%bc/%sc     - beconn/srv_conn
%rc         - retries
%sq/%bq     - srv_queue/backend_queue
```

### 自定义日志格式

```haproxy
defaults
    log-format "%ci:%cp [%tr] %ft %b/%s %TR/%Tw/%Tc/%Tr/%Ta %ST %B %CC %CS %tsc %ac/%fc/%bc/%sc/%rc %sq/%bq %hr %hs %{+Q}r"
```

**字段说明**:
- `%ci` - 客户端 IP
- `%cp` - 客户端端口
- `%tr` - 接收时间
- `%ft` - frontend 名称
- `%b` - backend 名称
- `%s` - 服务器名称
- `%TR` - 总响应时间
- `%ST` - HTTP 状态码
- `%B` - 字节数
- `%CC` - 客户端 cookie
- `%CS` - 服务器 cookie
- `%tsc` - 终止状态代码

### 日志分析

使用 `goaccess`:

```bash
# 安装 goaccess
sudo yum install -y goaccess

# 分析日志
goaccess /var/log/haproxy.log -o report.html --log-format=HAPROXY

# 实时监控
goaccess /var/log/haproxy.log -o /var/www/html/haproxy-report.html --log-format=HAPROXY --real-time-html
```

使用 `awk` 分析:

```bash
# 统计每个后端的连接数
awk '{print $6}' /var/log/haproxy.log | sort | uniq -c | sort -rn

# 统计错误数
grep "SC--" /var/log/haproxy.log | wc -l

# 统计平均响应时间
awk '{sum+=$9; count++} END {print sum/count}' /var/log/haproxy.log

# 统计最慢的请求
awk '{print $9, $0}' /var/log/haproxy.log | sort -rn | head -20
```

### 日志轮转

创建 `/etc/logrotate.d/haproxy`:

```conf
/var/log/haproxy*.log {
    daily
    rotate 30
    missingok
    notifempty
    compress
    delaycompress
    postrotate
        /bin/kill -HUP $(cat /var/run/rsyslog.pid 2>/dev/null) 2>/dev/null || true
    endscript
}
```

---

## 性能调优

### 系统参数优化

编辑 `/etc/sysctl.conf`:

```conf
# 网络参数
net.ipv4.ip_local_port_range = 1024 65535
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_fin_timeout = 30
net.core.somaxconn = 65535
net.core.netdev_max_backlog = 65535
net.ipv4.tcp_max_syn_backlog = 65535

# 内存参数
vm.swappiness = 10

# 文件句柄
fs.file-max = 2097152
fs.nr_open = 2097152
```

应用配置:

```bash
sudo sysctl -p
```

### HAProxy 性能配置

```haproxy
global
    # 多线程
    nbthread 8                          # 线程数（等于 CPU 核心数）
    cpu-map auto:1/1-8 0-7              # CPU 亲和性

    # 连接数
    maxconn 100000                      # 最大并发连接数

    # 缓冲区
    tune.bufsize 32768                  # 缓冲区大小（默认 16384）
    tune.maxrewrite 8192                # 重写缓冲区大小

    # 连接参数
    tune.ssl.default-dh-param 2048      # DH 参数大小
    tune.tcp.maxretries 3               # TCP 重试次数

    # 性能优化
    tune.idle-pool.shared on            # 共享空闲连接池
    tune.pool-high-fd-ratio 80          # 高 FD 比率

defaults
    # 超时优化
    timeout connect 5s
    timeout client 50s
    timeout server 50s
    timeout tunnel 3600s                # 长连接超时
    timeout client-fin 30s              # 客户端 FIN 超时
    timeout server-fin 30s              # 服务器 FIN 超时

    # 连接优化
    option splice-auto                  # 自动使用内核 splice
    option tcp-smart-accept             # 智能接受连接
    option tcp-smart-connect            # 智能连接后端

    # 队列优化
    maxconn 50000                       # 默认最大连接数
```

### Backend 优化

```haproxy
backend pgsql_read
    mode tcp
    balance leastconn

    # 连接池
    option prefer-last-server           # 优先使用上次的服务器

    # 连接重用
    option http-keep-alive              # 保持连接
    option http-server-close            # 服务器关闭连接

    # 队列管理
    maxconn 10000                       # 最大连接数
    maxqueue 1000                       # 最大队列长度

    # 服务器配置
    server pg-standby1 192.168.1.12:5432 \
        check \
        maxconn 500 \                   # 单服务器最大连接
        minconn 10 \                    # 最小连接数
        maxqueue 100                    # 单服务器最大队列
```

### 监控性能指标

```bash
# 查看连接数
echo "show info" | socat /var/lib/haproxy/stats stdio | grep -i conn

# 查看队列长度
echo "show stat" | socat /var/lib/haproxy/stats stdio | grep -i queue

# 查看响应时间
echo "show stat" | socat /var/lib/haproxy/stats stdio | grep -i time

# 查看错误率
echo "show errors" | socat /var/lib/haproxy/stats stdio
```

### 性能测试

使用 `pgbench`:

```bash
# 初始化测试数据
pgbench -h haproxy-server -p 5432 -i -s 100 testdb

# 测试写性能（通过 HAProxy）
pgbench -h haproxy-server -p 5432 -c 50 -j 4 -T 60 testdb

# 测试读性能（通过 HAProxy 读端口）
pgbench -h haproxy-server -p 5433 -c 100 -j 8 -T 60 -S testdb
```

---

## 高可用配置

### 使用 Keepalived

**架构**:
```
HAProxy-1 (MASTER) + HAProxy-2 (BACKUP) → VIP (192.168.1.100)
```

### 安装 Keepalived

```bash
sudo yum install -y keepalived
```

### 配置 Keepalived

**HAProxy-1 (MASTER)** - `/etc/keepalived/keepalived.conf`:

```conf
global_defs {
    router_id HAPROXY_1
    script_user root
    enable_script_security
}

vrrp_script check_haproxy {
    script "/usr/local/bin/check_haproxy.sh"
    interval 2
    weight -20
    fall 3
    rise 2
}

vrrp_instance VI_1 {
    state MASTER
    interface eth0
    virtual_router_id 51
    priority 100
    advert_int 1

    authentication {
        auth_type PASS
        auth_pass StrongPassword123
    }

    virtual_ipaddress {
        192.168.1.100/24 dev eth0
    }

    track_script {
        check_haproxy
    }

    notify_master "/usr/local/bin/notify_master.sh"
    notify_backup "/usr/local/bin/notify_backup.sh"
    notify_fault "/usr/local/bin/notify_fault.sh"
}
```

**HAProxy-2 (BACKUP)** - `/etc/keepalived/keepalived.conf`:

```conf
global_defs {
    router_id HAPROXY_2
    script_user root
    enable_script_security
}

vrrp_script check_haproxy {
    script "/usr/local/bin/check_haproxy.sh"
    interval 2
    weight -20
    fall 3
    rise 2
}

vrrp_instance VI_1 {
    state BACKUP
    interface eth0
    virtual_router_id 51
    priority 90                        # 比 MASTER 低
    advert_int 1

    authentication {
        auth_type PASS
        auth_pass StrongPassword123
    }

    virtual_ipaddress {
        192.168.1.100/24 dev eth0
    }

    track_script {
        check_haproxy
    }

    notify_master "/usr/local/bin/notify_master.sh"
    notify_backup "/usr/local/bin/notify_backup.sh"
    notify_fault "/usr/local/bin/notify_fault.sh"
}
```

### 健康检查脚本

创建 `/usr/local/bin/check_haproxy.sh`:

```bash
#!/bin/bash
# HAProxy 健康检查脚本

if systemctl is-active --quiet haproxy; then
    # HAProxy 运行中，检查统计页面
    curl -s -o /dev/null -w "%{http_code}" http://localhost:7000/stats | grep -q "200"
    exit $?
else
    # HAProxy 未运行
    exit 1
fi
```

### 通知脚本

**notify_master.sh**:

```bash
#!/bin/bash
echo "$(date) - Transitioned to MASTER state" >> /var/log/keepalived-notify.log
# 发送邮件/Slack 通知
```

**notify_backup.sh**:

```bash
#!/bin/bash
echo "$(date) - Transitioned to BACKUP state" >> /var/log/keepalived-notify.log
```

**notify_fault.sh**:

```bash
#!/bin/bash
echo "$(date) - Entered FAULT state" >> /var/log/keepalived-notify.log
# 发送告警
```

赋予执行权限:

```bash
chmod +x /usr/local/bin/check_haproxy.sh
chmod +x /usr/local/bin/notify_*.sh
```

### 启动服务

```bash
# 启动 Keepalived
sudo systemctl start keepalived
sudo systemctl enable keepalived

# 查看状态
sudo systemctl status keepalived

# 查看 VIP
ip addr show eth0 | grep 192.168.1.100
```

### 测试故障转移

```bash
# 在 MASTER 节点停止 HAProxy
sudo systemctl stop haproxy

# 等待 3-5 秒，查看 BACKUP 节点
ip addr show eth0 | grep 192.168.1.100  # 应该看到 VIP

# 恢复 MASTER 节点
sudo systemctl start haproxy

# VIP 应该自动切回 MASTER
```

---

## 监控 HAProxy

### 使用 Prometheus + Grafana

**docker-compose.yml**:

```yaml
version: '3.8'

services:
  prometheus:
    image: prom/prometheus:latest
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml
      - prometheus_data:/prometheus
    ports:
      - "9090:9090"
    command:
      - '--config.file=/etc/prometheus/prometheus.yml'
      - '--storage.tsdb.retention.time=30d'

  grafana:
    image: grafana/grafana:latest
    volumes:
      - grafana_data:/var/lib/grafana
    ports:
      - "3000:3000"
    environment:
      - GF_SECURITY_ADMIN_PASSWORD=admin

volumes:
  prometheus_data:
  grafana_data:
```

**prometheus.yml**:

```yaml
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: 'haproxy'
    static_configs:
      - targets: ['haproxy-server:9101']
        labels:
          instance: 'haproxy-1'
      - targets: ['haproxy-server-2:9101']
        labels:
          instance: 'haproxy-2'
```

### 关键监控指标

**前端监控**:
- `haproxy_frontend_current_sessions` - 当前会话数
- `haproxy_frontend_connections_total` - 总连接数
- `haproxy_frontend_bytes_in_total` - 流入字节数
- `haproxy_frontend_bytes_out_total` - 流出字节数

**后端监控**:
- `haproxy_backend_current_sessions` - 当前会话数
- `haproxy_backend_queue_current` - 当前队列长度
- `haproxy_backend_response_time_average_seconds` - 平均响应时间
- `haproxy_backend_up` - 后端状态（1=UP, 0=DOWN）

**服务器监控**:
- `haproxy_server_up` - 服务器状态
- `haproxy_server_current_sessions` - 当前会话数
- `haproxy_server_response_time_average_seconds` - 平均响应时间

### Grafana Dashboard

导入预制 Dashboard: **HAProxy 2 Full (ID: 12693)**

或手动创建:

```json
{
  "dashboard": {
    "title": "HAProxy Monitoring",
    "panels": [
      {
        "title": "Backend Status",
        "targets": [
          {
            "expr": "haproxy_backend_up"
          }
        ]
      },
      {
        "title": "Current Sessions",
        "targets": [
          {
            "expr": "haproxy_backend_current_sessions"
          }
        ]
      },
      {
        "title": "Queue Length",
        "targets": [
          {
            "expr": "haproxy_backend_queue_current"
          }
        ]
      }
    ]
  }
}
```

### 告警规则

创建 `alerts.yml`:

```yaml
groups:
  - name: haproxy
    interval: 30s
    rules:
      # 后端服务器 DOWN
      - alert: HAProxyBackendDown
        expr: haproxy_backend_up == 0
        for: 1m
        labels:
          severity: critical
        annotations:
          summary: "HAProxy backend {{ $labels.backend }} is down"
          description: "Backend {{ $labels.backend }} has been down for more than 1 minute"

      # 队列过长
      - alert: HAProxyHighQueue
        expr: haproxy_backend_queue_current > 50
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "HAProxy backend {{ $labels.backend }} has high queue"
          description: "Backend {{ $labels.backend }} queue length is {{ $value }}"

      # 响应时间过长
      - alert: HAProxySlowResponse
        expr: haproxy_backend_response_time_average_seconds > 5
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "HAProxy backend {{ $labels.backend }} is slow"
          description: "Backend {{ $labels.backend }} response time is {{ $value }}s"

      # 服务器 DOWN
      - alert: HAProxyServerDown
        expr: haproxy_server_up == 0
        for: 1m
        labels:
          severity: critical
        annotations:
          summary: "HAProxy server {{ $labels.server }} is down"
          description: "Server {{ $labels.server }} in backend {{ $labels.backend }} is down"
```

---

## 故障排查

### 常见问题

#### 1. HAProxy 无法启动

**错误**: `haproxy.service failed to start`

**排查**:

```bash
# 检查配置语法
haproxy -c -f /etc/haproxy/haproxy.cfg

# 查看详细错误
sudo journalctl -u haproxy -n 50

# 检查端口占用
sudo netstat -tlnp | grep :5432
```

#### 2. 后端服务器一直 DOWN

**排查**:

```bash
# 检查网络连接
telnet 192.168.1.11 5432

# 检查 PostgreSQL 状态
psql -h 192.168.1.11 -U haproxy -d postgres

# 查看 HAProxy 日志
tail -f /var/log/haproxy.log | grep DOWN

# 手动测试健康检查
psql -h 192.168.1.11 -U haproxy -c "SELECT 1"
```

#### 3. 连接数过高

**排查**:

```bash
# 查看当前连接数
echo "show info" | socat /var/lib/haproxy/stats stdio | grep CurrConns

# 查看每个后端的连接数
echo "show stat" | socat /var/lib/haproxy/stats stdio | column -t

# 查看系统文件句柄
lsof -u haproxy | wc -l
ulimit -n
```

**解决**:

```haproxy
# 增加连接数限制
global
    maxconn 100000

defaults
    maxconn 50000

backend pgsql_read
    maxconn 10000
    server pg-standby1 192.168.1.12:5432 maxconn 5000
```

#### 4. 队列积压

**排查**:

```bash
# 查看队列长度
echo "show stat" | socat /var/lib/haproxy/stats stdio | grep queue

# 查看后端响应时间
echo "show stat" | socat /var/lib/haproxy/stats stdio | grep time
```

**解决**:

```haproxy
backend pgsql_read
    balance leastconn              # 改用最少连接算法
    maxqueue 1000                  # 增加队列长度
    timeout queue 10s              # 设置队列超时
```

#### 5. SSL/TLS 错误

**排查**:

```bash
# 测试 SSL 连接
openssl s_client -connect haproxy-server:5432

# 查看证书
openssl x509 -in /etc/haproxy/cert.pem -text -noout

# 检查 HAProxy SSL 配置
haproxy -c -f /etc/haproxy/haproxy.cfg | grep -i ssl
```

### 调试模式

```bash
# 前台运行 HAProxy（调试模式）
sudo haproxy -f /etc/haproxy/haproxy.cfg -d

# 启用详细日志
sudo haproxy -f /etc/haproxy/haproxy.cfg -d -V
```

### 性能分析

```bash
# 使用 strace 跟踪系统调用
sudo strace -p $(pgrep haproxy) -e trace=network -f

# 使用 tcpdump 抓包
sudo tcpdump -i eth0 port 5432 -w haproxy.pcap

# 分析抓包文件
wireshark haproxy.pcap
```

---

## 最佳实践

### 1. 配置管理

- ✅ 使用版本控制管理配置文件（Git）
- ✅ 配置文件添加注释说明
- ✅ 每次修改前先备份
- ✅ 使用 `haproxy -c` 验证语法
- ✅ 测试环境先验证配置

### 2. 健康检查

- ✅ 使用专用健康检查用户
- ✅ 设置合理的检查间隔（3-5 秒）
- ✅ 设置合理的失败阈值（3-5 次）
- ✅ 监控健康检查日志
- ✅ 定期验证健康检查逻辑

### 3. 负载均衡

- ✅ 读写分离使用不同端口
- ✅ 读取使用 leastconn 算法
- ✅ 根据服务器性能设置权重
- ✅ 使用慢启动避免新服务器过载
- ✅ 监控负载分布情况

### 4. 高可用

- ✅ 部署多个 HAProxy 实例
- ✅ 使用 Keepalived 实现 VIP
- ✅ 配置自动故障转移
- ✅ 定期测试故障转移
- ✅ 监控 Keepalived 状态

### 5. 监控告警

- ✅ 部署 Prometheus + Grafana
- ✅ 监控关键指标（连接数、队列、响应时间）
- ✅ 设置告警规则
- ✅ 配置告警通知（邮件、Slack）
- ✅ 定期检查监控数据

### 6. 安全

- ✅ 限制统计页面访问
- ✅ 使用强密码
- ✅ 配置 IP 白名单
- ✅ 启用连接速率限制
- ✅ 定期更新 HAProxy 版本

### 7. 性能优化

- ✅ 优化系统参数（sysctl）
- ✅ 启用多线程（nbthread）
- ✅ 配置合理的超时时间
- ✅ 使用连接池
- ✅ 监控性能指标

### 8. 日志管理

- ✅ 配置日志轮转
- ✅ 分离不同级别的日志
- ✅ 定期分析日志
- ✅ 保留足够的历史日志
- ✅ 监控日志中的错误

### 9. 灾难恢复

- ✅ 定期备份配置文件
- ✅ 文档化恢复流程
- ✅ 定期演练故障恢复
- ✅ 准备应急预案
- ✅ 保留多个版本的配置

### 10. 文档

- ✅ 维护配置文档
- ✅ 记录变更历史
- ✅ 文档化故障处理流程
- ✅ 记录性能基线
- ✅ 定期更新文档

---

## 总结

HAProxy 是 PostgreSQL 高可用架构中的关键组件，提供了负载均衡、读写分离、健康检查等功能。

**关键点**:
1. **架构设计**: 多 HAProxy + Keepalived 实现高可用
2. **读写分离**: 使用不同端口区分读写流量
3. **负载均衡**: 根据场景选择合适的算法
4. **健康检查**: 使用 pgsql-check 实时监控后端状态
5. **监控告警**: Prometheus + Grafana 监控关键指标
6. **性能优化**: 系统参数 + HAProxy 配置优化
7. **安全加固**: IP 限制 + 连接速率限制
8. **高可用**: Keepalived VIP + 自动故障转移

**下一步**:
- 学习 PgBouncer 连接池配置（06-connection-pool.md）
- 实践 HAProxy + PgBouncer 集成
- 部署监控和告警系统
- 执行性能测试和调优

**参考资源**:
- HAProxy 官方文档: https://www.haproxy.org/
- HAProxy Configuration Manual: http://cbonte.github.io/haproxy-dconv/
- Keepalived 文档: https://www.keepalived.org/
- PostgreSQL 高可用: https://wiki.postgresql.org/wiki/Replication,_Clustering,_and_Connection_Pooling
