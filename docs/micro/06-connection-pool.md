# PgBouncer 连接池配置指南

## 目录

1. [PgBouncer 简介](#pgbouncer-简介)
2. [工作原理](#工作原理)
3. [池化模式](#池化模式)
4. [安装与配置](#安装与配置)
5. [配置参数详解](#配置参数详解)
6. [认证配置](#认证配置)
7. [连接池管理](#连接池管理)
8. [监控与诊断](#监控与诊断)
9. [性能调优](#性能调优)
10. [与应用集成](#与应用集成)
11. [高可用配置](#高可用配置)
12. [常见问题排查](#常见问题排查)
13. [最佳实践](#最佳实践)
14. [与 HAProxy 集成](#与-haproxy-集成)

---

## PgBouncer 简介

### 什么是 PgBouncer

PgBouncer 是一个轻量级的 PostgreSQL 连接池管理器，用于减少 PostgreSQL 后端进程数量，提高数据库性能和可扩展性。

**核心特性**:
- **连接复用**: 多个客户端连接共享后端数据库连接
- **轻量级**: 单进程、事件驱动架构，内存占用小
- **三种池化模式**: session、transaction、statement
- **认证灵活**: 支持多种认证方式（trust、md5、scram-sha-256）
- **在线重载**: 无需重启即可重载配置
- **统计信息**: 丰富的监控和诊断命令

### 为什么需要 PgBouncer

**PostgreSQL 连接模型的限制**:
- PostgreSQL 为每个连接创建一个后端进程（fork 模型）
- 每个进程占用 2-10 MB 内存
- 进程创建和销毁有开销
- 连接数受系统资源限制

**PgBouncer 的价值**:
```
无连接池:
App (1000 连接) → PostgreSQL (1000 进程) → 10-20 GB 内存

使用 PgBouncer:
App (1000 连接) → PgBouncer (1 进程, 50 MB) → PostgreSQL (50 进程) → 100-500 MB 内存
```

**性能提升**:
- 减少连接建立/销毁开销
- 降低数据库内存消耗
- 提高并发处理能力
- 更好的资源利用

---

## 工作原理

### 架构图

```
┌──────────────────────────────────────────────────┐
│              Application Layer                   │
│  ┌─────────┐ ┌─────────┐ ┌─────────┐            │
│  │ Client 1│ │ Client 2│ │ Client 3│  ... (N)   │
│  └────┬────┘ └────┬────┘ └────┬────┘            │
└───────┼───────────┼───────────┼──────────────────┘
        │           │           │
        └───────────┼───────────┘
                    │
        ┌───────────▼────────────┐
        │      PgBouncer         │
        │   ┌───────────────┐    │
        │   │ Client Pool   │    │  (1000+ connections)
        │   └───────┬───────┘    │
        │           │            │
        │   ┌───────▼───────┐    │
        │   │ Server Pool   │    │  (50-100 connections)
        │   └───────┬───────┘    │
        └───────────┼────────────┘
                    │
        ┌───────────▼────────────┐
        │     PostgreSQL         │
        │  ┌────────────────┐    │
        │  │ Backend        │    │  (50-100 processes)
        │  │ Processes      │    │
        │  └────────────────┘    │
        └────────────────────────┘
```

### 连接流程

1. **客户端连接**: 应用连接到 PgBouncer（默认 6432 端口）
2. **身份验证**: PgBouncer 验证客户端身份
3. **连接分配**:
   - 检查是否有空闲的服务器连接
   - 有空闲连接：复用现有连接
   - 无空闲连接：创建新连接（如果未达到 `pool_size`）
4. **执行查询**: 转发客户端请求到 PostgreSQL
5. **连接释放**: 根据池化模式释放连接回连接池

### 连接状态

**客户端连接状态**:
- `active`: 正在执行查询
- `waiting`: 等待服务器连接
- `idle`: 空闲，等待客户端请求

**服务器连接状态**:
- `active`: 正在处理查询
- `idle`: 空闲，可被复用
- `used`: 被客户端占用
- `tested`: 正在进行健康检查
- `login`: 正在登录 PostgreSQL

---

## 池化模式

PgBouncer 提供三种池化模式，选择合适的模式对性能至关重要。

### 1. Session Pooling（会话池化）

**原理**: 客户端连接期间，独占一个服务器连接

```
Client → PgBouncer → Server
   │         │          │
   ├─────────┼──────────┤  (连接建立)
   │         │          │
   │    Query 1         │
   ├────────────────────►
   │◄───────────────────┤
   │         │          │
   │    Query 2         │
   ├────────────────────►
   │◄───────────────────┤
   │         │          │
   └─────────┼──────────┘  (连接断开)
```

**特点**:
- ✅ 完全兼容所有 PostgreSQL 特性
- ✅ 支持事务、预处理语句、临时表、通知等
- ✅ 行为与直连 PostgreSQL 完全一致
- ❌ 连接复用率低
- ❌ 仍需较多后端连接

**适用场景**:
- 需要使用 `SET` 命令修改会话参数
- 使用预处理语句（Prepared Statements）
- 使用临时表
- 使用 `LISTEN/NOTIFY`
- 长时间运行的应用

**配置**:

```ini
[databases]
mydb = host=192.168.1.11 port=5432 dbname=mydb

[pgbouncer]
pool_mode = session
default_pool_size = 25
max_client_conn = 1000
```

### 2. Transaction Pooling（事务池化，推荐）

**原理**: 事务结束后立即释放服务器连接

```
Client → PgBouncer → Server
   │         │          │
   │    BEGIN          │
   ├────────────────────►  (分配连接)
   │         │          │
   │    Query 1         │
   ├────────────────────►
   │◄───────────────────┤
   │         │          │
   │    COMMIT          │
   ├────────────────────►
   │◄───────────────────┤  (释放连接)
   │         │          │
   │    BEGIN          │
   ├────────────────────►  (可能分配不同连接)
   │         │          │
```

**特点**:
- ✅ 高连接复用率（10:1 到 100:1）
- ✅ 大幅减少后端连接数
- ✅ 最佳性能
- ❌ 不支持跨事务的会话状态
- ❌ 不支持预处理语句
- ❌ 不支持临时表

**适用场景**（推荐大多数 Web 应用）:
- REST API 服务
- 微服务架构
- 无状态应用
- 短事务为主的业务

**配置**:

```ini
[databases]
mydb = host=192.168.1.11 port=5432 dbname=mydb

[pgbouncer]
pool_mode = transaction
default_pool_size = 25
max_client_conn = 2500
```

### 3. Statement Pooling（语句池化）

**原理**: 每条 SQL 执行完立即释放连接

```
Client → PgBouncer → Server
   │         │          │
   │    Query 1         │
   ├────────────────────►  (分配连接)
   │◄───────────────────┤  (立即释放)
   │         │          │
   │    Query 2         │
   ├────────────────────►  (可能分配不同连接)
   │◄───────────────────┤  (立即释放)
   │         │          │
```

**特点**:
- ✅ 最高连接复用率（100:1 到 1000:1）
- ✅ 极少的后端连接
- ❌ 不支持多语句事务
- ❌ 不支持任何会话状态
- ❌ 限制最多

**适用场景**:
- 纯粹的单条 SELECT 查询
- 只读、无事务的简单查询
- 极高并发的查询场景

**配置**:

```ini
[databases]
mydb = host=192.168.1.11 port=5432 dbname=mydb

[pgbouncer]
pool_mode = statement
default_pool_size = 10
max_client_conn = 10000
```

### 模式对比

| 特性                    | Session | Transaction | Statement |
|-------------------------|---------|-------------|-----------|
| 连接复用率              | 低 (1:1)| 高 (10-100:1) | 极高 (100-1000:1) |
| 后端连接数              | 多      | 中等        | 极少      |
| 事务支持                | ✅      | ✅          | ❌        |
| 预处理语句              | ✅      | ❌          | ❌        |
| 临时表                  | ✅      | ❌          | ❌        |
| SET 命令                | ✅      | ❌          | ❌        |
| LISTEN/NOTIFY           | ✅      | ❌          | ❌        |
| 性能                    | 中等    | 高          | 极高      |
| 复杂度                  | 低      | 中等        | 高        |
| 推荐场景                | 传统应用| Web 应用    | 只读查询  |

### 模式选择建议

**使用 Transaction 模式（推荐 90% 场景）**:
```typescript
// ✅ 适合 Transaction 模式
async function createUser(data: UserData) {
  const client = await pool.connect()
  try {
    await client.query('BEGIN')
    const user = await client.query('INSERT INTO users ...')
    await client.query('INSERT INTO audit_log ...')
    await client.query('COMMIT')
    return user
  } catch (error) {
    await client.query('ROLLBACK')
    throw error
  } finally {
    client.release()  // 事务结束，连接立即释放
  }
}
```

**必须使用 Session 模式**:
```typescript
// ❌ Transaction 模式不支持
async function useSessionFeatures() {
  const client = await pool.connect()

  // 修改会话参数
  await client.query('SET search_path TO custom_schema')

  // 预处理语句
  await client.query('PREPARE stmt AS SELECT * FROM users WHERE id = $1')
  await client.query('EXECUTE stmt (123)')

  // 临时表
  await client.query('CREATE TEMP TABLE tmp AS SELECT ...')

  client.release()
}
```

---

## 安装与配置

### 安装 PgBouncer

```bash
# CentOS/RHEL
sudo yum install -y pgbouncer

# Ubuntu/Debian
sudo apt-get update
sudo apt-get install -y pgbouncer

# 从源码编译（获取最新版本）
sudo yum install -y libevent-devel openssl-devel
wget https://www.pgbouncer.org/downloads/files/1.21.0/pgbouncer-1.21.0.tar.gz
tar xvf pgbouncer-1.21.0.tar.gz
cd pgbouncer-1.21.0
./configure --prefix=/usr/local/pgbouncer
make
sudo make install

# 查看版本
pgbouncer --version
```

### 基础配置

创建配置目录:

```bash
sudo mkdir -p /etc/pgbouncer
sudo chown postgres:postgres /etc/pgbouncer
```

创建 `/etc/pgbouncer/pgbouncer.ini`:

```ini
;; PgBouncer 配置文件

;;;
;;; 数据库定义
;;;
[databases]

; 直接连接到 PostgreSQL
mydb = host=192.168.1.11 port=5432 dbname=mydb

; 通过 HAProxy 连接（写）
mydb_write = host=haproxy.example.com port=5432 dbname=mydb

; 通过 HAProxy 连接（读）
mydb_read = host=haproxy.example.com port=5433 dbname=mydb

; 使用通配符（所有数据库）
* = host=192.168.1.11 port=5432

;;;
;;; 用户定义
;;;
[users]

; 特定用户配置
; user1 = pool_mode=session

;;;
;;; PgBouncer 配置
;;;
[pgbouncer]

;;;
;;; 基本配置
;;;

; 监听地址和端口
listen_addr = 0.0.0.0
listen_port = 6432

; 运行用户
user = postgres

; 认证配置
auth_type = md5
auth_file = /etc/pgbouncer/userlist.txt

; 管理员用户
admin_users = postgres, admin
stats_users = stats, postgres

;;;
;;; 连接池配置
;;;

; 池化模式（session, transaction, statement）
pool_mode = transaction

; 默认连接池大小
default_pool_size = 25

; 最小连接池大小
min_pool_size = 10

; 保留连接池大小
reserve_pool_size = 5

; 保留连接池超时
reserve_pool_timeout = 3

; 最大客户端连接数
max_client_conn = 2000

; 最大数据库连接数
max_db_connections = 100

; 最大用户连接数
max_user_connections = 100

;;;
;;; 超时配置
;;;

; 服务器连接超时
server_connect_timeout = 15

; 服务器登录超时
server_login_retry = 15

; 查询超时
query_timeout = 0

; 查询等待超时
query_wait_timeout = 120

; 客户端登录超时
client_login_timeout = 60

; 空闲超时
server_idle_timeout = 600
client_idle_timeout = 0

; 生命周期超时
server_lifetime = 3600

; 连接关闭超时
server_reset_query_always = 0
server_check_query = SELECT 1

;;;
;;; 日志配置
;;;

; 日志文件
logfile = /var/log/pgbouncer/pgbouncer.log

; PID 文件
pidfile = /var/run/pgbouncer/pgbouncer.pid

; 日志级别（0=DEBUG, 1=INFO, 2=WARNING, 3=ERROR）
log_connections = 1
log_disconnections = 1
log_pooler_errors = 1

; 统计信息
stats_period = 60

;;;
;;; 性能调优
;;;

; 最大准备语句数（session 模式）
max_prepared_statements = 0

; 服务器检查延迟
server_check_delay = 30

; TCP 相关
tcp_keepalive = 1
tcp_keepcnt = 5
tcp_keepidle = 60
tcp_keepintvl = 10

; TCP 用户超时
tcp_user_timeout = 0

; 应用名称支持
application_name_add_host = 0

;;;
;;; 安全配置
;;;

; 忽略启动参数
ignore_startup_parameters = extra_float_digits

; 禁用 pqexec
disable_pqexec = 0
```

### 创建用户列表

创建 `/etc/pgbouncer/userlist.txt`:

```txt
"postgres" "md5<MD5_HASH>"
"app_user" "md5<MD5_HASH>"
"readonly_user" "md5<MD5_HASH>"
```

生成 MD5 密码哈希:

```bash
# 方法 1: 使用 Python
python3 -c "import hashlib; print('md5' + hashlib.md5(b'passwordusername').hexdigest())"

# 方法 2: 使用 PostgreSQL
psql -U postgres -t -c "SELECT 'md5' || md5('password' || 'username')"

# 方法 3: 使用脚本
echo -n "passwordusername" | md5sum | awk '{print "md5"$1}'
```

示例:

```bash
# 用户: app_user, 密码: MyPassword123
python3 -c "import hashlib; print('md5' + hashlib.md5(b'MyPassword123app_user').hexdigest())"
# 输出: md5xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
```

更新 `userlist.txt`:

```txt
"app_user" "md5xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
```

### 设置权限

```bash
sudo chown postgres:postgres /etc/pgbouncer/pgbouncer.ini
sudo chown postgres:postgres /etc/pgbouncer/userlist.txt
sudo chmod 640 /etc/pgbouncer/pgbouncer.ini
sudo chmod 600 /etc/pgbouncer/userlist.txt

# 创建日志目录
sudo mkdir -p /var/log/pgbouncer
sudo chown postgres:postgres /var/log/pgbouncer

# 创建 PID 目录
sudo mkdir -p /var/run/pgbouncer
sudo chown postgres:postgres /var/run/pgbouncer
```

### 启动 PgBouncer

```bash
# 前台运行（测试）
pgbouncer -v /etc/pgbouncer/pgbouncer.ini

# 后台运行
pgbouncer -d /etc/pgbouncer/pgbouncer.ini

# 使用 systemd
sudo systemctl start pgbouncer
sudo systemctl enable pgbouncer

# 查看状态
sudo systemctl status pgbouncer

# 查看日志
sudo tail -f /var/log/pgbouncer/pgbouncer.log
```

### 创建 systemd 服务

创建 `/etc/systemd/system/pgbouncer.service`:

```ini
[Unit]
Description=PgBouncer connection pooler
After=network.target postgresql.service

[Service]
Type=forking
User=postgres
Group=postgres

ExecStart=/usr/bin/pgbouncer -d /etc/pgbouncer/pgbouncer.ini
ExecReload=/bin/kill -HUP $MAINPID

PIDFile=/var/run/pgbouncer/pgbouncer.pid

# Give a reasonable amount of time for the server to start up/shut down
TimeoutSec=300

# Restart on failure
Restart=on-failure
RestartSec=5s

[Install]
WantedBy=multi-user.target
```

重载并启动:

```bash
sudo systemctl daemon-reload
sudo systemctl start pgbouncer
sudo systemctl enable pgbouncer
```

---

## 配置参数详解

### 数据库配置

```ini
[databases]

; 基本格式
dbname = host=hostname port=5432 dbname=realdb

; 常用参数
mydb = host=192.168.1.11 port=5432 dbname=mydb \
       user=pgbouncer password=secret \
       pool_size=30 \
       pool_mode=transaction \
       connect_query='SELECT 1'

; 多主机（故障转移）
mydb = host=primary.db,standby.db port=5432 dbname=mydb

; 通配符数据库
* = host=192.168.1.11 port=5432

; 只读副本
mydb_read = host=192.168.1.12 port=5432 dbname=mydb
```

### 连接池参数

```ini
[pgbouncer]

;;;
;;; 连接池大小
;;;

; 默认连接池大小（每个 user+database 对）
default_pool_size = 25

; 最小连接池大小（保持的最小连接数）
min_pool_size = 10

; 保留连接池大小（额外的连接，用于突发流量）
reserve_pool_size = 5

; 保留连接池超时（秒）
reserve_pool_timeout = 3

; 最大数据库连接数（所有池的总和）
max_db_connections = 100

; 最大用户连接数（单个用户的最大连接）
max_user_connections = 100

; 最大客户端连接数（PgBouncer 接受的最大连接）
max_client_conn = 2000
```

**计算示例**:

```
场景: 2 个数据库 × 3 个用户 = 6 个连接池

default_pool_size = 25
→ 每个池 25 个连接
→ 总共: 6 × 25 = 150 个连接

max_db_connections = 100
→ 实际最多 100 个连接到数据库

max_client_conn = 2000
→ PgBouncer 可接受 2000 个客户端连接
```

### 超时参数

```ini
;;;
;;; 服务器端超时
;;;

; 服务器连接超时（秒）
server_connect_timeout = 15

; 服务器登录重试（秒）
server_login_retry = 15

; 服务器空闲超时（秒，0=禁用）
server_idle_timeout = 600

; 服务器生命周期（秒，0=禁用）
server_lifetime = 3600

; 服务器检查延迟（秒）
server_check_delay = 30

; 服务器快速关闭（秒）
server_fast_close = 15

;;;
;;; 客户端端超时
;;;

; 客户端登录超时（秒）
client_login_timeout = 60

; 客户端空闲超时（秒，0=禁用）
client_idle_timeout = 0

;;;
;;; 查询超时
;;;

; 查询超时（秒，0=禁用）
query_timeout = 0

; 查询等待超时（秒）
query_wait_timeout = 120

; 取消等待超时（秒）
cancel_wait_timeout = 10
```

**超时配置建议**:

```ini
; Web 应用
server_idle_timeout = 600      # 10 分钟
server_lifetime = 3600         # 1 小时
query_wait_timeout = 120       # 2 分钟

; 长连接应用
server_idle_timeout = 0        # 禁用
server_lifetime = 7200         # 2 小时
query_wait_timeout = 300       # 5 分钟

; 高并发场景
server_idle_timeout = 300      # 5 分钟
server_lifetime = 1800         # 30 分钟
query_wait_timeout = 60        # 1 分钟
```

### 日志参数

```ini
;;;
;;; 日志配置
;;;

; 日志文件路径
logfile = /var/log/pgbouncer/pgbouncer.log

; PID 文件路径
pidfile = /var/run/pgbouncer/pgbouncer.pid

; 是否记录连接
log_connections = 1

; 是否记录断开连接
log_disconnections = 1

; 是否记录池化器错误
log_pooler_errors = 1

; 统计信息周期（秒）
stats_period = 60

; 详细日志
verbose = 0
```

### 性能参数

```ini
;;;
;;; 性能优化
;;;

; TCP keepalive
tcp_keepalive = 1
tcp_keepcnt = 5
tcp_keepidle = 60
tcp_keepintvl = 10

; TCP 用户超时（毫秒，0=禁用）
tcp_user_timeout = 0

; SO_REUSEPORT（Linux 3.9+）
so_reuseport = 0

; 最大包大小（字节）
pkt_buf = 4096

; 最大数据包缓冲区数量
max_packet_size = 2147483647

; SBUF 大小
sbuf_loopcnt = 5

; 暂停超时
suspend_timeout = 10

; 服务器检查查询
server_check_query = SELECT 1

; 服务器重置查询
server_reset_query = DISCARD ALL

; 是否总是执行重置查询
server_reset_query_always = 0
```

---

## 认证配置

### 认证方式

#### 1. md5（推荐）

**配置**:

```ini
[pgbouncer]
auth_type = md5
auth_file = /etc/pgbouncer/userlist.txt
```

**userlist.txt**:

```txt
"app_user" "md5<hash>"
```

生成密码哈希:

```bash
python3 << 'EOF'
import hashlib
username = 'app_user'
password = 'MyPassword123'
hash_str = password + username
print(f'"{username}" "md5{hashlib.md5(hash_str.encode()).hexdigest()}"')
EOF
```

#### 2. scram-sha-256（PostgreSQL 10+）

**配置**:

```ini
[pgbouncer]
auth_type = scram-sha-256
auth_file = /etc/pgbouncer/userlist.txt
```

**userlist.txt**:

```txt
"app_user" "SCRAM-SHA-256$<iterations>:<salt>$<StoredKey>:<ServerKey>"
```

从 PostgreSQL 获取 SCRAM 密码:

```sql
-- 在 PostgreSQL 中执行
SELECT rolname, rolpassword FROM pg_authid WHERE rolname = 'app_user';
```

复制结果到 `userlist.txt`:

```txt
"app_user" "SCRAM-SHA-256$4096:xxxx$yyyy:zzzz"
```

#### 3. auth_query（动态认证）

**配置**:

```ini
[pgbouncer]
auth_type = md5
auth_query = SELECT usename, passwd FROM pg_shadow WHERE usename=$1
```

**优点**:
- 无需维护 userlist.txt
- 密码自动同步

**缺点**:
- 需要额外的数据库连接
- 性能稍低

**使用自定义认证表**:

```sql
-- 创建认证表
CREATE TABLE pgbouncer_users (
    username TEXT PRIMARY KEY,
    password TEXT NOT NULL
);

-- 插入用户
INSERT INTO pgbouncer_users (username, password)
VALUES ('app_user', 'md5' || md5('MyPassword123' || 'app_user'));

-- 授权
GRANT SELECT ON pgbouncer_users TO pgbouncer;
```

配置 PgBouncer:

```ini
[pgbouncer]
auth_type = md5
auth_query = SELECT username, password FROM pgbouncer_users WHERE username=$1
auth_user = pgbouncer
```

#### 4. trust（仅测试使用）

**配置**:

```ini
[pgbouncer]
auth_type = trust
```

**警告**: 仅用于开发/测试环境，生产环境禁用！

#### 5. cert（客户端证书）

**配置**:

```ini
[pgbouncer]
auth_type = cert
client_tls_sslmode = require
client_tls_ca_file = /etc/pgbouncer/ca.crt
client_tls_cert_file = /etc/pgbouncer/server.crt
client_tls_key_file = /etc/pgbouncer/server.key
```

### 认证选择建议

| 场景                | 推荐认证方式      | 原因                          |
|---------------------|-------------------|-------------------------------|
| 生产环境            | scram-sha-256     | 最安全                        |
| 兼容旧版 PG         | md5               | 兼容性好                      |
| 动态用户管理        | auth_query        | 自动同步密码                  |
| 内网环境            | md5 + auth_file   | 简单高效                      |
| 高安全要求          | cert              | 双向 TLS 认证                 |

---

## 连接池管理

### 连接到 PgBouncer

```bash
# 连接到业务数据库
psql -h localhost -p 6432 -U app_user -d mydb

# 连接到管理控制台
psql -h localhost -p 6432 -U postgres -d pgbouncer
```

### 管理命令

#### SHOW 命令

```sql
-- 显示数据库
SHOW DATABASES;

-- 显示连接池
SHOW POOLS;

-- 显示客户端连接
SHOW CLIENTS;

-- 显示服务器连接
SHOW SERVERS;

-- 显示统计信息
SHOW STATS;

-- 显示统计信息（重置）
SHOW STATS_TOTALS;

-- 显示统计信息（平均值）
SHOW STATS_AVERAGES;

-- 显示配置
SHOW CONFIG;

-- 显示 FDS（文件描述符）
SHOW FDS;

-- 显示 SOCKETS
SHOW SOCKETS;

-- 显示活动 SOCKETS
SHOW ACTIVE_SOCKETS;

-- 显示列表
SHOW LISTS;

-- 显示用户
SHOW USERS;

-- 显示版本
SHOW VERSION;

-- 显示帮助
SHOW HELP;
```

#### 管理命令

```sql
-- 重新加载配置
RELOAD;

-- 暂停所有数据库
PAUSE;

-- 暂停特定数据库
PAUSE mydb;

-- 恢复所有数据库
RESUME;

-- 恢复特定数据库
RESUME mydb;

-- 禁用数据库
DISABLE mydb;

-- 启用数据库
ENABLE mydb;

-- 杀掉特定数据库的连接
KILL mydb;

-- 暂停并等待所有连接关闭
SUSPEND;

-- 关闭 PgBouncer
SHUTDOWN;

-- 等待关闭
WAIT_CLOSE;
```

### 监控连接池状态

```sql
-- 查看连接池状态
pgbouncer=# SHOW POOLS;
 database  |   user    | cl_active | cl_waiting | sv_active | sv_idle | sv_used | sv_tested | sv_login | maxwait | maxwait_us | pool_mode
-----------+-----------+-----------+------------+-----------+---------+---------+-----------+----------+---------+------------+-----------
 mydb      | app_user  |        15 |          3 |        10 |       5 |      10 |         0 |        0 |       2 |     123456 | transaction
```

**字段说明**:
- `cl_active`: 活动的客户端连接
- `cl_waiting`: 等待服务器连接的客户端
- `sv_active`: 活动的服务器连接
- `sv_idle`: 空闲的服务器连接
- `sv_used`: 被使用的服务器连接
- `sv_tested`: 正在测试的服务器连接
- `sv_login`: 正在登录的服务器连接
- `maxwait`: 最大等待时间（秒）
- `pool_mode`: 池化模式

### 监控统计信息

```sql
-- 查看统计信息
pgbouncer=# SHOW STATS;
 database  | total_xact_count | total_query_count | total_received | total_sent | total_xact_time | total_query_time | total_wait_time | avg_xact_count | avg_query_count | avg_recv | avg_sent | avg_xact_time | avg_query_time | avg_wait_time
-----------+------------------+-------------------+----------------+------------+-----------------+------------------+-----------------+----------------+-----------------+----------+----------+---------------+----------------+---------------
 mydb      |           123456 |            234567 |     1234567890 | 2345678901 |        12345678 |         23456789 |          123456 |           1234 |            2345 |    12345 |    23456 |            12 |             23 |             1
```

**关键指标**:
- `total_xact_count`: 总事务数
- `total_query_count`: 总查询数
- `total_xact_time`: 总事务时间（微秒）
- `total_query_time`: 总查询时间（微秒）
- `total_wait_time`: 总等待时间（微秒）
- `avg_xact_time`: 平均事务时间（微秒）
- `avg_query_time`: 平均查询时间（微秒）
- `avg_wait_time`: 平均等待时间（微秒）

### 监控脚本

创建 `/usr/local/bin/pgbouncer-monitor.sh`:

```bash
#!/bin/bash
# PgBouncer 监控脚本

PGBOUNCER_HOST="localhost"
PGBOUNCER_PORT="6432"
PGBOUNCER_USER="postgres"

# 连接池状态
echo "=== Connection Pools ==="
psql -h $PGBOUNCER_HOST -p $PGBOUNCER_PORT -U $PGBOUNCER_USER \
     -d pgbouncer -t -c "SHOW POOLS" | column -t

# 统计信息
echo ""
echo "=== Statistics ==="
psql -h $PGBOUNCER_HOST -p $PGBOUNCER_PORT -U $PGBOUNCER_USER \
     -d pgbouncer -t -c "SHOW STATS" | column -t

# 客户端连接
echo ""
echo "=== Client Connections ==="
psql -h $PGBOUNCER_HOST -p $PGBOUNCER_PORT -U $PGBOUNCER_USER \
     -d pgbouncer -t -c "SELECT database, user, COUNT(*) as count FROM (SHOW CLIENTS) AS c GROUP BY database, user" | column -t

# 服务器连接
echo ""
echo "=== Server Connections ==="
psql -h $PGBOUNCER_HOST -p $PGBOUNCER_PORT -U $PGBOUNCER_USER \
     -d pgbouncer -t -c "SELECT database, user, state, COUNT(*) as count FROM (SHOW SERVERS) AS s GROUP BY database, user, state" | column -t
```

使用:

```bash
chmod +x /usr/local/bin/pgbouncer-monitor.sh
./pgbouncer-monitor.sh
```

---

## 监控与诊断

### Prometheus + PgBouncer Exporter

安装 PgBouncer Exporter:

```bash
# 下载
wget https://github.com/spreaker/prometheus-pgbouncer-exporter/releases/download/v1.0.0/pgbouncer_exporter-1.0.0.linux-amd64.tar.gz
tar xvf pgbouncer_exporter-1.0.0.linux-amd64.tar.gz
sudo mv pgbouncer_exporter /usr/local/bin/

# 创建 systemd 服务
sudo tee /etc/systemd/system/pgbouncer_exporter.service > /dev/null <<'EOF'
[Unit]
Description=PgBouncer Exporter
After=network.target pgbouncer.service

[Service]
Type=simple
User=postgres
Environment="PGBOUNCER_EXPORTER_HOST=localhost"
Environment="PGBOUNCER_EXPORTER_PORT=6432"
Environment="PGBOUNCER_EXPORTER_DATABASE=pgbouncer"
Environment="PGBOUNCER_EXPORTER_USER=postgres"
ExecStart=/usr/local/bin/pgbouncer_exporter
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

# 启动
sudo systemctl daemon-reload
sudo systemctl start pgbouncer_exporter
sudo systemctl enable pgbouncer_exporter

# 验证
curl http://localhost:9127/metrics | grep pgbouncer
```

### 关键监控指标

```prometheus
# 连接池使用率
pgbouncer_pools_server_active_connections / pgbouncer_pools_server_max_connections * 100

# 等待客户端数
pgbouncer_pools_client_waiting_connections

# 平均等待时间
pgbouncer_stats_avg_wait_time_seconds

# 事务率
rate(pgbouncer_stats_total_xact_count[5m])

# 查询率
rate(pgbouncer_stats_total_query_count[5m])
```

### Grafana Dashboard

导入 Dashboard ID: **11577** (PgBouncer Dashboard)

或手动创建面板:

```json
{
  "panels": [
    {
      "title": "Active Connections",
      "targets": [
        {
          "expr": "pgbouncer_pools_server_active_connections"
        }
      ]
    },
    {
      "title": "Waiting Clients",
      "targets": [
        {
          "expr": "pgbouncer_pools_client_waiting_connections"
        }
      ]
    },
    {
      "title": "Transaction Rate",
      "targets": [
        {
          "expr": "rate(pgbouncer_stats_total_xact_count[5m])"
        }
      ]
    }
  ]
}
```

### 告警规则

创建 `pgbouncer_alerts.yml`:

```yaml
groups:
  - name: pgbouncer
    interval: 30s
    rules:
      # 等待客户端过多
      - alert: PgBouncerHighWaitingClients
        expr: pgbouncer_pools_client_waiting_connections > 10
        for: 2m
        labels:
          severity: warning
        annotations:
          summary: "PgBouncer has high waiting clients"
          description: "Database {{ $labels.database }} has {{ $value }} waiting clients"

      # 连接池使用率过高
      - alert: PgBouncerHighPoolUsage
        expr: (pgbouncer_pools_server_active_connections / pgbouncer_pools_server_max_connections) > 0.9
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "PgBouncer pool usage is high"
          description: "Database {{ $labels.database }} pool usage is {{ $value | humanizePercentage }}"

      # 平均等待时间过长
      - alert: PgBouncerHighWaitTime
        expr: pgbouncer_stats_avg_wait_time_seconds > 1
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "PgBouncer has high wait time"
          description: "Database {{ $labels.database }} average wait time is {{ $value }}s"

      # PgBouncer 宕机
      - alert: PgBouncerDown
        expr: up{job="pgbouncer"} == 0
        for: 1m
        labels:
          severity: critical
        annotations:
          summary: "PgBouncer is down"
          description: "PgBouncer instance {{ $labels.instance }} is down"
```

---

## 性能调优

### 连接池大小调优

**计算公式**:

```
default_pool_size = (核心数 × 2) + 有效磁盘数
```

**示例**:

```
服务器: 8 核 CPU, 2 块 SSD
default_pool_size = (8 × 2) + 2 = 18

保守: 15-20
激进: 20-30
```

**调优步骤**:

1. **从小开始**: `default_pool_size = 10`
2. **监控等待**: 查看 `cl_waiting` 和 `maxwait`
3. **逐步增加**: 如果等待多，增加到 15, 20, 25...
4. **观察数据库**: 监控 PostgreSQL CPU 和 I/O
5. **找到平衡点**: 等待少 + 数据库负载合理

**不同场景的配置**:

```ini
# 场景 1: 高并发 Web 应用
[pgbouncer]
pool_mode = transaction
default_pool_size = 25
min_pool_size = 10
reserve_pool_size = 5
max_client_conn = 2000

# 场景 2: 低并发分析型应用
[pgbouncer]
pool_mode = session
default_pool_size = 10
min_pool_size = 5
reserve_pool_size = 2
max_client_conn = 100

# 场景 3: 混合型应用
[pgbouncer]
pool_mode = transaction
default_pool_size = 20
min_pool_size = 10
reserve_pool_size = 10
max_client_conn = 1000
```

### 超时参数调优

```ini
;;;
;;; 快速失败策略（推荐）
;;;

; 客户端快速失败
query_wait_timeout = 30        # 等待 30 秒后失败
client_login_timeout = 15      # 登录 15 秒超时

; 服务器连接快速失败
server_connect_timeout = 5     # 连接 5 秒超时
server_login_retry = 3         # 登录重试 3 秒

; 保持连接池活跃
server_idle_timeout = 300      # 5 分钟空闲超时
server_lifetime = 1800         # 30 分钟生命周期

;;;
;;; 宽松策略（长连接应用）
;;;

; 客户端宽松
query_wait_timeout = 120
client_login_timeout = 60

; 服务器宽松
server_connect_timeout = 15
server_login_retry = 15

; 保持长连接
server_idle_timeout = 0        # 禁用空闲超时
server_lifetime = 3600         # 1 小时生命周期
```

### 系统参数调优

编辑 `/etc/sysctl.conf`:

```conf
# 文件句柄
fs.file-max = 2097152

# 网络参数
net.ipv4.ip_local_port_range = 1024 65535
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_fin_timeout = 30
net.core.somaxconn = 65535
net.core.netdev_max_backlog = 65535
net.ipv4.tcp_max_syn_backlog = 65535

# TCP keepalive
net.ipv4.tcp_keepalive_time = 600
net.ipv4.tcp_keepalive_intvl = 10
net.ipv4.tcp_keepalive_probes = 5
```

应用:

```bash
sudo sysctl -p
```

设置 PgBouncer 进程限制:

```bash
# 编辑 systemd 服务
sudo systemctl edit pgbouncer
```

添加:

```ini
[Service]
LimitNOFILE=65536
LimitNPROC=65536
```

重启:

```bash
sudo systemctl daemon-reload
sudo systemctl restart pgbouncer
```

### 性能测试

使用 `pgbench`:

```bash
# 直连 PostgreSQL
pgbench -h postgres-server -p 5432 -U app_user -c 100 -j 10 -T 60 mydb

# 通过 PgBouncer
pgbench -h pgbouncer-server -p 6432 -U app_user -c 100 -j 10 -T 60 mydb

# 对比结果
# 关注: TPS, 延迟, 连接时间
```

---

## 与应用集成

### Node.js (pg)

```typescript
// src/database/index.ts
import { Pool } from 'pg'

// 直连 PostgreSQL（不推荐）
const directPool = new Pool({
  host: 'postgres-server',
  port: 5432,
  database: 'mydb',
  user: 'app_user',
  password: process.env.DB_PASSWORD,
  max: 20,  // 受限于 PostgreSQL max_connections
})

// 通过 PgBouncer（推荐）
const pool = new Pool({
  host: 'pgbouncer-server',
  port: 6432,  // PgBouncer 端口
  database: 'mydb',
  user: 'app_user',
  password: process.env.DB_PASSWORD,
  max: 100,  // 可以更大，PgBouncer 会管理
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 5000,
})

// 事务模式使用示例
export async function createUser(data: any) {
  const client = await pool.connect()
  try {
    await client.query('BEGIN')
    const result = await client.query(
      'INSERT INTO users (name, email) VALUES ($1, $2) RETURNING *',
      [data.name, data.email]
    )
    await client.query('COMMIT')
    return result.rows[0]
  } catch (error) {
    await client.query('ROLLBACK')
    throw error
  } finally {
    client.release()  // 释放回连接池
  }
}

// 只读查询
export async function getUsers() {
  const result = await pool.query('SELECT * FROM users')
  return result.rows
}
```

### Python (psycopg2)

```python
# database.py
import os
import psycopg2
from psycopg2 import pool

# 创建连接池
connection_pool = psycopg2.pool.ThreadedConnectionPool(
    minconn=1,
    maxconn=100,  # 通过 PgBouncer 可以更大
    host='pgbouncer-server',
    port=6432,
    database='mydb',
    user='app_user',
    password=os.environ['DB_PASSWORD']
)

def create_user(name, email):
    conn = connection_pool.getconn()
    try:
        with conn:
            with conn.cursor() as cur:
                cur.execute(
                    'INSERT INTO users (name, email) VALUES (%s, %s) RETURNING *',
                    (name, email)
                )
                return cur.fetchone()
    finally:
        connection_pool.putconn(conn)

def get_users():
    conn = connection_pool.getconn()
    try:
        with conn.cursor() as cur:
            cur.execute('SELECT * FROM users')
            return cur.fetchall()
    finally:
        connection_pool.putconn(conn)
```

### Go (pgx)

```go
// database.go
package database

import (
    "context"
    "fmt"
    "os"

    "github.com/jackc/pgx/v5/pgxpool"
)

var pool *pgxpool.Pool

func Init() error {
    config, err := pgxpool.ParseConfig(fmt.Sprintf(
        "host=pgbouncer-server port=6432 user=app_user password=%s dbname=mydb pool_max_conns=100",
        os.Getenv("DB_PASSWORD"),
    ))
    if err != nil {
        return err
    }

    pool, err = pgxpool.NewWithConfig(context.Background(), config)
    return err
}

func CreateUser(name, email string) error {
    ctx := context.Background()

    tx, err := pool.Begin(ctx)
    if err != nil {
        return err
    }
    defer tx.Rollback(ctx)

    _, err = tx.Exec(ctx,
        "INSERT INTO users (name, email) VALUES ($1, $2)",
        name, email,
    )
    if err != nil {
        return err
    }

    return tx.Commit(ctx)
}

func GetUsers() ([]User, error) {
    rows, err := pool.Query(context.Background(), "SELECT * FROM users")
    if err != nil {
        return nil, err
    }
    defer rows.Close()

    var users []User
    for rows.Next() {
        var user User
        err := rows.Scan(&user.ID, &user.Name, &user.Email)
        if err != nil {
            return nil, err
        }
        users = append(users, user)
    }

    return users, rows.Err()
}
```

### Java (HikariCP + JDBC)

```java
// DatabaseConfig.java
import com.zaxxer.hikari.HikariConfig;
import com.zaxxer.hikari.HikariDataSource;
import javax.sql.DataSource;

public class DatabaseConfig {
    private static HikariDataSource dataSource;

    public static DataSource getDataSource() {
        if (dataSource == null) {
            HikariConfig config = new HikariConfig();
            config.setJdbcUrl("jdbc:postgresql://pgbouncer-server:6432/mydb");
            config.setUsername("app_user");
            config.setPassword(System.getenv("DB_PASSWORD"));
            config.setMaximumPoolSize(100);  // 通过 PgBouncer 可以更大
            config.setMinimumIdle(10);
            config.setConnectionTimeout(5000);
            config.setIdleTimeout(30000);

            dataSource = new HikariDataSource(config);
        }
        return dataSource;
    }

    public static void createUser(String name, String email) throws SQLException {
        Connection conn = getDataSource().getConnection();
        try {
            conn.setAutoCommit(false);
            PreparedStatement stmt = conn.prepareStatement(
                "INSERT INTO users (name, email) VALUES (?, ?)"
            );
            stmt.setString(1, name);
            stmt.setString(2, email);
            stmt.executeUpdate();
            conn.commit();
        } catch (SQLException e) {
            conn.rollback();
            throw e;
        } finally {
            conn.close();
        }
    }
}
```

### 注意事项

**Transaction 模式限制**:

```typescript
// ❌ 不支持: 预处理语句
await client.query('PREPARE stmt AS SELECT * FROM users WHERE id = $1')
await client.query('EXECUTE stmt', [123])

// ✅ 支持: 直接参数化查询
await client.query('SELECT * FROM users WHERE id = $1', [123])

// ❌ 不支持: SET 命令
await client.query('SET search_path TO custom_schema')

// ✅ 支持: 在连接字符串中设置
const pool = new Pool({
  connectionString: 'postgresql://...?options=-c search_path=custom_schema'
})

// ❌ 不支持: 临时表
await client.query('CREATE TEMP TABLE tmp AS SELECT ...')

// ✅ 支持: 使用 CTE
await client.query('WITH tmp AS (SELECT ...) SELECT * FROM tmp')
```

---

## 与 HAProxy 集成

### 架构图

```
Application
    │
    ▼
PgBouncer (6432)
    │
    ├──► HAProxy:5432 (Write) ──► PostgreSQL Primary
    │
    └──► HAProxy:5433 (Read)  ──┬─► PostgreSQL Standby 1
                                 ├─► PostgreSQL Standby 2
                                 └─► PostgreSQL Standby 3
```

### 配置示例

**pgbouncer.ini**:

```ini
[databases]

; 写数据库（通过 HAProxy）
mydb_write = host=haproxy.example.com port=5432 dbname=mydb pool_size=25

; 读数据库（通过 HAProxy）
mydb_read = host=haproxy.example.com port=5433 dbname=mydb pool_size=50

; 通配符（默认写）
* = host=haproxy.example.com port=5432

[pgbouncer]
pool_mode = transaction
max_client_conn = 2000
default_pool_size = 25
```

**应用代码**:

```typescript
// 写连接池
const writePool = new Pool({
  host: 'pgbouncer-server',
  port: 6432,
  database: 'mydb_write',
  user: 'app_user',
  password: process.env.DB_PASSWORD,
  max: 50,
})

// 读连接池
const readPool = new Pool({
  host: 'pgbouncer-server',
  port: 6432,
  database: 'mydb_read',
  user: 'app_user',
  password: process.env.DB_PASSWORD,
  max: 100,
})

// 写操作
export async function createUser(data: any) {
  const client = await writePool.connect()
  try {
    await client.query('BEGIN')
    const result = await client.query('INSERT INTO users ...')
    await client.query('COMMIT')
    return result
  } catch (error) {
    await client.query('ROLLBACK')
    throw error
  } finally {
    client.release()
  }
}

// 读操作
export async function getUsers() {
  return readPool.query('SELECT * FROM users')
}
```

---

## 常见问题排查

### 1. PgBouncer 无法启动

**错误**: `LOG could not create socket: Too many open files`

**解决**:

```bash
# 检查文件句柄限制
ulimit -n

# 增加限制
sudo systemctl edit pgbouncer
```

添加:

```ini
[Service]
LimitNOFILE=65536
```

重启:

```bash
sudo systemctl daemon-reload
sudo systemctl restart pgbouncer
```

### 2. 客户端等待过多

**排查**:

```sql
pgbouncer=# SHOW POOLS;
 database | cl_waiting | sv_active | sv_idle
----------+------------+-----------+---------
 mydb     |         50 |        25 |       0
```

**解决**:

```ini
; 增加连接池大小
default_pool_size = 50

; 增加保留连接
reserve_pool_size = 10
```

### 3. 认证失败

**错误**: `ERROR no such user`

**排查**:

```bash
# 检查 userlist.txt
cat /etc/pgbouncer/userlist.txt

# 重新生成密码哈希
python3 -c "import hashlib; print('md5' + hashlib.md5(b'passwordusername').hexdigest())"

# 重新加载配置
psql -h localhost -p 6432 -U postgres -d pgbouncer -c "RELOAD"
```

### 4. 连接池耗尽

**排查**:

```sql
pgbouncer=# SHOW POOLS;
 sv_active | sv_idle | maxwait
-----------+---------+---------
        25 |       0 |     120  -- 最大等待 120 秒
```

**解决**:

```ini
; 检查应用是否正确释放连接
; 增加连接池
default_pool_size = 50

; 减少连接生命周期
server_lifetime = 600
server_idle_timeout = 300
```

### 5. Transaction 模式兼容性问题

**错误**: `ERROR prepared statement "stmt" does not exist`

**原因**: Transaction 模式不支持预处理语句

**解决**:

```typescript
// ❌ 错误用法
await client.query('PREPARE stmt AS ...')

// ✅ 正确用法
await client.query('SELECT * FROM users WHERE id = $1', [123])

// 或使用 Session 模式
// pgbouncer.ini: pool_mode = session
```

---

## 最佳实践

### 1. 选择合适的池化模式

- ✅ 90% 场景使用 **transaction** 模式
- ✅ 需要会话特性时使用 **session** 模式
- ✅ 纯只读查询考虑 **statement** 模式
- ❌ 避免混合使用多种模式

### 2. 连接池大小配置

- ✅ 从小开始，逐步调优
- ✅ 监控 `cl_waiting` 和 `maxwait`
- ✅ 考虑数据库 CPU 和 I/O 能力
- ❌ 不要设置过大的连接池

### 3. 认证安全

- ✅ 生产环境使用 **scram-sha-256**
- ✅ `userlist.txt` 设置 `600` 权限
- ✅ 定期轮换密码
- ❌ 避免使用 **trust** 模式

### 4. 监控告警

- ✅ 部署 Prometheus + Grafana
- ✅ 监控等待客户端数
- ✅ 监控连接池使用率
- ✅ 设置告警规则

### 5. 高可用

- ✅ 部署多个 PgBouncer 实例
- ✅ 使用 HAProxy 做负载均衡
- ✅ 配置健康检查
- ✅ 定期测试故障转移

### 6. 应用集成

- ✅ 应用层也使用连接池
- ✅ 正确处理事务（BEGIN/COMMIT/ROLLBACK）
- ✅ 及时释放连接（finally 块）
- ❌ 避免长时间占用连接

### 7. 性能优化

- ✅ 优化系统参数（文件句柄、网络）
- ✅ 设置合理的超时时间
- ✅ 使用 TCP keepalive
- ✅ 定期重启连接（server_lifetime）

### 8. 日志管理

- ✅ 启用连接日志（开发/测试）
- ✅ 禁用连接日志（生产，性能优先）
- ✅ 配置日志轮转
- ✅ 定期检查错误日志

### 9. 灾难恢复

- ✅ 备份配置文件
- ✅ 文档化配置参数
- ✅ 准备应急预案
- ✅ 定期演练故障恢复

### 10. 测试验证

- ✅ 性能测试（pgbench）
- ✅ 故障测试（杀掉进程）
- ✅ 负载测试（高并发）
- ✅ 兼容性测试（应用功能）

---

## 总结

PgBouncer 是 PostgreSQL 高可用架构中不可或缺的连接池组件，通过连接复用大幅提升数据库性能和可扩展性。

**关键点**:
1. **池化模式**: Transaction 模式适合 90% 场景
2. **连接池大小**: 从小开始，监控调优
3. **认证方式**: scram-sha-256 或 md5 + auth_file
4. **监控告警**: Prometheus + Grafana 监控关键指标
5. **与 HAProxy 集成**: 实现读写分离 + 连接池
6. **应用集成**: 正确处理事务，及时释放连接
7. **性能调优**: 系统参数 + PgBouncer 配置优化
8. **高可用**: 多 PgBouncer + HAProxy 负载均衡

**最佳实践**:
```
Application (1000+ clients)
    ↓
PgBouncer (6432) - transaction mode
    ↓ (25 connections)
HAProxy (5432/5433) - load balancing
    ↓ (read-write split)
PostgreSQL (Primary + Standby)
```

**下一步**:
- 部署 PgBouncer + HAProxy 集成环境
- 配置监控和告警系统
- 执行性能测试和调优
- 实践故障转移和恢复

**参考资源**:
- PgBouncer 官方文档: https://www.pgbouncer.org/
- PgBouncer FAQ: https://www.pgbouncer.org/faq.html
- PostgreSQL Connection Pooling: https://wiki.postgresql.org/wiki/Number_Of_Database_Connections

---

✅ **Task #4 完成: 05-load-balancing.md + 06-connection-pool.md 已创建**
