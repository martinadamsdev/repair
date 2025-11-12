# 🚀 部署流程完整指南

> 从零到生产环境的完整部署手册

---

## 📋 目录

1. [部署前准备](#部署前准备)
2. [开发环境部署](#开发环境部署)
3. [生产环境部署](#生产环境部署)
4. [验证与测试](#验证与测试)
5. [故障排查](#故障排查)

---

## 🎯 部署前准备

### 系统要求

#### 开发环境（最低配置）

| 资源 | 要求 |
|------|------|
| CPU | 4 核心 |
| 内存 | 8GB RAM |
| 磁盘 | 50GB 可用空间 (SSD) |
| OS | macOS 12+, Ubuntu 20.04+, Windows 11 + WSL2 |

#### 生产环境（推荐配置）

| 资源 | 要求 |
|------|------|
| CPU | 8 核心+ (16 核推荐) |
| 内存 | 16GB RAM+ (32GB 推荐) |
| 磁盘 | 200GB+ NVMe SSD |
| 网络 | 1Gbps+ |
| OS | Ubuntu 22.04 LTS / RHEL 9 |

### 软件依赖检查

```bash
# 检查 Podman
podman --version
# 要求: 4.0+

# 检查 Podman Compose
podman compose version
# 要求: 1.0+

# 检查 Bun
bun --version
# 要求: 1.0+

# 检查 Git
git --version
# 要求: 2.30+

# 检查磁盘空间
df -h

# 检查可用内存
free -h
```

### 安装依赖（如果缺少）

#### macOS

```bash
# 安装 Homebrew（如果没有）
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# 安装 Podman
brew install podman podman-compose

# 初始化 Podman 虚拟机
podman machine init --cpus 4 --memory 8192 --disk-size 100
podman machine start

# 安装 Bun
curl -fsSL https://bun.sh/install | bash
```

#### Ubuntu/Debian

```bash
# 更新系统
sudo apt update && sudo apt upgrade -y

# 安装 Podman
sudo apt install -y podman podman-compose

# 安装 Bun
curl -fsSL https://bun.sh/install | bash

# 安装其他工具
sudo apt install -y postgresql-client redis-tools curl wget
```

---

## 💻 开发环境部署

### Step 1: 准备项目

```bash
# 1. 克隆项目（如果还没有）
git clone https://github.com/your-org/repair.git
cd repair

# 2. 备份当前工作
git stash save "backup before microservices migration"

# 3. 创建并切换到微服务分支
git switch -c feature/micro

# 4. 创建必要目录
mkdir -p infrastructure/podman
```

### Step 2: 复制配置文件

```bash
# 复制所有配置文件到 infrastructure/podman
cp -r docs/micro/configs/* infrastructure/podman/

# 进入配置目录
cd infrastructure/podman
```

### Step 3: 配置环境变量

```bash
# 复制环境变量模板
cp .env.example .env

# 编辑 .env 文件
nano .env  # 或使用 vim, code 等编辑器

# 必须修改以下配置（使用强密码）:
# - POSTGRES_PASSWORD
# - POSTGRES_REPLICATION_PASSWORD
# - REDIS_PASSWORD
# - BETTER_AUTH_SECRET
# - MINIO_ROOT_PASSWORD
# - GRAFANA_PASSWORD
```

### Step 4: 生成开发环境 SSL 证书

```bash
# 运行证书生成脚本
bash scripts/generate-ssl-dev.sh

# 验证证书已生成
ls -la traefik/certs/
# 应该看到: cert.pem, key.pem
```

### Step 5: 启动基础设施层

```bash
# 5.1 启动 etcd 集群（分布式协调）
podman compose up -d etcd1 etcd2 etcd3

# 等待 etcd 集群初始化（30秒）
echo "⏳ 等待 etcd 集群启动..."
sleep 30

# 验证 etcd 集群健康
podman exec etcd1 etcdctl \
  --endpoints=http://etcd1:2379,http://etcd2:2379,http://etcd3:2379 \
  endpoint health

# 5.2 启动 MinIO（S3 对象存储，用于备份）
podman compose up -d minio

# 等待 MinIO 启动
sleep 10

# 验证 MinIO
curl -f http://localhost:9000/minio/health/live && echo "✅ MinIO 正常"
```

### Step 6: 启动数据库集群

```bash
# 6.1 启动 PostgreSQL Primary（主库）
podman compose up -d postgres-primary

# 等待主库初始化（60秒）
echo "⏳ 等待主库初始化..."
sleep 60

# 验证主库启动
podman exec postgres-primary pg_isready -U postgres && echo "✅ 主库正常"

# 6.2 启动 PostgreSQL Replicas（从库）
podman compose up -d postgres-replica1 postgres-replica2

# 等待从库同步（30秒）
echo "⏳ 等待从库同步..."
sleep 30

# 6.3 验证 Patroni 集群
podman exec postgres-primary patronictl -c /etc/patroni.yml list

# 预期输出:
# + Cluster: repair-cluster (7xxx) -----+----+-----------+
# | Member            | Host | Role    | State   | TL | Lag in MB |
# +-------------------+------+---------+---------+----+-----------+
# | postgres-primary  | ...  | Leader  | running |  1 |           |
# | postgres-replica1 | ...  | Replica | running |  1 |         0 |
# | postgres-replica2 | ...  | Replica | running |  1 |         0 |
```

### Step 7: 启动负载均衡层

```bash
# 7.1 启动 HAProxy（数据库负载均衡）
podman compose up -d haproxy

# 验证 HAProxy
curl -f http://localhost:7000/stats && echo "✅ HAProxy 正常"

# 7.2 启动 PgBouncer（连接池）
podman compose up -d pgbouncer

# 验证 PgBouncer
podman exec pgbouncer psql -h localhost -p 6432 -U postgres -d pgbouncer -c "SHOW POOLS;"
```

### Step 8: 启动缓存层

```bash
# 8.1 启动 Redis Master
podman compose up -d redis-master

# 8.2 启动 Redis Replicas
podman compose up -d redis-replica1 redis-replica2

# 验证 Redis 集群
podman exec redis-master redis-cli -a redis123 --no-auth-warning INFO replication
```

### Step 9: 启动监控系统

```bash
# 9.1 启动 Exporters（指标导出）
podman compose up -d postgres-exporter node-exporter redis-exporter

# 9.2 启动 Prometheus
podman compose up -d prometheus

# 验证 Prometheus
curl -f http://localhost:9090/-/healthy && echo "✅ Prometheus 正常"

# 9.3 启动 Grafana
podman compose up -d grafana

# 等待 Grafana 启动
sleep 15

# 访问 Grafana
echo "📊 Grafana: http://localhost:3030 (admin/admin123)"
```

### Step 10: 启动微服务

```bash
# 10.1 启动 Traefik（API 网关）
podman compose up -d traefik

# 10.2 启动应用服务
podman compose up -d gateway auth-service user-service

# 等待服务启动
sleep 20
```

### Step 11: 验证部署

```bash
# 查看所有服务状态
podman compose ps

# 所有服务都应该是 "Up" 状态

# 测试健康检查
curl -k https://localhost/health
curl -k https://localhost/api/auth/health
curl -k https://localhost/api/users/health

# 访问管理界面
echo "
🎉 部署成功！访问以下地址:

📊 Grafana 监控: http://localhost:3030 (admin/admin123)
📈 Prometheus:   http://localhost:9090
🔀 HAProxy 统计: http://localhost:7000/stats (admin/admin)
🚦 Traefik:      http://localhost:8080
💾 MinIO:        http://localhost:9001 (minioadmin/minioadmin123)
🌐 API Gateway:  https://localhost
"
```

---

## 🏭 生产环境部署

### 生产环境检查清单

在生产环境部署前，确保完成以下检查：

- [ ] **安全检查**
  - [ ] 所有默认密码已修改为强密码
  - [ ] 已配置真实的 SSL 证书（Let's Encrypt 或购买的证书）
  - [ ] 防火墙已正确配置
  - [ ] 仅开放必要端口（80, 443）
  - [ ] SSH 密钥认证已启用

- [ ] **资源检查**
  - [ ] 服务器满足推荐配置（16GB+ RAM, 8+ CPU）
  - [ ] 磁盘空间充足（200GB+）
  - [ ] 网络带宽充足（1Gbps+）
  - [ ] 已配置磁盘监控告警

- [ ] **备份检查**
  - [ ] WAL-G 备份已配置
  - [ ] 备份存储已配置（S3 或 MinIO）
  - [ ] 已测试备份恢复流程
  - [ ] 已配置备份监控告警

- [ ] **监控检查**
  - [ ] Prometheus 告警规则已配置
  - [ ] Grafana 仪表盘已导入
  - [ ] 告警通知已配置（邮件/Slack/钉钉）
  - [ ] 日志收集已配置

- [ ] **高可用检查**
  - [ ] Patroni 自动故障转移已测试
  - [ ] 数据库主从复制正常
  - [ ] HAProxy 健康检查正常
  - [ ] Redis 主从复制正常

### 生产环境部署步骤

#### 1. 服务器准备

```bash
# 1.1 更新系统
sudo apt update && sudo apt upgrade -y

# 1.2 配置时区
sudo timedatectl set-timezone Asia/Shanghai

# 1.3 配置主机名
sudo hostnamectl set-hostname repair-prod-01

# 1.4 禁用 swap（推荐用于数据库服务器）
sudo swapoff -a
sudo sed -i '/ swap / s/^/#/' /etc/fstab

# 1.5 调整内核参数
sudo tee /etc/sysctl.d/99-postgresql.conf > /dev/null <<EOF
# 内存管理
vm.swappiness = 10
vm.overcommit_memory = 2
vm.overcommit_ratio = 80

# 网络优化
net.core.somaxconn = 1024
net.ipv4.tcp_max_syn_backlog = 4096
net.ipv4.tcp_keepalive_time = 600
net.ipv4.tcp_keepalive_intvl = 30
net.ipv4.tcp_keepalive_probes = 10

# 文件系统
fs.file-max = 1000000
fs.aio-max-nr = 1048576
EOF

# 应用内核参数
sudo sysctl -p /etc/sysctl.d/99-postgresql.conf

# 1.6 配置文件描述符限制
sudo tee -a /etc/security/limits.conf > /dev/null <<EOF
* soft nofile 65536
* hard nofile 65536
* soft nproc 65536
* hard nproc 65536
EOF
```

#### 2. 防火墙配置

```bash
# 2.1 安装 UFW（如果没有）
sudo apt install -y ufw

# 2.2 配置防火墙规则
# 仅开放必要端口
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow ssh
sudo ufw allow 80/tcp    # HTTP
sudo ufw allow 443/tcp   # HTTPS

# 内网访问（根据实际情况调整）
# sudo ufw allow from 10.0.0.0/8 to any port 5432  # PostgreSQL
# sudo ufw allow from 10.0.0.0/8 to any port 6379  # Redis

# 启用防火墙
sudo ufw --force enable
sudo ufw status
```

#### 3. SSL 证书配置（Let's Encrypt）

```bash
# 3.1 安装 Certbot（如果手动申请证书）
sudo apt install -y certbot

# 3.2 申请证书（使用 standalone 模式）
# 注意：需要停止 Traefik 或使用 DNS 验证
sudo certbot certonly --standalone \
  -d your-domain.com \
  -d www.your-domain.com \
  --email admin@your-domain.com \
  --agree-tos

# 证书位置：
# 证书: /etc/letsencrypt/live/your-domain.com/fullchain.pem
# 私钥: /etc/letsencrypt/live/your-domain.com/privkey.pem

# 3.3 复制证书到 Traefik 目录
sudo cp /etc/letsencrypt/live/your-domain.com/fullchain.pem \
  infrastructure/podman/traefik/certs/cert.pem
sudo cp /etc/letsencrypt/live/your-domain.com/privkey.pem \
  infrastructure/podman/traefik/certs/key.pem

# 3.4 设置权限
sudo chmod 600 infrastructure/podman/traefik/certs/key.pem
sudo chmod 644 infrastructure/podman/traefik/certs/cert.pem

# 或者使用 Traefik 自动申请（推荐）
# 修改 .env 文件：
# ACME_EMAIL=admin@your-domain.com
# Traefik 会自动申请和续期证书
```

#### 4. 生产环境配置

```bash
# 4.1 修改 .env 文件
cd infrastructure/podman
nano .env

# 必须修改的配置：
# - NODE_ENV=production
# - POSTGRES_PASSWORD=<强密码>
# - POSTGRES_REPLICATION_PASSWORD=<强密码>
# - REDIS_PASSWORD=<强密码>
# - BETTER_AUTH_SECRET=<32位随机字符串>
# - BETTER_AUTH_URL=https://your-domain.com/api/auth
# - MINIO_ROOT_PASSWORD=<强密码>
# - GRAFANA_PASSWORD=<强密码>

# 生成强密码：
openssl rand -base64 32

# 4.2 调整资源限制（根据服务器配置）
# 编辑 .env:
# POSTGRES_SHARED_BUFFERS=4GB
# POSTGRES_EFFECTIVE_CACHE_SIZE=12GB
# POSTGRES_MAX_CONNECTIONS=500
# PGBOUNCER_DEFAULT_POOL_SIZE=50
# REDIS_MAXMEMORY=4gb
```

#### 5. 配置外部备份存储

如果使用 AWS S3 或阿里云 OSS：

```bash
# 5.1 修改 .env 文件
# 替换 MinIO 配置为真实的 S3
AWS_ENDPOINT=https://s3.amazonaws.com  # 或阿里云/腾讯云 endpoint
AWS_ACCESS_KEY_ID=<your-access-key>
AWS_SECRET_ACCESS_KEY=<your-secret-key>
AWS_REGION=us-east-1
WALG_S3_BUCKET=your-backup-bucket

# 5.2 禁用 MinIO 服务
# 编辑 docker-compose.yml，注释掉 minio 服务
```

#### 6. 启动生产环境

```bash
# 按照开发环境的步骤 5-10 启动所有服务
# 唯一区别：使用真实的 SSL 证书和生产配置

# 查看日志确保无错误
podman compose logs -f
```

---

## ✅ 验证与测试

### 数据库集群验证

```bash
# 1. 检查 Patroni 集群状态
podman exec postgres-primary patronictl -c /etc/patroni.yml list

# 预期输出：所有节点 State 都是 running

# 2. 检查主从复制延迟
podman exec postgres-primary psql -U postgres -c "
  SELECT
    application_name,
    client_addr,
    state,
    sync_state,
    pg_wal_lsn_diff(pg_current_wal_lsn(), sent_lsn) AS lag_bytes
  FROM pg_stat_replication;
"

# 预期：lag_bytes 应该为 0 或很小的值（<1MB）

# 3. 测试写入主库，读取从库
# 写入主库
podman exec postgres-primary psql -U postgres -d repair -c "
  CREATE TABLE IF NOT EXISTS test_replication (
    id SERIAL PRIMARY KEY,
    message TEXT,
    created_at TIMESTAMP DEFAULT NOW()
  );
  INSERT INTO test_replication (message) VALUES ('Test from primary');
"

# 读取从库（应该能看到刚才的数据）
sleep 1
podman exec postgres-replica1 psql -U postgres -d repair -c "
  SELECT * FROM test_replication;
"

# 4. 验证从库只读
# 应该失败
podman exec postgres-replica1 psql -U postgres -d repair -c "
  INSERT INTO test_replication (message) VALUES ('Test from replica');
"
# 预期错误: cannot execute INSERT in a read-only transaction
```

### 故障转移测试

```bash
# 1. 模拟主库故障
podman stop postgres-primary

# 2. 观察 Patroni 自动故障转移（30秒内）
watch -n 1 'podman exec postgres-replica1 patronictl -c /etc/patroni.yml list'

# 预期：30秒内，某个 Replica 会变成 Leader

# 3. 恢复原主库
podman start postgres-primary

# 4. 观察原主库变成 Replica
podman exec postgres-replica1 patronictl -c /etc/patroni.yml list

# 5. 清理测试表
podman exec postgres-primary psql -U postgres -d repair -c "
  DROP TABLE IF EXISTS test_replication;
"
```

### 负载均衡测试

```bash
# 1. 查看 HAProxy 统计
curl http://localhost:7000/stats
# 或在浏览器打开查看图形界面

# 2. 测试读负载均衡
# 多次执行以下命令，观察连接到不同的从库
for i in {1..10}; do
  podman exec user-service psql \
    -h haproxy -p 5433 -U postgres -d repair \
    -c "SELECT inet_server_addr(), inet_server_port();"
done

# 预期：轮询连接到不同的从库 IP
```

### 监控系统验证

```bash
# 1. 检查 Prometheus 目标状态
curl http://localhost:9090/api/v1/targets | jq '.data.activeTargets[] | {job:.labels.job, health:.health}'

# 预期：所有目标都是 "up" 状态

# 2. 访问 Grafana
echo "打开 http://localhost:3030"
echo "默认用户名/密码: admin/admin123"

# 3. 导入 PostgreSQL 仪表盘
# Grafana UI: Dashboards -> Import -> 输入 ID: 9628
# 选择 Prometheus 数据源

# 4. 查看关键指标
# - Database Connections
# - Replication Lag
# - Query Performance
# - Cache Hit Ratio
```

### API 功能测试

```bash
# 1. 测试用户注册
curl -k -X POST https://localhost/api/auth/sign-up \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "password": "Test123456",
    "name": "Test User"
  }'

# 2. 测试用户登录
curl -k -X POST https://localhost/api/auth/sign-in \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test@example.com",
    "password": "Test123456"
  }'

# 3. 测试获取用户列表
curl -k https://localhost/api/users
```

---

## 🔧 故障排查

### 常见问题

#### 1. etcd 集群启动失败

**症状**：etcd 容器不断重启

**排查**：
```bash
# 查看日志
podman logs etcd1

# 常见原因：
# - 端口被占用
# - 数据目录权限问题
# - 集群配置错误

# 解决：
# 清理 etcd 数据并重启
podman compose down
podman volume rm repair_etcd1_data repair_etcd2_data repair_etcd3_data
podman compose up -d etcd1 etcd2 etcd3
```

#### 2. Patroni 无法启动

**症状**：PostgreSQL 容器启动后立即退出

**排查**：
```bash
# 查看 Patroni 日志
podman logs postgres-primary

# 常见原因：
# - etcd 未就绪
# - 配置文件错误
# - 数据目录已初始化但配置不匹配

# 解决：
# 确保 etcd 正常
podman exec etcd1 etcdctl endpoint health

# 重新初始化数据库
podman compose down postgres-primary
podman volume rm repair_postgres_primary_data
podman compose up -d postgres-primary
```

#### 3. 主从复制不同步

**症状**：从库延迟很大或停止同步

**排查**：
```bash
# 主库检查复制状态
podman exec postgres-primary psql -U postgres -c "
  SELECT * FROM pg_stat_replication;
"

# 从库检查复制延迟
podman exec postgres-replica1 psql -U postgres -c "
  SELECT
    CASE WHEN pg_last_wal_receive_lsn() = pg_last_wal_replay_lsn()
      THEN 0
      ELSE EXTRACT(EPOCH FROM now() - pg_last_xact_replay_timestamp())
    END AS lag_seconds;
"

# 解决：
# 如果延迟持续很大，考虑重建从库
podman exec postgres-replica1 patronictl -c /etc/patroni.yml reinit repair-cluster postgres-replica1
```

#### 4. PgBouncer 连接失败

**症状**：应用无法连接到 PgBouncer

**排查**：
```bash
# 测试 PgBouncer
podman exec pgbouncer psql -h localhost -p 6432 -U postgres -d repair -c "SELECT 1;"

# 查看 PgBouncer 日志
podman logs pgbouncer

# 检查用户列表
podman exec pgbouncer cat /etc/pgbouncer/userlist.txt

# 解决：
# 重新生成用户列表
podman exec postgres-primary psql -U postgres -c "
  SELECT concat('\"', usename, '\" \"', passwd, '\"')
  FROM pg_shadow
  WHERE usename = 'postgres';
" > infrastructure/podman/pgbouncer/userlist.txt

# 重启 PgBouncer
podman compose restart pgbouncer
```

#### 5. SSL 证书错误

**症状**：浏览器显示证书不安全

**排查**：
```bash
# 检查证书有效期
openssl x509 -in infrastructure/podman/traefik/certs/cert.pem -noout -dates

# 检查证书域名
openssl x509 -in infrastructure/podman/traefik/certs/cert.pem -noout -text | grep -A 1 "Subject Alternative Name"

# 解决：
# 开发环境：信任自签名证书
# 生产环境：使用 Let's Encrypt 或购买的证书
```

### 日志查看命令

```bash
# 查看所有服务日志
podman compose logs -f

# 查看特定服务日志
podman compose logs -f postgres-primary
podman compose logs -f haproxy
podman compose logs -f auth-service

# 查看最近 100 行日志
podman compose logs --tail=100 postgres-primary

# 搜索错误日志
podman compose logs | grep -i error
```

---

## 📊 部署后检查清单

部署完成后，使用此清单验证系统：

- [ ] 所有容器都在运行（`podman compose ps`）
- [ ] etcd 集群健康（3个节点都是 healthy）
- [ ] Patroni 集群正常（1个 Leader + 2个 Replica）
- [ ] 主从复制延迟 < 1秒
- [ ] HAProxy 健康检查通过
- [ ] PgBouncer 连接池正常
- [ ] Redis 主从复制正常
- [ ] Prometheus 所有目标都是 UP
- [ ] Grafana 可以访问并显示数据
- [ ] API 接口可以正常访问（/health）
- [ ] 可以成功注册和登录用户
- [ ] SSL 证书正常（浏览器无警告）
- [ ] 日志无严重错误（ERROR, FATAL）

---

## 🔄 后续维护

### 日常运维任务

| 任务 | 频率 | 命令 |
|------|------|------|
| 检查集群状态 | 每天 | `patronictl list` |
| 查看备份状态 | 每天 | 检查 MinIO/S3 |
| 查看监控告警 | 每天 | Grafana |
| 数据库备份 | 自动 | WAL-G (cron) |
| 日志清理 | 每周 | `podman system prune` |
| 证书续期 | 自动 | Traefik (Let's Encrypt) |
| 系统更新 | 每月 | `apt update && apt upgrade` |

详见 [运维手册](./12-operations.md)

---

**下一步**: [运维手册](./12-operations.md) →
